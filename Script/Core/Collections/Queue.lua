---
--- Queue —— 先进先出队列（FIFO）
---
--- 风格：class 化集合类型，遵循 Core 注解/分段规范。
--- 定位：Core 基建，零引擎依赖。使用 head/tail 双索引避免频繁 table.remove(1)；
---       队列空时自动重置索引，避免长寿命队列下索引无限增长。
---
--- 用法：
---   local Queue = require("Script.System.Utils.Collections.Queue")
---   local q = Queue.new("string")
---   q:Enqueue("a"); q:Enqueue("b")
---   print(q:Dequeue())  -- "a"

local class = require("Script.Core.Class")

---@class Queue Queue<T> 先进先出队列；元素类型由构造时 valueType 约束，LuaHelper 不支持泛型时按 any 处理
---@field _items any[] 内部数据存储
---@field _head number 队首索引
---@field _tail number 队尾索引
---@field _count number 元素数量
---@field valueType string|nil 类型约束
---@field new fun(valueType?:string):Queue 创建一个新的队列
local Queue = class("Queue")
Queue.ValueTypes = require("Script.Core.Collections.ValueTypes")
--- 构造函数
---@param valueType string|nil 限制元素类型；"any" 表示完全跳过校验
function Queue:ctor(valueType)
    self._items = {}
    self._head = 1
    self._tail = 0
    self._count = 0
    self.valueType = valueType
end

--------------------------------------------------------------------------------
-- 内部校验
--------------------------------------------------------------------------------

--- 校验入队元素：拒绝 nil；如设置 valueType 还校验类型
---@param value any 待校验值
---@param context string|nil 上下文（用于报错前缀）
function Queue:_checkValue(value, context)
    if self.valueType == "any" then
        return
    end
    if value == nil then
        error(string.format("[Queue%s] value is nil", context or ""), 2)
    end
    if self.valueType and type(value) ~= self.valueType then
        error(string.format("[Queue%s] type mismatch: expected '%s', got '%s'",
            context or "", self.valueType, type(value)), 2)
    end
end

--------------------------------------------------------------------------------
-- 基础操作
--------------------------------------------------------------------------------

--- 入队（加入尾部）
---@param item any 要加入的元素（不允许 nil）
function Queue:Enqueue(item)
    self:_checkValue(item, ":Enqueue")
    self._tail = self._tail + 1
    self._items[self._tail] = item
    self._count = self._count + 1
end

--- 出队（移除并返回头部元素）
--- ★ 队列空时自动重置 head/tail，避免索引无限增长
---@return any|nil item 头部元素，队列为空时返回 nil
function Queue:Dequeue()
    if self._count == 0 then
        return nil
    end

    local item = self._items[self._head]
    self._items[self._head] = nil
    self._head = self._head + 1
    self._count = self._count - 1

    if self._count == 0 then
        self._head = 1
        self._tail = 0
    end

    return item
end

--- 查看头部元素但不出队
---@return any|nil item 头部元素，队列为空时返回 nil
function Queue:Peek()
    if self._count == 0 then
        return nil
    end
    return self._items[self._head]
end

--- 清空队列
function Queue:Clear()
    self._items = {}
    self._head = 1
    self._tail = 0
    self._count = 0
end

--- 获取元素数量
---@return number count 元素数量
function Queue:Count()
    return self._count
end

--- 是否为空
---@return boolean empty 是否为空
function Queue:IsEmpty()
    return self._count == 0
end

--- 检查是否包含指定元素
---@param item any 要查找的元素
---@return boolean contains 是否包含
function Queue:Contains(item)
    for i = self._head, self._tail do
        if self._items[i] == item then
            return true
        end
    end
    return false
end

--------------------------------------------------------------------------------
-- 转换 / 遍历
--------------------------------------------------------------------------------

--- 转换为数组（从队首到队尾）
---@return any[] arr 原生数组
function Queue:ToArray()
    local result = {}
    local n = 0
    for i = self._head, self._tail do
        n = n + 1
        result[n] = self._items[i]
    end
    return result
end

--- 遍历队列（从队首到队尾）
---@param func fun(item:any, index:number) 回调函数，index 从 1 起算
function Queue:ForEach(func)
    if type(func) ~= "function" then
        error("[Queue:ForEach] argument must be function", 2)
    end
    local index = 0
    for i = self._head, self._tail do
        index = index + 1
        func(self._items[i], index)
    end
end

--------------------------------------------------------------------------------
-- Try / Clone
--------------------------------------------------------------------------------

--- 尝试出队
---@return boolean success 是否成功
---@return any|nil item 元素（队列为空时为 nil）
function Queue:TryDequeue()
    if self._count == 0 then
        return false, nil
    end
    return true, self:Dequeue()
end

--- 尝试查看头部
---@return boolean success 是否成功
---@return any|nil item 元素（队列为空时为 nil）
function Queue:TryPeek()
    if self._count == 0 then
        return false, nil
    end
    return true, self:Peek()
end

--- 复制队列（浅拷贝；共享 valueType）
---@return Queue clone 新的队列
function Queue:Clone()
    local newQueue = Queue.new(self.valueType)
    for i = self._head, self._tail do
        newQueue._items[i] = self._items[i]
    end
    newQueue._head = self._head
    newQueue._tail = self._tail
    newQueue._count = self._count
    return newQueue
end

--------------------------------------------------------------------------------
-- 迭代器
--------------------------------------------------------------------------------

--- 正向迭代器（从队首到队尾）
---@return fun():any|nil, number|nil iter 返回 (item, index) 或 nil
function Queue:Iterate()
    local i = self._head - 1
    local index = 0
    return function()
        i = i + 1
        index = index + 1
        if i > self._tail then
            return nil
        end
        return self._items[i], index
    end
end

return Queue
