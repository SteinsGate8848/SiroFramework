---
--- EventSystem —— 纯 Lua 进程内事件总线（观察者模式）
---
--- 风格：事件名注册分发 + owner 维度托管清理，数据模型与分发语义对齐 Framework/Net，
---       但本层零引擎依赖（只 require Core 自身），可原样搬到任意 Lua 工程。
---
--- 定位：本地、同端、同步的"机制"。它只负责"谁关心什么、发生了就通知谁"，
---       不认识引擎事件，也不跨网络。把引擎事件（OnPlayerLeave 等）接进来、
---       或跨端广播，是 Framework/业务层的适配职责（见 Core/README 末注）。
---
--- 数据模型：双层字典（与 Net 同构）
---   _handlers : Dictionary< eventName(string) -> bucket >
---   bucket    : Dictionary< owner(any)        -> fn >
--- "每个 owner 对每个事件至多一个 handler"由 bucket 的 key 唯一性天然保证：
---   同 (event, owner) 重复 On 即覆盖，无需手写查找/去重。
---   不传 owner 时自动分配一枚匿名令牌，使多个匿名订阅互不覆盖；On 返回该令牌，
---   可凭它精确 Off。
---
--- 分发快照：Emit 时对 bucket 取值快照后再逐个调用，故 handler 内部可安全地
---   On/Off（含退订自己），不影响本次派发。
---
--- 可实例化：与 Net（包裹全局 RPC 通道、故为单例）不同，事件总线无唯一全局资源，
---   可按需开多个（全局一个 + 某系统私有一个）。需要进程级共享时用 EventSystem.Default()。
---
--- 用法：
---   local EventSystem = require("Script.Core.EventSystem")
---   local bus = EventSystem.new()
---   bus:On("PlayerDied", function(who, by) ... end, self)  -- 带 owner，便于批量注销
---   bus:Emit("PlayerDied", victim, killer)                 -- 透传任意参数给 handler
---   bus:Off("PlayerDied", self)                            -- 注销单个
---   bus:OffOwner(self)                                     -- 注销该 owner 的全部订阅
---
---   local token = bus:On("Tick", function(dt) ... end)     -- 不带 owner：返回令牌
---   bus:Off("Tick", token)

local class      = require("Script.System.Utils.Class")
local Dictionary = require("Script.System.Utils.Collections.Dictionary")
local ArrayList  = require("Script.System.Utils.Collections.ArrayList")
local LogSystem        = require("Script.System.LogSystem")

---@class EventSystem
---@field _handlers Dictionary eventName(string) -> bucket(Dictionary: owner -> fn)
---@field new fun():EventSystem 创建一个独立的事件总线实例
local EventSystem = class("EventSystem")

--------------------------------------------------------------------------------
-- 私有校验 / 辅助
--------------------------------------------------------------------------------

--- 校验事件名是公开 API 必备：非空字符串
---@param eventName any 待校验的事件名
---@param context string 调用上下文（拼入错误信息）
local function _checkEventName(eventName, context)
    if type(eventName) ~= "string" or eventName == "" then
        error(string.format("[EventSystem%s] eventName must be a non-empty string, got '%s'",
            context, type(eventName)), 3)
    end
end

--- 校验 handler 是函数
---@param fn any 待校验的回调
---@param context string 调用上下文（拼入错误信息）
local function _checkHandler(fn, context)
    if type(fn) ~= "function" then
        error(string.format("[EventSystem%s] handler must be a function, got '%s'",
            context, type(fn)), 3)
    end
end

--- 取事件对应的 bucket（Emit/Pipeline 公用快照入口）
---@param self EventSystem 总线实例
---@param eventName string 事件名
---@return Dictionary|nil bucket owner->fn 的桶；不存在返回 nil
local function _getBucket(self, eventName)
    return self._handlers:Get(eventName)
end

--- 构造函数
function EventSystem:ctor()
    self._handlers = Dictionary.new("string")
end

--------------------------------------------------------------------------------
-- 订阅 / 退订
--------------------------------------------------------------------------------

--- 订阅事件，同 (eventName, owner) 重复订阅即覆盖
---@param eventName string 事件名
---@param fn fun(...):any 回调，参数为 Emit 透传的实参
---@param owner any|nil 持有者（建议传 self）；省略则自动分配匿名令牌
---@return any owner 实际使用的 owner（不传时为新分配的匿名令牌），可用于 Off
function EventSystem:On(eventName, fn, owner)
    _checkEventName(eventName, ":On")
    _checkHandler(fn, ":On")
    -- 不传 owner 时分配独立令牌，避免多个匿名订阅互相覆盖
    owner = owner or {}
    local bucket = self._handlers:GetOrAdd(eventName, function() return Dictionary.new() end)
    bucket:Set(owner, fn)
    LogSystem.Debug("[EventSystem] On", eventName)
    return owner
