-- 接线：本组件 = UBackpackComponentV2 实例，承担两类事件的"瘦壳"角色：
--   1. 单实例 Multicast 委托：玩家登录后用 DelegateBridge.Bind 一行接进 EventBus，组件销毁反注册。
--      （单播委托 ItemInstanceDataChangeV2 默认不接，业务知情后可单独 Bind Maps.BackpackV2_InstanceDataChange）
--   2. 引擎类虚函数 Event：本类重写后引擎调用，转发到 Bridge.BackpackXxx 后由 EventBus 派发。
--      通知型: SuperClass 调一次 + Bridge 转发一次；
--      改值型: 先取 SuperClass 默认值作种子，传 Bridge.BackpackCanXxx（内部走 Pipeline），最后 return 回引擎。
--
-- 拥有者注入：所有事件（两路）的 payload 自动带 `uid`，业务 handler 可直接调
--   BackpackModule.GetCount(info.uid, ...) 等门面 API，零接触引擎对象。
local M              = require("Script.System.Kernel.M")
local DelegateBridge = M.DelegateBridge
local Bridge         = M.EngineEventBridge

local BP_BackpackComponentV2_Custom = {}

--- 从背包组件实例反查所属玩家 UID（owner → controller → uid）。
--- 链路任一步缺失返回 nil；用于把"哪个玩家触发了事件"信息注入 payload。
---@param bp UBackpackComponentV2 背包组件实例
---@return number|nil
local function _uidOfBp(bp)
    if bp == nil or bp.GetOwner == nil then return nil end
    local owner = bp:GetOwner()
    if owner == nil then return nil end
    -- owner 可能直接是 PlayerController，也可能是 Pawn（再取 Controller）
    local pc = owner
    if (pc.PlayerUID == nil) and owner.GetController then
        pc = owner:GetController()
    end
    if pc == nil then return nil end
    if UGCGameSystem and UGCGameSystem.GetUIDByPlayerController then
        local uid = UGCGameSystem.GetUIDByPlayerController(pc)
        if uid ~= nil then return tonumber(uid) end
    end
    return pc.PlayerUID and tonumber(pc.PlayerUID) or nil
end

---func 背包初始化函数，玩家登录后执行一次(服务端调用)
function BP_BackpackComponentV2_Custom:InitEventAfterPlayerEnter()
    -- 保留基类初始化逻辑（若有）
    if BP_BackpackComponentV2_Custom.SuperClass.InitEventAfterPlayerEnter then
        BP_BackpackComponentV2_Custom.SuperClass.InitEventAfterPlayerEnter(self)
    end
    -- 把本背包组件的委托接进 EventBus，业务层即可订阅 GameEvents.BackpackV2.*
    -- 本组件是 UBackpackComponentV2（UCommonBackpackComponent 链），用 BackpackV2 映射。
    -- Bind 是防御性的：实例上不存在的委托属性会被跳过并 Log.Warn。
    -- ownerExtractor: 让 Multicast 委托事件 payload 自动注入 uid。
    self._unbindBackpackEvents = DelegateBridge.Bind(self, DelegateBridge.Maps.BackpackV2, nil, {
        ownerExtractor = _uidOfBp,
    })
end

---func 组件销毁：反注册委托绑定（委托挂在引擎实例上，不随 Module:_stop 自动清理）
function BP_BackpackComponentV2_Custom:ReceiveEndPlay(EndPlayReason)
    if self._unbindBackpackEvents then
        self._unbindBackpackEvents()
        self._unbindBackpackEvents = nil
    end
    if BP_BackpackComponentV2_Custom.SuperClass.ReceiveEndPlay then
        BP_BackpackComponentV2_Custom.SuperClass.ReceiveEndPlay(self, EndPlayReason)
    end
end

--------------------------------------------------------------------------------
-- 引擎类虚函数事件转发（蓝图重写 → Bridge → EventBus）
--   通知型：先调 SuperClass（保留引擎默认行为），再转发到 Bridge.BackpackOnXxx
--   改值型：先取 SuperClass 返回作种子，传 Bridge.BackpackCanXxx；订阅者归约后回传引擎
--   防御性：SuperClass 上的虚函数未必都有实现，访问前判断字段存在
--------------------------------------------------------------------------------

