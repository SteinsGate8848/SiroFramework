---
--- DelegateBridge —— 单实例委托适配器（把绿洲"挂在实例上的委托"接进 Core 的 EventBus）
---
--- 风格：单例模块（参考 Net/ModuleManager），遵循 Core 校验/注解/分段规范。
--- 角色：Framework 层防腐层。武器/Buff/技能/背包/载具/拾取物/角色等的事件以**委托**形式
---       挂在具体实例上（`实例.XxxDelegate:Add(cb)`），没有全局锚点，必须在**每个实例**上
---       逐个绑定。本模块把"绑定某实例的一组委托并转发到 EventSystem"封装成一行。
---
--- 与 EngineEventBridge 的分工：那个处理全局锚点（GameMode/PC/Pawn 重写方法），本模块
---   处理单实例委托。两者最终都发布到同一个 EventSystem.Default()，业务订阅方式一致。
---
--- 委托 ABI（见 LuaHelper/Manual/ULuaMulticastDelegate）：
---   Add(Callback, Obj)：不传 Obj 时 Callback 直接收委托原始参数；传 Obj 时 Obj 作首参。
---   Remove(Callback)：按函数引用移除。本模块按"不传 Obj"绑定，保留闭包引用以便移除。
---
--- 重要：委托绑定生命周期挂在引擎实例上，**不**随 Module:_stop 的 OffOwner 自动清理
---   （那只清 EventSystem 订阅）。Bind 返回一个反注册函数，请在实例销毁/不再需要时调用。
---
--- 用法（在实例可用时绑定，如 BeginPlay / 装备武器 / 进入载具）：
---   local DelegateBridge = require("Script.Framework.Event.DelegateBridge")
---   self._unbindBuff = DelegateBridge.Bind(buffComp, DelegateBridge.Maps.Buff)
---   ...
---   self._unbindBuff()   -- 不再需要时反注册
---
---   -- 业务侧订阅与其它事件完全一致：
---   self:On(GameEvents.Buff.Attached, function(info) ... end)  -- info = { buffName = ... }

local EventSystem   = require("Script.System.EventSystem")
local GameEvents = require("Script.System.GameEvents")
local LogSystem        = require("Script.System.LogSystem")
local ArrayList  = require("Script.System.Utils.Collections.ArrayList")

---@class DelegateBridge
local DelegateBridge = {}

local E = GameEvents

--------------------------------------------------------------------------------
-- 内部小函数（关注点分离：构造 cb / 单项绑定 / 单项反注册）
--------------------------------------------------------------------------------

--- 构造委托回调：pack 规整原始参数 → 注入 owner → Emit 到总线
---@param bus EventSystem 目标事件总线
---@param event string 语义事件名
---@param pack fun(...):table|nil 把委托原始参数规整为 payload 的函数
---@param instance any 委托所属实例（供 extract 反查 owner）
---@param ownerKey string 写入 payload 的 owner 字段名
---@param extract fun(instance:any):any|nil owner 提取函数；nil 表示不注入
---@return fun(...) cb 委托侧实际执行的回调
local function _makeCb(bus, event, pack, instance, ownerKey, extract)
    return function(...)
        local payload = pack and pack(...) or { ... }
        if extract then
            local v = extract(instance)
            if v ~= nil then payload[ownerKey] = v end
        end
        bus:Emit(event, payload)
    end
end

--- 在 instance 上绑定单项委托；实例无该属性时返回 nil（由调用方记入 skipped）
---@param instance any 持有委托的引擎实例
---@param m table 单项映射 { name, event, pack, kind? }
---@param bus EventSystem 目标总线
---@param ownerKey string owner 字段名
---@param extract fun(instance:any):any|nil owner 提取函数
---@return { name:string, delegate:any, cb:fun(...), kind:string }|nil rec 绑定记录
local function _bindOne(instance, m, bus, ownerKey, extract)
    local delegate = instance[m.name]
    if not delegate then return nil end
    local cb   = _makeCb(bus, m.event, m.pack, instance, ownerKey, extract)
    local kind = m.kind or "multicast"
    if kind == "single" then delegate:Bind(cb) else delegate:Add(cb) end
    return { name = m.name, delegate = delegate, cb = cb, kind = kind }
end

--- 反注册单项委托
---@param b { delegate:any, cb:fun(...), kind:string } 绑定记录
local function _unbindOne(b)
    if b.kind == "single" then b.delegate:UnBind() else b.delegate:Remove(b.cb) end
end

--------------------------------------------------------------------------------
-- 公开 API
--------------------------------------------------------------------------------

