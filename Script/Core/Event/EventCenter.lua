---
--- EventCenter —— 名字索引的事件中心（总线）
---
--- 风格：class 化模块，遵循 Core 注解/分段规范。
--- 定位：在 Event 对象之上提供"按名字"的统一入口。发布方与订阅方都只引用事件名，
---       互不持有对方，达成全局解耦（适合 GameEvents 这类跨模块语义事件）。
---
--- 关键点：
---   - Define(name, kind) 一处声明事件名与类型；On/Emit 据此多态分发，调用方无需知道类型
---   - On/Emit/Off/OffOwner/HasHandler 全部委托给对应的 Event 对象，自身只做名字→Event 的路由
---   - 未声明的事件名 On/Emit 直接报错（fail fast，避免拼写漂移静默吞掉）
---
--- 用法：
---   local center = EventCenter.Default()
---   center:Define("Player.Died", EventCenter.Kind.Notify)
---   center:On("Player.Died", function(info) ... end, self)
---   center:Emit("Player.Died", { uid = 1 })
---
---   center:Define("Pawn.TakeDamage", EventCenter.Kind.Request)
---   local finalDmg = center:Emit("Pawn.TakeDamage", 100, extra)   -- 折叠返回
---

local class = require("Script.Core.Class")
local Dictionary = require("Script.Core.Collections.Dictionary")
local Log = require("Script.Core.Log.Log")
local NotifyEvent = require("Script.Core.Event.NotifyEvent")
local RequestEvent = require("Script.Core.Event.RequestEvent")
local DelegateEvent = require("Script.Core.Event.DelegateEvent")

---@class EventCenter 名字索引事件中心
---@field _events Dictionary name -> Event
---@field new fun():EventCenter
local EventCenter = class("EventCenter")

--- 事件类型枚举
---@class EventCenter.Kind
---@field Notify string 无返回值（多播）
---@field Request string 有返回值（折叠）
---@field Delegate string 委托（单播）
EventCenter.Kind = {
    Notify   = "notify",
    Request  = "request",
    Delegate = "delegate",
}

-- 类型 -> Event 子类工厂
local _factories = {
    notify   = NotifyEvent,
    request  = RequestEvent,
    delegate = DelegateEvent,
}

--- 构造函数
function EventCenter:ctor()
    self._events = Dictionary.new("string")
end

--- 取已声明的事件，未声明则报错（fail fast）
---@param name string 事件名
---@param context string 调用上下文（拼入错误信息）
---@return Event event
function EventCenter:_get(name, context)
    local event = self._events:Get(name)
    if event == nil then
        error(string.format("[EventCenter%s] 事件 '%s' 未声明，请先 Define", context, tostring(name)), 3)
    end
    return event
end

--------------------------------------------------------------------------------
-- 声明
--------------------------------------------------------------------------------

--- 声明一个事件及其类型；重复声明会警告并保留原有
---@param name string 事件名
---@param kind string|nil 见 EventCenter.Kind，默认 Notify
---@return Event event 对应的事件对象（也可直接持有）
function EventCenter:Define(name, kind)
    kind = kind or EventCenter.Kind.Notify
    local factory = _factories[kind]
    if factory == nil then
        error(string.format("[EventCenter:Define] 未知事件类型 '%s'", tostring(kind)), 2)
    end
    if self._events:ContainsKey(name) then
        Log:Warn("事件 %s 已声明，重复 Define 已忽略", name)
        return self._events:Get(name)
    end
    local event = factory.new()
    self._events:Add(name, event)
    return event
end

--------------------------------------------------------------------------------
-- 订阅 / 退订
--------------------------------------------------------------------------------

--- 订阅
---@param name string 事件名
---@param handler fun(...):any 回调
---@param owner any|nil 持有者（建议传 self）
---@return any owner 实际 owner，可用于 Off
function EventCenter:On(name, handler, owner)
    return self:_get(name, ":On"):On(handler, owner)
end

--- 退订单个 owner（事件不存在则忽略）
---@param name string 事件名
---@param owner any 持有者
function EventCenter:Off(name, owner)
    local event = self._events:Get(name)
    if event then
        event:Off(owner)
    end
end

--- 退订某 owner 在所有事件上的订阅（对象销毁时一次性清理）
---@param owner any 持有者
function EventCenter:OffOwner(owner)
    if owner == nil then return end
    ---@param event Event
    self._events:ForEach(function(_, event)
        event:Off(owner)
    end)
end

--------------------------------------------------------------------------------
-- 分发 / 查询
--------------------------------------------------------------------------------

--- 触发事件；行为由声明的类型决定（Notify 无返回 / Request 折叠 / Delegate 单播返回）
---@param name string 事件名
---@param ... any 透传参数（Request 时首参为种子 value）
---@return any result 取决于事件类型
function EventCenter:Emit(name, ...)
    return self:_get(name, ":Emit"):Emit(...)
end

--- 某事件当前是否有订阅者（未声明返回 false）
---@param name string 事件名
---@return boolean
function EventCenter:HasHandler(name)
    local event = self._events:Get(name)
    return event ~= nil and event:HasHandler()
end

--------------------------------------------------------------------------------
-- 进程级共享实例
--------------------------------------------------------------------------------

---@type EventCenter|nil
local _default = nil

--- 获取进程级共享的默认中心（懒创建）
---@return EventCenter
function EventCenter.Default()
    if _default == nil then
        _default = EventCenter.new()
    end
    return _default
end

return EventCenter
