---@class UGCPlayerPawn_C:BP_UGCPlayerPawn_C
---@field NewVar_0 bool
--Edit Below--
-- 主角 Pawn 锚点：把 ASTExtraBaseCharacter / ASTExtraCharacter 的引擎事件转发到 EventBus。
-- 通知型 Bridge.Xxx(...)；改值型 return Bridge.Xxx(...)（返回值回传引擎）。
local M      = require("Script.System.Kernel.M")
local Bridge = M.EngineEventBridge

local UGCPlayerPawn = {}

---@return string[] 需要复制的属性名列表
function UGCPlayerPawn:GetReplicatedProperties()
    return {"__SubObjectRepList", "Lazy"}
end

--------------------------------------------------------------------------------
-- 通知型事件
--------------------------------------------------------------------------------

---@param ShootWeapon AActor 武器
---@param Bullet AActor 子弹
function UGCPlayerPawn:UGC_WeaponShootBulletEvent(ShootWeapon, Bullet)        Bridge.WeaponShootBullet(ShootWeapon, Bullet) end
---@param ShootWeapon AActor 武器
---@param Bullet AActor 子弹
---@param HitInfo table 命中信息
function UGCPlayerPawn:UGC_WeaponBulletHitEvent(ShootWeapon, Bullet, HitInfo) Bridge.WeaponBulletHit(ShootWeapon, Bullet, HitInfo) end
---@param UsingWeaponSlot number 当前武器槽
---@param LastSlot number 上一个武器槽
function UGCPlayerPawn:UGC_ChangeCurrentUsingWeaponEvent(UsingWeaponSlot, LastSlot) Bridge.ChangeCurrentUsingWeapon(UsingWeaponSlot, LastSlot) end
---@param Slot number 装备的武器槽
function UGCPlayerPawn:UGC_EquipWeaponEvent(Slot)        Bridge.EquipWeapon(Slot) end
---@param IsAuto boolean 是否自动开火
function UGCPlayerPawn:UGC_WeaponStartFireEvent(IsAuto)  Bridge.WeaponStartFire(IsAuto) end
function UGCPlayerPawn:UGC_WeaponStopFireEvent()         Bridge.WeaponStopFire() end
function UGCPlayerPawn:UGC_WeaponSwitchEvent()           Bridge.WeaponSwitch() end
function UGCPlayerPawn:UGC_ReloadStartEvent()            Bridge.ReloadStart() end
function UGCPlayerPawn:UGC_ReloadEndEvent()              Bridge.ReloadEnd() end
function UGCPlayerPawn:UGC_OpenScopeEvent()              Bridge.OpenScope() end
function UGCPlayerPawn:UGC_CloseScopeEvent()             Bridge.CloseScope() end
---@param PawnState number 进入的 Pawn 状态
function UGCPlayerPawn:UGC_EnterPawnStateEvent(PawnState) Bridge.EnterPawnState(PawnState) end
---@param PawnState number 离开的 Pawn 状态
function UGCPlayerPawn:UGC_LeavePawnStateEvent(PawnState) Bridge.LeavePawnState(PawnState) end
function UGCPlayerPawn:UGC_PlayerPickUpEvent()           Bridge.PawnPlayerPickUp() end
---@param Killer APlayerController 凶手
---@param DamageType any 伤害类型
function UGCPlayerPawn:UGC_PlayerDeadEvent(Killer, DamageType) Bridge.PlayerDead(Killer, DamageType) end

--------------------------------------------------------------------------------
-- 改值型事件（返回值回传引擎）
--------------------------------------------------------------------------------

--- 重载伤害：返回修改后伤害
---@param Damage number 原始伤害
---@param DamageType any 伤害类型
---@param EventInstigator APlayerController 伤害发起者
---@param DamageCauser AActor 伤害源 Actor
---@param Hit table 命中信息
---@return number 修改后的伤害
function UGCPlayerPawn:UGC_TakeDamageOverrideEvent(Damage, DamageType, EventInstigator, DamageCauser, Hit)
    return Bridge.TakeDamageOverride(Damage, DamageType, EventInstigator, DamageCauser, Hit)
end

--- 受伤前改值（ASTExtraCharacter）：返回修改后伤害
---@param Damage number 原始伤害
---@param EventInstigator APlayerController 伤害发起者
---@param DamageEvent table 伤害事件
---@param DamageCauser AActor 伤害源 Actor
---@return number 修改后的伤害
function UGCPlayerPawn:UGC_PreTakeDamageEvent(Damage, EventInstigator, DamageEvent, DamageCauser)
    return Bridge.PreTakeDamage(Damage, EventInstigator, DamageEvent, DamageCauser)
end

--- 伤害数字配置索引（ASTExtraCharacter）：无订阅者时回传引擎默认（此处约定 -1）
---@param Damage number 伤害值
---@param bHeadShot boolean 是否爆头
---@param EventInstigator APlayerController 伤害发起者
---@param DamageCauser AActor 伤害源 Actor
---@param DamageTypeID number 伤害类型 ID
---@return number 伤害数字配置索引
function UGCPlayerPawn:UGC_GetDamageNumberConfigIndex(Damage, bHeadShot, EventInstigator, DamageCauser, DamageTypeID)
    return Bridge.GetDamageNumberConfigIndex(-1, Damage, bHeadShot, EventInstigator, DamageCauser, DamageTypeID)
end

return UGCPlayerPawn
