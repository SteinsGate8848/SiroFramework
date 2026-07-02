---
--- GameEvents —— 绿洲（和平精英 UGC）引擎事件名常量表
---
--- 角色：约定一套"玩法无关、引擎能产生"的语义事件名，供引擎桥接层发布、业务订阅。
---       两边都引用本表常量而非裸字符串，避免拼写漂移、便于跳转改名。
---
--- 标注（trailing 注释）：
---   端    [S]服务端 [C]客户端 [SC]两端 —— 决定该事件在哪一端订阅。
---   payload 形状 { ... } 仅作说明；业务 handler 可在上方加 ---@param 精确标注。
---
--- 类型映射（本框架统一抽象 vs 参考工程）：
---   notify   -> EventCenter.Kind.Notify    多播、无返回
---   request  -> EventCenter.Kind.Request   折叠、有返回（否决/改值）
---   delegate -> 多播委托按 Notify 处理（引擎委托本就允许多个订阅者）；
---               仅真正的单播委托用 EventCenter.Kind.Delegate（见 ItemInstanceDataChange）
---
--- 发布来源：这些事件由"引擎桥接层"（DelegateBridge / 蓝图重写）Emit 到 EventCenter；
---           桥接层与引擎强耦合，不在本纯 Lua 框架内，接入引擎时再补。本表只提供
---           "事件词汇 + 类型声明"，业务即可据此订阅。
---

local EventCenter = require("Script.Core.Event.EventCenter")
local Kind = EventCenter.Kind

