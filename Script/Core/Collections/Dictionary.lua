---
--- Dictionary —— 字典/映射（增强版）
---
--- 风格：class 化集合类型，遵循 Core 注解/分段规范。
--- 定位：Core 基建，零引擎依赖。提供 KV 语义、键值类型可选约束，以及一组
---       函数式接口（Find/Filter/MapValues/Every/Some/ForEach）。
---
--- 类型约束：
---   - 构造时传入 keyType / valueType（"number"/"string" 等）启用类型检查
---   - 传 nil 或 valueType="any" 表示不做类型校验（仍拒绝 nil 键值）
---
--- 用法：
---   local Dictionary = require("Script.System.Utils.Collections.Dictionary")
---   local dict = Dictionary.new("string", "number")
---   dict:Add("a", 1); dict:Add("b", 2)
---   dict:ForEach(function(k, v) print(k, v) end)

local class = require("Script.Core.Class")

---@class Dictionary Dictionary<K, V> 字典/映射；键值类型由构造时 keyType/valueType 约束，LuaHelper 不支持泛型时按 any 处理
---@field datas table<any, any> 内部数据存储
---@field len number 键值对数量
---@field keyType string|nil 键类型约束
---@field valueType string|nil 值类型约束
---@field new fun(keyType?:string, valueType?:string):Dictionary 创建新的 Dictionary 实例
local Dictionary = class("Dictionary")
Dictionary.ValueTypes = require("Script.Core.Collections.ValueTypes")
--- 构造函数
---@param keyType string|nil 限制 key 类型（如 "number"/"string"）
---@param valueType string|nil 限制 value 类型；"any" 表示完全跳过校验
function Dictionary:ctor(keyType, valueType)
    self.datas = {}
    self.len = 0
    self.keyType = keyType
    self.valueType = valueType
end

--------------------------------------------------------------------------------
-- 内部校验
--------------------------------------------------------------------------------

--- 校验 key：拒绝 nil；如设置 keyType 还校验类型
---@param key any 待校验的 key
---@param context string|nil 上下文（用于报错前缀）
function Dictionary:_checkKey(key, context)
    if self.keyType == "any" then
        return
    end
    if key == nil then
        error(string.format("[Dictionary%s] key is nil", context or ""), 2)
    end
    if self.keyType and type(key) ~= self.keyType then
        error(string.format("[Dictionary%s] key type mismatch: expected '%s', got '%s'",
            context or "", self.keyType, type(key)), 2)
    end
end

--- 校验 value：拒绝 nil；如设置 valueType 还校验类型
---@param value any 待校验的 value
---@param context string|nil 上下文（用于报错前缀）
function Dictionary:_checkValue(value, context)
    if self.valueType == "any" then
        return
    end
    if value == nil then
        error(string.format("[Dictionary%s] value is nil", context or ""), 2)
    end
    if self.valueType and type(value) ~= self.valueType then
        error(string.format("[Dictionary%s] value type mismatch: expected '%s', got '%s'",
            context or "", self.valueType, type(value)), 2)
    end
end

--------------------------------------------------------------------------------
-- 基础操作
--------------------------------------------------------------------------------

--- 添加或更新键值对
---@param key any 键（不允许 nil）
---@param value any 值（不允许 nil）
function Dictionary:Add(key, value)
    self:_checkKey(key, ":Add")
    self:_checkValue(value, ":Add")
    if self.datas[key] == nil then
        self.len = self.len + 1
    end
    self.datas[key] = value
end

--- 获取键值对数量
---@return number size 键值对数量
function Dictionary:Len()
    return self.len
end

--- 设置键值对（同 Add）
---@param key any 键
---@param value any 值
function Dictionary:Set(key, value)
    self:Add(key, value)
end

--- 取值
---@param key any 键
---@return any|nil value 值，不存在或 key 为 nil 时返回 nil
function Dictionary:Get(key)
    if key == nil then
        return nil
    end
    return self.datas[key]
end

--- 取值；不存在则用工厂函数创建并存入
---@param key any 键
---@param defaultFactory fun():any 创建默认值的工厂函数
---@return any|nil value 已有值或新建的默认值；key 为 nil 时返回 nil
function Dictionary:GetOrAdd(key, defaultFactory)
    if key == nil then
        return nil
    end
    local value = self.datas[key]
    if value == nil then
        if type(defaultFactory) ~= "function" then
            error("[Dictionary:GetOrAdd] defaultFactory must be function", 2)
        end
        value = defaultFactory()
        self:Add(key, value)
    end
    return value
end

--- 尝试取值
---@param key any 键
---@return boolean exists 是否存在
---@return any|nil value 值（不存在时为 nil）
function Dictionary:TryGet(key)
    if key == nil then
        return false, nil
    end
    local value = self.datas[key]
    if value ~= nil then
        return true, value
    end
    return false, nil
end

--- 检查 key 是否存在
---@param key any 键
---@return boolean exists 是否存在
function Dictionary:ContainsKey(key)
    if key == nil then
        return false
    end
    return self.datas[key] ~= nil
end

