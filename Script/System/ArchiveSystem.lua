---
--- ArchiveSystem —— 玩家存档门面（Facade）
---
--- ─── 模式定位 ─────────────────────────────────────────────────────────────
--- 这是一个**门面（Facade Pattern）**：把"绿洲 UGCPlayerStateSystem 的整表读写 + per-UID 内存
--- 缓存维护"封装为业务友好的"加载 → 按字段读写 → 持久化"的简洁 API。
---
---   业务侧：    ArchiveSystem.SetField(uid, "gold", 100)
---   门面背后：  全表读 → 改字段 → 全表写 + 内存缓存 + 校验 + 日志
---
--- 业务**不直接接触 UGCPlayerStateSystem**。这是"通过门面共享数据"的核心机制：
--- ShopServer 改金币、QuestServer 加奖励，两个业务**互不感知**，都只调本门面。
---
--- ─── 门面隔离了哪些复杂度 ────────────────────────────────────────────────
---   • 整表 vs 字段：引擎只提供整表 IO，业务习惯按字段读写
---   • IO 频次：内存缓存避免每次 IO，由门面维护
---   • 输入校验：uid/key 类型校验集中在门面，业务侧不必每处再判
---   • 错误降级：未 Load 调 Save 不让引擎炸，门面拦截并 LogSystem.Warn
---   • API 稳定：将来换引擎/换后端，业务零改动，只改门面内部
---
--- ─── 形态 ────────────────────────────────────────────────────────────────
---   普通 Lua 表（非 Module 子类，不注册 Bootstrap）。状态仅限**内存缓存**（per UID）。
---   端：所有操作走服务端（UGCPlayerStateSystem 仅服务端有效）。
---   依赖：业务 → 本门面；本门面绝不 require 业务。
---
--- ─── 用法（典型链路由业务层在玩家登录/退出钩子里驱动）────────────────
---   登录时：    ArchiveSystem.Load(uid)              从存档加载到缓存（若无返回空 table）
---   游戏时：    ArchiveSystem.SetField(uid, k, v)    写缓存
---               ArchiveSystem.GetField(uid, k)       读缓存
---               ArchiveSystem.Inc(uid, k, delta)     原子自增（统计/计数）
---               ArchiveSystem.Get(uid)               取整张表（只读副本语义）
---   退出时：    ArchiveSystem.Save(uid)              缓存 → 持久化
---               ArchiveSystem.Drop(uid)              释放缓存
---   游戏结束：  ArchiveSystem.SaveAll()              全员持久化（★必须在结算上报之前调用！）
---
--- ─── 注意 ────────────────────────────────────────────────────────────────
---   • 单玩家存档容量 256KB 上限
---   • 发送结算数据后再调 Save 会丢档（官方限制）
---   • 不支持单字段删除接口，将字段设为 nil 即等同删除
---   • 调试环境跨 DS 仅一次会话有效；正式环境持久化

local LogSystem = require("Script.System.LogSystem")
local Storage   = require("Script.Platform.Api.Storage")

---@class ArchiveSystem
local ArchiveSystem = {}

---@type table<number, table> per-UID 缓存
local _cache = {}

--------------------------------------------------------------------------------
-- 私有校验
--------------------------------------------------------------------------------

---@param uid number|string 待校验的 UID
---@param context string 错误提示上下文（如 ":Load"）
---@return number 规范化后的 number 形式 UID
local function _checkUid(uid, context)
    local n = tonumber(uid)
    if not n then
        error(string.format("[ArchiveSystem%s] uid 必须是 number 或可 tonumber 的值，got '%s'",
            context, tostring(uid)), 3)
    end
    return n
end

---@param key any 待校验的 key
---@param context string 错误提示上下文（如 ":GetField"）
local function _checkKey(key, context)
    if type(key) ~= "number" then
        error(string.format("[ArchiveSystem%s] key 必须是 number，got '%s'", context, type(key)), 3)
    end
end

--------------------------------------------------------------------------------
-- 加载 / 持久化
--------------------------------------------------------------------------------

