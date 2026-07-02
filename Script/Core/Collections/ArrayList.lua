---
--- ArrayList —— 动态数组（增强版）
---
--- 风格：class 化集合类型，遵循 Core 注解/分段规范。
--- 定位：Core 基建，零引擎依赖。提供数组语义（1-based）、类型可选约束、
---       以及一组函数式接口（Map/Filter/Reduce/Find/Every/Some/ForEach）。
---
--- 类型约束：
---   - 构造时传入 valueType（"number"/"string"/"table" 等）启用类型检查
---   - 传 nil 或 "any" 表示不做类型校验（仍拒绝 nil 元素）
---   - 校验仅在公共写入路径触发，内部迁移（Slice/Filter/Concat/Map）信任既有元素
---
--- 用法：
---   local ArrayList = require("Script.System.Utils.Collections.ArrayList")
---   local list = ArrayList.new("number")
---   list:Add(1); list:Add(2); list:Add(3)
---   list:Map(function(v) return v * 2 end):ForEach(print)

local class = require("Script.Core.Class")

---@class ArrayList ArrayList<T> 动态数组；元素类型由构造时 valueType 约束，LuaHelper 不支持泛型时按 any 处理
---@field len number 元素数量
---@field datas any[] 内部数据存储
---@field valueType string|nil 类型约束
---@field new fun(valueType?:string):ArrayList 创建新的 ArrayList 实例
local ArrayList = class("ArrayList")
ArrayList.ValueTypes = require("Script.Core.Collections.ValueTypes")
--- 构造函数
---@param valueType string|nil 限制元素类型（如 "number"/"string"/"table"），nil 或 "any" 表示不约束
function ArrayList:ctor(valueType)
    self.len = 0
    self.datas = {}
    self.valueType = valueType
end

--------------------------------------------------------------------------------
-- 内部校验
--------------------------------------------------------------------------------

--- 校验元素：拒绝 nil；如设置 valueType 还校验类型
--- ⚠ 仅在公共写入路径调用；内部迁移（Slice/Concat/Filter/Map）不再二次校验
---@param data any 待校验值
---@param context string|nil 上下文（用于报错前缀）
function ArrayList:_checkValue(data, context)
    if self.valueType == "any" then
        return
    end
    if data == nil then
        error(string.format("[ArrayList%s] value is nil", context or ""), 2)
    end
    if self.valueType and type(data) ~= self.valueType then
        error(string.format("[ArrayList%s] type mismatch: expected '%s', got '%s'",
            context or "", self.valueType, type(data)), 2)
    end
end

--- 校验索引是否在 [1, len] 范围内
---@param index number 待校验索引
---@param context string|nil 上下文（用于报错前缀）
function ArrayList:_checkIndex(index, context)
    if type(index) ~= "number" then
        error(string.format("[ArrayList%s] index must be number, got %s",
            context or "", type(index)), 2)
    end
    if index <= 0 or index > self.len then
        error(string.format("[ArrayList%s] index %d out of range [1, %d]",
            context or "", index, self.len), 2)
    end
end

--------------------------------------------------------------------------------
-- 基础操作
--------------------------------------------------------------------------------

--- 在末尾追加元素
---@param data any 要添加的数据（不允许 nil）
function ArrayList:Add(data)
    self:_checkValue(data, ":Add")
    self.len = self.len + 1
    self.datas[self.len] = data
end

--- 通过索引获取元素；支持负索引（-1 表示最后一个）；越界返回 nil
---@param index number 索引（1-based，支持负数）
---@return any|nil value 元素，越界返回 nil
function ArrayList:Get(index)
    if type(index) ~= "number" then
        return nil
    end
    if index < 0 then
        index = self.len + index + 1
    end
    if index <= 0 or index > self.len then
        return nil
    end
    return self.datas[index]
end

--- 覆盖指定索引的元素
---@param index number 索引（1-based）
---@param data any 新值（不允许 nil）
function ArrayList:Set(index, data)
    self:_checkIndex(index, ":Set")
    self:_checkValue(data, ":Set")
    self.datas[index] = data
end

