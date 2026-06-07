---
--- GameEvents —— 框架级语义事件名常量表（业务与桥接的共享词汇）
---
--- 风格：纯常量表，遵循 Core 校验/注解/分段规范；属 Framework 层。
--- 角色：约定一套"玩法无关"的语义事件名，供 EngineEventBridge / DelegateBridge 发布、
---       业务 Module 订阅。两边都引用本表常量而非裸字符串，避免拼写漂移、便于跳转改名。
---
--- 组织：按事件来源（引擎类）分组；字符串值全局唯一（EventBus 是单一命名空间），
---       故以 "来源.事件" 命名，避免不同类的同名事件（如多处 Reload/Scope）相撞。
---
--- 标注：
---   端    [S]=服务端  [C]=客户端  [SC]=两端    —— 决定该事件在哪个端的总线上触发，
---                                                  订阅逻辑须写在对应的 OnServerStart/OnClientStart。
---   类型  (notify)=通知型，走 Emit，返回值无意义
---         (request)=否决/改值型，走 Pipeline，订阅者返回值会回传引擎
---         (delegate)=单实例委托，须用 DelegateBridge 在实例上绑定（无全局锚点）
---
--- 边界：这里只放"引擎能产生、与具体玩法无关"的事件。某模式特有的玩法事件属业务层。
---
--- ============================ 业务订阅 handler 类型 ============================
--- 每个事件的 payload 字段都有一个对应的 `---@class` 类型，命名 `<Group>_<Event>_Payload`。
--- 改值/否决型事件附加参数另有 `<Group>_<Event>_Extra`（value 类型已是基础类型，无需 class）。
---
--- 业务订阅时在 handler 上方加一行 ---@param：
---
---   ---@param info BackpackV2_OnAddItem_Payload
---   function MyMod:OnItemAdd(info) Log.Info(info.itemDefineId, info.count) end
---
---   ---@param canUse boolean
---   ---@param extra BackpackV2_CanUseItem_Extra
---   ---@return boolean
---   function MyMod:OnCanUseItem(canUse, extra)
---       if isLocked(extra.itemDefineId) then return false end
---       return canUse
---   end
---
--- 空 payload（事件无字段）：handler 可省略 ---@param 或写 `---@param info table`。
--- ===============================================================================

--========================= GameMode（[S] 通知型）payload =========================
---@class GameMode_PlayerPreLoading_Payload
---@field uid number 玩家 UID
---@field playerKey number 玩家 key
---@field teamId number 队伍 ID

---@class GameMode_PlayerLogin_Payload
---@field controller APlayerController 登录的玩家

---@class GameMode_PlayerExit_Payload
---@field controller APlayerController 退出的玩家

---@class GameMode_PlayerKilled_Payload
---@field killer APlayerController 凶手
---@field victim AController 被淘汰玩家
---@field victimPawn AActor 死者 Pawn
---@field damageType any 伤害类型

---@class GameMode_PlayerRespawn_Payload
---@field controller APlayerController 重生的玩家

---@class GameMode_AISpawned_Payload
---@field aiController AActor 新生成的 AI 控制器

---@class GameMode_PlayerPickUp_Payload
---@field controller APlayerController 拾取的玩家
---@field target AActor 被拾取目标
---@field itemResId number 物品资源 ID
---@field pickCount number 拾取数量

--========================= PlayerController（通知型）payload =====================
---@class PC_Move_Payload
---@field axis FVector2D 移动轴向量

---@class PC_Look_Payload
---@field rot FVector2D 视角旋转

---@class PC_Reconnected_Payload
---@field isRecovered boolean 是否成功恢复

---@class PC_IsSpectating_Payload
---@field isSpec boolean 是否观战中

---@class PC_FingerMove_Payload
---@field fingerIndex number 手指索引
---@field loc FVector 触摸位置

---@class PC_ReleaseScreen_Payload
---@field fingerIndex number

---@class PC_TouchScreen_Payload
---@field fingerIndex number
---@field loc FVector

-- 空 payload：LostConnection / InitializationComplete

--========================= PlayerController（否决型）extra ======================
---@class PC_PickupItem_Extra
---@field itemId number
---@field count number

---@class PC_SwitchWeaponControl_Extra
---@field switchSlot number

-- 无 extra：StartFireControl / ReloadControl / OpenScopeControl / ThrowGrenade