--- 检查 value 是否存在
---@param value any 值
---@return boolean exists 是否存在
function Dictionary:ContainsValue(value)
    for _, v in pairs(self.datas) do
        if v == value then
            return true
        end
    end
    return false
end

--- 移除键值对
---@param key any 键
---@return boolean removed 是否成功移除
function Dictionary:Remove(key)
    if key == nil or self.datas[key] == nil then
        return false
    end
    self.datas[key] = nil
    self.len = self.len - 1
    return true
end

--- 清空字典
function Dictionary:Clear()
    self.datas = {}
    self.len = 0
end

--- 是否为空
---@return boolean empty 是否为空
function Dictionary:IsEmpty()
    return self.len == 0
end

--------------------------------------------------------------------------------
-- 高级操作
--------------------------------------------------------------------------------

--- 获取所有 key（原生数组）
---@return any[] keys key 数组
function Dictionary:GetKeys()
    local keys = {}
    local i = 0
    for k in pairs(self.datas) do
        i = i + 1
        keys[i] = k
    end
    return keys
end

--- 获取所有 value（原生数组）
---@return any[] values value 数组
function Dictionary:GetValues()
    local values = {}
    local i = 0
    for _, v in pairs(self.datas) do
        i = i + 1
        values[i] = v
    end
    return values
end

--- 获取所有键值对
---@return any[][] pairs 形如 { {key, value}, ... } 的数组
function Dictionary:GetPairs()
    local pairsList = {}
    local i = 0
    for k, v in pairs(self.datas) do
        i = i + 1
        pairsList[i] = { k, v }
    end
    return pairsList
end

--- 获取排序后的 key 数组
---@param comparator fun(a:any, b:any):boolean|nil 比较函数（nil 使用默认排序）
---@return any[] keys 排序后的 key 数组
function Dictionary:GetSortedKeys(comparator)
    local keys = self:GetKeys()
    table.sort(keys, comparator)
    return keys
end

--- 查找满足条件的第一个键值对
---@param func fun(key:any, value:any):boolean 判断函数
---@return any|nil key 键，未找到返回 nil
---@return any|nil value 值，未找到返回 nil
function Dictionary:Find(func)
    if type(func) ~= "function" then
        error("[Dictionary:Find] argument must be function", 2)
    end
    for k, v in pairs(self.datas) do
        if func(k, v) then
            return k, v
        end
    end
    return nil, nil
end

--- 检查是否所有键值对都满足条件
---@param func fun(key:any, value:any):boolean 判断函数
---@return boolean all 是否全部满足
function Dictionary:Every(func)
    if type(func) ~= "function" then
        error("[Dictionary:Every] argument must be function", 2)
    end
    for k, v in pairs(self.datas) do
        if not func(k, v) then
            return false
        end
    end
    return true
end

--- 检查是否至少有一个键值对满足条件
---@param func fun(key:any, value:any):boolean 判断函数
---@return boolean any 是否至少有一个满足
function Dictionary:Some(func)
    if type(func) ~= "function" then
        error("[Dictionary:Some] argument must be function", 2)
    end
    for k, v in pairs(self.datas) do
        if func(k, v) then
            return true
        end
    end
    return false
end

--- 遍历所有键值对
---@param func fun(key:any, value:any) 回调函数
function Dictionary:ForEach(func)
    if type(func) ~= "function" then
        error("[Dictionary:ForEach] argument must be function", 2)
    end
    for k, v in pairs(self.datas) do
        func(k, v)
    end
end

--- 过滤：返回满足条件的键值对组成的新 Dictionary（保留 keyType/valueType）
---@param func fun(key:any, value:any):boolean 判断函数
---@return Dictionary result 新的字典
function Dictionary:Filter(func)
    if type(func) ~= "function" then
        error("[Dictionary:Filter] argument must be function", 2)
    end
    local result = Dictionary.new(self.keyType, self.valueType)
    for k, v in pairs(self.datas) do
        if func(k, v) then
            result:Add(k, v)
        end
    end
    return result
end

--- 映射值：对每个值应用函数，键不变
--- ⚠ 结果只保留 keyType；valueType 因映射可能变化而清空
---@param func fun(key:any, value:any):any 映射函数
---@return Dictionary result 新的字典
function Dictionary:MapValues(func)
    if type(func) ~= "function" then
        error("[Dictionary:MapValues] argument must be function", 2)
    end
    local result = Dictionary.new(self.keyType)
    for k, v in pairs(self.datas) do
        result:Add(k, func(k, v))
    end
    return result
end

--------------------------------------------------------------------------------
-- 迭代器
--------------------------------------------------------------------------------

--- 标准 pairs 迭代器
---@return fun(t:table, k:any):any, any iter 返回 (key, value)
function Dictionary:Iterate()
    return pairs(self.datas)
end

--- 按排序后的 key 迭代
---@param comparator fun(a:any, b:any):boolean|nil 比较函数
---@return fun():any|nil, any|nil iter 返回 (key, value) 或 nil
function Dictionary:IterateSorted(comparator)
    local keys = self:GetSortedKeys(comparator)
    local i = 0
    return function()
        i = i + 1
        if i > #keys then
            return nil
        end
        local k = keys[i]
        return k, self.datas[k]
    end
end

return Dictionary