--- 按索引移除元素并返回
---@param index number 索引（1-based）
---@return any value 被移除的元素
function ArrayList:RemoveByIndex(index)
    self:_checkIndex(index, ":RemoveByIndex")
    local value = self.datas[index]
    table.remove(self.datas, index)
    self.len = self.len - 1
    return value
end

--- 按对象移除第一个匹配项
---@param obj any 要移除的对象
---@return boolean removed 是否成功移除
function ArrayList:RemoveByObject(obj)
    for i = 1, self.len do
        if self.datas[i] == obj then
            table.remove(self.datas, i)
            self.len = self.len - 1
            return true
        end
    end
    return false
end

--- 检查是否包含某个元素
---@param obj any 要查找的对象
---@return boolean contains 是否包含
function ArrayList:Contains(obj)
    return self:IndexOf(obj) ~= nil
end

--- 正向查找元素索引
---@param obj any 要查找的对象
---@return number|nil index 索引，未找到返回 nil
function ArrayList:IndexOf(obj)
    for i = 1, self.len do
        if self.datas[i] == obj then
            return i
        end
    end
    return nil
end

--- 反向查找元素索引
---@param obj any 要查找的对象
---@return number|nil index 索引，未找到返回 nil
function ArrayList:LastIndexOf(obj)
    for i = self.len, 1, -1 do
        if self.datas[i] == obj then
            return i
        end
    end
    return nil
end

--- 原地排序
---@param comparator fun(a:any, b:any):boolean|nil 比较函数，返回 true 表示 a 排在 b 前面
function ArrayList:Sort(comparator)
    if comparator ~= nil and type(comparator) ~= "function" then
        error("[ArrayList:Sort] comparator must be function or nil", 2)
    end
    table.sort(self.datas, comparator)
end

--- 清空列表
function ArrayList:Clear()
    self.datas = {}
    self.len = 0
end

--- 是否为空
---@return boolean empty 是否为空
function ArrayList:IsEmpty()
    return self.len == 0
end

--- 元素数量
---@return number size 元素数量
function ArrayList:Size()
    return self.len
end

--------------------------------------------------------------------------------
-- 函数式接口
--------------------------------------------------------------------------------

--- 映射：对每个元素应用函数，返回新的 ArrayList
--- ⚠ 结果不继承 valueType 约束（映射后类型可能变化）
---@param func fun(value:any, index:number):any 映射函数
---@return ArrayList result 新的列表
function ArrayList:Map(func)
    if type(func) ~= "function" then
        error("[ArrayList:Map] argument must be function", 2)
    end
    local result = ArrayList.new()
    for i = 1, self.len do
        result.len = result.len + 1
        result.datas[result.len] = func(self.datas[i], i)
    end
    return result
end

--- 过滤：返回满足条件的元素组成的新 ArrayList（保留 valueType）
---@param func fun(value:any, index:number):boolean 判断函数
---@return ArrayList result 新的列表
function ArrayList:Filter(func)
    if type(func) ~= "function" then
        error("[ArrayList:Filter] argument must be function", 2)
    end
    local result = ArrayList.new(self.valueType)
    for i = 1, self.len do
        local v = self.datas[i]
        if func(v, i) then
            result.len = result.len + 1
            result.datas[result.len] = v
        end
    end
    return result
end

--- 归约：将列表归约为单个值
---@param func fun(accumulator:any, value:any, index:number):any 归约函数
---@param initial any|nil 初始值；缺省时取首元素作为初值
---@return any acc 归约结果（空列表且无初值时返回 nil）
function ArrayList:Reduce(func, initial)
    if type(func) ~= "function" then
        error("[ArrayList:Reduce] argument must be function", 2)
    end
    local acc = initial
    local start = 1
    if acc == nil then
        if self.len == 0 then
            return nil
        end
        acc = self.datas[1]
        start = 2
    end
    for i = start, self.len do
        acc = func(acc, self.datas[i], i)
    end
    return acc
end

--- 查找：返回第一个满足条件的元素
---@param func fun(value:any, index:number):boolean 判断函数
---@return any|nil value 元素，未找到返回 nil
---@return number|nil index 索引，未找到返回 nil
function ArrayList:Find(func)
    if type(func) ~= "function" then
        error("[ArrayList:Find] argument must be function", 2)
    end
    for i = 1, self.len do
        local v = self.datas[i]
        if func(v, i) then
            return v, i
        end
    end
    return nil, nil