--========================= PlayerPawn（通知型）payload ==========================
---@class Pawn_WeaponShootBullet_Payload
---@field shootWeapon AActor
---@field bullet AActor

---@class Pawn_WeaponBulletHit_Payload
---@field shootWeapon AActor
---@field bullet AActor
---@field hitInfo table 命中信息

---@class Pawn_ChangeCurrentUsingWeapon_Payload
---@field usingSlot number 当前武器槽
---@field lastSlot number 上一个武器槽

---@class Pawn_EquipWeapon_Payload
---@field slot number 装备的武器槽

---@class Pawn_WeaponStartFire_Payload
---@field isAuto ESTEWeaponShootType 开火类型枚举

---@class Pawn_EnterPawnState_Payload
---@field pawnState number 进入的状态

---@class Pawn_LeavePawnState_Payload
---@field pawnState number 离开的状态

---@class Pawn_PlayerDead_Payload
---@field killer APlayerController
---@field damageType any

-- 空 payload：WeaponStopFire / WeaponSwitch / ReloadStart / ReloadEnd / OpenScope / CloseScope / PlayerPickUp

--========================= PlayerPawn（改值型）extra ===========================
---@class Pawn_TakeDamageOverride_Extra
---@field damageType any
---@field instigator APlayerController 伤害发起者
---@field causer AActor 伤害源 Actor
---@field hit table 命中信息

--========================= Character（改值型）extra ============================
---@class Char_GetDamageNumberConfigIndex_Extra
---@field damage number
---@field bHeadShot boolean 是否爆头
---@field instigator APlayerController
---@field causer AActor
---@field damageTypeId number

---@class Char_PreTakeDamage_Extra
---@field instigator APlayerController
---@field damageEvent table
---@field causer AActor

--========================= Character（委托）payload ============================
---@class Char_HPChanged_Payload
---@field hp number
---@field hpChanged number HP 变化量

---@class Char_TakeDamage_Payload
---@field damage number
---@field instigator APlayerController
---@field damageEvent table
---@field causer AActor

--========================= Weapon 委托 payload ================================
---@class Weapon_DrawHUD_Payload
---@field hudWidget UUserWidget
---@field canvas UCanvas

---@class Weapon_PressingFuncBtn_Payload
---@field deltaTime number

---@class Weapon_AttachmentChange_Payload
---@field attachHandleId number
---@field isEquip boolean

---@class Weapon_TriggerEvent_Payload
---@field event any 事件枚举
---@field eventData any 事件数据

-- 空 payload：Weapon.AttachToBackpack

--========================= Buff 委托 payload ==================================
---@class Buff_Attached_Payload
---@field buffName string

---@class Buff_Detached_Payload
---@field buffName string

--========================= Skill 委托 payload =================================
---@class Skill_Active_Payload
---@field skillPath string

---@class Skill_Start_Payload
---@field skillPath string

---@class Skill_End_Payload
---@field skillPath string

---@class Skill_CD_Payload
---@field skillPath string

--========================= Backpack（旧版）委托 payload =======================
---@class Backpack_ItemOperationFailed_Payload
---@field defineId FItemDefineID
---@field operationType number
---@field failedReason number

---@class Backpack_ItemOperation_Payload
---@field defineId FItemDefineID
---@field operationType number
---@field reason number

---@class Backpack_ItemBeforeRemoved_Payload
---@field defineId FItemDefineID

-- 空 payload：Backpack.CapacityUpdated

--========================= BackpackV2 共同基类（带触发者 UID）==================
--- 所有 BackpackV2 事件 payload/extra 的基类：自动携带 `uid`，由 BP_BackpackComponentV2_Custom
--- 蓝图层从 `bp:GetOwner().Controller.PlayerUID` 解出并注入。业务 handler 可直接调
--- `BackpackModule.GetCount(info.uid, ...)` 等门面 API，零接触引擎对象。
---@class BackpackV2_OwnerPayload
---@field uid number 拥有者 UID（蓝图层注入；偶发解析失败为 nil）

--========================= BackpackV2 Multicast 委托 payload ==================
---@class BackpackV2_ItemAdd_Payload : BackpackV2_OwnerPayload
---@field defineId FItemDefineID

---@class BackpackV2_ItemRemove_Payload : BackpackV2_OwnerPayload
---@field defineId FItemDefineID

