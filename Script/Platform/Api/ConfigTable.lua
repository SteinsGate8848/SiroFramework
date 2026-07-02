---
--- ConfigTable —— 配置表读取能力（平台无关抽象）
---
--- 角色：六边形架构的出站端口之一。定义"按表名/行读配置"的抽象，真实读取(.uasset DataTable)
---       由平台实现在启动时 Bind 注入。业务模块依赖本抽象 → 纯 Lua 可 mock 测试、换平台只换实现。
---
--- 平台实现需满足 ConfigTableImpl 契约。绿洲实现(读 DataTable)接入引擎时补，在 Bootstrap 里 Bind。
---
--- 用法：
---   ConfigTable.Bind(require("Script.Platform.Oasis.OasisConfigTable"))   -- 启动装配
---   local row  = ConfigTable.GetRow("PlayerAttributeConfig", 1)
---   local rows = ConfigTable.GetRows("PlayerAttributeConfig")
---

---@class ConfigTableImpl 平台实现契约
---@field GetRow fun(tableName:string, rowId:any):table|nil 取单行
---@field GetRows fun(tableName:string):table[] 取全表行数组

---@class ConfigTable
local ConfigTable = {}

---@type ConfigTableImpl|nil
local impl = nil

--- 绑定平台实现（启动时调用一次）
---@param implementation ConfigTableImpl
function ConfigTable.Bind(implementation)
    impl = implementation
end

--- 是否已绑定
---@return boolean
function ConfigTable.IsBound()
    return impl ~= nil
end

---@return ConfigTableImpl
local function need()
    if impl == nil then
        error("[ConfigTable] 未绑定平台实现，请在启动时 Bind(绿洲实现)", 3)
    end
    return impl
end

--- 取某表某行
---@param tableName string 表名
---@param rowId any 行键
---@return table|nil
function ConfigTable.GetRow(tableName, rowId)
    return need().GetRow(tableName, rowId)
end

--- 取某表全部行
---@param tableName string 表名
---@return table[]
function ConfigTable.GetRows(tableName)
    return need().GetRows(tableName)
end

return ConfigTable
