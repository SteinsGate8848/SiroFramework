---@class UGCGameState_C:BP_UGCGameState_C
--Edit Below--
UGCGameSystem.UGCRequire('Script.Common.ue_enum_custom')

-- 框架锚点：GameState 双端都存在，作为模块系统的生命周期驱动点
local M             = require("Script.System.Kernel.M")
local Bootstrap     = require("Script.Bootstrap")
local ModuleManager = M.ModuleManager
local UGCGameState = {};

function UGCGameState:ReceiveBeginPlay()
    UGCGameState.SuperClass.ReceiveBeginPlay(self)
    ---@type boolean
    local isServer = UGCGameSystem.IsServer()
    -- 装配（框架）：注册可复用模块（双端都执行同一批）
    Bootstrap.RegisterAll()
    -- 装配（业务）：业务自己的组合根，按端装配
    if isServer then
        require("Script.Business.BusinessBoot.ServerBootstrap").RegisterAll()
    else
        require("Script.Business.BusinessBoot.ClientBootstrap").RegisterAll()
    end
    -- 点火：按端启动，模块的 OnServerStart / OnClientStart 自动分流
    ModuleManager.StartAll(isServer)
end

-- function UGCGameState:ReceiveTick(DeltaTime)

-- end

function UGCGameState:ReceiveEndPlay()
    ModuleManager.StopAll()
    UGCGameState.SuperClass.ReceiveEndPlay(self)
end

return UGCGameState;
