---
--- Class —— Lua OOP 基础设施
---
--- 风格：纯 Lua 工厂函数，遵循 Core 注解/分段规范。
--- 定位：Core 基建，零依赖（被 Log/Collections 等所有 class 化模块依赖）。
---
--- 能力：
---   - 单继承：通过元表 __index 串接父类
---   - 共享元表：实例共用 clazz 作为元表，避免每次 new 都创建新元表
---   - 构造转发：clazz.new(...) 自动调用 ctor；子类未定义 ctor 时沿用父类
---   - __cname 标记：写入类表，供 Log.Dump 美化打印识别 class 实例
---
--- 用法：
---   local class = require("Script.Core.Class")
---   local Animal = class("Animal")
---   function Animal:ctor(name) self.name = name end
---
---   local Dog = class("Dog", Animal)
---   function Dog:ctor(name) self:Super(name) end  -- 调用父类构造
---
---   local d = Dog.new("旺财")
---   d:isInstanceOf(Animal) -- true

--- 声明一个 Lua 类
---@param className string 类名（写入 __cname，供 Log 美化打印识别）
---@param super table|nil 父类（可选）
---@return table clazz 新建的类表
local function class(className, super)
    local clazz = { __cname = className, super = super }
    -- 实例共用 clazz 作为元表，避免每次 new 都创建新元表
    clazz.__index = clazz

    if super then
        -- 类表自身的元表指向父类，未在子类找到的成员沿元表链到父类
        setmetatable(clazz, { __index = super })
    end

    --- 构造实例：以 clazz 为元表，并转发参数到 ctor
    ---@param ... any 转发给 ctor 的构造参数
    ---@return table instance 新构造的实例
    clazz.new = function(...)
        local instance = setmetatable({}, clazz)
        -- 走元表链查找 ctor：子类未定义 ctor 时自动使用父类的
        if instance.ctor then
            instance.ctor(instance, ...)
        end
        return instance
    end

    --- 在子类 ctor 中调用父类构造：self:Super(...)
    ---@param self table 实例
    ---@param ... any 转发给父类 ctor 的参数
    clazz.Super = function(self, ...)
        if super and super.ctor then
            super.ctor(self, ...)
        end
    end

    --- 判断自身是否为 target（或其某个父类）的实例
    ---@param self table 实例
    ---@param target table 目标类
    ---@return boolean isInstance 是否为 target 或其某个父类的实例
    clazz.isInstanceOf = function(self, target)
        local c = getmetatable(self)
        while c do
            if c == target then
                return true
            end
            c = c.super
        end
        return false
    end

    return clazz
end

return class
