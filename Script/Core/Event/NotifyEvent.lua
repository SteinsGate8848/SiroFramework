---
--- NotifyEvent —— 无返回值事件（多播）
---
--- 语义：调用全部订阅者，忽略其返回值。用于"发生了就通知"——玩家死亡、加分等。
--- 取值快照后再逐个调用，故 handler 内部可安全 On/Off（含退订自己）。
---

local class = require("Script.Core.Class")
local Event = require("Script.Core.Event.Event")

---@class NotifyEvent : Event 无返回值事件；多播
local NotifyEvent = class("NotifyEvent", Event)

--- 触发：调用全部订阅者，透传参数，返回被调用数量
---@param ... any 透传给每个 handler
---@return number count 被调用的 handler 数量
function NotifyEvent:Emit(...)
    local fns = self._handlers:GetValues()
    for i = 1, #fns do
        fns[i](...)
    end
    return #fns
end

return NotifyEvent
