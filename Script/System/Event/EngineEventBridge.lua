---
--- EngineEventBridge —— 引擎事件适配器（把绿洲"全局锚点"类事件接进 Core 的 EventBus）
---
--- 风格：单例模块（参考 Net/ModuleManager），遵循 Core 校验/注解/分段规范。
--- 角色：Framework 层防腐层。绿洲类事件以重写引擎方法触发，参数为引擎类型且位置参数；
---       本模块把它们规整成具名 payload，以 GameEvents 的语义事件名发布到 EventSystem.Default()。
---
--- 仅处理"全局锚点"事件（有唯一全局蓝图被引擎按名回调）：GameMode / PlayerController /
---   PlayerPawn / Character / Vehicle / BackpackV2。单实例委托事件（武器/Buff/技能/拾取物等）
---   无全局锚点，见 DelegateBridge。
---
--- 两类派发：
---   通知型(notify)    —— _emit / bus():Emit，返回值无意义。
---   否决/改值型(request) —— _request / bus():Pipeline，把引擎默认值作种子，归约结果 return
---     回引擎。业务订阅时 handler(value, extra) 须 return 新值（否决型 `return value and 决定`）。
---
--- 设计说明：本文件 ~50 个方法 90% 都是单行 Emit/Pipeline。曾考虑用一张表数据驱动批量
---   生成方法，但会失去 EmmyLua 单方法注解（业务侧 `Bridge.PlayerLogin(pc)` 不再能跳转
---   /提示参数），破坏 IDE 体验，故仅抽 _emit / _request 两个 helper 缩短长链调用，
---   逐方法保留独立签名与注解。
---
--- ============================ 接线（一次性） ============================
--- 在各蓝图锚点 Lua 里重写引擎事件并转发到这里：
---   UGCGameMode.lua        : function UGCGameMode:UGC_PlayerLoginEvent(PC) Bridge.PlayerLogin(PC) end ...
---   UGCPlayerController.lua: 通知型 Bridge.Xxx(...)；否决型 return Bridge.Xxx(...) ...
---   UGCPlayerPawn.lua      : 通知型 Bridge.Xxx(...)；改值型 return Bridge.Xxx(...) ...
--- 各蓝图已按本说明接好，新增事件照葫芦画瓢即可。
--- =======================================================================

local EventSystem   = require("Script.System.EventSystem")
local GameEvents = require("Script.System.GameEvents")

---@class EngineEventBridge
local EngineEventBridge = {}

local E = GameEvents

--------------------------------------------------------------------------------
-- 内部小函数（关注点分离：取总线 / 通知派发 / 改值派发）
--------------------------------------------------------------------------------

--- 取进程级共享总线（与业务 Module:On/Emit 同一实例）
---@return EventSystem
local function bus()
    return EventSystem.Default()
end

--- 通知型派发：Emit 到默认总线，返回值无意义
---@param event string 语义事件名
---@param payload table|nil 具名参数表；nil 时按空表派发
local function _emit(event, payload)
    bus():Emit(event, payload or {})
end

--- 否决/改值型派发：以 seed 为种子 Pipeline 归约，结果回传引擎
---@param event string 语义事件名
---@param seed any 引擎默认值（订阅者无修改时原样返回）
---@param extra table|nil 附加 payload；nil 时按 Pipeline 缺省处理
---@return any result 订阅者归约后的最终值
local function _request(event, seed, extra)
    return bus():Pipeline(event, seed, extra)
end

--------------------------------------------------------------------------------
-- GameMode 类事件（[S]，全部通知型；由 UGCGameMode 蓝图锚点调用）
--------------------------------------------------------------------------------

--- 玩家预加载（[S] 通知）—— PlayerController 尚未创建
---@param uid number UID
---@param playerKey number PlayerKey
---@param teamId number 队伍 ID
function EngineEventBridge.PlayerPreLoading(uid, playerKey, teamId)
    _emit(E.GameMode.PlayerPreLoading, { uid = uid, playerKey = playerKey, teamId = teamId })
end

--- 玩家登录（[S] 通知）
---@param playerController APlayerController 登录的玩家控制器
function EngineEventBridge.PlayerLogin(playerController)
    _emit(E.GameMode.PlayerLogin, { controller = playerController })
end