---@class GameEvents
local GameEvents = {

    --- AUGCGameModeBase
    GameMode = {
        PlayerPreLoading = "GameMode.PlayerPreLoading", -- [S] notify {uid,playerKey,teamId}
        PlayerLogin      = "GameMode.PlayerLogin",      -- [S] notify {controller}
        PlayerExit       = "GameMode.PlayerExit",       -- [S] notify {controller}
        PlayerKilled     = "GameMode.PlayerKilled",     -- [S] notify {killer,victim,victimPawn,damageType}
        PlayerRespawn    = "GameMode.PlayerRespawn",    -- [S] notify {controller}
        AISpawned        = "GameMode.AISpawned",        -- [S] notify {aiController}
        PlayerPickUp     = "GameMode.PlayerPickUp",     -- [S] notify {controller,target,itemResId,pickCount}
    },

    --- ASTExtraPlayerController
    PlayerController = {
        Move                   = "PC.Move",                   -- [C] notify {axis}
        Look                   = "PC.Look",                   -- [C] notify {rot}
        LostConnection         = "PC.LostConnection",         -- notify {}
        Reconnected            = "PC.Reconnected",            -- notify {isRecovered}
        InitializationComplete = "PC.InitializationComplete", -- [S] notify {}
        IsSpectating           = "PC.IsSpectating",           -- [SC] notify {isSpec}
        FingerMove             = "PC.FingerMove",             -- [SC] notify {fingerIndex,loc}
        ReleaseScreen          = "PC.ReleaseScreen",          -- [SC] notify {fingerIndex}
        TouchScreen            = "PC.TouchScreen",            -- [SC] notify {fingerIndex,loc}
        PickupItem             = "PC.PickupItem",             -- [S] request:bool value=allow {itemId,count}
        SwitchWeaponControl    = "PC.SwitchWeaponControl",    -- [C] request:bool value=allow {switchSlot}
        StartFireControl       = "PC.StartFireControl",       -- [C] request:bool value=allow
        ReloadControl          = "PC.ReloadControl",          -- [C] request:bool value=allow
        OpenScopeControl       = "PC.OpenScopeControl",       -- [C] request:bool value=allow
        ThrowGrenade           = "PC.ThrowGrenade",           -- [C] request:bool value=allow
    },

    --- ASTExtraBaseCharacter（主角 Pawn）
    PlayerPawn = {
        WeaponShootBullet        = "Pawn.WeaponShootBullet",        -- [C] notify {shootWeapon,bullet}
        WeaponBulletHit          = "Pawn.WeaponBulletHit",          -- [SC] notify {shootWeapon,bullet,hitInfo}
        ChangeCurrentUsingWeapon = "Pawn.ChangeCurrentUsingWeapon", -- [SC] notify {usingSlot,lastSlot}
        EquipWeapon              = "Pawn.EquipWeapon",              -- [SC] notify {slot}
        WeaponStartFire          = "Pawn.WeaponStartFire",          -- [SC] notify {isAuto}
        WeaponStopFire           = "Pawn.WeaponStopFire",           -- [SC] notify {}
        WeaponSwitch             = "Pawn.WeaponSwitch",             -- [C] notify {}
        ReloadStart              = "Pawn.ReloadStart",              -- [SC] notify {}
        ReloadEnd                = "Pawn.ReloadEnd",                -- [SC] notify {}
        OpenScope                = "Pawn.OpenScope",                -- [C] notify {}
        CloseScope               = "Pawn.CloseScope",               -- [C] notify {}
        EnterPawnState           = "Pawn.EnterPawnState",           -- [SC] notify {pawnState}
        LeavePawnState           = "Pawn.LeavePawnState",           -- [SC] notify {pawnState}
        PlayerPickUp             = "Pawn.PlayerPickUp",             -- [SC] notify {}
        PlayerDead               = "Pawn.PlayerDead",               -- [SC] notify {killer,damageType}
        TakeDamageOverride       = "Pawn.TakeDamageOverride",       -- [S] request:number value=damage {damageType,instigator,causer,hit}
    },

    --- ASTExtraCharacter（角色基类：主角与怪物共用）
    Character = {
        GetDamageNumberConfigIndex = "Char.GetDamageNumberConfigIndex", -- [C] request:int value=index {damage,bHeadShot,instigator,causer,damageTypeId}
        PreTakeDamage              = "Char.PreTakeDamage",              -- [S] request:number value=damage {instigator,damageEvent,causer}
        HPChanged                  = "Char.HPChanged",                 -- [SC] delegate(多播) {hp,hpChanged}
        TakeDamage                 = "Char.TakeDamage",                -- [S] delegate(多播) {damage,instigator,damageEvent,causer}
    },

    --- ASTExtraWeapon（单实例委托，多播）
    Weapon = {
        DrawHUD          = "Weapon.DrawHUD",          -- [C] delegate(多播) {hudWidget,canvas}
        PressingFuncBtn  = "Weapon.PressingFuncBtn",  -- [C] delegate(多播) {deltaTime}
        AttachmentChange = "Weapon.AttachmentChange", -- [SC] delegate(多播) {attachHandleId,isEquip}
        TriggerEvent     = "Weapon.TriggerEvent",     -- [C] delegate(多播) {event,eventData}
        AttachToBackpack = "Weapon.AttachToBackpack", -- [SC] delegate(多播) {}
    },

    --- USTBaseBuffSystemComponent
    Buff = {
        Attached = "Buff.Attached", -- delegate(多播) {buffName}
        Detached = "Buff.Detached", -- delegate(多播) {buffName}
    },

    --- UUTSkillManagerComponent
    Skill = {
        Active = "Skill.Active", -- delegate(多播) {skillPath}
        Start  = "Skill.Start",  -- delegate(多播) {skillPath}
        End    = "Skill.End",    -- delegate(多播) {skillPath}
        CD     = "Skill.CD",     -- delegate(多播) {skillPath}
    },

    --- UBackpackComponent（旧版背包）
    Backpack = {
        ItemOperationFailed = "Backpack.ItemOperationFailed", -- [SC] delegate(多播) {defineId,operationType,failedReason}
        ItemOperation       = "Backpack.ItemOperation",       -- [SC] delegate(多播) {defineId,operationType,reason}
        ItemBeforeRemoved   = "Backpack.ItemBeforeRemoved",   -- [S] delegate(多播) {defineId}
        CapacityUpdated     = "Backpack.CapacityUpdated",     -- [SC] delegate(多播) {}
    },

    --- UBackpackComponentV2
    BackpackV2 = {
        -- Multicast 委托 -> Notify
        ItemAdd                     = "BackpackV2.ItemAdd",                     -- [SC] delegate(多播) {defineId}
        ItemRemove                  = "BackpackV2.ItemRemove",                  -- [SC] delegate(多播) {defineId}
        ItemUpdate                  = "BackpackV2.ItemUpdate",                  -- [SC] delegate(多播) {defineId}
        ItemChange                  = "BackpackV2.ItemChange",                  -- [SC] delegate(多播) {changeType,defineId}
        ItemUsingState              = "BackpackV2.ItemUsingState",              -- [S] delegate(多播) {itemDefineId,bUse}
        ItemOperationInfo           = "BackpackV2.ItemOperationInfo",           -- [S] delegate(多播) {operationInfo}
        CellCapacityChange          = "BackpackV2.CellCapacityChange",          -- [SC] delegate(多播) {newCapacity}
        MaxCellCapacityChange       = "BackpackV2.MaxCellCapacityChange",       -- [SC] delegate(多播) {newCapacity}
        WarehouseCellCapacityChange = "BackpackV2.WarehouseCellCapacityChange", -- [SC] delegate(多播) {newCapacity}
        ItemAttachParentChange      = "BackpackV2.ItemAttachParentChange",      -- [SC] delegate(多播) {itemDefineId,old/new Attach...}
        -- Single 委托 -> Delegate（单播：业务订阅会取代引擎原回调）
        ItemInstanceDataChange      = "BackpackV2.ItemInstanceDataChange",      -- [C] delegate(单播) {}
        -- 蓝图重写虚函数（notify）
        OnAddItem                = "BackpackV2.OnAddItem",                -- [S] notify {itemDefineId,count}
        OnMergeItem              = "BackpackV2.OnMergeItem",              -- [S] notify {itemDefineId,oldCount,mergeCount}
        OnRemoveItem             = "BackpackV2.OnRemoveItem",             -- [S] notify {itemDefineId,count}
        OnDropItem               = "BackpackV2.OnDropItem",               -- [S] notify {itemDefineId,count}
        OnUseItem                = "BackpackV2.OnUseItem",                -- [S] notify {itemDefineId}
        OnDisuseItem             = "BackpackV2.OnDisuseItem",             -- [S] notify {itemDefineId}
        OnAttachToSlot           = "BackpackV2.OnAttachToSlot",           -- [S] notify {slotName,itemDefineId}
        OnDetachBySlot           = "BackpackV2.OnDetachBySlot",           -- [S] notify {slotName,itemDefineId}
        HandleExceedCellCapacity = "BackpackV2.HandleExceedCellCapacity", -- [S] notify {itemDefineId,count}
        -- 蓝图重写虚函数（request；种子=引擎默认）
        CanAddItem           = "BackpackV2.CanAddItem",           -- [S] request:number value=allowCount {itemId,count}
        CanAddItemByDefineID = "BackpackV2.CanAddItemByDefineID", -- [S] request:number value=allowCount {defineId,count}
        CanMergeItem         = "BackpackV2.CanMergeItem",         -- [S] request:number value=allowCount {itemDefineId,countNow,mergeCount}
        CanRemoveItem        = "BackpackV2.CanRemoveItem",        -- [SC] request:number value=allowCount {itemDefineId,count}
        CanDropItem          = "BackpackV2.CanDropItem",          -- [SC] request:number value=allowCount {itemDefineId,count}
        CanUseItem           = "BackpackV2.CanUseItem",           -- [SC] request:bool value=canUse {itemDefineId}
        CanAttachToSlot      = "BackpackV2.CanAttachToSlot",      -- [S] request:bool value=allow {slotName,itemDefineId}
    },

    --- ASTExtraVehicleBase
    Vehicle = {
        Enter              = "Vehicle.Enter",              -- [SC] notify {isSucc,character,seatType}
        Exit               = "Vehicle.Exit",               -- [SC] notify {character}
        HealthStateChanged = "Vehicle.HealthStateChanged", -- [SC] delegate(多播) {healthState}
        Explosion          = "Vehicle.Explosion",          -- [S] delegate(多播) {}
    },

    --- APickUpWrapperActor
    PickUp = {
        Show    = "PickUp.Show",    -- delegate(多播) {}
        Hide    = "PickUp.Hide",    -- delegate(多播) {refreshTimeStamp}
        Destroy = "PickUp.Destroy", -- delegate(多播) {}
    },
}