---@class BackpackV2_ItemUpdate_Payload : BackpackV2_OwnerPayload
---@field defineId FItemDefineID

---@class BackpackV2_ItemChange_Payload : BackpackV2_OwnerPayload
---@field changeType EUGCItemChangeType
---@field defineId FItemDefineID

---@class BackpackV2_ItemUsingState_Payload : BackpackV2_OwnerPayload
---@field itemDefineId FItemDefineID
---@field bUse boolean

---@class BackpackV2_ItemOperationInfo_Payload : BackpackV2_OwnerPayload
---@field operationInfo FItemOperationInfoV2

---@class BackpackV2_CellCapacityChange_Payload : BackpackV2_OwnerPayload
---@field newCapacity number

---@class BackpackV2_MaxCellCapacityChange_Payload : BackpackV2_OwnerPayload
---@field newCapacity number

---@class BackpackV2_WarehouseCellCapacityChange_Payload : BackpackV2_OwnerPayload
---@field newCapacity number

---@class BackpackV2_ItemAttachParentChange_Payload : BackpackV2_OwnerPayload
---@field itemDefineId FItemDefineID
---@field oldAttachItem FItemDefineID
---@field oldAttachSlotName string
---@field newAttachItem FItemDefineID
---@field newAttachSlotName string

-- 空 payload：BackpackV2.ItemInstanceDataChange（Single Delegate）

--========================= BackpackV2 蓝图 notify payload =====================
---@class BackpackV2_OnAddItem_Payload : BackpackV2_OwnerPayload
---@field itemDefineId FItemDefineID
---@field count number

---@class BackpackV2_OnMergeItem_Payload : BackpackV2_OwnerPayload
---@field itemDefineId FItemDefineID
---@field oldCount number
---@field mergeCount number

---@class BackpackV2_OnRemoveItem_Payload : BackpackV2_OwnerPayload
---@field itemDefineId FItemDefineID
---@field count number

---@class BackpackV2_OnDropItem_Payload : BackpackV2_OwnerPayload
---@field itemDefineId FItemDefineID
---@field count number

---@class BackpackV2_OnUseItem_Payload : BackpackV2_OwnerPayload
---@field itemDefineId FItemDefineID

---@class BackpackV2_OnDisuseItem_Payload : BackpackV2_OwnerPayload
---@field itemDefineId FItemDefineID

---@class BackpackV2_OnAttachToSlot_Payload : BackpackV2_OwnerPayload
---@field slotName string
---@field itemDefineId FItemDefineID

---@class BackpackV2_OnDetachBySlot_Payload : BackpackV2_OwnerPayload
---@field slotName string
---@field itemDefineId FItemDefineID

---@class BackpackV2_HandleExceedCellCapacity_Payload : BackpackV2_OwnerPayload
---@field itemDefineId FItemDefineID
---@field count number

--========================= BackpackV2 request extra ===========================
---@class BackpackV2_CanAddItem_Extra : BackpackV2_OwnerPayload
---@field itemId number
---@field count number

---@class BackpackV2_CanAddItemByDefineID_Extra : BackpackV2_OwnerPayload
---@field defineId FItemDefineID
---@field count number

---@class BackpackV2_CanMergeItem_Extra : BackpackV2_OwnerPayload
---@field itemDefineId FItemDefineID
---@field countNow number
---@field mergeCount number

---@class BackpackV2_CanRemoveItem_Extra : BackpackV2_OwnerPayload
---@field itemDefineId FItemDefineID
---@field count number

---@class BackpackV2_CanDropItem_Extra : BackpackV2_OwnerPayload
---@field itemDefineId FItemDefineID
---@field count number

---@class BackpackV2_CanUseItem_Extra : BackpackV2_OwnerPayload
---@field itemDefineId FItemDefineID

---@class BackpackV2_CanAttachToSlot_Extra : BackpackV2_OwnerPayload
---@field slotName string
---@field itemDefineId FItemDefineID

--========================= Vehicle payload ====================================
---@class Vehicle_Enter_Payload
---@field isSucc boolean
---@field character AActor
---@field seatType number

---@class Vehicle_Exit_Payload
---@field character AActor

---@class Vehicle_HealthStateChanged_Payload
---@field healthState number

-- 空 payload：Vehicle.Explosion

--========================= PickUp payload =====================================
---@class PickUp_Hide_Payload
---@field refreshTimeStamp number

