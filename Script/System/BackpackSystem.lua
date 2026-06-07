---
--- BackpackSystem —— 背包查询大脑（平台无关）
---
--- 角色：派生判断(HasItem/IsCellFull)与 payload 描述(describe)的纯逻辑。
---       原始查询委托给 Platform.Api.Inventory(由 OasisInventory 落到引擎)。
---
--- 平台无关验证：本文件只 require Inventory(抽象),无任何 UGCxxx。
---              多业务共享:ShopSystem 校验金币、QuestSystem 检查道具,都走这里,互不感知。
---
--- 用法：
---   if BackpackSystem.HasItem(uid, ItemIdGold) then ... end
---   local n = BackpackSystem.GetCount(uid, ItemIdGold)
---   for _, id in ipairs(BackpackSystem.GetAllDefineIDs(uid)) do ... end
---   LogSystem.Info(BackpackSystem.describe(eventPayload))

local Inventory = require("Script.Platform.Api.Inventory")

---@class BackpackSystem
local BackpackSystem = {}

--------------------------------------------------------------------------------
-- 查询（委托 Inventory）
--------------------------------------------------------------------------------

--- 取某物品 ID 的总数量
---@param uid number|string 玩家 UID
---@param itemId number 物品 ID
---@return number count 不在线/无效返回 0
function BackpackSystem.GetCount(uid, itemId)
    return Inventory.getCount(uid, itemId)
end

--- 取某 DefineID 实例数量
---@param uid number|string
---@param defineId FItemDefineID
---@return number count
function BackpackSystem.GetCountByDefineID(uid, defineId)
    return Inventory.getCountByDefineID(uid, defineId)
end

--- 取全部占格实例 DefineID
---@param uid number|string
---@return FItemDefineID[] ids 不在线返回空表
function BackpackSystem.GetAllDefineIDs(uid)
    return Inventory.getAllDefineIDs(uid)
end

--------------------------------------------------------------------------------
-- 派生判断（纯逻辑）
--------------------------------------------------------------------------------

--- 是否拥有某物品(数量 > 0)
---@param uid number|string
---@param itemId number
---@return boolean
function BackpackSystem.HasItem(uid, itemId)
    return BackpackSystem.GetCount(uid, itemId) > 0
end

--- 背包格子是否已满(占用 ≥ 上限)
---@param uid number|string
---@return boolean
function BackpackSystem.IsCellFull(uid)
    local used, max = Inventory.getCellUsage(uid)
    return max > 0 and used >= max
end

--------------------------------------------------------------------------------
-- 事件 payload 工具（纯逻辑,用于日志/调试）
--------------------------------------------------------------------------------

--- 把 V2 背包事件 payload 整理成一句可读描述
---@param info table 事件 payload(来自 GameEvents.BackpackV2.* 任意事件)
---@return string
function BackpackSystem.describe(info)
    if info == nil then
        return "<nil>"
    end
    -- 槽位变更(OnAttachToSlot / OnDetachBySlot)
    if info.slotName ~= nil then
        return string.format("slot(%s,item=%s)", tostring(info.slotName), tostring(info.itemDefineId))
    end
    -- 数量变化(OnAdd/OnRemove/OnDrop/HandleExceedCellCapacity)
    if info.itemDefineId ~= nil and info.count ~= nil then
        return string.format("item(itemDefineId=%s,count=%s)", tostring(info.itemDefineId), tostring(info.count))
    end
    -- 仅物品标识(OnUse/OnDisuse/ItemAttachParentChange 等)
    if info.itemDefineId ~= nil then
        return string.format("item(itemDefineId=%s)", tostring(info.itemDefineId))
    end
    -- Multicast 三件套(ItemAdd/ItemRemove/ItemUpdate/ItemOperation)
    if info.defineId ~= nil then
        return string.format("item(defineId=%s)", tostring(info.defineId))
    end
    if info.operationInfo ~= nil then
        return string.format("operation(%s)", tostring(info.operationInfo))
    end
    if info.newCapacity ~= nil then
        return string.format("capacity(%s)", tostring(info.newCapacity))
    end
    return "unknown"
end

return BackpackSystem
