---
--- IOC —— 轻量级控制反转容器（IoC / DI Container）
---
--- 风格：class 化模块，遵循 Core 注解/分段规范。
--- 定位：Core 基建，零引擎依赖。以 Descriptor（注册描述符）为配置单元，
---       注册的是"如何生产一个 Bean"而非"造好的实例"，从而支持：
---         - 懒实例化：工厂在首次 Resolve 时才调用
---         - 生命周期：单例（Singleton）/ 瞬态（Transient）
---         - 自动装配：按 Deps 递归解析并注入依赖
---         - 循环依赖检测：构造路径成环时报错并打印依赖链
---
--- 状态隔离：容器状态（Registry / Resolving）挂在实例上，
---           每个 IOC.new() 都是一个相互独立的容器。
---
--- 写配置（推荐）：用 Descriptor 链式声明，单条 Register 或批量 LoadConfig
---   local container = IOC.new()
---   container:LoadConfig({
---       Descriptor.new("Logger"):Factory(function() return Logger.new() end):Singleton(),
---       Descriptor.new("UserRepo"):Factory(function(log) return UserRepo.new(log) end)
---                                 :Singleton():DependsOn("Logger"),
---       Descriptor.new("UserService"):Factory(function(repo, log) return UserService.new(repo, log) end)
---                                    :Singleton():DependsOn("UserRepo", "Logger"),
---   })
---   local svc = container:Resolve("UserService")   -- 自动装配整条依赖链
---
--- 便捷糖（等价的命令式写法）：
---   container:RegisterBean("Config", cfgInstance)
---   container:RegisterSingleton("Logger", function() return Logger.new() end)
---   container:RegisterFactory("UserService", factory, IOC.Lifecycle.Singleton, { "UserRepo", "Logger" })
---

---@class IOC IoC 容器：注册 Descriptor 并按生命周期、依赖图解析装配 Bean
---@field Registry Dictionary name -> Descriptor 注册表
---@field Resolving string[] 当前正在构造的 Bean 名称栈，用于循环依赖检测
---@field _parent IOC|nil 父容器（作用域回退用）；根容器为 nil
---@field new fun():IOC 创建一个新的独立容器
local IOC = require("Script.Core.Class")("IOC")
local Dictionary = require("Script.Core.Collections.Dictionary")
local Descriptor = require("Script.Core.IOC.Descriptor")
local Condition = require("Script.Core.DSL.Condition")
local Log = require("Script.Core.Log.Log")
local unpack = table.unpack or unpack

--- 生命周期枚举（转发自 Descriptor，供外部直接引用）
---@type Descriptor.Lifecycle
IOC.Lifecycle = Descriptor.Lifecycle

--- 构造函数
function IOC:ctor()
    self.Registry = Dictionary.new(Dictionary.ValueTypes.String, Dictionary.ValueTypes.Any)
    self.Resolving = {}
    self._parent = nil
end

--------------------------------------------------------------------------------
-- 内部：注册（含查重）
--------------------------------------------------------------------------------

--- 写入描述符并打印日志（查重通过后的"添加"分支）
---@param Desc Descriptor 注册描述符
function IOC:_AddDescriptor(Desc)
    self.Registry:Add(Desc.Name, Desc)
    Log:Info("容器 %s 已注册(%s)", Desc.Name, Desc._Lifecycle)
end

--- 重名时的"失败"分支
---@param Name string Bean 名称
function IOC:_RegisterFail(Name)
    Log:Warn("已存在相同容器 %s,注册失败", Name)
end

--------------------------------------------------------------------------------
-- 注册 API
--------------------------------------------------------------------------------

--- 注册一个 Descriptor：名称不存在则写入，已存在则拒绝
---@param Desc Descriptor 注册描述符
function IOC:Register(Desc)
    Condition.When(not self.Registry:ContainsKey(Desc.Name))
             :Then(function() self:_AddDescriptor(Desc) end)
             :Else(function() self:_RegisterFail(Desc.Name) end)
end

--- 批量注册：遍历 Descriptor 列表逐条 Register（声明式配置入口）
---@param ConfigList Descriptor[] 描述符列表
function IOC:LoadConfig(ConfigList)
    for _, Desc in ipairs(ConfigList) do
        self:Register(Desc)
    end
end

--- 注册一个已构造的实例（单例语义）
---@param Name string Bean 名称
---@param Bean any 已构造的实例
function IOC:RegisterBean(Name, Bean)
    self:Register(Descriptor.new(Name):Bean(Bean))
