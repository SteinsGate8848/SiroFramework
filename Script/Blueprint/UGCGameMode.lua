---@class UGCGameMode_C:BP_UGCGameBase_C
--Edit Below--

-- 接线：把绿洲 GameMode 类事件转发到 Framework 的引擎事件桥，由其发布到 EventBus。
-- 业务侧通过 self:On(GameEvents.PlayerXxx, ...) 订阅，不直接接触这些引擎回调。
local M      = require("Script.System.Kernel.M")
local Bridge = M.EngineEventBridge

local UGCGameMode = {};

---@param UID number 玩家 UID
---@param PlayerKey number 玩家 key
---@param TeamID number 队伍 ID
function UGCGameMode:UGC_PlayerPreLoadingEvent(UID, PlayerKey, TeamID)
    Bridge.PlayerPreLoading(UID, PlayerKey, TeamID)
end

---@param PlayerController APlayerController 登录的玩家
function UGCGameMode:UGC_PlayerLoginEvent(PlayerController)
    Bridge.PlayerLogin(PlayerController)
end

---@param PlayerController APlayerController 退出的玩家
function UGCGameMode:UGC_PlayerExitEvent(PlayerController)
    Bridge.PlayerExit(PlayerController)
end

---@param Killer APlayerController 凶手
---@param VictimPlayer APlayerController 死者控制器
---@param VictimPawn AActor 死者 Pawn
---@param DamageType any 伤害类型
function UGCGameMode:UGC_PlayerKilledEvent(Killer, VictimPlayer, VictimPawn, DamageType)
    Bridge.PlayerKilled(Killer, VictimPlayer, VictimPawn, DamageType)
end

---@param RespawnedController APlayerController 重生的玩家
function UGCGameMode:UGC_PlayerRespawnEvent(RespawnedController)
    Bridge.PlayerRespawn(RespawnedController)
end

---@param NewAIController AActor 新生成的 AI 控制器
function UGCGameMode:UGC_SpawnedAIEvent(NewAIController)
    Bridge.AISpawned(NewAIController)
end

---@param PlayerController APlayerController 拾取的玩家
---@param Target AActor 被拾取的目标
---@param ItemResId number 物品资源 ID
---@param PickCount number 拾取数量
function UGCGameMode:UGC_PlayerPickUpEvent(PlayerController, Target, ItemResId, PickCount)
    Bridge.GameModePlayerPickUp(PlayerController, Target, ItemResId, PickCount)
end

return UGCGameMode;