-- 空 payload：PickUp.Show / PickUp.Destroy

---@class GameEvents
local GameEvents = {

    --- AUGCGameModeBase —— 全局锚点：Script/Blueprint/UGCGameMode.lua
    GameMode = {
        PlayerPreLoading = "GameMode.PlayerPreLoading", -- [S](notify) { uid, playerKey, teamId }
        PlayerLogin      = "GameMode.PlayerLogin",      -- [S](notify) { controller }
        PlayerExit       = "GameMode.PlayerExit",       -- [S](notify) { controller }
        PlayerKilled     = "GameMode.PlayerKilled",     -- [S](notify) { killer, victim, victimPawn, damageType }
        PlayerRespawn    = "GameMode.PlayerRespawn",    -- [S](notify) { controller }
        AISpawned        = "GameMode.AISpawned",        -- [S](notify) { aiController }
        PlayerPickUp     = "GameMode.PlayerPickUp",     -- [S](notify) { controller, target, itemResId, pickCount }
    },

    --- ASTExtraPlayerController —— 全局锚点：Script/Blueprint/UGCPlayerController.lua
    PlayerController = {
        -- 通知型
        Move                  = "PC.Move",                  -- [C](notify) { axis }（需 SetMoveInputEventEnable 开启）
        Look                  = "PC.Look",                  -- [C](notify) { rot }（需 SetLookInputEventEnable 开启）
        LostConnection        = "PC.LostConnection",        -- (notify) {}
        Reconnected           = "PC.Reconnected",           -- (notify) { isRecovered }
        InitializationComplete= "PC.InitializationComplete",-- [S](notify) {}
        IsSpectating          = "PC.IsSpectating",          -- [SC](notify) { isSpec }
        FingerMove            = "PC.FingerMove",            -- [SC](notify) { fingerIndex, loc }
        ReleaseScreen         = "PC.ReleaseScreen",         -- [SC](notify) { fingerIndex }
        TouchScreen           = "PC.TouchScreen",           -- [SC](notify) { fingerIndex, loc }
        -- 否决/改值型（Pipeline；订阅者返回 bool 决定是否允许）
        PickupItem            = "PC.PickupItem",            -- [S](request:bool) value=allow, 附加 { itemId, count }
        SwitchWeaponControl   = "PC.SwitchWeaponControl",   -- [C](request:bool) value=allow, 附加 { switchSlot }
        StartFireControl      = "PC.StartFireControl",      -- [C](request:bool) value=allow
        ReloadControl         = "PC.ReloadControl",         -- [C](request:bool) value=allow
        OpenScopeControl      = "PC.OpenScopeControl",      -- [C](request:bool) value=allow
        ThrowGrenade          = "PC.ThrowGrenade",          -- [C](request:bool) value=allow
    },

    --- ASTExtraBaseCharacter（主角 Pawn）—— 全局锚点：Script/Blueprint/UGCPlayerPawn.lua
    PlayerPawn = {
        -- 通知型
        WeaponShootBullet       = "Pawn.WeaponShootBullet",       -- [C](notify) { shootWeapon, bullet }
        WeaponBulletHit         = "Pawn.WeaponBulletHit",         -- [SC](notify) { shootWeapon, bullet, hitInfo }
        ChangeCurrentUsingWeapon= "Pawn.ChangeCurrentUsingWeapon",-- [SC](notify) { usingSlot, lastSlot }
        EquipWeapon             = "Pawn.EquipWeapon",             -- [SC](notify) { slot }
        WeaponStartFire         = "Pawn.WeaponStartFire",         -- [SC](notify) { isAuto }
        WeaponStopFire          = "Pawn.WeaponStopFire",          -- [SC](notify) {}
        WeaponSwitch            = "Pawn.WeaponSwitch",            -- [C](notify) {}
        ReloadStart             = "Pawn.ReloadStart",             -- [SC](notify) {}
        ReloadEnd               = "Pawn.ReloadEnd",               -- [SC](notify) {}
        OpenScope               = "Pawn.OpenScope",               -- [C](notify) {}
        CloseScope              = "Pawn.CloseScope",              -- [C](notify) {}
        EnterPawnState          = "Pawn.EnterPawnState",          -- [SC](notify) { pawnState }
        LeavePawnState          = "Pawn.LeavePawnState",          -- [SC](notify) { pawnState }
        PlayerPickUp            = "Pawn.PlayerPickUp",            -- [SC](notify) {}
        PlayerDead              = "Pawn.PlayerDead",              -- [SC](notify) { killer, damageType }
        -- 改值型（Pipeline；订阅者返回修改后的伤害）
        TakeDamageOverride      = "Pawn.TakeDamageOverride",      -- [S](request:number) value=damage, 附加 { damageType, instigator, causer, hit }
    },

    --- ASTExtraCharacter（角色基类：主角与怪物共用）
    --- 事件部分可在 Pawn 蓝图重写（主角走 UGCPlayerPawn.lua；怪物需各自蓝图）；
    --- 委托部分为单实例，须用 DelegateBridge 在角色实例上绑定。
    Character = {
        -- 改值型事件（Pipeline）
        GetDamageNumberConfigIndex = "Char.GetDamageNumberConfigIndex", -- [C](request:int) value=index, 附加 { damage, bHeadShot, instigator, causer, damageTypeId }
        PreTakeDamage              = "Char.PreTakeDamage",              -- [S](request:number) value=damage, 附加 { instigator, damageEvent, causer }
        -- 单实例委托
        HPChanged                  = "Char.HPChanged",                 -- [SC](delegate) { hp, hpChanged }
        TakeDamage                 = "Char.TakeDamage",                -- [S](delegate) { damage, instigator, damageEvent, causer }
    },

    --- ASTExtraWeapon（武器基类）—— 单实例委托，DelegateBridge 在武器实例上绑定
    Weapon = {
        DrawHUD            = "Weapon.DrawHUD",            -- [C](delegate) { hudWidget, canvas }
        PressingFuncBtn    = "Weapon.PressingFuncBtn",    -- [C](delegate) { deltaTime }
        AttachmentChange   = "Weapon.AttachmentChange",   -- [SC](delegate) { attachHandleId, isEquip }
        TriggerEvent       = "Weapon.TriggerEvent",       -- [C](delegate) { event, eventData }
        AttachToBackpack   = "Weapon.AttachToBackpack",   -- [SC](delegate) {}
    },

    --- USTBaseBuffSystemComponent（Buff 管理组件）—— 单实例委托
    Buff = {
        Attached = "Buff.Attached", -- (delegate) { buffName }
        Detached = "Buff.Detached", -- (delegate) { buffName }
    },

    --- UUTSkillManagerComponent（技能组件）—— 单实例委托
    Skill = {
        Active = "Skill.Active", -- (delegate) { skillPath }
        Start  = "Skill.Start",  -- (delegate) { skillPath }
        End    = "Skill.End",    -- (delegate) { skillPath }
        CD     = "Skill.CD",     -- (delegate) { skillPath }
    },

    --- UBackpackComponent（旧版背包组件）—— 单实例委托
    Backpack = {
        ItemOperationFailed = "Backpack.ItemOperationFailed", -- [SC](delegate) { defineId, operationType, failedReason }
        ItemOperation       = "Backpack.ItemOperation",       -- [SC](delegate) { defineId, operationType, reason }
        ItemBeforeRemoved   = "Backpack.ItemBeforeRemoved",   -- [S](delegate) { defineId }
        CapacityUpdated      = "Backpack.CapacityUpdated",     -- [SC](delegate) {}
    },

    --- UBackpackComponentV2（V2 背包组件，UCommonBackpackComponent 链）
    --- 三类来源：
    ---   (delegate)        ULuaMulticastDelegate，DelegateBridge.Maps.BackpackV2 自动绑定
    ---   (delegate:single) ULuaSingleDelegate，DelegateBridge.Maps.BackpackV2_InstanceDataChange 单独绑定（业务知情后用）
    ---   (notify/request)  蓝图重写虚函数事件，由 BP_BackpackComponentV2_Custom 蓝图转发到 Bridge.BackpackXxx
    BackpackV2 = {
        -- ── Multicast 委托 ─────────────────────────────────────────────
        ItemAdd                    = "BackpackV2.ItemAdd",                    -- [SC](delegate) { defineId }
        ItemRemove                 = "BackpackV2.ItemRemove",                 -- [SC](delegate) { defineId }
        ItemUpdate                 = "BackpackV2.ItemUpdate",                 -- [SC](delegate) { defineId }
        ItemChange                 = "BackpackV2.ItemChange",                 -- [SC](delegate) { changeType, defineId }
        ItemUsingState             = "BackpackV2.ItemUsingState",             -- [S](delegate) { itemDefineId, bUse }
        ItemOperationInfo          = "BackpackV2.ItemOperationInfo",          -- [S](delegate) { operationInfo }
        CellCapacityChange         = "BackpackV2.CellCapacityChange",         -- [SC](delegate) { newCapacity }
        MaxCellCapacityChange      = "BackpackV2.MaxCellCapacityChange",      -- [SC](delegate) { newCapacity }
        WarehouseCellCapacityChange= "BackpackV2.WarehouseCellCapacityChange",-- [SC](delegate) { newCapacity }
        ItemAttachParentChange     = "BackpackV2.ItemAttachParentChange",     -- [SC](delegate) { itemDefineId, oldAttachItem, oldAttachSlotName, newAttachItem, newAttachSlotName }

        -- ── Single 委托（⚠ 单播：业务订阅会覆盖引擎原有回调；反注册后委托完全空）
        ItemInstanceDataChange     = "BackpackV2.ItemInstanceDataChange",     -- [C](delegate:single) {}

        -- ── 蓝图重写虚函数事件（通知型 notify）─────────────────────────
        OnAddItem                  = "BackpackV2.OnAddItem",                  -- [S](notify) { itemDefineId, count }
        OnMergeItem                = "BackpackV2.OnMergeItem",                -- [S](notify) { itemDefineId, oldCount, mergeCount }
        OnRemoveItem               = "BackpackV2.OnRemoveItem",               -- [S](notify) { itemDefineId, count }
        OnDropItem                 = "BackpackV2.OnDropItem",                 -- [S](notify) { itemDefineId, count }
        OnUseItem                  = "BackpackV2.OnUseItem",                  -- [S](notify) { itemDefineId }
        OnDisuseItem               = "BackpackV2.OnDisuseItem",               -- [S](notify) { itemDefineId }
        OnAttachToSlot             = "BackpackV2.OnAttachToSlot",             -- [S](notify) { slotName, itemDefineId }
        OnDetachBySlot             = "BackpackV2.OnDetachBySlot",             -- [S](notify) { slotName, itemDefineId }
        HandleExceedCellCapacity   = "BackpackV2.HandleExceedCellCapacity",   -- [S](notify) { itemDefineId, count }

        -- ── 蓝图重写虚函数事件（改值/否决型 request；种子=引擎默认）─────
        CanAddItem                 = "BackpackV2.CanAddItem",                 -- [S](request:number) value=allowCount, 附加 { itemId, count }
        CanAddItemByDefineID       = "BackpackV2.CanAddItemByDefineID",       -- [S](request:number) value=allowCount, 附加 { defineId, count }
        CanMergeItem               = "BackpackV2.CanMergeItem",               -- [S](request:number) value=allowCount, 附加 { itemDefineId, countNow, mergeCount }
        CanRemoveItem              = "BackpackV2.CanRemoveItem",              -- [SC](request:number) value=allowCount, 附加 { itemDefineId, count }
        CanDropItem                = "BackpackV2.CanDropItem",                -- [SC](request:number) value=allowCount, 附加 { itemDefineId, count }
        CanUseItem                 = "BackpackV2.CanUseItem",                 -- [SC](request:bool) value=canUse, 附加 { itemDefineId }
        CanAttachToSlot            = "BackpackV2.CanAttachToSlot",            -- [S](request:bool) value=allow, 附加 { slotName, itemDefineId }
    },

    --- ASTExtraVehicleBase（载具基类）—— 事件须在载具蓝图重写，委托为单实例
    Vehicle = {
        Enter             = "Vehicle.Enter",             -- [SC](notify) { isSucc, character, seatType }
        Exit              = "Vehicle.Exit",              -- [SC](notify) { character }
        HealthStateChanged= "Vehicle.HealthStateChanged",-- [SC](delegate) { healthState }
        Explosion         = "Vehicle.Explosion",         -- [S](delegate) {}
    },

    --- APickUpWrapperActor（地面可拾取物）—— 单实例委托
    PickUp = {
        Show    = "PickUp.Show",    -- (delegate) {}
        Hide    = "PickUp.Hide",    -- (delegate) { refreshTimeStamp }
        Destroy = "PickUp.Destroy", -- (delegate) {}
    },
}

return GameEvents