end

--- 注册一个工厂（懒实例化）；可指定生命周期与依赖
---@param Name string Bean 名称
---@param Func fun(...):any 工厂函数，依赖按 Deps 顺序作为参数传入
---@param Lifecycle string|nil 生命周期，默认 Singleton，见 IOC.Lifecycle
---@param Deps string[]|nil 依赖的 Bean 名称列表，默认空
function IOC:RegisterFactory(Name, Func, Lifecycle, Deps)
    local Desc = Descriptor.new(Name):Factory(Func)
    if Lifecycle == IOC.Lifecycle.Transient then
        Desc:Transient()
    else
        Desc:Singleton()
    end
    if Deps then
        Desc:DependsOn(unpack(Deps))
    end
    self:Register(Desc)
end

--- 注册单例工厂（RegisterFactory 的语法糖）
---@param Name string Bean 名称
---@param Func fun(...):any 工厂函数
---@param Deps string[]|nil 依赖的 Bean 名称列表
function IOC:RegisterSingleton(Name, Func, Deps)
    self:RegisterFactory(Name, Func, IOC.Lifecycle.Singleton, Deps)
end

--- 注册瞬态工厂（RegisterFactory 的语法糖）
---@param Name string Bean 名称
---@param Func fun(...):any 工厂函数
---@param Deps string[]|nil 依赖的 Bean 名称列表
function IOC:RegisterTransient(Name, Func, Deps)
    self:RegisterFactory(Name, Func, IOC.Lifecycle.Transient, Deps)
end

--------------------------------------------------------------------------------
-- 内部：构造与循环依赖检测
--------------------------------------------------------------------------------

--- 检测循环依赖：若 Name 已在构造栈中则报错并打印依赖链
---@param Name string 即将构造的 Bean 名称
function IOC:_CheckCircular(Name)
    for _, Resolving in ipairs(self.Resolving) do
        if Resolving == Name then
            local Chain = table.concat(self.Resolving, " → ") .. " → " .. Name
            error(string.format("[IOC] 检测到循环依赖: %s", Chain), 0)
        end
    end
end

--- 构造实例：先递归解析依赖，再调用工厂注入（自动装配）
---@param Desc Descriptor 注册描述符
---@return any instance 构造出的实例
function IOC:_Build(Desc)
    -- 预置实例（:Bean）：无工厂，直接返回
    if Desc._Factory == nil then
        return Desc._Instance
    end
    -- 命名注入：把每个别名解析后塞进一张表，作为单个参数传入（顺序无关、参数恒为 1）
    if Desc._DependenceInject then
        local deps = {}
        for Alias, BeanName in pairs(Desc._DependenceInject) do
            deps[Alias] = self:Resolve(BeanName)
        end
        return Desc._Factory(deps)
    end
    -- 位置注入：按 DependsOn 顺序展开为多个参数
    local Args = {}
    for Index, DepName in ipairs(Desc._Deps) do
        Args[Index] = self:Resolve(DepName)
    end
    return Desc._Factory(unpack(Args))
end

--------------------------------------------------------------------------------
-- 解析 API
--------------------------------------------------------------------------------

--- 解析（获取）一个 Bean，按生命周期与依赖图自动装配
--- 注意：未注册返回 nil；构造失败或循环依赖会抛错（属配置错误，应修复而非吞掉）
---@param Name string Bean 名称
---@return any|nil instance 解析出的实例；未注册时返回 nil
function IOC:Resolve(Name)
    local Desc = self.Registry:Get(Name)
    if Desc == nil then
        -- 作用域回退：本层未注册则交由父容器解析（父级单例由父级共享）
        if self._parent then
            return self._parent:Resolve(Name)
        end
        Log:Warn("未注册的容器 %s,解析失败", Name)
        return nil
        
    end

    -- 单例已缓存：直接返回，不参与循环检测
    if Desc._Lifecycle == IOC.Lifecycle.Singleton and Desc._Instance ~= nil then
        return Desc._Instance
    end

    -- 进入构造：先检测环，再压栈
    self:_CheckCircular(Name)
    table.insert(self.Resolving, Name)

    -- pcall 保证无论成败都出栈，避免构造失败污染 Resolving
    local Ok, Result = pcall(self._Build, self, Desc)
    table.remove(self.Resolving)
    if not Ok then
        error(Result, 0) -- 出栈后继续上抛，让最外层拿到完整错误链
    end

    if Desc._Lifecycle == IOC.Lifecycle.Singleton then
        Desc._Instance = Result
    end
    return Result
