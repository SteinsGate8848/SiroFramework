---
--- PlayerInitialized —— 玩家初始化接入（引擎 PostLogin → 框架"玩家就绪"事件）
---
--- 角色：把绿洲的"玩家 PostLogin"委托翻译成框架事件。玩家登录后,等取得有效 playerKey,
---       再通过 EventSystem 分发 PlayerInitialized.EVENT,业务订阅它做 per-player 初始化。
---       业务侧只认框架事件,不接触 STExtraGMDelegatesMgr / UGCGameSystem。
---
--- ⚠ 架构归属：本文件直接调引擎(UGCGameSystem/UE),严格按新架构应归"引擎事件接入"——
---   与 EngineEventBridge/DelegateBridge 同类。建议后续搬到 System/Event/ 或下沉
---   到 Platform/Oasis(把委托监听做成 OasisPlayerEvents)。当前先就地补完可用。
---
--- 接线：服务端启动时实例化并调 OnInitialized 一次,例如在 Bootstrap.RegisterAll 后:
---   local pi = M.class 不需要;直接 require 本文件取类
---   local PlayerInitialized = require("Script.Framework.Initialized.PlayerInitialized")
---   local inst = PlayerInitialized.new()
---   inst:OnInitialized()
---
--- 业务订阅(在某 Module 的 OnServerStart)：
---   self:On("Player.Initialized", function(info)
---       -- info = { controller, playerKey, uid }
---       ArchiveSystem.Load(info.uid)
---   end)

local M           = require("Script.System.Kernel.M")
local Log         = M.LogSystem
local EventSystem = M.EventSystem

---@class PlayerInitialized
local PlayerInitialized = M.class("PlayerInitialized")

--- 框架事件名:玩家初始化完成(playerKey 已就绪)。业务订阅此事件做 per-player 初始化。
PlayerInitialized.EVENT = "Player.Initialized"

---@type ArrayList 已登录玩家(controller),供查询/遍历
local PlayerList = M.ArrayList.new("any")

---@type Dictionary uid(string) -> true,已分发初始化的去重表
--- 无参委托不告知"谁登录",每次遍历全员,靠本表跳过已处理过的玩家
local _seenUid = M.Dictionary.new("string")

--- 接线入口:监听绿洲玩家 PostLogin 委托(服务端启动时调一次)
function PlayerInitialized:OnInitialized()
    local mgr = UGCGameSystem.GetSTExtraGMDelegatesMgr()
    if mgr ~= nil then
        mgr.GetInstance().OnPlayerPostLoginDelegate:AddInstance(self.OnPostLogin_Server, self)
        Log.Info("[PlayerInitialized] 已监听 PostLogin")
    else
        Log.Warn("[PlayerInitialized] STExtraGMDelegatesMgr 不可用,PostLogin 未接线")
    end
end

--- 绿洲回调:有玩家 PostLogin(服务端)
--- ⚠ 该委托【无参】——只通知"有玩家登录",不告知是谁;故遍历当前所有 controller,
---   对未处理过的(按 UID 去重)分发初始化。AddInstance 注入的 self 是唯一参数。
function PlayerInitialized:OnPostLogin_Server()
    local all = UGCGameSystem.GetAllPlayerController() or {}
    for i = 1, #all do
        local pc = all[i]
        if UE.IsValid(pc) then
            local uid = pc:GetInt64UID()
            local key = tostring(uid)
            if not _seenUid:Get(key) then
                _seenUid:Set(key, true)
                PlayerList:Add(pc)
                Log.Info("玩家UID加入游戏 = ", uid)
                self:DispatchInitialized(pc)
            end
        end
    end
end

--- 取得有效 playerKey 后,分发框架"玩家初始化"事件
--- ★ 此刻该玩家的 controller 已就绪,playerKey 可取;无效则跳过(由日志暴露)
---@param playerController any 玩家控制器
function PlayerInitialized:DispatchInitialized(playerController)
    local playerKey = UGCGameSystem.GetPlayerKeyByPlayerController(playerController)
    if playerKey == nil or playerKey == -1 then
        Log.Warn("[PlayerInitialized] playerKey 未就绪,跳过分发 uid=",
            playerController:GetInt64UID())
        return
    end
    EventSystem.Default():Emit(PlayerInitialized.EVENT, {
        controller = playerController,
        playerKey  = playerKey,
        uid        = playerController:GetInt64UID(),
    })
    Log.Info("[PlayerInitialized] 分发初始化事件 playerKey=", playerKey)
end

--- 取当前已登录玩家列表(controller 数组的只读用途)
---@return ArrayList players
function PlayerInitialized:GetPlayers()
    return PlayerList
end

return PlayerInitialized
