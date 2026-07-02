---
--- Descriptor —— IOC 注册描述符（链式构建器）
---
--- 风格：class 化模块，遵循 Core 注解/分段规范。
--- 定位：IOC 的配置单元。一个 Descriptor 自包含"如何生产一个 Bean"的全部信息
---       （名称 / 工厂 / 预置实例 / 生命周期 / 依赖），通过链式 API 声明，
---       由 IOC:Register / IOC:LoadConfig 消费。
---
--- 约定：
---   - 对外链式方法 PascalCase（:Factory/:Bean/:Singleton/...），均返回 self 以便串联
---   - 内部存储字段用 `_` 前缀，避免与同名方法互相遮蔽；由 IOC 读取
---   - 工厂式（:Factory）与实例式（:Bean）二选一；未指定生命周期默认单例
---
--- 用法：
---   Descriptor.new("Logger")
---       :Factory(function() return Logger.new() end)
---       :Singleton()
---
---   Descriptor.new("UserService")
---       :Factory(function(repo, log) return UserService.new(repo, log) end)
---       :Singleton()
---       :DependsOn("UserRepo", "Logger")
---
---   Descriptor.new("Config"):Bean(cfgInstance)   -- 注册已有实例
---

---@class Descriptor IOC 注册描述符；描述"如何生产一个 Bean"
---@field Name string Bean 名称（注册表唯一键）
---@field _Factory fun(...):any|nil 工厂函数
---@field _Instance any|nil 预置实例（:Bean 设置）/ 单例缓存（IOC 首次构造后回填）
---@field _Lifecycle string 生命周期，取值见 Descriptor.Lifecycle
---@field _Deps string[] 位置依赖：Bean 名列表，顺序对应工厂参数（:DependsOn）
---@field _DependenceInject table<string,string>|nil 命名依赖存储：别名 -> Bean 名（由 :DependenceInject 设置）；设置后工厂只收一个 deps 表
---@field new fun(Name:string):Descriptor 创建一个描述符
local Descriptor = require("Script.Core.Class")("Descriptor")

---@class Descriptor.Lifecycle 生命周期枚举
---@field Singleton string 单例：首次解析构造并缓存，后续返回同一实例
---@field Transient string 瞬态：每次解析都构造新实例，从不缓存
Descriptor.Lifecycle = {
    Singleton = "singleton",
    Transient = "transient",
}

--- 构造函数
---@param Name string Bean 名称
function Descriptor:ctor(Name)
    self.Name = Name
    self._Factory = nil
    self._Instance = nil
    self._Lifecycle = Descriptor.Lifecycle.Singleton
    self._Deps = {}
    self._DependenceInject = nil
end

--------------------------------------------------------------------------------
-- 链式配置（均返回 self）
--------------------------------------------------------------------------------

--- 设置工厂函数（懒实例化）
---@param Func fun(...):any 工厂；依赖按 DependsOn 声明顺序作为参数注入
---@return Descriptor self
function Descriptor:Factory(Func)
    self._Factory = Func
    return self
end

--- 设置一个已构造的实例（实例式注册，与 Factory 二选一）
---@param Instance any 实例
---@return Descriptor self
function Descriptor:Bean(Instance)
    self._Instance = Instance
    return self
end

--- 标记为单例生命周期（默认即单例，可省略）
---@return Descriptor self
function Descriptor:Singleton()
    self._Lifecycle = Descriptor.Lifecycle.Singleton
    return self
end

--- 标记为瞬态生命周期
---@return Descriptor self
function Descriptor:Transient()
    self._Lifecycle = Descriptor.Lifecycle.Transient
    return self
end

--- 声明位置依赖：Bean 名称按顺序作为工厂参数注入
--- 适合 1~2 个依赖；依赖多时用 :Inject 避免参数膨胀与顺序错位
---@vararg string 依赖名称
---@return Descriptor self
function Descriptor:DependsOn(...)
    self._Deps = { ... }
    return self
end

--- 声明命名依赖：别名 -> Bean 名。工厂/ctor 只收一个 deps 表（deps[别名]=实例）
--- 顺序无关、依赖再多参数恒为 1，推荐用于多依赖。
---
--- 智能提示：给工厂/ctor 的 deps 参数标注一个具名 class（字段 = 各别名），IDE 即可对
---   deps.xxx 自动补全、拼错告警；本表要填的键就是该 class 的字段。写法见
---   Script/App/Server/HelloServer.lua 里的 HelloServerDeps 示例。
---@param Map table<string,string> 别名 -> Bean 名（键即 deps class 的字段名）
---@return Descriptor self
function Descriptor:DependenceInject(Map)
    self._DependenceInject = Map
    return self
end

--- 列出本描述符依赖的全部 Bean 名（位置 + 命名），供 IOC 校验/环检测统一读取
---@return string[] names
function Descriptor:DepNames()
    local names = {}
    for _, name in ipairs(self._Deps) do
        names[#names + 1] = name
    end
    if self._DependenceInject then
        for _, name in pairs(self._DependenceInject) do
            names[#names + 1] = name
        end
    end
    return names
end

return Descriptor
