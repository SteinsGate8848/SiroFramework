---
--- TableDataCenter —— 配置表数据中心
---
--- 风格：class 化模块，遵循 Core 注解/分段规范。
--- 定位：Core 基建，零引擎依赖。读表能力（ConfigTable）与表定义清单（Script/Config/Table/ConfigTables.lua）
---       均由组装根注入，本身不 require 任何 App/Platform 层文件。
---
--- 职责：初始化时按定义清单一次性加载全部配置表，并按定义的 key 规则建好字典索引：
---   · key = "字段名"          → 单级索引：字段值 -> 行
---   · key = {"字段1","字段2"} → 复合索引（逐级嵌套）：字段1值 -> 字段2值 -> 行
---   · key 未配置              → 整表直接用 row 键
---   规则兜底（每张表各警告一次）：
---   · 某行缺任一 key 字段 → 该行降级挂到顶层 row 键
---   · 键路径重复（后行覆盖前行）→ 警告提示排查表数据
---
--- 用法（业务模块注入后，key 形参个数与表定义的 key 层级一致）：
---   local row   = self._tables:GetRow(ConfigTables.Player, "Level1")          -- 单级键
---   local row   = self._tables:GetRow(ConfigTables.Mob, "Slime", "Level1")    -- 复合键
---   local group = self._tables:GetGroup(ConfigTables.Mob, "Slime")            -- 复合键取子索引：Level -> 行
---   local rows  = self._tables:GetRows(ConfigTables.Skill)                    -- 原始整表
---   self._tables:ForEach(ConfigTables.Skill, function(k, v) ... end)          -- 遍历顶层索引
---

local class = require("Script.Core.Class")

---@class TableDataCenterDeps
---@field config ConfigTable 配置表读取能力
---@field Log Log 日志

---@class TableDataCenter
---@field _config ConfigTable
---@field _tables table<TableConfigEntry, table> 定义 -> { name, rows, byKey }
local TableDataCenter = class("TableDataCenter")

--- 构造并加载：遍历定义清单，逐表读取并按 key 规则建索引
---@param deps TableDataCenterDeps
---@param defs table<string, TableConfigEntry> 表定义清单（见 Script/Config/Table/ConfigTables.lua）
function TableDataCenter:ctor(deps, defs)
    self._config = deps.config
    self.Log = deps.Log
    self._tables = {}
    for name, def in pairs(defs or {}) do
        if type(def) == "table" and def.path then
            self._tables[def] = self:_Load(name, def)
        end
    end
end

--- 归一化 key 规则："字段名" -> {"字段名"}；nil -> nil（row 键模式）
---@param key string|string[]|nil
---@return string[]|nil fields
local function normalizeKey(key)
    if key == nil then
        return nil
    end
    if type(key) == "string" then
        return { key }
    end
    return key
end

--- 加载一张表：读全部行，应用定义的 key 规则建索引
---@param name string 表在定义清单里的名字（仅用于日志）
---@param def TableConfigEntry 表定义
---@return table entry { name, rows, byKey }
function TableDataCenter:_Load(name, def)
    local rows = self._config.GetRows(def.path)
    local fields = normalizeKey(def.key)
    local byKey = {}
    local warnedMissing, warnedDup = false, false
    for row, v in pairs(rows) do
        -- 1) 按规则取出本行的键路径；缺任一字段视为降级
        local path = nil
        if fields then
            path = {}
            for i, field in ipairs(fields) do
                local kv = v[field]
                if kv == nil then
                    path = nil
                    break
                end
                path[i] = kv
            end
        end
        if fields and path == nil then
            -- 降级：该行缺 key 字段，挂到顶层 row 键兜底；同一张表只警告一次
            if not warnedMissing then
                warnedMissing = true
                self.Log:Warn("[TableDataCenter] 表 %s(%s) 存在行缺少 key 字段(%s)，已降级用 row 作为键",
                    name, def.path, table.concat(fields, "."))
            end
            byKey[row] = v
        elseif path == nil then
            -- 未配置 key：整表用 row 键
            byKey[row] = v
        else
            -- 2) 沿键路径逐级建嵌套索引，叶子挂行
            local node = byKey
            for i = 1, #path - 1 do
                local nxt = node[path[i]]
                if nxt == nil then
                    nxt = {}
                    node[path[i]] = nxt
                end
                node = nxt
            end
            local leaf = path[#path]
            if node[leaf] ~= nil and not warnedDup then
                warnedDup = true
                self.Log:Warn("[TableDataCenter] 表 %s(%s) 的键路径存在重复值（如 %s），后行覆盖前行",
                    name, def.path, table.concat(path, "."))
            end
            node[leaf] = v
        end
    end
    return { name = name, rows = rows, byKey = byKey }
end

--- 取已加载的表条目；传入未在定义清单里的 def 属配置错误，直接抛错
---@param def TableConfigEntry 表定义
---@return table entry
function TableDataCenter:_Need(def)
    local entry = self._tables[def]
    if entry == nil then
        error(string.format("[TableDataCenter] 未定义的配置表(path=%s)，请先在 Script/Config/Table/ConfigTables.lua 登记",
            type(def) == "table" and tostring(def.path) or tostring(def)), 3)
    end
    return entry
end

--- 沿键路径逐级下钻索引；路径不完整时返回中间层（子索引表）
---@param def TableConfigEntry 表定义
---@param ... any 键路径（与表定义的 key 层级对应）
---@return any node 行 / 子索引表 / nil
function TableDataCenter:_Walk(def, ...)
    local node = self:_Need(def).byKey
    for i = 1, select("#", ...) do
        if type(node) ~= "table" then
            return nil
        end
        node = node[(select(i, ...))]
        if node == nil then
            return nil
        end
    end
    return node
end

--- 按键取一行。键个数与表定义的 key 层级一致：
---   单级键 GetRow(def, k)；复合键 GetRow(def, k1, k2, ...)；row 键模式 GetRow(def, row)
---@param def TableConfigEntry 表定义（ConfigTables.Xxx）
---@param ... any 键路径
---@return table|nil row
function TableDataCenter:GetRow(def, ...)
    return self:_Walk(def, ...)
end

--- 复合键表按前缀取子索引（如 Mob 表按 MobName 取 Level -> 行 的映射）
---@param def TableConfigEntry 表定义（ConfigTables.Xxx）
---@param ... any 键路径前缀
---@return table|nil group 子索引表
function TableDataCenter:GetGroup(def, ...)
    return self:_Walk(def, ...)
end

--- 取整表原始行（ConfigTable.GetRows 的返回，未经索引）
---@param def TableConfigEntry 表定义（ConfigTables.Xxx）
---@return table rows
function TableDataCenter:GetRows(def)
    return self:_Need(def).rows
end

--- 遍历某表的顶层索引（单级键为 键->行；复合键为 首级键->子索引）
---@param def TableConfigEntry 表定义（ConfigTables.Xxx）
---@param fn fun(key:any, node:table) 访问器
function TableDataCenter:ForEach(def, fn)
    for k, v in pairs(self:_Need(def).byKey) do
        fn(k, v)
    end
end

return TableDataCenter
