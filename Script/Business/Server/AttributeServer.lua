---
--- AttributeServer —— 服务端属性接线模块（业务侧，可直接改）
---
--- 角色：把属性系统接到玩家/怪物生命周期上。服务端启动时注册属性定义，
---       监听"玩家初始化"事件给玩家载入属性；并提供怪物接线入口。
---
--- ─── 接线时序 ──────────────────────────────────────────────────────────
---   OnServerStart           → AttributeProfile.install()(注册公式) + 订阅 Player.Initialized
---   收到 Player.Initialized  → 读存档档案 → AttributeProfile.setup(玩家属性就绪+同步)
---   玩家退出(你的离场钩子)   → OnPlayerLeave(uid) 清属性数据
---   刷怪逻辑                 → AttributeServer.setupMonster(mobId, actor, classId, level)
---
--- 依赖：本模块需在 ServerBootstrap 注册才会被框架启动。

local M      = require("Script.System.Kernel.M")
local Module = M.Module
local Log    = M.Log
local AS      = M.AttributeSystem
local Profile = require("Script.Business.Attribute.AttributeProfile")

---@class AttributeServer : Module
local AttributeServer = Module.define("AttributeServer")

-- 存档字段键(number;与其它系统的存档键避免冲突,自行规划区段)
local KEY = { Class = 101, Level = 102, Equips = 103 }

--------------------------------------------------------------------------------
-- 生命周期
--------------------------------------------------------------------------------

function AttributeServer:OnServerStart()
    Log.Info("[AttributeServer] start")
    Profile.install()
    self:On("Player.Initialized", self.OnPlayerInitialized)
end

function AttributeServer:OnServerStop()
    Log.Info("[AttributeServer] stop")
end

--------------------------------------------------------------------------------
-- 玩家接线
--------------------------------------------------------------------------------

--- 玩家初始化完成 → 载入属性(entityId 用 uid)
---@param info table { controller, playerKey, uid }
function AttributeServer:OnPlayerInitialized(info)
    local uid = info.uid
    Profile.setup(uid, info.controller, self:loadProfile(uid))
    Log.Info("[AttributeServer] 玩家属性就绪 uid=", uid,
        "Atk=", AS.get(uid, "Atk"):toString(),
        "MaxHP=", AS.get(uid, "MaxHP"):toString())
end

--- 从存档读职业/等级/装备(未加载或无值则给默认)
--- ★ 前提:玩家存档应已 ArchiveSystem.Load(uid)；否则这里走默认值
---@param uid number
---@return table profile
function AttributeServer:loadProfile(uid)
    local Archive = M.ArchiveSystem
    return {
        classId = Archive.GetField(uid, KEY.Class)  or 1,
        level   = Archive.GetField(uid, KEY.Level)  or 1,
        equips  = Archive.GetField(uid, KEY.Equips) or {},
        buffs   = {},
    }
end

--- 玩家退出时调(在你的离场钩子里)：清属性数据 + 解除同步
---@param uid number
function AttributeServer:OnPlayerLeave(uid)
    Profile.teardown(uid)
end

--------------------------------------------------------------------------------
-- 怪物接线（在你的刷怪逻辑里，对每个需外显属性的怪物调一次）
--------------------------------------------------------------------------------

--- 怪物属性接线
---@param mobId any 业务分配的实体 id(怪物无 uid，需全局唯一,如 "mob:"..index)
---@param actor any 怪物 actor(供 Sync 解析复制组件)
---@param classId any 怪物种类配置 id(对应 AttrClass 行)
---@param level number 怪物等级
function AttributeServer.setupMonster(mobId, actor, classId, level)
    Profile.setup(mobId, actor, { classId = classId, level = level })
end

--- 怪物销毁时调：清属性数据
---@param mobId any
function AttributeServer.removeMonster(mobId)
    Profile.teardown(mobId)
end

return AttributeServer
