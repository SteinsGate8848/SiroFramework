
---
--- AttributeProfile —— 游戏属性档案编排（业务侧逻辑）
---
--- 角色：用配置(AttributeConfig) 驱动通用底层(System/Attribute/AttributeLoader)，
---       把一个实体的「职业 / 等级 / 装备 / buff」翻译成属性来源并装载，外加注册公式。
---       三层职责清晰：
---         AttributeConfig  纯配置数据(改参只动它)
---         AttributeProfile 本文件:游戏专属编排(来源划分 + 等级成长这类非线性变换 + 注册)
---         AttributeLoader  System 通用机制(读行/求和/coerce/setSource/生命周期)
---
--- ─── 来源划分 ──────────────────────────────────────────────────────────
---   "class" 职业基础  : baseAtk/baseHp/baseDef            (applyRow + CLASS_FIELDS)
---   "level" 等级成长  : atkFlat/hpFlat/defFlat = 成长系数×等级 (非纯列映射,本文件算)
---   "equip" 装备汇总  : MODIFIER_FIELDS 整套(多件求和)     (applyTable)
---   "buff"  buff/药水 : MODIFIER_FIELDS 整套(多个求和)     (applyTable)
---   同名贡献跨来源自动求和，故 level/equip/buff 的 atkFlat 叠加进同一聚合变量。

local M      = require("Script.System.Kernel.M")
local AS     = M.AttributeSystem
local BN     = M.BigNumber
local Config = M.Config                 -- 配置表读取能力(Platform.Api)
local Loader = M.AttributeLoader         -- 通用装载机制(System)
local Log    = M.LogSystem
local Cfg    = require("Script.Config.AttributeConfig")  -- 代码版配置(Script/Config/)

---@class AttributeProfile
local AttributeProfile = {}

local installed = false

--- 注册全部属性公式(幂等;在服务端启动时调一次)
function AttributeProfile.install()
    if installed then
        return
    end
    for name, expr in pairs(Cfg.FORMULAS) do
        AS.defineAttr(name, expr)
    end
    installed = true
end

--- 职业基础属性 + 等级成长(同读一行 Class 配置)
---@param entityId any
---@param classId any 职业/种类配置 id
---@param level number 等级
function AttributeProfile.applyClassAndLevel(entityId, classId, level)
    local row = Config.getRow(Cfg.CLASS_PATH, classId)
    if row == nil then
        Log.Warn("[AttributeProfile] 缺职业配置 classId=", classId)
        return
    end
    -- 职业基础:纯列映射,交给通用组件
    Loader.applyRow(entityId, "class", row, Cfg.CLASS_FIELDS)
    -- 等级成长:成长系数 × 等级,非纯列映射,业务自己算(大数安全)
    level = level or 1
    AS.setSource(entityId, "level", {
        atkFlat = BN.coerce(row.AtkGrowth or 0) * level,
        hpFlat  = BN.coerce(row.HpGrowth or 0) * level,
        defFlat = BN.coerce(row.DefGrowth or 0) * level,
    })
end

--- 装备汇总(多件求和;平加 + 百分比)
---@param entityId any
---@param itemIds any[] 已装备物品 id 列表
function AttributeProfile.applyEquip(entityId, itemIds)
    Loader.applyTable(entityId, "equip", Cfg.EQUIP_PATH, itemIds, Cfg.MODIFIER_FIELDS)
end

--- buff/药水汇总(多个求和;每条按填列区分固定值 / 百分比)
---@param entityId any
---@param buffIds any[] 生效 buff id 列表
function AttributeProfile.applyBuffs(entityId, buffIds)
    Loader.applyTable(entityId, "buff", Cfg.BUFF_PATH, buffIds, Cfg.MODIFIER_FIELDS)
end

--- 一站式接线：关联同步句柄 + 载入全部来源 + 触发首次计算/同步
---@param entityId any 实体 id(玩家=uid，怪物=业务分配 id)
---@param actor any 引擎对象(供 Sync 解析复制组件)
---@param profile table { classId, level, equips, buffs }
function AttributeProfile.setup(entityId, actor, profile)
    profile = profile or {}
    Loader.register(entityId, actor)
    AttributeProfile.applyClassAndLevel(entityId, profile.classId or 1, profile.level or 1)
    AttributeProfile.applyEquip(entityId, profile.equips)
    AttributeProfile.applyBuffs(entityId, profile.buffs)
    AS.get(entityId, "MaxHP")   -- 触发重算 → diff → 同步到客户端
end

--- 解除：移除实体属性数据(内部自动解除同步关联)
---@param entityId any
function AttributeProfile.teardown(entityId)
    Loader.teardown(entityId)
end

return AttributeProfile