--- 能否添加物品（[S] 改值）
---@param ItemID FItemDefineID 物品 ID
---@param Count number 请求添加数量
---@return number allow 允许添加数量
function BP_BackpackComponentV2_Custom:CanAddItemV2(ItemID, Count)
    ---@type table|nil
    local S = BP_BackpackComponentV2_Custom.SuperClass
    local default = (S and S.CanAddItemV2) and S.CanAddItemV2(self, ItemID, Count) or Count
    return Bridge.BackpackCanAddItem(default, ItemID, Count, _uidOfBp(self))
end

--- 能否按 DefineID 添加物品（[S] 改值）
---@param DefineID FItemDefineID
---@param Count number
---@return number allow
function BP_BackpackComponentV2_Custom:CanAddItemByDefineIDV2(DefineID, Count)
    ---@type table|nil
    local S = BP_BackpackComponentV2_Custom.SuperClass
    local default = (S and S.CanAddItemByDefineIDV2) and S.CanAddItemByDefineIDV2(self, DefineID, Count) or Count
    return Bridge.BackpackCanAddItemByDefineID(default, DefineID, Count, _uidOfBp(self))
end

--- 添加物品后回调（[S] 通知）
---@param DefineID FItemDefineID
---@param Count number 已添加数量
function BP_BackpackComponentV2_Custom:OnAddItemV2(DefineID, Count)
    ---@type table|nil
    local S = BP_BackpackComponentV2_Custom.SuperClass
    if S and S.OnAddItemV2 then S.OnAddItemV2(self, DefineID, Count) end
    Bridge.BackpackOnAddItem(DefineID, Count, _uidOfBp(self))
end

--- 能否合并物品（[S] 改值）
---@param ItemDefineID FItemDefineID 目标格子 DefineID
---@param CountNow number 当前格子数量
---@param MergeCount number 要合并数量
---@return number allow
function BP_BackpackComponentV2_Custom:CanMergeItemV2(ItemDefineID, CountNow, MergeCount)
    ---@type table|nil
    local S = BP_BackpackComponentV2_Custom.SuperClass
    local default = (S and S.CanMergeItemV2) and S.CanMergeItemV2(self, ItemDefineID, CountNow, MergeCount) or MergeCount
    return Bridge.BackpackCanMergeItem(default, ItemDefineID, CountNow, MergeCount, _uidOfBp(self))
end

--- 合并物品后回调（[S] 通知）
---@param ItemDefineID FItemDefineID
---@param OldCount number 合并前格子数量
---@param MergeCount number 本次合并新增数量
function BP_BackpackComponentV2_Custom:OnMergeItemV2(ItemDefineID, OldCount, MergeCount)
    ---@type table|nil
    local S = BP_BackpackComponentV2_Custom.SuperClass
    if S and S.OnMergeItemV2 then S.OnMergeItemV2(self, ItemDefineID, OldCount, MergeCount) end
    Bridge.BackpackOnMergeItem(ItemDefineID, OldCount, MergeCount, _uidOfBp(self))
end

--- 能否移除物品（[SC] 改值）
---@param ItemDefineID FItemDefineID
---@param Count number
---@return number allow
function BP_BackpackComponentV2_Custom:CanRemoveItemV2(ItemDefineID, Count)
    ---@type table|nil
    local S = BP_BackpackComponentV2_Custom.SuperClass
    local default = (S and S.CanRemoveItemV2) and S.CanRemoveItemV2(self, ItemDefineID, Count) or Count
    return Bridge.BackpackCanRemoveItem(default, ItemDefineID, Count, _uidOfBp(self))
end

--- 移除物品后回调（[S] 通知）
---@param ItemDefineID FItemDefineID
---@param Count number 已移除数量
function BP_BackpackComponentV2_Custom:OnRemoveItemV2(ItemDefineID, Count)
    ---@type table|nil
    local S = BP_BackpackComponentV2_Custom.SuperClass
    if S and S.OnRemoveItemV2 then S.OnRemoveItemV2(self, ItemDefineID, Count) end
    Bridge.BackpackOnRemoveItem(ItemDefineID, Count, _uidOfBp(self))
end

--- 能否丢弃物品（[SC] 改值）
---@param ItemDefineID FItemDefineID
---@param Count number
---@return number allow
function BP_BackpackComponentV2_Custom:CanDropItemV2(ItemDefineID, Count)
    ---@type table|nil
    local S = BP_BackpackComponentV2_Custom.SuperClass
    local default = (S and S.CanDropItemV2) and S.CanDropItemV2(self, ItemDefineID, Count) or Count
    return Bridge.BackpackCanDropItem(default, ItemDefineID, Count, _uidOfBp(self))
end

