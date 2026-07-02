---
--- Greeter —— 服务端业务：问候语生成（IOC 依赖链中的一环）
---
--- 依赖核心层 Log，演示 IOC 的多层依赖装配（HelloServer → Greeter → Log）。
--- 用 Class 系统：方法挂元表共享，self 存状态，与 Core 各模块写法一致。
---
--- class/Descriptor/BeanNames 由 Prelude 全局提供，无需 require。
---

---@class Greeter 问候服务
---@field _log table 核心层日志
local Greeter = class("Greeter")

---@param log table 注入的核心层日志
function Greeter:ctor(log)
    self._log = log
end

---@param name string 名字
---@return string greeting 问候语
function Greeter:Greet(name)
    self._log:Info("[Greeter] 生成问候: %s", name)
    return "Hello, " .. name .. "!"
end

Greeter.Desc = Descriptor.new(BeanNames.Server.Greeter)
    :Factory(Greeter.new)
    :Singleton()
    :DependsOn(BeanNames.Core.Log)

return Greeter