--- 玩家离开（[S] 通知）
---@param playerController APlayerController 离开的玩家控制器
function EngineEventBridge.PlayerExit(playerController)
    _emit(E.GameMode.PlayerExit, { controller = playerController })
end

--- 玩家被淘汰（[S] 通知）
---@param killer AController 淘汰方
---@param victim AController 被淘汰玩家
---@param victimPawn APawn 被淘汰玩家 Pawn
---@param damageType EDamageType 伤害类型
function EngineEventBridge.PlayerKilled(killer, victim, victimPawn, damageType)
    _emit(E.GameMode.PlayerKilled, {
        killer = killer, victim = victim, victimPawn = victimPawn, damageType = damageType,
    })
end

--- 玩家复活（[S] 通知）
---@param respawnedController AController 复活后的玩家控制器
function EngineEventBridge.PlayerRespawn(respawnedController)
    _emit(E.GameMode.PlayerRespawn, { controller = respawnedController })
end

--- AI 创建（[S] 通知）
---@param aiController AAIController 新创建的 AI 控制器
function EngineEventBridge.AISpawned(aiController)
    _emit(E.GameMode.AISpawned, { aiController = aiController })
end

--- 玩家拾取（[S] 通知）—— GameMode 维度
---@param playerController ASTExtraPlayerController 拾取者
---@param target AActor 盒子 Actor 或单个掉落物
---@param itemResId number 物品资源 ID
---@param pickCount number 拾取数量
function EngineEventBridge.GameModePlayerPickUp(playerController, target, itemResId, pickCount)
    _emit(E.GameMode.PlayerPickUp, {
        controller = playerController, target = target, itemResId = itemResId, pickCount = pickCount,
    })
end

--------------------------------------------------------------------------------
-- PlayerController 类事件（由 UGCPlayerController 蓝图锚点调用）
--------------------------------------------------------------------------------

-- 通知型 ----------------------------------------------------------------------

--- 角色移动控制（[C] 通知）—— 需 SetMoveInputEventEnable 开启
---@param axis FVector2D 移动轴向，取值范围 (-1~1)
function EngineEventBridge.Move(axis)
    _emit(E.PlayerController.Move, { axis = axis })
end

--- 玩家转向控制（[C] 通知）—— 需 SetLookInputEventEnable 开启
---@param rot FVector2D 转向轴向，取值范围 (-1~1)
function EngineEventBridge.Look(rot)
    _emit(E.PlayerController.Look, { rot = rot })
end

--- 玩家断线（[C] 通知）
function EngineEventBridge.LostConnection()
    _emit(E.PlayerController.LostConnection)
end

--- 玩家重连（[C] 通知）
---@param isRecovered boolean 是否静默重连
function EngineEventBridge.Reconnected(isRecovered)
    _emit(E.PlayerController.Reconnected, { isRecovered = isRecovered })
end

--- 初始化完成（[S] 通知）
function EngineEventBridge.InitializationComplete()
    _emit(E.PlayerController.InitializationComplete)
end

--- 是否在观战（[SC] 通知）
---@param isSpec boolean 当前是否处于观战状态
function EngineEventBridge.IsSpectating(isSpec)
    _emit(E.PlayerController.IsSpectating, { isSpec = isSpec })
end

--- 手指移动（[SC] 通知）
---@param fingerIndex ETouchIndex 手指序号
---@param loc FVector 当前屏幕坐标
function EngineEventBridge.FingerMove(fingerIndex, loc)
    _emit(E.PlayerController.FingerMove, { fingerIndex = fingerIndex, loc = loc })
end

--- 松开屏幕（[SC] 通知）
---@param fingerIndex ETouchIndex 抬起的手指序号
function EngineEventBridge.ReleaseScreen(fingerIndex)
    _emit(E.PlayerController.ReleaseScreen, { fingerIndex = fingerIndex })
end

--- 触摸屏幕（[SC] 通知）
---@param fingerIndex ETouchIndex 触摸的手指序号
---@param loc FVector 触点屏幕坐标
function EngineEventBridge.TouchScreen(fingerIndex, loc)
    _emit(E.PlayerController.TouchScreen, { fingerIndex = fingerIndex, loc = loc })
end

-- 否决型（种子=true 允许；返回最终 bool 回传引擎）-----------------------------

