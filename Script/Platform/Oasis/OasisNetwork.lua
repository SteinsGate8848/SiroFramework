---
--- OasisNetwork —— Network 能力的绿洲实现（平台相关,移植时整个替换）
---
--- 角色：把 Network 抽象接口落到绿洲引擎的 UnrealNetwork / UGCGameSystem 上。
---       这是**唯一**出现 UnrealNetwork.CallUnrealRPC / UGCGameSystem 的网络文件。
---       移植到其它平台 = 写一个 UnityNetwork 实现同样几个方法,然后 bind 它即可。
---
--- 接口契约(NetworkImpl)：sendToServer / sendToClient / localController / allControllers
---
--- 接线说明(蓝图侧统一入口,与原 Net 一致)：
---   function UGCPlayerController:ServerRPC_Dispatch(msgName, payload)  -- C2S 入口
---   function UGCPlayerController:ClientRPC_Dispatch(msgName, payload)  -- S2C 入口
---   它们转发到 NetSystem.ReceiveOnServer/ReceiveOnClient。

---@class NetworkImpl
---@class OasisNetwork : NetworkImpl
local OasisNetwork = {}

--- 按可靠性挑底层 RPC 发送函数
---@param reliable boolean 是否可靠
---@return fun(targetPC:any, targetObj:any, fnName:string, ...:any) send
local function rpcFn(reliable)
    if reliable == false then
        return UnrealNetwork.CallUnrealRPC_Unreliable
    end
    return UnrealNetwork.CallUnrealRPC
end

--- 客户端 → 服务器
---@param dispatchName string 统一入口 RPC 名
---@param msgName string 业务消息名
---@param payload any 负载
---@param reliable boolean 是否可靠
function OasisNetwork.sendToServer(dispatchName, msgName, payload, reliable)
    local ctrl = UGCGameSystem.GetLocalPlayerController()
    if not ctrl then
        error("[OasisNetwork] 本地 PlayerController 不存在(是否在服务器调用?)", 2)
    end
    rpcFn(reliable)(ctrl, ctrl, dispatchName, msgName, payload)
end

--- 服务器 → 指定客户端
---@param controller any 目标客户端控制器
---@param dispatchName string 统一入口 RPC 名
---@param msgName string 业务消息名
---@param payload any 负载
---@param reliable boolean 是否可靠
function OasisNetwork.sendToClient(controller, dispatchName, msgName, payload, reliable)
    if not controller then
        error("[OasisNetwork] controller 不能为空", 2)
    end
    rpcFn(reliable)(controller, controller, dispatchName, msgName, payload)
end

--- 取本地玩家控制器
---@return any controller 本地 PlayerController,无则 nil
function OasisNetwork.localController()
    return UGCGameSystem.GetLocalPlayerController()
end

--- 取全部玩家控制器
---@return any[] controllers 控制器数组(无则空表)
function OasisNetwork.allControllers()
    return UGCGameSystem.GetAllPlayerController() or {}
end

return OasisNetwork
