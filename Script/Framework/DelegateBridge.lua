---
--- DelegateBridge —— 委托桥（把挂在引擎实例上的委托转发到 EventCenter）
---
--- 角色：Framework 层防腐适配。武器/Buff/技能/背包等的事件以**委托**形式挂在具体实例上
---       （`实例.XxxDelegate:Add(cb)`），没有全局锚点，须在每个实例上逐个绑定。本模块把
---       "绑定某实例的一组委托并转发到 EventCenter"封装成一行，业务侧订阅方式与其它事件一致。
---
--- 委托 ABI（引擎 ULuaMulticastDelegate / ULuaSingleDelegate）：
---   多播：delegate:Add(cb) / delegate:Remove(cb)
---   单播：delegate:Bind(cb) / delegate:UnBind()
---
--- 生命周期：委托绑定挂在引擎实例上，不随框架自动清理。Bind 返回一个反注册闭包，
---           请在实例销毁/不再需要时调用。
---
--- 用法（实例可用时绑定，如 BeginPlay / 装备武器）：
---   local center = EventCenter.Default()
---   center:Define(GameEvents.Buff.Attached, EventCenter.Kind.Notify)  -- 一处声明
---   local unbind = DelegateBridge.Bind(buffComp, DelegateBridge.Maps.Buff, center)
---   ...
---   unbind()   -- 不再需要时反注册
---
---   -- 业务订阅与普通事件完全一致：
---   center:On(GameEvents.Buff.Attached, function(info) ... end, self)  -- info = { buffName = ... }
---
--- 注：本文件为骨架——只内置了 Buff 一组示例 Maps；其余组（Character/Weapon/Skill/
---     Backpack/BackpackV2/Vehicle/PickUp）按同一形状从 Framework/GameEvents 的事件补全即可。
---

local Log = require("Script.Core.Log.Log")
local EventCenter = require("Script.Core.Event.EventCenter")
local GameEvents = require("Script.Framework.GameEvents")

---@class DelegateBridge
local DelegateBridge = {}

--- 构造委托回调：把委托原始参数 pack 成 payload，Emit 到事件中心
---@param center EventCenter 目标事件中心
---@param event string 语义事件名
---@param pack fun(...):table|nil 规整原始参数为 payload；nil 则按 { ... } 打包
---@return fun(...) cb
local function makeCb(center, event, pack)
    return function(...)
        center:Emit(event, pack and pack(...) or { ... })
    end
end

--- 把某实例的一组委托一次性绑定到事件中心，返回反注册闭包
---@param instance any 持有委托的引擎实例
---@param mapping table[] 委托映射数组，元素 { name=委托字段名, event=事件名, pack?=fun, single?=bool }
---@param center EventCenter|nil 目标事件中心，缺省 EventCenter.Default()
---@return fun() unbind 反注册闭包，移除本次全部绑定
function DelegateBridge.Bind(instance, mapping, center)
    center = center or EventCenter.Default()
    local bound = {}
    for i = 1, #mapping do
        local m = mapping[i]
        local delegate = instance[m.name]
        if delegate then
            local cb = makeCb(center, m.event, m.pack)
            if m.single then
                delegate:Bind(cb)
            else
                delegate:Add(cb)
            end
            bound[#bound + 1] = { delegate = delegate, cb = cb, single = m.single }
        else
            Log:Warn("[DelegateBridge] 实例无委托字段 %s，跳过", m.name)
        end
    end
    Log:Info("[DelegateBridge] 已绑定 %d 个委托", #bound)

    return function()
        for i = 1, #bound do
            local b = bound[i]
            if b.single then
                b.delegate:UnBind()
            else
                b.delegate:Remove(b.cb)
            end
        end
        Log:Info("[DelegateBridge] 已反注册 %d 个委托", #bound)
    end
end

--------------------------------------------------------------------------------
-- 委托映射表（委托字段名 -> 语义事件名 + payload 规整）—— 骨架仅含 Buff 一组示例
--------------------------------------------------------------------------------

DelegateBridge.Maps = {
    --- USTBaseBuffSystemComponent
    Buff = {
        { name = "UGC_BuffAttachedDelegate", event = GameEvents.Buff.Attached,
          pack = function(buffName) return { buffName = buffName } end },
        { name = "UGC_BuffDetachedDelegate", event = GameEvents.Buff.Detached,
          pack = function(buffName) return { buffName = buffName } end },
    },
    -- TODO: Character / Weapon / Skill / Backpack / BackpackV2 / Vehicle / PickUp
    --       按同一形状从 GameEvents 对应组补全；单播委托加 single = true。
}

return DelegateBridge