end

--- 退订单个订阅；owner 为 nil 表示清空该事件全部订阅
---@param eventName string 事件名
---@param owner any|nil 持有者；nil 时整桶移除
function EventSystem:Off(eventName, owner)
    _checkEventName(eventName, ":Off")
    local bucket = _getBucket(self, eventName)
    if not bucket then return end
    if owner == nil then
        self._handlers:Remove(eventName)
        return
    end
    bucket:Remove(owner)
    if bucket:IsEmpty() then
        self._handlers:Remove(eventName)
    end
end

--- 退订某 owner 的全部订阅（不限事件名），用于对象销毁时一次性清理
---@param owner any 持有者；nil 无意义，直接返回
function EventSystem:OffOwner(owner)
    if owner == nil then return end
    local emptied = ArrayList.new("string")
    self._handlers:ForEach(function(eventName, bucket)
        bucket:Remove(owner)
        if bucket:IsEmpty() then emptied:Add(eventName) end
    end)
    emptied:ForEach(function(eventName) self._handlers:Remove(eventName) end)
end

--- 清空所有事件的所有订阅
function EventSystem:Clear()
    self._handlers:Clear()
end

--------------------------------------------------------------------------------
-- 派发
--------------------------------------------------------------------------------

--- 触发事件：按订阅顺序无关地调用全部 handler，并把额外参数原样透传
--- ★ 取值快照后再调用，故 handler 内部可安全 On/Off（含退订自己）
---@param eventName string 事件名
---@param ... any 透传给 handler 的参数
---@return number count 被调用的 handler 数量
function EventSystem:Emit(eventName, ...)
    _checkEventName(eventName, ":Emit")
    local bucket = _getBucket(self, eventName)
    if not bucket then return 0 end
    local fns = bucket:GetValues()
    LogSystem.Debug("[EventSystem] Emit", eventName, "->", #fns, "listener(s)")
    for i = 1, #fns do
        fns[i](...)
    end
    return #fns
end

--- 归约/管道式派发：用于"否决/改值"型事件（订阅者返回值有意义）
--- 以 value 为种子依次喂给每个 handler：handler(value, ...) -> newValue，用其返回值更新 value
---
--- ★ handler "不 return" 等于透传 ★
---   handler 返回 nil 视为不改变 value（不是把 value 改成 nil）。所以业务里
---   "条件分支没 return" 是**安全行为**，等同于"我对这个 value 没意见"。例：
---     function MyMod:OnCanFire(allow)
---         if isCooldown then return false end   -- 否决
---         -- 不 return = 透传 allow，无影响
---     end
---   这意味着改值/否决 handler 不会因为"忘 return"把 value 写成 nil 让引擎崩。
---
--- 典型用途：
---   - 否决：value=true，handler `return value and 自己的决定`，任一否决即 false
---   - 改值：value=伤害数，handler 返回修改后的数
---
--- 同样取值快照，handler 内可安全 On/Off。
---@param eventName string 事件名
---@param value any 种子值（引擎默认值）
---@param ... any 透传给 handler 的附加参数（在 value 之后）
---@return any value 归约后的最终值
function EventSystem:Pipeline(eventName, value, ...)
    _checkEventName(eventName, ":Pipeline")
    local bucket = _getBucket(self, eventName)
    if not bucket then return value end
    local fns = bucket:GetValues()
    for i = 1, #fns do
        local r = fns[i](value, ...)
        if r ~= nil then value = r end
    end
    return value
end

--- 历史名：与 Pipeline 完全等价，保留以兼容现有调用（新代码建议用 Pipeline）
---@param eventName string 事件名
---@param value any 种子值
---@param ... any 透传给 handler 的附加参数
---@return any value 归约后的最终值
function EventSystem:EmitRequest(eventName, value, ...)
    return self:Pipeline(eventName, value, ...)
end

--- 某事件当前是否有订阅者
---@param eventName string 事件名
---@return boolean hasListener 是否存在订阅者
function EventSystem:HasListener(eventName)
    local bucket = _getBucket(self, eventName)
    return bucket ~= nil and not bucket:IsEmpty()
end

--------------------------------------------------------------------------------
-- 进程级共享实例（按需使用；不需要全局共享时直接 EventSystem.new()）
--------------------------------------------------------------------------------

---@type EventSystem|nil
local _default = nil

--- 获取进程级共享的默认总线（懒创建），跨模块通信的简便接入点
---@return EventSystem bus 进程级共享总线
function EventSystem.Default()
    if _default == nil then
        _default = EventSystem.new()
    end
    return _default
end

return EventSystem