--- 把某实例的一组委托一次性绑定到事件总线，返回反注册函数
--- ⚠ kind="single" 是覆盖式 Bind，订阅会取代引擎原回调；仅在确认无其他订阅者时使用
---@param instance any 持有委托的引擎实例
---@param mapping table 委托映射数组（元素 { name, event, pack, kind? }，见下方 Maps.*）
---@param targetBus EventSystem|nil 目标总线，缺省 EventSystem.Default()
---@param opts? { ownerKey?:string, ownerExtractor?:fun(instance:any):any } owner 注入配置
---@return fun() unbind 反注册闭包，移除本次全部绑定
function DelegateBridge.Bind(instance, mapping, targetBus, opts)
    local bus      = targetBus or EventSystem.Default()
    local ownerKey = opts and opts.ownerKey or "uid"
    local extract  = opts and opts.ownerExtractor
    local bound    = ArrayList.new()
    local skipped  = ArrayList.new()

    for i = 1, #mapping do
        local rec = _bindOne(instance, mapping[i], bus, ownerKey, extract)
        if rec then bound:Add(rec) else skipped:Add(mapping[i].name) end
    end

    local singles = bound
        :Filter(function(b) return b.kind == "single" end)
        :Map   (function(b) return b.name end)

    LogSystem.Info("[DelegateBridge] 绑定", bound:Size(), "个委托到总线")
    if not skipped:IsEmpty() then LogSystem.Warn("[DelegateBridge] 跳过不存在的委托", skipped:ToTable()) end
    if not singles:IsEmpty() then LogSystem.Warn("[DelegateBridge] 单播覆盖式绑定（请确认无其他订阅者）", singles:ToTable()) end

    return function()
        bound:ForEach(_unbindOne)
        LogSystem.Info("[DelegateBridge] 反注册", bound:Size(), "个委托")
    end
end

--------------------------------------------------------------------------------
-- 各引擎类的委托映射表（委托属性名 -> 语义事件名 + payload 规整）
--------------------------------------------------------------------------------