end

--- 获取 Bean（Resolve 的别名，兼容旧接口）
---@param Name string Bean 名称
---@return any|nil instance 解析出的实例
function IOC:GetBean(Name)
    return self:Resolve(Name)
end

--- 是否已注册某 Bean（含父作用域）
---@param Name string Bean 名称
---@return boolean registered 是否已注册
function IOC:HasBean(Name)
    if self.Registry:ContainsKey(Name) then
        return true
    end
    if self._parent then
        return self._parent:HasBean(Name)
    end
    return false
end

--- 移除一个 Bean 的注册（含已缓存的单例实例）
---@param Name string Bean 名称
function IOC:RemoveBean(Name)
    if self.Registry:Remove(Name) then
        Log:Info("容器 %s 已移除", Name)
    else
        Log:Warn("容器 %s 不存在,移除失败", Name)
    end
end

--------------------------------------------------------------------------------
-- 启动期校验
--------------------------------------------------------------------------------

--- 沿作用域链查找描述符（本层未命中则向父级查）
---@param Name string Bean 名称
---@return Descriptor|nil
function IOC:_FindDescriptor(Name)
    local Desc = self.Registry:Get(Name)
    if Desc == nil and self._parent then
        return self._parent:_FindDescriptor(Name)
    end
    return Desc
end


--- 名字级 DFS 检测循环依赖；visiting/visited/stack 由调用方建一次并贯穿整次遍历
---@param container IOC 容器（用于沿作用域链查描述符）
---@param Name string 当前节点
---@param errors string[] 错误累积
---@param visiting table<string,boolean> 当前栈上节点集合（环判定）
---@param visited table<string,boolean> 已完成节点集合（剪枝）
---@param stack string[] 当前路径（拼链路用）
local function ValidateDfs(container, Name, errors, visiting, visited, stack)
    if visited[Name] then return end
    if visiting[Name] then
        errors[#errors + 1] = "  循环依赖: " .. table.concat(stack, " → ") .. " → " .. Name
        return
    end
    local Desc = container:_FindDescriptor(Name)
    if Desc == nil then return end
    visiting[Name] = true
    stack[#stack + 1] = Name
    for _, DepName in ipairs(Desc:DepNames()) do
        ValidateDfs(container, DepName, errors, visiting, visited, stack)
    end
    stack[#stack] = nil
    visiting[Name] = nil
    visited[Name] = true
end

--- 启动期全量校验：缺失依赖 + 循环依赖，一次性报出（应在 Bootstrap 注册完成后调用）
--- 仅做名字级图遍历，不构造任何实例
---@return IOC self
function IOC:Validate()
    local errors = {}

    -- 1) 缺失依赖：每个 Descriptor 的依赖必须可解析（含父作用域；位置 + 命名）
    self.Registry:ForEach(function(Name, Desc)
        for _, Dep in ipairs(Desc:DepNames()) do
            if not self:HasBean(Dep) then
                errors[#errors + 1] = string.format("  %s 的依赖 '%s' 未注册", Name, Dep)
            end
        end
    end)
    
    -- 2) 循环依赖：名字级 DFS（visiting/visited/stack 建一次，贯穿整次遍历）
    local visiting, visited, stack = {}, {}, {}
    self.Registry:ForEach(function(Name)
        ValidateDfs(self, Name, errors, visiting, visited, stack)
    end)

    if #errors > 0 then
        error("[IOC] 依赖校验失败:\n" .. table.concat(errors, "\n"), 0)
    end
    Log:Info("容器校验通过，共 %d 个 Bean", self.Registry:Len())
    return self
end

--------------------------------------------------------------------------------
-- 作用域（子容器）
--------------------------------------------------------------------------------

--- 创建一个子作用域容器：解析本层未命中时回退到本容器（父级单例由父级共享）
--- 适合对局/关卡级生命周期——把该范围的 Bean 注册进子作用域，结束时整体 Dispose
---@return IOC scope 子作用域容器
function IOC:CreateScope()
    local scope = IOC.new()
    scope._parent = self
    return scope
end

--- 销毁本作用域：清空本层注册与缓存（不影响父容器）
function IOC:Dispose()
    self.Registry:ForEach(function(_,Desc)
        local instance = Desc._Instance
        if instance and type(instance.OnDispose) == "function" then
            pcall(instance.OnDispose,instance)
        end
    end)
    self.Registry:Clear()
    self.Resolving = {}
end

return IOC
