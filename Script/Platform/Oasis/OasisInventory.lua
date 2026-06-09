---
--- OasisInventory —— Inventory 能力的绿洲实现（平台相关,移植时替换）
---
--- 角色：把背包查询/增删落到绿洲 UGCBackpackSystemV2 上。
---       这是**唯一**出现 UGCBackpackSystemV2 / UBackpackComponentV2 的背包文件。
---       uid→PlayerController→BackpackComponentV2 的解析链也封装在这里。
---
--- 读取走组件方法(c:GetXxxV2)；增删走系统库函数(UGCBackpackSystemV2.XxxItemV2(pc,...))。
--- 两者均先 uid→Controller,只是 API 形态不同,功能等价。
---
--- 接口契约(InventoryImpl)：
---   查询  getCount / getCountByDefineID / getAllDefineIDs / getCellUsage
---   增删  addItem / removeItem / dropItem
---   全部 nil 安全:解析失败返回 0 / {} / (0,0)。

---@class InventoryImpl
---@class OasisInventory : InventoryImpl
local OasisInventory = {}

--- uid → PlayerController；非法/取不到返回 nil
---@param uid number|string
---@return any|nil
local function controllerOf(uid)
    local n = tonumber(uid)
    if n == nil or UGCGameSystem == nil then return nil end
    return UGCGameSystem.GetPlayerControllerByUID(n)
end

--- uid → V2 背包组件；链路任一步失败返回 nil
---@param uid number|string
---@return UBackpackComponentV2|nil
local function comp(uid)
    local pc = controllerOf(uid)
    if pc == nil or UGCBackpackSystemV2 == nil then return nil end
    return UGCBackpackSystemV2.GetBackpackComponentV2(pc)
end

--------------------------------------------------------------------------------
-- 查询（走背包组件方法）
--------------------------------------------------------------------------------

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

--------------------------------------------------------------------------------
-- 增删（走系统库函数；均为服务端权威操作）
--------------------------------------------------------------------------------

--- 添加物品(凭空创建,自动尝试堆叠)
---@param uid number|string
---@param itemId number
---@param count number 数量(默认 1)
---@return number added 实际添加数量
function OasisInventory.addItem(uid, itemId, count)
    local pc = controllerOf(uid)
    if pc == nil or itemId == nil or UGCBackpackSystemV2 == nil then
        return 0
    end
    return UGCBackpackSystemV2.AddItemV2(pc, itemId, count or 1) or 0
end

--- 移除物品(不生成掉落物)
---@param uid number|string
---@param itemId number
---@param count number 数量(默认 1)
---@return number removed 实际移除数量
function OasisInventory.removeItem(uid, itemId, count)
    local pc = controllerOf(uid)
    if pc == nil or itemId == nil or UGCBackpackSystemV2 == nil then
        return 0
    end
    return UGCBackpackSystemV2.RemoveItemV2(pc, itemId, count or 1) or 0
end

--- 丢弃物品(生成地面可拾取物)
---@param uid number|string
---@param itemId number
---@param count number 数量(默认 1)
---@return number dropped 实际丢弃数量
function OasisInventory.dropItem(uid, itemId, count)
    local pc = controllerOf(uid)
    if pc == nil or itemId == nil or UGCBackpackSystemV2 == nil then
        return 0
    end
    return UGCBackpackSystemV2.DropItemV2(pc, itemId, count or 1) or 0
end

return OasisInventory
