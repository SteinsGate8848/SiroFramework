---
--- Network —— 网络收发能力（平台无关抽象，类比 Unity 的 Graphics/Input）
---
--- 角色：定义"把字节发给谁、从哪收"这件事的抽象接口,本身**不碰任何引擎 API**。
---       运行时由平台实现(OasisNetwork / 未来 UnityNetwork)通过 Network.bind() 注入。
---
--- 平台无关性：本文件可在裸 Lua 跑——它只转发给 bind 进来的 impl,不知道底层是
---            UnrealNetwork 还是别的。移植换平台 = 换一个 impl,本文件一行不改。
---
--- 与 NetSystem 的分工：
---   Network(本文件)  = 管道:发字节/收字节/取控制器(平台相关能力的抽象)
---   NetSystem        = 协议:消息名注册/分发/路由(平台无关大脑,调用 Network)
---
--- 用法（装配阶段,通常在 Bootstrap）：
---   Network.bind(require("Script.Platform.Oasis.OasisNetwork"))
--- 之后 NetSystem 内部调 Network.sendToServer(...) 即可,无需知道是哪个平台。

---@class Network
local Network = {}

---@type NetworkImpl|nil 当前绑定的平台实现
local impl = nil

--------------------------------------------------------------------------------
-- 装配
--------------------------------------------------------------------------------

--- 绑定平台实现(启动时调用一次)
---@param implementation NetworkImpl 平台实现(如 OasisNetwork)
function Network.bind(implementation)
    impl = implementation
end

--- 当前是否已绑定实现
---@return boolean
function Network.isBound()
    return impl ~= nil
end

--------------------------------------------------------------------------------
-- 能力转发（全部委托给 impl;未 bind 时报错,定位装配遗漏）
--------------------------------------------------------------------------------

--- 取实现,未绑定则报错
---@return NetworkImpl
local function need()
    if impl == nil then
        error("[Network] 未绑定平台实现,请在启动时调 Network.bind(OasisNetwork)", 3)
    end
    return impl
end

--- 客户端 → 服务器:发一条消息
---@param dispatchName string 统一入口 RPC 名(由协议层约定)
---@param msgName string 业务消息名
---@param payload any 负载
---@param reliable boolean 是否可靠
function Network.sendToServer(dispatchName, msgName, payload, reliable)
    return need().sendToServer(dispatchName, msgName, payload, reliable)
end

--- 服务器 → 指定客户端
---@param controller any 目标客户端控制器
---@param dispatchName string 统一入口 RPC 名
---@param msgName string 业务消息名
---@param payload any 负载
---@param reliable boolean 是否可靠
function Network.sendToClient(controller, dispatchName, msgName, payload, reliable)
    return need().sendToClient(controller, dispatchName, msgName, payload, reliable)
end

--- 取本地玩家控制器(客户端用)
---@return any controller 本地 PlayerController,无则 nil
function Network.localController()
    return need().localController()
end

--- 取全部玩家控制器(服务器广播用)
---@return any[] controllers 控制器数组
function Network.allControllers()
    return need().allControllers()
end

return Network
