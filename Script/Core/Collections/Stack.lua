---
--- Stack —— 后进先出栈（LIFO）
---
--- 风格：class 化集合类型，遵循 Core 注解/分段规范。
--- 定位：Core 基建，零引擎依赖。使用单调递增/递减计数器，所有操作 O(1)。
---
--- 用法：
---   local Stack = require("Script.System.Utils.Collections.Stack")
---   local s = Stack.new("number")
---   s:Push(1); s:Push(2)
---   print(s:Pop())  -- 2

local class = require("Script.Core.Class")

---@class Stack Stack<T> 后进先出栈；元素类型由构造时 valueType 约束，LuaHelper 不支持泛型时按 any 处理
---@field _items any[] 内部数据存储
---@field _count number 元素数量
---@field valueType string|nil 类型约束
---@field new fun(valueType?:string):Stack 创建一个新的栈
local Stack = class("Stack")
Stack.ValueTypes = require("Script.Core.Collections.ValueTypes")
--- 构造函数
---@param valueType string|nil 限制元素类型；"any" 表示完全跳过校验
function Stack:ctor(valueType)
    self._items = {}
    self._count = 0
    self.valueType = valueType
end

--------------------------------------------------------------------------------
-- 内部校验
--------------------------------------------------------------------------------

--- 校验压栈元素：拒绝 nil；如设置 valueType 还校验类型
---@param value any 待校验值
---@param context string|nil 上下文（用于报错前缀）
function Stack:_checkValue(value, context)
    if self.valueType == "any" then
        return
    end
    if value == nil then
        error(string.format("[Stack%s] value is nil", context or ""), 2)
    end
    if self.valueType and type(value) ~= self.valueType then
        error(string.format("[Stack%s] type mismatch: expected '%s', got '%s'",
            context or "", self.valueType, type(value)), 2)
    end
end

--------------------------------------------------------------------------------
-- 基础操作
--------------------------------------------------------------------------------

--- 压栈
---@param item any 要压入的元素（不允许 nil）
function Stack:Push(item)
    self:_checkValue(item, ":Push")
    self._count = self._count + 1
    self._items[self._count] = item
end

--- 弹栈
---@return any|nil item 栈顶元素，栈为空时返回 nil
function Stack:Pop()
    if self._count == 0 then
        return nil
    end
    local item = self._items[self._count]
    self._items[self._count] = nil
    self._count = self._count - 1
    return item
end

--- 查看栈顶但不弹出
---@return any|nil item 栈顶元素，栈为空时返回 nil
function Stack:Peek()
    if self._count == 0 then
        return nil
    end
    return self._items[self._count]
end

--- 清空栈
function Stack:Clear()
    self._items = {}
    self._count = 0
end

--- 获取元素数量
---@return number count 元素数量
function Stack:Count()
    return self._count
end

--- 是否为空
---@return boolean empty 是否为空
function Stack:IsEmpty()
    return self._count == 0
end

--- 检查是否包含指定元素
---@param item any 要查找的元素
---@return boolean contains 是否包含
function Stack:Contains(item)
    for i = 1, self._count do
        if self._items[i] == item then
            return true
        end
    end
    return false
end

--------------------------------------------------------------------------------
-- 转换 / 遍历
--------------------------------------------------------------------------------

--- 转换为数组（从栈顶到栈底）
---@return any[] arr 原生数组
function Stack:ToArray()
    local result = {}
    local n = 0
    for i = self._count, 1, -1 do
        n = n + 1
        result[n] = self._items[i]
    end
    return result
end

--- 遍历栈（从栈顶到栈底）
---@param func fun(item:any, index:number) 回调函数，index 从 1 起算（栈顶为 1）
function Stack:ForEach(func)
    if type(func) ~= "function" then
        error("[Stack:ForEach] argument must be function", 2)
    end
    for i = self._count, 1, -1 do
        func(self._items[i], self._count - i + 1)
    end
end

--------------------------------------------------------------------------------
-- Try / Clone
--------------------------------------------------------------------------------

--- 尝试弹栈
---@return boolean success 是否成功
---@return any|nil item 元素（栈为空时为 nil）
function Stack:TryPop()
    if self._count == 0 then
        return false, nil
    end
    return true, self:Pop()
end

--- 尝试查看栈顶
---@return boolean success 是否成功
---@return any|nil item 元素（栈为空时为 nil）
function Stack:TryPeek()
    if self._count == 0 then
        return false, nil
    end
    return true, self:Peek()
end

--- 复制栈（浅拷贝；共享 valueType）
---@return Stack clone 新的栈
function Stack:Clone()
    local newStack = Stack.new(self.valueType)
    for i = 1, self._count do
        newStack._items[i] = self._items[i]
    end
    newStack._count = self._count
    return newStack
end

--------------------------------------------------------------------------------
-- 迭代器
--------------------------------------------------------------------------------

--- 迭代器（从栈顶到栈底）
---@return fun():any|nil, number|nil iter 返回 (item, index) 或 nil；index 从 1 起算（栈顶为 1）
function Stack:Iterate()
    local i = self._count + 1
    return function()
        i = i - 1
        if i < 1 then
            return nil
        end
        return self._items[i], self._count - i + 1
    end
end

return Stack