end

--- 检查是否所有元素都满足条件
---@param func fun(value:any, index:number):boolean 判断函数
---@return boolean all 是否全部满足
function ArrayList:Every(func)
    if type(func) ~= "function" then
        error("[ArrayList:Every] argument must be function", 2)
    end
    for i = 1, self.len do
        if not func(self.datas[i], i) then
            return false
        end
    end
    return true
end

--- 检查是否至少有一个元素满足条件
---@param func fun(value:any, index:number):boolean 判断函数
---@return boolean any 是否至少有一个满足
function ArrayList:Some(func)
    if type(func) ~= "function" then
        error("[ArrayList:Some] argument must be function", 2)
    end
    for i = 1, self.len do
        if func(self.datas[i], i) then
            return true
        end
    end
    return false
end

--- 遍历列表
---@param func fun(value:any, index:number) 回调函数
function ArrayList:ForEach(func)
    if type(func) ~= "function" then
        error("[ArrayList:ForEach] argument must be function", 2)
    end
    for i = 1, self.len do
        func(self.datas[i], i)
    end
end

--------------------------------------------------------------------------------
-- 高级操作
--------------------------------------------------------------------------------

--- 切片：返回子列表（保留 valueType）
---@param from number|nil 起始索引（默认 1，支持负索引）
---@param to number|nil 结束索引（默认 len，支持负索引）
---@return ArrayList result 新的列表
function ArrayList:Slice(from, to)
    from = from or 1
    to = to or self.len
    if from < 0 then from = self.len + from + 1 end
    if to < 0 then to = self.len + to + 1 end
    if from < 1 then from = 1 end
    if to > self.len then to = self.len end

    local result = ArrayList.new(self.valueType)
    for i = from, to do
        result.len = result.len + 1
        result.datas[result.len] = self.datas[i]
    end
    return result
end

--- 连接：将另一个列表或原生数组追加到一份副本（不修改本列表）
--- ⚠ 来源元素仍走 _checkValue（确保 valueType 一致）
---@param other ArrayList|table 另一个 ArrayList 或原生数组
---@return ArrayList result 新的列表
function ArrayList:Concat(other)
    local result = ArrayList.new(self.valueType)
    for i = 1, self.len do
        result.len = result.len + 1
        result.datas[result.len] = self.datas[i]
    end

    if type(other) == "table" then
        local source = other.datas or other
        for _, v in ipairs(source) do
            self:_checkValue(v, ":Concat")
            result.len = result.len + 1
            result.datas[result.len] = v
        end
    end
    return result
end

--- 原地反转
function ArrayList:Reverse()
    local lo, hi = 1, self.len
    while lo < hi do
        self.datas[lo], self.datas[hi] = self.datas[hi], self.datas[lo]
        lo = lo + 1
        hi = hi - 1
    end
end

--- 连接为字符串
---@param separator string|nil 分隔符（默认 ", "）
---@return string s 连接后的字符串
function ArrayList:Join(separator)
    separator = separator or ", "
    return table.concat(self.datas, separator, 1, self.len)
end

--- 转换为原生 Lua 数组（拷贝）
---@return any[] arr 原生数组
function ArrayList:ToTable()
    local result = {}
    for i = 1, self.len do
        result[i] = self.datas[i]
    end
    return result
end

--------------------------------------------------------------------------------
-- 迭代器
--------------------------------------------------------------------------------

--- 正向迭代器
---@return fun():any|nil, number|nil iter 迭代器函数，返回 (value, index) 或 nil
function ArrayList:Iterate()
    local i = 0
    return function()
        i = i + 1
        if i > self.len then
            return nil
        end
        return self.datas[i], i
    end
end

--- 反向迭代器
---@return fun():any|nil, number|nil iter 迭代器函数，返回 (value, index) 或 nil
function ArrayList:ReverseIterate()
    local i = self.len + 1
    return function()
        i = i - 1
        if i < 1 then
            return nil
        end
        return self.datas[i], i
    end
end

return ArrayList
