---@class UGCPlayerController_C:BP_UGCPlayerController_C
--Edit Below--
--
-- Net 框架的 RPC 统一入口承载控制器。
-- 仅做"中转"：把引擎 RPC 转交给 Net 的接收入口，不写业务逻辑。
--
-- 声明规则（绿洲只校验上行 RPC）：
--   - ServerRPC_Dispatch（客户端→服务器）必须在 GetAvailableServerRPCs 白名单声明。
--   - ClientRPC_Dispatch（服务器→客户端）直接定义即可，无需声明。

local M      = require("Script.System.Kernel.M")
local Net    = M.Net
local Bridge = M.EngineEventBridge
local class    = require("Script.System.Utils.Class")
local PlayerInitialized = class("PlayerInitialized")

local UGCPlayerController = {}

--- 【必须】声明可被客户端调用的服务器 RPC（统一入口）
---@return string 白名单字符串
function UGCPlayerController:GetAvailableServerRPCs()
    return "ServerRPC_Dispatch"
end

--- 客户端 → 服务器：在服务器侧执行，转交 Net 派发
---@param msgName string
---@param payload any
function UGCPlayerController:ServerRPC_Dispatch(msgName, payload)
    Net.ReceiveOnServer(self, msgName, payload)
end

--- 服务器 → 客户端：在客户端侧执行，转交 Net 派发（无需声明）
---@param msgName string
---@param payload any
function UGCPlayerController:ClientRPC_Dispatch(msgName, payload)
    Net.ReceiveOnClient(msgName, payload)
end

--------------------------------------------------------------------------------
-- 引擎事件转发到 EventBus（通知型 Bridge.Xxx(...)；否决型 return Bridge.Xxx(...)）
--------------------------------------------------------------------------------

---@param Axis FVector 移动轴向量
function UGCPlayerController:UGCMoveEvent(Axis)                 Bridge.Move(Axis) end
---@param Rot FRotator 视角旋转
function UGCPlayerController:UGCLookEvent(Rot)                  Bridge.Look(Rot) end
function UGCPlayerController:UGC_PlayerLostConnectionEvent()    Bridge.LostConnection() end
---@param IsRecovered boolean 是否成功恢复连接
function UGCPlayerController:UGC_PlayerReconnectedEvent(IsRecovered) Bridge.Reconnected(IsRecovered) end
function UGCPlayerController:UGC_InitializationCompleteEvent()  Bridge.InitializationComplete() end
---@param bIsSpec boolean 是否处于观战状态
function UGCPlayerController:UGC_IsSpectatingEvent(bIsSpec)     Bridge.IsSpectating(bIsSpec) end
---@param FingerIndex number 手指索引
---@param Loc FVector2D 触摸位置
function UGCPlayerController:UGC_FingerMoveEvent(FingerIndex, Loc)  Bridge.FingerMove(FingerIndex, Loc) end
---@param FingerIndex number 手指索引
function UGCPlayerController:UGC_ReleaseScreenEvent(FingerIndex)    Bridge.ReleaseScreen(FingerIndex) end
---@param FingerIndex number 手指索引
---@param Loc FVector2D 触摸位置
function UGCPlayerController:UGC_TouchScreenEvent(FingerIndex, Loc) Bridge.TouchScreen(FingerIndex, Loc) end

-- 否决型：返回值回传引擎，决定是否允许该操作

---@param ItemID FItemDefineID 物品定义 ID
---@param Count number 数量
---@return boolean 是否允许拾取
function UGCPlayerController:UGC_PickupItemEvent(ItemID, Count)       return Bridge.PickupItem(ItemID, Count) end
---@param SwitchSlot number 切换到的武器槽
---@return boolean 是否允许切枪
function UGCPlayerController:UGC_SwitchWeaponControlEvent(SwitchSlot) return Bridge.SwitchWeaponControl(SwitchSlot) end
---@return boolean 是否允许开火
function UGCPlayerController:UGC_StartFireControlEvent()              return Bridge.StartFireControl() end
---@return boolean 是否允许换弹
function UGCPlayerController:UGC_ReloadControlEvent()                 return Bridge.ReloadControl() end
---@return boolean 是否允许开镜
function UGCPlayerController:UGC_OpenScopeControlEvent()              return Bridge.OpenScopeControl() end
---@return boolean 是否允许投掷手雷
function UGCPlayerController:UGC_ThrowGrenadeEvent()                  return Bridge.ThrowGrenade() end

return UGCPlayerController
