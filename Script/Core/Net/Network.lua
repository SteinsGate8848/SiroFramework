---
--- Network —— 网络收发能力（平台无关抽象）
---
--- 风格：纯模块，零引擎依赖。定义"把消息发给谁、取哪些控制器"这件事的抽象，
---       真实收发由平台实现（如绿洲的 OasisNetwork）在启动时 Bind 注入。
---
--- 与 NetSystem 的分工：
---   Network(本文件) = 管道：发字节 / 取控制器（平台相关能力的抽象）
---   NetSystem       = 协议：消息名注册 / 分发 / 路由（平台无关，调用 Network）
---
--- 平台实现需满足 NetworkImpl 契约；换平台 = 换一个 impl，本文件与 NetSystem 一行不改。
---
--- 用法（启动装配阶段）：
---   Network.Bind(require("Script.Platform.Oasis.OasisNetwork"))
---

---@class NetworkImpl 平台实现需提供的方法（契约）
---@field SendToServer fun(dispatchName:string, msgName:string, payload:any, reliable:boolean)
---@field SendToClient fun(controller:any, dispatchName:string, msgName:string, payload:any, reliable:boolean)
---@field LocalController fun():any 本地玩家控制器（客户端）
---@field AllControllers fun():any[] 全部玩家控制器（服务器广播用）

---@class Network
local Network = {}

---@type NetworkImpl|nil
local impl = nil

--- 绑定平台实现（启动时调用一次）
---@param implementation NetworkImpl 平台实现
function Network.Bind(implementation)
    impl = implementation
end

--- 是否已绑定实现
---@return boolean
function Network.IsBound()
    return impl ~= nil
end

--- 取实现，未绑定则报错（定位装配遗漏）
---@return NetworkImpl
local function need()
    if impl == nil then
        error("[Network] 未绑定平台实现，请在启动时调用 Network.Bind(...)", 3)
    end
    return impl
end

--- 客户端 → 服务器
function Network.SendToServer(dispatchName, msgName, payload, reliable)
    return need().SendToServer(dispatchName, msgName, payload, reliable)
end

--- 服务器 → 指定客户端
function Network.SendToClient(controller, dispatchName, msgName, payload, reliable)
    return need().SendToClient(controller, dispatchName, msgName, payload, reliable)
end

--- 取本地玩家控制器（客户端用）
---@return any
function Network.LocalController()
    return need().LocalController()
end

--- 取全部玩家控制器（服务器广播用）
---@return any[]
function Network.AllControllers()
    return need().AllControllers()
end

return Network
