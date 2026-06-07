---
--- Inventory —— 背包查询能力（平台无关抽象）
---
--- 角色：定义"按 UID 查背包数量/实例/容量"的抽象。本身不碰引擎。
---       uid→背包组件的解析、引擎方法调用全在实现(OasisInventory)里。
---
--- 与 BackpackSystem 的分工：
---   Inventory(本文件)  = 取数管道:按 uid 查询原始数据(平台相关:绿洲 V2 背包组件)
---   BackpackSystem     = 派生逻辑:HasItem/IsCellFull 等判断 + describe(平台无关)

---@class Inventory
local Inventory = {}

---@type InventoryImpl|nil
local impl = nil

---@return InventoryImpl
local function need()
    if impl == nil then
        error("[Inventory] 未绑定平台实现,请在启动时调 Inventory.bind(OasisInventory)", 3)
    end
    return impl
end

--- 绑定平台实现(启动时调用一次)
---@param implementation InventoryImpl 平台实现(如 OasisInventory)
function Inventory.bind(implementation)
    impl = implementation
end

--- 取某物品 ID 的总数量
---@param uid number|string 玩家 UID
---@param itemId number 物品 ID
---@return number count 不在线/无效返回 0
function Inventory.getCount(uid, itemId)
    return need().getCount(uid, itemId)
end

--- 取某 DefineID 实例的数量
---@param uid number|string
---@param defineId FItemDefineID
---@return number count
function Inventory.getCountByDefineID(uid, defineId)
    return need().getCountByDefineID(uid, defineId)
end

--- 取全部占格物品的实例 DefineID
---@param uid number|string
---@return FItemDefineID[] ids 不在线返回空表
function Inventory.getAllDefineIDs(uid)
    return need().getAllDefineIDs(uid)
end

--- 取格子用量
---@param uid number|string
---@return number used 已用格数
---@return number max 上限(0 表示未知/不在线)
function Inventory.getCellUsage(uid)
    return need().getCellUsage(uid)
end

return Inventory