--------------------------------------------------------------------------------
-- 类型分组（用于在 EventCenter 上批量 Define）
--------------------------------------------------------------------------------
local E = GameEvents

-- 有返回值（折叠）
local REQUEST = {
    E.PlayerController.PickupItem, E.PlayerController.SwitchWeaponControl,
    E.PlayerController.StartFireControl, E.PlayerController.ReloadControl,
    E.PlayerController.OpenScopeControl, E.PlayerController.ThrowGrenade,
    E.PlayerPawn.TakeDamageOverride,
    E.Character.GetDamageNumberConfigIndex, E.Character.PreTakeDamage,
    E.BackpackV2.CanAddItem, E.BackpackV2.CanAddItemByDefineID, E.BackpackV2.CanMergeItem,
    E.BackpackV2.CanRemoveItem, E.BackpackV2.CanDropItem, E.BackpackV2.CanUseItem,
    E.BackpackV2.CanAttachToSlot,
}

-- 单播委托
local DELEGATE = {
    E.BackpackV2.ItemInstanceDataChange,
}

--- 在 EventCenter 上一次性声明全部绿洲事件
--- 其余（notify + 多播委托）统一按 Notify 声明
---@param center EventCenter 目标事件中心
function GameEvents.DefineAll(center)
    -- 先把 REQUEST / DELEGATE 收成集合，便于其余事件归入 Notify
    local special = {}
    for _, n in ipairs(REQUEST) do special[n] = Kind.Request end
    for _, n in ipairs(DELEGATE) do special[n] = Kind.Delegate end

    for _, group in pairs(E) do
        if type(group) == "table" then
            for _, name in pairs(group) do
                if type(name) == "string" then
                    center:Define(name, special[name] or Kind.Notify)
                end
            end
        end
    end
end

return GameEvents
