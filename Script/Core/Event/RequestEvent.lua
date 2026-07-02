---
--- RequestEvent —— 有返回值事件（多播折叠）
---
--- 语义：以 seed 为种子，依次喂给每个订阅者：handler(value, ...) -> newValue，
---       用返回值更新 value。用于"否决/改值"——能否拾取、伤害修正等。
---
--- ★ handler 不 return（返回 nil）= 透传 value，等同"我对这个值没意见"，
---   不会把 value 写成 nil。所以业务里"条件分支没 return"是安全行为。
---
--- 同样取值快照，handler 内可安全 On/Off。
---

local class = require("Script.Core.Class")
local Event = require("Script.Core.Event.Event")

---@class RequestEvent : Event 有返回值事件；以 seed 折叠
local RequestEvent = class("RequestEvent", Event)

--- 触发：以 value 为种子折叠所有订阅者的返回值
---@param value any 种子值（默认值）
---@param ... any 附加参数（在 value 之后透传）
---@return any value 折叠后的最终值
function RequestEvent:Emit(value, ...)
    local fns = self._handlers:GetValues()
    for i = 1, #fns do
        local r = fns[i](value, ...)
        if r ~= nil then
            value = r
        end
    end
    return value
end

return RequestEvent
