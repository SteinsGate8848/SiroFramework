---
--- OasisInventory —— Inventory 能力的绿洲实现（平台相关,移植时替换）
---
--- 角色：把背包查询落到绿洲 UGCBackpackSystemV2 上。
---       这是**唯一**出现 UGCBackpackSystemV2 / UBackpackComponentV2 的背包文件。
---       uid→PlayerController→BackpackComponentV2 的解析链也封装在这里。
---
--- 接口契约(InventoryImpl)：getCount / getCountByDefineID / getAllDefineIDs / getCellUsage
---   全部 nil 安全:解析失败返回 0 / {} / (0,0)。

---@class InventoryImpl
---@class OasisInventory : InventoryImpl
local OasisInventory = {}

--- uid → 背包组件;链路任一步失败返回 nil
---@param uid number|string
---@return UBackpackComponentV2|nil
local function comp(uid)
    local n = tonumber(uid)
    if n == nil then return nil end
    if UGCGameSystem == nil or UGCBackpackSystemV2 == nil then return nil end
    local pc = UGCGameSystem.GetPlayerControllerByUID(n)
    if pc == nil then return nil end
    return UGCBackpackSystemV2.GetBackpackComponentV2(pc)
end

--- 取某物品 ID 的总数量
---@param uid number|string
---@param itemId number
---@return number
function OasisInventory.getCount(uid, itemId)
    local c = comp(uid)
    if c == nil or itemId == nil then return 0 end
    return c:GetItemCountV2(itemId) or 0
end

--- 取某 DefineID 实例数量
---@param uid number|string
---@param defineId FItemDefineID
---@return number
function OasisInventory.getCountByDefineID(uid, defineId)
    local c = comp(uid)
    if c == nil or defineId == nil then return 0 end
    return c:GetItemCountByDefineIDV2(defineId) or 0
end

--- 取全部占格实例 DefineID
---@param uid number|string
---@return FItemDefineID[]
function OasisInventory.getAllDefineIDs(uid)
    local c = comp(uid)
    if c == nil then return {} end
    return c:GetAllItemDefineIDsV2() or {}
end

--- 取格子用量
---@param uid number|string
---@return number used
---@return number max
function OasisInventory.getCellUsage(uid)
    local c = comp(uid)
    if c == nil then return 0, 0 end
    return (c:GetCellItemCount() or 0), (c.MaxCellCapacity or 0)
end

return OasisInventory