--- 能否拾取物品（[S] 否决）
---@param itemId number 物品 ID
---@param count number 拾取数量（-1 表示未知）
---@return boolean allow 是否允许拾取
function EngineEventBridge.PickupItem(itemId, count)
    return _request(E.PlayerController.PickupItem, true, { itemId = itemId, count = count })
end

--- 能否切换武器（[C] 否决）
---@param switchSlot ESurviveWeaponPropSlot 目标武器槽
---@return boolean allow 是否允许切换
function EngineEventBridge.SwitchWeaponControl(switchSlot)
    return _request(E.PlayerController.SwitchWeaponControl, true, { switchSlot = switchSlot })
end

--- 能否开火（[C] 否决）
---@return boolean allow 是否允许开火
function EngineEventBridge.StartFireControl()
    return _request(E.PlayerController.StartFireControl, true)
end

--- 能否换弹（[C] 否决）
---@return boolean allow 是否允许换弹
function EngineEventBridge.ReloadControl()
    return _request(E.PlayerController.ReloadControl, true)
end

--- 能否开镜（[C] 否决）
---@return boolean allow 是否允许开镜
function EngineEventBridge.OpenScopeControl()
    return _request(E.PlayerController.OpenScopeControl, true)
end

--- 能否投掷（[C] 否决）
---@return boolean allow 是否允许投掷
function EngineEventBridge.ThrowGrenade()
    return _request(E.PlayerController.ThrowGrenade, true)
end

--------------------------------------------------------------------------------
-- PlayerPawn 类事件（ASTExtraBaseCharacter；由 UGCPlayerPawn 蓝图锚点调用）
--------------------------------------------------------------------------------

-- 通知型 ----------------------------------------------------------------------

--- 武器发射子弹（[C] 通知）
---@param shootWeapon ASTExtraShootWeapon 射击武器
---@param bullet ASTExtraShootWeaponBulletBase 子弹
function EngineEventBridge.WeaponShootBullet(shootWeapon, bullet)
    _emit(E.PlayerPawn.WeaponShootBullet, { shootWeapon = shootWeapon, bullet = bullet })
end

--- 子弹命中（[SC] 通知）
---@param shootWeapon ASTExtraShootWeapon 射击武器
---@param bullet ASTExtraShootWeaponBulletBase 命中子弹
---@param hitInfo FHitResult 命中信息
function EngineEventBridge.WeaponBulletHit(shootWeapon, bullet, hitInfo)
    _emit(E.PlayerPawn.WeaponBulletHit, { shootWeapon = shootWeapon, bullet = bullet, hitInfo = hitInfo })
end

--- 当前手持武器变化（[SC] 通知）
---@param usingSlot ESurviveWeaponPropSlot 当前武器插槽
---@param lastSlot ESurviveWeaponPropSlot 上次武器插槽
function EngineEventBridge.ChangeCurrentUsingWeapon(usingSlot, lastSlot)
    _emit(E.PlayerPawn.ChangeCurrentUsingWeapon, { usingSlot = usingSlot, lastSlot = lastSlot })
end

--- 装备武器到身上（非手持）（[SC] 通知）
---@param slot ESurviveWeaponPropSlot 装备到的武器槽
function EngineEventBridge.EquipWeapon(slot)
    _emit(E.PlayerPawn.EquipWeapon, { slot = slot })
end

--- 按下开火（[SC] 通知）—— 仅在按下时调用一次
---@param isAuto ESTEWeaponShootType 是否自动开火
function EngineEventBridge.WeaponStartFire(isAuto)
    _emit(E.PlayerPawn.WeaponStartFire, { isAuto = isAuto })
end

--- 停火（[SC] 通知）
function EngineEventBridge.WeaponStopFire()
    _emit(E.PlayerPawn.WeaponStopFire)
end

--- 切换武器（[C] 通知）
function EngineEventBridge.WeaponSwitch()
    _emit(E.PlayerPawn.WeaponSwitch)
end

--- 开始换弹（[SC] 通知）
function EngineEventBridge.ReloadStart()
    _emit(E.PlayerPawn.ReloadStart)
end

--- 换弹结束（[SC] 通知）
function EngineEventBridge.ReloadEnd()
    _emit(E.PlayerPawn.ReloadEnd)
end