--- 丢弃物品后回调（[S] 通知）
---@param ItemDefineID FItemDefineID
---@param Count number 已丢弃数量
function BP_BackpackComponentV2_Custom:OnDropItemV2(ItemDefineID, Count)
    ---@type table|nil
    local S = BP_BackpackComponentV2_Custom.SuperClass
    if S and S.OnDropItemV2 then S.OnDropItemV2(self, ItemDefineID, Count) end
    Bridge.BackpackOnDropItem(ItemDefineID, Count, _uidOfBp(self))
end

--- 能否使用物品（[SC] 否决）—— 返回 bool；显式判 nil 避免 `or` 把 false 误覆盖
---@param ItemDefineID FItemDefineID
---@return boolean canUse
function BP_BackpackComponentV2_Custom:CanUseItemV2(ItemDefineID)
    ---@type table|nil
    local S = BP_BackpackComponentV2_Custom.SuperClass
    ---@type boolean|nil
    local default
    if S and S.CanUseItemV2 then default = S.CanUseItemV2(self, ItemDefineID) end
    if default == nil then default = true end
    return Bridge.BackpackCanUseItem(default, ItemDefineID, _uidOfBp(self))
end

--- 使用物品后回调（[S] 通知）
---@param ItemDefineID FItemDefineID
function BP_BackpackComponentV2_Custom:OnUseItemV2(ItemDefineID)
    ---@type table|nil
    local S = BP_BackpackComponentV2_Custom.SuperClass
    if S and S.OnUseItemV2 then S.OnUseItemV2(self, ItemDefineID) end
    Bridge.BackpackOnUseItem(ItemDefineID, _uidOfBp(self))
end

--- 取消使用物品后回调（[S] 通知）
---@param ItemDefineID FItemDefineID
function BP_BackpackComponentV2_Custom:OnDisuseItemV2(ItemDefineID)
    ---@type table|nil
    local S = BP_BackpackComponentV2_Custom.SuperClass
    if S and S.OnDisuseItemV2 then S.OnDisuseItemV2(self, ItemDefineID) end
    Bridge.BackpackOnDisuseItem(ItemDefineID, _uidOfBp(self))
end

--- 能否附加到背包槽位（[S] 否决）—— 返回 bool；显式判 nil
---@param SlotName string 槽位名
---@param ItemDefineID FItemDefineID
---@return boolean allow
function BP_BackpackComponentV2_Custom:CanAttachToSlot(SlotName, ItemDefineID)
    ---@type table|nil
    local S = BP_BackpackComponentV2_Custom.SuperClass
    ---@type boolean|nil
    local default
    if S and S.CanAttachToSlot then default = S.CanAttachToSlot(self, SlotName, ItemDefineID) end
    if default == nil then default = true end
    return Bridge.BackpackCanAttachToSlot(default, SlotName, ItemDefineID, _uidOfBp(self))
end

--- 附加到槽位后回调（[S] 通知）
---@param SlotName string
---@param ItemDefineID FItemDefineID
function BP_BackpackComponentV2_Custom:OnAttachToSlot(SlotName, ItemDefineID)
    ---@type table|nil
    local S = BP_BackpackComponentV2_Custom.SuperClass
    if S and S.OnAttachToSlot then S.OnAttachToSlot(self, SlotName, ItemDefineID) end
    Bridge.BackpackOnAttachToSlot(SlotName, ItemDefineID, _uidOfBp(self))
end

--- 从槽位卸下后回调（[S] 通知）
---@param SlotName string
---@param ItemDefineID FItemDefineID
function BP_BackpackComponentV2_Custom:OnDetachBySlot(SlotName, ItemDefineID)
    ---@type table|nil
    local S = BP_BackpackComponentV2_Custom.SuperClass
    if S and S.OnDetachBySlot then S.OnDetachBySlot(self, SlotName, ItemDefineID) end
    Bridge.BackpackOnDetachBySlot(SlotName, ItemDefineID, _uidOfBp(self))
end

--- 处理超过格子容量的物品（[S] 通知）
---@param ItemDefineID FItemDefineID
---@param Count number 超出数量
function BP_BackpackComponentV2_Custom:HandleExceedCellCapacity(ItemDefineID, Count)
    ---@type table|nil
    local S = BP_BackpackComponentV2_Custom.SuperClass
    if S and S.HandleExceedCellCapacity then S.HandleExceedCellCapacity(self, ItemDefineID, Count) end
    Bridge.BackpackHandleExceedCellCapacity(ItemDefineID, Count, _uidOfBp(self))
end

return BP_BackpackComponentV2_Custom