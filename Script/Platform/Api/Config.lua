---
--- Config —— 配置表读取能力（平台无关抽象，类比 Unity 的 Resources/ScriptableObject 读取）
---
--- 角色：定义"按路径读配置表(整表 / 指定行 / 行数 / 异步整表)"的抽象。本身不碰引擎。
---       绿洲实现(OasisConfig)落到 UGCGameSystem.GetTableData 等。
---
--- 移植：Unity 实现可把 path 映射到 CSV / ScriptableObject；System / 业务零改动。
---
--- 定位(与属性系统的关系)：
---   AttributeSystem 保持平台无关、不自己读表；由业务/Bootstrap 用本能力读出配置
---   (装备表/等级成长/职业加成...)成普通 Lua 表，再 setSource/defineAttr 注入。
---
--- 用法：
---   local Config = require("Script.Platform.Api.Config")
---   local rows = Config.getTable("Data/Table/AttrGrowth")     -- 整表
---   local row  = Config.getRow("Data/Table/AttrGrowth", 1)    -- 指定行
---   local n    = Config.getCount("Data/Table/AttrGrowth")     -- 行数
---   Config.getTableAsync("Data/Table/Big", function(t) ... end) -- 异步整表

---@class Config
local Config = {}

---@type ConfigImpl|nil
local impl = nil

--- 取实现,未绑定则报错
---@return ConfigImpl
local function need()
    if impl == nil then
        error("[Config] 未绑定平台实现,请在启动时调 Config.bind(OasisConfig)", 3)
    end
    return impl
end

--- 绑定平台实现(启动时调用一次)
---@param implementation ConfigImpl 平台实现(如 OasisConfig)
function Config.bind(implementation)
    impl = implementation
end

--- 读整张配置表
---@param path string 配置表路径(相对 Asset 目录,如 "Data/Table/Xxx")
---@return table|nil rows 全部内容(无则 nil)
function Config.getTable(path)
    return need().getTable(path)
end

--- 读指定行
---@param path string 配置表路径
---@param rowName any 行键(按表定义,常为 number 或 string)
---@return table|nil row 该行内容(无则 nil)
function Config.getRow(path, rowName)
    return need().getRow(path, rowName)
end

--- 读行数
---@param path string 配置表路径
---@return number count 行数(读不到为 0)
function Config.getCount(path)
    return need().getCount(path)
end

--- 异步读整表(大表用,避免主线程卡顿)
---@param path string 配置表路径
---@param callback fun(rows:table) 读取完成回调
function Config.getTableAsync(path, callback)
    return need().getTableAsync(path, callback)
end

--- 异步读指定行
---@param path string 配置表路径
---@param rowName any 行键
---@param callback fun(row:table) 读取完成回调
function Config.getRowAsync(path, rowName, callback)
    return need().getRowAsync(path, rowName, callback)
end

--- 异步读行数
---@param path string 配置表路径
---@param callback fun(count:number) 读取完成回调
function Config.getCountAsync(path, callback)
    return need().getCountAsync(path, callback)
end

return Config