--- 开镜（[C] 通知）
function EngineEventBridge.OpenScope()
    _emit(E.PlayerPawn.OpenScope)
end

--- 关镜（[C] 通知）
function EngineEventBridge.CloseScope()
    _emit(E.PlayerPawn.CloseScope)
end

--- 进入某 PawnState（[SC] 通知）
---@param pawnState EPawnState 进入的状态枚举
function EngineEventBridge.EnterPawnState(pawnState)
    _emit(E.PlayerPawn.EnterPawnState, { pawnState = pawnState })
end

--- 离开某 PawnState（[SC] 通知）
---@param pawnState EPawnState 离开的状态枚举
function EngineEventBridge.LeavePawnState(pawnState)
    _emit(E.PlayerPawn.LeavePawnState, { pawnState = pawnState })
end

--- 玩家拾取（[SC] 通知）—— Pawn 维度
function EngineEventBridge.PawnPlayerPickUp()
    _emit(E.PlayerPawn.PlayerPickUp)
end

--- 玩家死亡（[SC] 通知）
---@param killer AController 把该角色淘汰的玩家
---@param damageType EDamageType 伤害类型
function EngineEventBridge.PlayerDead(killer, damageType)
    _emit(E.PlayerPawn.PlayerDead, { killer = killer, damageType = damageType })
end

-- 改值型（种子=原始伤害；返回修改后伤害回传引擎）-------------------------------

--- 承伤改值（[S] 改值）
---@param damage number 原始伤害
---@param damageType EDamageType 伤害类型
---@param instigator AController 造成伤害的玩家
---@param causer AActor 造成伤害的对象
---@param hit FHitResult 命中信息
---@return number damage 修改后伤害
function EngineEventBridge.TakeDamageOverride(damage, damageType, instigator, causer, hit)
    return _request(E.PlayerPawn.TakeDamageOverride, damage, {
        damageType = damageType, instigator = instigator, causer = causer, hit = hit,
    })
end

--------------------------------------------------------------------------------
-- Character 改值型事件（ASTExtraCharacter：主角走本桥；怪物需各自蓝图同样转发）
--------------------------------------------------------------------------------

--- 受伤前改值（[S] 改值）—— 种子=原始伤害，返回修改后伤害
---@param damage number 原始伤害
---@param instigator AController 伤害来源 Controller
---@param damageEvent FDamageEvent 伤害事件
---@param causer AActor 伤害来源 Actor
---@return number damage 修改后伤害
function EngineEventBridge.PreTakeDamage(damage, instigator, damageEvent, causer)
    return _request(E.Character.PreTakeDamage, damage, {
        instigator = instigator, damageEvent = damageEvent, causer = causer,
    })
end

--- 取伤害数字配置索引（[C] 改值）—— 种子=defaultIndex（引擎默认；无订阅者时原样返回）
---@param defaultIndex number 引擎默认索引
---@param damage number 伤害数值
---@param bHeadShot boolean 是否爆头
---@param instigator AController 伤害来源 Controller
---@param causer AActor 伤害来源物体
---@param damageTypeId number 伤害类型
---@return number index 最终配置索引
function EngineEventBridge.GetDamageNumberConfigIndex(defaultIndex, damage, bHeadShot, instigator, causer, damageTypeId)
    return _request(E.Character.GetDamageNumberConfigIndex, defaultIndex, {
        damage = damage, bHeadShot = bHeadShot, instigator = instigator, causer = causer, damageTypeId = damageTypeId,
    })
end

--------------------------------------------------------------------------------
-- Vehicle 类事件（ASTExtraVehicleBase；通知型）
-- 注意：无全局载具锚点，须在载具蓝图的重写方法里转发到这两个函数（见文件头与 README）。
--       载具的健康状态/爆炸是单实例委托，走 DelegateBridge.Maps.Vehicle。
--------------------------------------------------------------------------------

--- 玩家进入载具（[SC] 通知）
---@param isSucc boolean 上车是否成功
---@param character ASTExtraPlayerCharacter 乘客
---@param seatType ESTExtraVehicleSeatType 座位类型
function EngineEventBridge.VehicleEnter(isSucc, character, seatType)
    _emit(E.Vehicle.Enter, { isSucc = isSucc, character = character, seatType = seatType })
end

