---
--- OasisConfigTable —— ConfigTable 能力的绿洲实现
---
--- 角色：把"读配置表"落到绿洲 UGCGameSystem 表格接口上。这是唯一出现 UGCGameSystem 表格 API 的文件。
---
--- 关键：本工程自己的表资源，必须先用 UGCGameSystem.GetUGCResourcesFullPath(相对路径) 取全路径，
---       再调 GetTableData / GetTableDataByRowName。和平精英内置目录资源才不需要拼全路径。
---
--- 入参 tableName 为"相对 Asset 目录"的相对路径（见 Script/App/ConfigTables.lua）。
--- nil 安全：引擎不可用（UGCGameSystem 为 nil）时返回 {} / nil，便于纯 Lua 环境不崩。
---
--- 装配：Bootstrap 里 ConfigTable.Bind(OasisConfigTable)。
---

---@class OasisConfigTable : ConfigTableImpl
local OasisConfigTable = {}

--- 相对路径 -> 全路径（仅本工程资源需要）
---@param relativePath string
---@return string|nil fullPath
local function fullPath(relativePath)
    if UGCGameSystem == nil then
        return nil
    end
    return UGCGameSystem.GetUGCResourcesFullPath(relativePath)
end

--- 读整表（全部行）
---@param tableName string 相对 Asset 目录的表路径
---@return table[] rows
function OasisConfigTable.GetRows(tableName)
    local path = fullPath(tableName)
    if path == nil then
        return {}
    end
    return UGCGameSystem.GetTableData(path) or {}
end

--- 读指定行
---@param tableName string 相对 Asset 目录的表路径
---@param rowId number 行号（RowName）
---@return table|nil row
function OasisConfigTable.GetRow(tableName, rowId)
    local path = fullPath(tableName)
    if path == nil then
        return nil
    end
    return UGCGameSystem.GetTableDataByRowName(path, rowId)
end

return OasisConfigTable
