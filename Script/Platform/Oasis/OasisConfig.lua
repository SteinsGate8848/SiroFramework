---
--- OasisConfig —— Config 能力的绿洲实现（平台相关,移植时替换）
---
--- 角色：把配置表读取落到绿洲 UGCGameSystem 的表格接口上。
---       这是**唯一**出现 UGCGameSystem.GetTableData 系列的配置文件。
---
--- 接口契约(ConfigImpl)：
---   同步  getTable / getRow / getCount
---   异步  getTableAsync / getRowAsync / getCountAsync
---   全部 nil 安全:引擎不可用时返回 nil / 0 / 空操作。
---
--- 路径(沿用绿洲规则)：相对 Asset 目录,如 "Data/Table/Xxx"。

---@class ConfigImpl
---@class OasisConfig : ConfigImpl
local OasisConfig = {}

--- 读整表
---@param path string
---@return table|nil
function OasisConfig.getTable(path)
    if UGCGameSystem == nil then
        return nil
    end
    return UGCGameSystem.GetTableData(path)
end

--- 读指定行
---@param path string
---@param rowName any
---@return table|nil
function OasisConfig.getRow(path, rowName)
    if UGCGameSystem == nil then
        return nil
    end
    return UGCGameSystem.GetTableDataByRowName(path, rowName)
end

--- 读行数
---@param path string
---@return number
function OasisConfig.getCount(path)
    if UGCGameSystem == nil then
        return 0
    end
    return UGCGameSystem.GetTableCount(path) or 0
end

--- 异步读整表(回调无 self,直接传闭包)
---@param path string
---@param callback fun(rows:table)
function OasisConfig.getTableAsync(path, callback)
    if UGCGameSystem == nil or callback == nil then
        return
    end
    UGCGameSystem.AsyncGetTableData(path, callback, nil)
end

--- 异步读指定行
---@param path string
---@param rowName any
---@param callback fun(row:table)
function OasisConfig.getRowAsync(path, rowName, callback)
    if UGCGameSystem == nil or callback == nil then
        return
    end
    UGCGameSystem.AsyncGetTableDataByRowName(path, rowName, callback, nil)
end

--- 异步读行数
---@param path string
---@param callback fun(count:number)
function OasisConfig.getCountAsync(path, callback)
    if UGCGameSystem == nil or callback == nil then
        return
    end
    UGCGameSystem.AsyncGetTableCount(path, callback, nil)
end

return OasisConfig