--- 玩家离开载具（[SC] 通知）
---@param character ASTExtraPlayerCharacter 乘客
function EngineEventBridge.VehicleExit(character)
    _emit(E.Vehicle.Exit, { character = character })
end

--------------------------------------------------------------------------------
-- BackpackComponentV2 蓝图重写虚函数事件
-- （由 GamePartCustom/BackpackV2/BP_BackpackComponentV2_Custom 蓝图锚点调用）
-- 改值型(request)：种子由蓝图侧传入（通常先调 SuperClass 取引擎默认值再传入）。
-- 每个方法末尾接受可选 `uid`，蓝图层从 self.GetOwner() 解出后传入，payload 自动携带。
--------------------------------------------------------------------------------

-- 通知型 ----------------------------------------------------------------------

--- 添加物品后回调（[S] 通知）
---@param itemDefineId FItemDefineID 物品 DefineID
---@param count number 已添加数量
---@param uid number|nil 拥有者 UID（蓝图层注入，业务可直接用）
function EngineEventBridge.BackpackOnAddItem(itemDefineId, count, uid)
    _emit(E.BackpackV2.OnAddItem, { itemDefineId = itemDefineId, count = count, uid = uid })
end

--- 合并物品后回调（[S] 通知）
---@param itemDefineId FItemDefineID 物品 DefineID
---@param oldCount number 合并前格子数量
---@param mergeCount number 本次合并新增数量
---@param uid number|nil 拥有者 UID
function EngineEventBridge.BackpackOnMergeItem(itemDefineId, oldCount, mergeCount, uid)
    _emit(E.BackpackV2.OnMergeItem, {
        itemDefineId = itemDefineId, oldCount = oldCount, mergeCount = mergeCount, uid = uid,
    })
end

--- 移除物品后回调（[S] 通知）
---@param itemDefineId FItemDefineID 物品 DefineID
---@param count number 已移除数量
---@param uid number|nil 拥有者 UID
function EngineEventBridge.BackpackOnRemoveItem(itemDefineId, count, uid)
    _emit(E.BackpackV2.OnRemoveItem, { itemDefineId = itemDefineId, count = count, uid = uid })
end

--- 丢弃物品后回调（[S] 通知）
---@param itemDefineId FItemDefineID 物品 DefineID
---@param count number 已丢弃数量
---@param uid number|nil 拥有者 UID
function EngineEventBridge.BackpackOnDropItem(itemDefineId, count, uid)
    _emit(E.BackpackV2.OnDropItem, { itemDefineId = itemDefineId, count = count, uid = uid })
end

--- 使用物品后回调（[S] 通知）
---@param itemDefineId FItemDefineID 物品 DefineID
---@param uid number|nil 拥有者 UID
function EngineEventBridge.BackpackOnUseItem(itemDefineId, uid)
    _emit(E.BackpackV2.OnUseItem, { itemDefineId = itemDefineId, uid = uid })
end

--- 取消使用物品后回调（[S] 通知）
---@param itemDefineId FItemDefineID 物品 DefineID
---@param uid number|nil 拥有者 UID
function EngineEventBridge.BackpackOnDisuseItem(itemDefineId, uid)
    _emit(E.BackpackV2.OnDisuseItem, { itemDefineId = itemDefineId, uid = uid })
end

--- 物品附加到槽位后回调（[S] 通知）
---@param slotName string 槽位名
---@param itemDefineId FItemDefineID 物品 DefineID
---@param uid number|nil 拥有者 UID
function EngineEventBridge.BackpackOnAttachToSlot(slotName, itemDefineId, uid)
    _emit(E.BackpackV2.OnAttachToSlot, { slotName = slotName, itemDefineId = itemDefineId, uid = uid })
end

--- 物品从槽位卸下后回调（[S] 通知）
---@param slotName string 槽位名
---@param itemDefineId FItemDefineID 物品 DefineID
---@param uid number|nil 拥有者 UID
function EngineEventBridge.BackpackOnDetachBySlot(slotName, itemDefineId, uid)
    _emit(E.BackpackV2.OnDetachBySlot, { slotName = slotName, itemDefineId = itemDefineId, uid = uid })
end

