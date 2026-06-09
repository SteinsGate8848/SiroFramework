---
--- AttributeLoader —— 属性来源装载通用组件（平台无关底层，schema 无关）
---
--- 风格：单例模块，零引擎依赖(只依赖 AttributeSystem 与 Platform.Api 抽象)。
--- 定位：把「配置行 → 来源贡献 → AttributeSystem.setSource」这套**重复机制**沉淀为
---       可复用工具。它**不认识**任何具体属性/列名/来源划分——这些由调用方(业务)
---       以 fieldMap(贡献名→列名) + 表路径 + 来源键 传入。任何属性方案都能复用本组件。
---
--- ─── 提供的能力 ────────────────────────────────────────────────────────
---   register/teardown      实体与同步句柄的关联 / 属性数据的清除
---   applyRow               把一行配置按 fieldMap 注入为一个来源
---   applyTable             把配置表里多行(ids)按 fieldMap 求和注入为一个来源
---
--- ─── 与业务的分工 ──────────────────────────────────────────────────────
---   本组件(System)：通用机制(读行/求和/coerce 大数/setSource/生命周期)
---   业务(Profile)  ：具体 schema(哪些表/列/来源) + 非线性变换(如等级成长 = 系数×等级)
---
--- 用法：
---   local Loader = require("Script.System.Attribute.AttributeLoader")
---   Loader.register(uid, controller)
---   Loader.applyRow(uid, "class", classRow, { baseAtk = "BaseAtk", baseHp = "BaseHp" })
---   Loader.applyTable(uid, "equip", "Data/Table/Equip", {2001,2002},
---                     { atkFlat = "AtkFlat", atkPct = "AtkPct" })

local AS     = require("Script.System.Attribute.AttributeSystem")
local BN     = require("Script.System.Utils.BigNumber")
local Config = require("Script.Platform.Api.Config")
local Sync   = require("Script.Platform.Api.Sync")

---@class AttributeLoader
local AttributeLoader = {}

--- 关联实体与引擎对象(供同步层解析复制目标)
---@param entityId any
---@param actor any
function AttributeLoader.register(entityId, actor)
    Sync.register(entityId, actor)
end

--- 移除实体属性数据(内部自动解除同步关联)
---@param entityId any
function AttributeLoader.teardown(entityId)
    AS.remove(entityId)
end

--- 把一行配置按 fieldMap(贡献名→列名)映射为一个来源；未填列按 0 计，值 coerce 大数
---@param entityId any
---@param sourceKey string 来源键(如 "class")
---@param row table|nil 配置行(nil 则空操作)
---@param fieldMap table<string,string> 贡献名 → 列名
function AttributeLoader.applyRow(entityId, sourceKey, row, fieldMap)
    if row == nil then
        return
    end
    local bag = {}
    for name, col in pairs(fieldMap) do
        bag[name] = BN.coerce(row[col] or 0)
    end
    AS.setSource(entityId, sourceKey, bag)
end

--- 把配置表里多行(ids)按 fieldMap 求和为一个来源(多件装备/多个 buff 汇总)
---@param entityId any
---@param sourceKey string 来源键(如 "equip"/"buff")
---@param path string 配置表路径
---@param ids any[]|nil 行键数组(nil/空 → 空来源)
---@param fieldMap table<string,string> 贡献名 → 列名
function AttributeLoader.applyTable(entityId, sourceKey, path, ids, fieldMap)
    local sum = {}
    for name in pairs(fieldMap) do
        sum[name] = BN.ZERO
    end
    ids = ids or {}
    for i = 1, #ids do
        local row = Config.getRow(path, ids[i])
        if row ~= nil then
            for name, col in pairs(fieldMap) do
                sum[name] = sum[name] + BN.coerce(row[col] or 0)
            end
        end
    end
    AS.setSource(entityId, sourceKey, sum)
end

return AttributeLoader