DelegateBridge.Maps = {

    --- ASTExtraCharacter 的两个委托（角色/怪物实例）
    Character = {
        { name = "UGC_OnHPChangedDelegate", event = E.Character.HPChanged,
          pack = function(hp, hpChanged) return { hp = hp, hpChanged = hpChanged } end },
        { name = "UGC_OnTakeDamageDelegate", event = E.Character.TakeDamage,
          pack = function(damage, instigator, damageEvent, causer)
              return { damage = damage, instigator = instigator, damageEvent = damageEvent, causer = causer }
          end },
    },

    --- ASTExtraWeapon
    Weapon = {
        { name = "OnWeaponDrawHUDDelegate", event = E.Weapon.DrawHUD,
          pack = function(hudWidget, canvas) return { hudWidget = hudWidget, canvas = canvas } end },
        { name = "OnPressingWeaponFuncBtnDelegate", event = E.Weapon.PressingFuncBtn,
          pack = function(deltaTime) return { deltaTime = deltaTime } end },
        { name = "UGC_AttachmentChangeDelegate", event = E.Weapon.AttachmentChange,
          pack = function(attachHandleId, isEquip) return { attachHandleId = attachHandleId, isEquip = isEquip } end },
        { name = "OnWeaponTriggerEventDelegate", event = E.Weapon.TriggerEvent,
          pack = function(event, eventData) return { event = event, eventData = eventData } end },
        { name = "OnWeaponAttachToBackpackDelegate", event = E.Weapon.AttachToBackpack,
          pack = function() return {} end },
    },

    --- USTBaseBuffSystemComponent
    Buff = {
        { name = "UGC_BuffAttachedDelegate", event = E.Buff.Attached,
          pack = function(buffName) return { buffName = buffName } end },
        { name = "UGC_BuffDetachedDelegate", event = E.Buff.Detached,
          pack = function(buffName) return { buffName = buffName } end },
    },

    --- UUTSkillManagerComponent
    Skill = {
        { name = "UGC_SkillActiveDelegate", event = E.Skill.Active,
          pack = function(skillPath) return { skillPath = skillPath } end },
        { name = "UGC_SkillStartDelegate", event = E.Skill.Start,
          pack = function(skillPath) return { skillPath = skillPath } end },
        { name = "UGC_SkillEndDelegate", event = E.Skill.End,
          pack = function(skillPath) return { skillPath = skillPath } end },
        { name = "UGC_SkillCDDelegate", event = E.Skill.CD,
          pack = function(skillPath) return { skillPath = skillPath } end },
    },

    --- UBackpackComponent
    Backpack = {
        { name = "UGC_ItemOperationFailedDelegate", event = E.Backpack.ItemOperationFailed,
          pack = function(defineId, operationType, failedReason)
              return { defineId = defineId, operationType = operationType, failedReason = failedReason }
          end },
        { name = "UGC_ItemOperationDelegate", event = E.Backpack.ItemOperation,
          pack = function(defineId, operationType, reason)
              return { defineId = defineId, operationType = operationType, reason = reason }
          end },
        { name = "UGC_ItemBeforeRemovedDelegate", event = E.Backpack.ItemBeforeRemoved,
          pack = function(defineId) return { defineId = defineId } end },
        { name = "UGC_CapacityUpdatedDelegate", event = E.Backpack.CapacityUpdated,
          pack = function() return {} end },
    },

    --- UBackpackComponentV2（V2 背包组件；委托字段名与旧版不同，回调参数见 BackpackComponentV2 存根）
    BackpackV2 = {
        { name = "ItemAddDelegateV2", event = E.BackpackV2.ItemAdd,
          pack = function(defineId) return { defineId = defineId } end },
        { name = "ItemRemoveDelegateV2", event = E.BackpackV2.ItemRemove,
          pack = function(defineId) return { defineId = defineId } end },
        { name = "ItemUpdateDelegateV2", event = E.BackpackV2.ItemUpdate,
          pack = function(defineId) return { defineId = defineId } end },
        { name = "ItemChangeDelegateV2", event = E.BackpackV2.ItemChange,
          pack = function(changeType, defineId) return { changeType = changeType, defineId = defineId } end },
        { name = "ItemUsingStateDelegateV2", event = E.BackpackV2.ItemUsingState,
          pack = function(itemDefineId, bUse) return { itemDefineId = itemDefineId, bUse = bUse } end },
        { name = "ItemOperationInfoDelegateV2", event = E.BackpackV2.ItemOperationInfo,
          pack = function(operationInfo) return { operationInfo = operationInfo } end },
        { name = "OnCellCapacityChange", event = E.BackpackV2.CellCapacityChange,
          pack = function(newCapacity) return { newCapacity = newCapacity } end },
        { name = "OnMaxCellCapacityChange", event = E.BackpackV2.MaxCellCapacityChange,
          pack = function(newCapacity) return { newCapacity = newCapacity } end },
        { name = "OnWarehouseCellCapacityChange", event = E.BackpackV2.WarehouseCellCapacityChange,
          pack = function(newCapacity) return { newCapacity = newCapacity } end },
        { name = "ItemAttachParentChangeDelegateV2", event = E.BackpackV2.ItemAttachParentChange,
          pack = function(itemDefineId, oldAttachItem, oldAttachSlotName, newAttachItem, newAttachSlotName)
              return {
                  itemDefineId = itemDefineId,
                  oldAttachItem = oldAttachItem, oldAttachSlotName = oldAttachSlotName,
                  newAttachItem = newAttachItem, newAttachSlotName = newAttachSlotName,
              }
          end },
    },

    --- UBackpackComponentV2 的单播委托（独立 Maps，业务知情后单独 Bind；不并入 BackpackV2）
    --- ⚠ 单播：Bind 是覆盖式、UnBind 清空。仅在确认无其他订阅者时使用。
    BackpackV2_InstanceDataChange = {
        { name = "ItemInstanceDataChangeV2", event = E.BackpackV2.ItemInstanceDataChange,
          kind = "single", pack = function() return {} end },
    },

    --- ASTExtraVehicleBase 的委托部分（进入/离开是重写事件，见下方蓝图接线说明）
    Vehicle = {
        { name = "UGC_OnVehicleHealthStateChangedDelegate", event = E.Vehicle.HealthStateChanged,
          pack = function(healthState) return { healthState = healthState } end },
        { name = "UGC_OnVehicleExplosionDelegate", event = E.Vehicle.Explosion,
          pack = function() return {} end },
    },

    --- APickUpWrapperActor
    PickUp = {
        { name = "UGC_PickUpWrapperShowDelegate", event = E.PickUp.Show,
          pack = function() return {} end },
        { name = "UGC_PickUpWrapperHideDelegate", event = E.PickUp.Hide,
          pack = function(refreshTimeStamp) return { refreshTimeStamp = refreshTimeStamp } end },
        { name = "UGC_PickUpWrapperDestroyDelegate", event = E.PickUp.Destroy,
          pack = function() return {} end },
    },
}

return DelegateBridge