--- 处理超过格子容量物品（[S] 通知）
---@param itemDefineId FItemDefineID 物品 DefineID
---@param count number 超出数量
---@param uid number|nil 拥有者 UID
function EngineEventBridge.BackpackHandleExceedCellCapacity(itemDefineId, count, uid)
    _emit(E.BackpackV2.HandleExceedCellCapacity, { itemDefineId = itemDefineId, count = count, uid = uid })
end

-- 改值/否决型（种子=default，订阅者归约后回传）-------------------------------

--- 能否添加物品（[S] 改值）—— 订阅者可下调允许数量
---@param defaultAllow number 引擎默认允许数量（通常=Count）
---@param itemId number 物品 ID
---@param count number 请求添加数量
---@param uid number|nil 拥有者 UID
---@return number allow 最终允许数量
function EngineEventBridge.BackpackCanAddItem(defaultAllow, itemId, count, uid)
    return _request(E.BackpackV2.CanAddItem, defaultAllow, { itemId = itemId, count = count, uid = uid })
end

--- 能否按 DefineID 添加物品（[S] 改值）
---@param defaultAllow number 引擎默认允许数量
---@param defineId FItemDefineID 物品 DefineID
---@param count number 请求添加数量
---@param uid number|nil 拥有者 UID
---@return number allow 最终允许数量
function EngineEventBridge.BackpackCanAddItemByDefineID(defaultAllow, defineId, count, uid)
    return _request(E.BackpackV2.CanAddItemByDefineID, defaultAllow, { defineId = defineId, count = count, uid = uid })
end

--- 能否合并到已有格子（[S] 改值）
---@param defaultAllow number 引擎默认允许数量
---@param itemDefineId FItemDefineID 物品 DefineID
---@param countNow number 当前格子数量
---@param mergeCount number 要合并数量
---@param uid number|nil 拥有者 UID
---@return number allow 最终允许数量
function EngineEventBridge.BackpackCanMergeItem(defaultAllow, itemDefineId, countNow, mergeCount, uid)
    return _request(E.BackpackV2.CanMergeItem, defaultAllow, {
        itemDefineId = itemDefineId, countNow = countNow, mergeCount = mergeCount, uid = uid,
    })
end

--- 能否移除物品（[SC] 改值）
---@param defaultAllow number 引擎默认允许数量
---@param itemDefineId FItemDefineID 物品 DefineID
---@param count number 请求移除数量
---@param uid number|nil 拥有者 UID
---@return number allow 最终允许数量
function EngineEventBridge.BackpackCanRemoveItem(defaultAllow, itemDefineId, count, uid)
    return _request(E.BackpackV2.CanRemoveItem, defaultAllow, { itemDefineId = itemDefineId, count = count, uid = uid })
end

--- 能否丢弃物品（[SC] 改值）
---@param defaultAllow number 引擎默认允许数量
---@param itemDefineId FItemDefineID 物品 DefineID
---@param count number 请求丢弃数量
---@param uid number|nil 拥有者 UID
---@return number allow 最终允许数量
function EngineEventBridge.BackpackCanDropItem(defaultAllow, itemDefineId, count, uid)
    return _request(E.BackpackV2.CanDropItem, defaultAllow, { itemDefineId = itemDefineId, count = count, uid = uid })
end

--- 能否使用物品（[SC] 否决）
---@param defaultCanUse boolean 引擎默认是否允许（通常 true）
---@param itemDefineId FItemDefineID 物品 DefineID
---@param uid number|nil 拥有者 UID
---@return boolean canUse 是否允许使用
function EngineEventBridge.BackpackCanUseItem(defaultCanUse, itemDefineId, uid)
    return _request(E.BackpackV2.CanUseItem, defaultCanUse, { itemDefineId = itemDefineId, uid = uid })
end

--- 能否附加到槽位（[S] 否决）
---@param defaultAllow boolean 引擎默认是否允许
---@param slotName string 槽位名
---@param itemDefineId FItemDefineID 物品 DefineID
---@param uid number|nil 拥有者 UID
---@return boolean allow 是否允许附加
function EngineEventBridge.BackpackCanAttachToSlot(defaultAllow, slotName, itemDefineId, uid)
    return _request(E.BackpackV2.CanAttachToSlot, defaultAllow, {
        slotName = slotName, itemDefineId = itemDefineId, uid = uid,
    })
end

return EngineEventBridge
