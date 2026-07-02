---
--- Event —— 事件基类（统一订阅机制）
---
--- 风格：class 化模块，遵循 Core 注解/分段规范。
--- 定位：三种事件类型（Notify / Request / Delegate）的共同基类。
---       订阅/退订/清理这套"大头"只在此写一遍；唯一的差异——分发(Emit)——交给子类。
---
--- 数据模型：owner -> handler 单层字典。
---   "每个 owner 至多一个 handler" 由 key 唯一性天然保证（重复 On 即覆盖）。
---   不传 owner 时分配匿名令牌，使多个匿名订阅互不覆盖；On 返回该令牌，可凭它精确 Off。
---
--- 快照分发：子类 Emit 取值快照后再逐个调用，故 handler 内部可安全 On/Off（含退订自己）。
---
--- 统一接口：On / Off / Clear / HasHandler / Emit —— 三种子类皆遵循，可被统一持有与清理。
---

local class = require("Script.Core.Class")
local Dictionary = require("Script.Core.Collections.Dictionary")

---@class Event 事件基类；分发由子类实现
---@field _handlers Dictionary owner -> handler
---@field new fun():Event
local Event = class("Event")

--- 构造函数
function Event:ctor()
    self._handlers = Dictionary.new()
end

--- 订阅；同一 owner 重复订阅即覆盖
---@param handler fun(...):any 回调
---@param owner any|nil 持有者（建议传 self）；省略则分配匿名令牌
---@return any owner 实际 owner，可用于 Off
function Event:On(handler, owner)
    if type(handler) ~= "function" then
        error("[Event:On] handler 必须是函数", 2)
    end
    owner = owner or {}
    self._handlers:Set(owner, handler)
    return owner
end

--- 退订单个 owner
---@param owner any 持有者
function Event:Off(owner)
    if owner == nil then return end
    self._handlers:Remove(owner)
end

--- 清空全部订阅
function Event:Clear()
    self._handlers:Clear()
end

--- 是否有订阅者
---@return boolean
function Event:HasHandler()
    return not self._handlers:IsEmpty()
end

--- 分发：抽象方法，由子类实现
function Event:Emit(...)
    error("[Event:Emit] 抽象方法，请使用 NotifyEvent / RequestEvent / DelegateEvent", 2)
end

return Event
