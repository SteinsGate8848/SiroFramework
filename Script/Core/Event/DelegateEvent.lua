---
--- DelegateEvent —— 委托（单播）
---
--- 语义：至多一个订阅者（覆盖式）。Emit 调用那个 handler 并返回其结果。
---       用于"单实例回调"——只应有一个响应者、且需要它的返回值的场景。
---
--- 与 Notify 的区别：单播。重复 On 不是新增而是替换；无订阅者时 Emit 返回 nil。
---

local class = require("Script.Core.Class")
local Event = require("Script.Core.Event.Event")

---@class DelegateEvent : Event 委托；单播，Emit 返回唯一 handler 的结果
local DelegateEvent = class("DelegateEvent", Event)

--- 覆盖式订阅：单播只保留最后一个
---@param handler fun(...):any 回调
---@param owner any|nil 持有者；省略则分配匿名令牌
---@return any owner 实际 owner
function DelegateEvent:On(handler, owner)
    if type(handler) ~= "function" then
        error("[DelegateEvent:On] handler 必须是函数", 2)
    end
    self._handlers:Clear() -- 单播：先清空再设入
    owner = owner or {}
    self._handlers:Set(owner, handler)
    return owner
end

--- 触发：调用唯一 handler 并返回其结果；无 handler 返回 nil
---@param ... any 透传给 handler
---@return any result 该 handler 的返回值
function DelegateEvent:Emit(...)
    local fns = self._handlers:GetValues()
    if #fns == 0 then
        return nil
    end
    return fns[1](...)
end

return DelegateEvent