--- 从官方存档加载到缓存（同 UID 重复调用会覆盖缓存为磁盘版本）。
---@param uid number|string 玩家 UID
---@return table 已加载的存档表（即缓存引用，可直接修改后 Save）
function ArchiveSystem.Load(uid)
    uid = _checkUid(uid, ":Load")
    ---@type table
    local data = Storage.read(uid)
    if type(data) ~= "table" then
        data = {}
    end
    _cache[uid] = data
    LogSystem.Info("[ArchiveSystem] Load uid=", uid, "data=", data)
    return data
end

--- 把指定 UID 的缓存写入官方存档。
---@param uid number|string
---@return boolean 是否写入（缓存不存在时返回 false 且不调官方接口）
function ArchiveSystem.Save(uid)
    uid = _checkUid(uid, ":Save")
    local data = _cache[uid]
    if data == nil then
        LogSystem.Warn("[ArchiveSystem] Save 跳过：uid=", uid, "未加载或已 Drop")
        return false
    end
    Storage.write(uid, data)
    LogSystem.Info("[ArchiveSystem] Save uid=", uid)
    return true
end

--- 全员持久化（遍历当前所有缓存逐个 Save）。
--- 务必在发送结算数据**之前**调用；之后调用官方接口会丢档。
---@return number 已写入的玩家数量
function ArchiveSystem.SaveAll()
    local n = 0
    for uid, _ in pairs(_cache) do
        Storage.write(uid, _cache[uid])
        n = n + 1
    end
    LogSystem.Info("[ArchiveSystem] SaveAll 写入", n, "份")
    return n
end

--- 释放某 UID 的内存缓存（不影响磁盘）。一般在 Save 后、玩家退出时调用。
---@param uid number|string
function ArchiveSystem.Drop(uid)
    uid = _checkUid(uid, ":Drop")
    if _cache[uid] then
        _cache[uid] = nil
        LogSystem.Info("[ArchiveSystem] Drop uid=", uid)
    end
end

--------------------------------------------------------------------------------
-- 游戏内操作（读写缓存；不触磁盘）
--------------------------------------------------------------------------------

--- 取整张缓存表（未 Load 时返回 nil）。直接修改返回值等同于改缓存。
---@param uid number|string
---@return table|nil
function ArchiveSystem.Get(uid)
    uid = _checkUid(uid, ":Get")
    return _cache[uid]
end

--- 该 UID 是否已加载到缓存
---@param uid number|string
---@return boolean
function ArchiveSystem.HasData(uid)
    uid = _checkUid(uid, ":HasData")
    return _cache[uid] ~= nil
end

--- 读单字段
---@param uid number|string
---@param key number
---@return any|nil 字段值；未 Load 或键不存在返回 nil
function ArchiveSystem.GetField(uid, key)
    uid = _checkUid(uid, ":GetField")
    _checkKey(key, ":GetField")
    local t = _cache[uid]
    return t and t[key] or nil
end

--- 写单字段（必须先 Load，否则返回 false 不写）
---@param uid number|string
---@param key number
---@param value any （nil 即删除该字段）
---@return boolean 是否写入
function ArchiveSystem.SetField(uid, key, value)
    uid = _checkUid(uid, ":SetField")
    _checkKey(key, ":SetField")
    local t = _cache[uid]
    if not t then
        LogSystem.Warn("[ArchiveSystem] SetField 跳过：uid=", uid, "未 Load，请先 ArchiveSystem.Load(uid)")
        return false
    end
    t[key] = value
    return true
end

--- 数值字段自增（常用于统计/计数）。未 Load 返回 nil；非数值字段从 0 起算。
---@param uid number|string
---@param key number
---@param delta number 增量（可为负）
---@return number|nil 自增后的值
function ArchiveSystem.Inc(uid, key, delta)
    uid = _checkUid(uid, ":Inc")
    _checkKey(key, ":Inc")
    if type(delta) ~= "number" then
        error("[ArchiveSystem:Inc] delta 必须是 number", 2)
    end
    local t = _cache[uid]
    if not t then
        LogSystem.Warn("[ArchiveSystem] Inc 跳过：uid=", uid, "未 Load")
        return nil
    end
    local v = (type(t[key]) == "number") and t[key] or 0
    v = v + delta
    t[key] = v
    return v
end

return ArchiveSystem
