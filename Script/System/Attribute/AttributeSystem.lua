---
--- AttributeSystem —— 属性系统门面（计算大脑）
---
--- 风格：单例模块，零引擎依赖(只依赖 Platform.Api.Sync 抽象)。遵循 lt-tree 规范。
--- 定位：把「来源贡献 → 公式求值 → 最终属性」串起来，变化后经 Sync 推客户端。
---
--- ─── 用法总览 ──────────────────────────────────────────────────────────
---   -- 1) 定义属性(配置公式串，预编译缓存)
---   AttributeSystem.defineAttr("Atk",   "(baseAtk + atkFlat) * (1 + atkPct)")
---   AttributeSystem.defineAttr("MaxHP", "A('Atk') * 10 + baseHp")
---   -- 2) 喂来源(存档/配置表读出后注入；值可为 number/string/BigNumber)
---   AttributeSystem.setSource(uid, "base",  { baseAtk = 50, baseHp = 200, level = 1 })
---   AttributeSystem.setSource(uid, "equip", { atkFlat = "1e8", atkPct = 0.2 })
---   -- 3) 取值(惰性重算 + 自动同步客户端)
---   local atk = AttributeSystem.get(uid, "Atk")        -- 返回 BigNumber
---   -- 4) 跨实体瞬时公式(技能伤害等，不缓存不同步)
---   local dmg = AttributeSystem.evaluate(
---       "me('Atk') * (1 - target('Def') / 100)", { self = atkUid, target = defUid })
---
--- ─── 两类计算 ──────────────────────────────────────────────────────────
---   自身属性(defineAttr)：只依赖自己的来源聚合 + 其它自身属性 A('xxx')(带环检测)，
---                        算出稳定值，缓存并 Sync.push 给客户端。
---   情境公式(evaluate)  ：依赖 me/target/ally，运行时算，结果瞬时不缓存。
---
--- ─── 公式可用符号 ──────────────────────────────────────────────────────
---   聚合变量：来源按名求和后的 BigNumber，如 baseAtk、atkFlat、level
---   A(name) ：读本实体另一个已定义属性(自身属性公式内用)
---   me/target/ally(name)：读对应实体的已定义属性(evaluate 内用)
---   助手    ：max/min/abs/floor(见 Formula 沙箱)

local Dictionary    = require("Script.System.Utils.Collections.Dictionary")
local BigNumber     = require("Script.System.Utils.BigNumber")
local Formula       = require("Script.System.Attribute.Formula")
local AttributeSet  = require("Script.System.Attribute.AttributeSet")
local Sync          = require("Script.Platform.Api.Sync")

---@class AttributeSystem
local AttributeSystem = {}

---@type Dictionary entityId → AttributeSet
local registry = Dictionary.new()

---@type Dictionary attrName → 公式串
local definitions = Dictionary.new("string")

-- 公式 ctx 兜底：未提供的变量按 0 处理(实体无该来源 = 贡献 0，而非 nil 报错)
local ZERO_MT = {
    __index = function()
        return BigNumber.ZERO
    end,
}

--------------------------------------------------------------------------------
-- 定义 / 来源
--------------------------------------------------------------------------------

--- 定义一个属性及其公式(预编译校验并缓存)
---@param name string 属性名
---@param expr string 公式串
function AttributeSystem.defineAttr(name, expr)
    Formula.compile(expr)
    definitions:Set(name, expr)
end

--- 取(惰性创建)实体的 AttributeSet
---@param entityId any
---@return AttributeSet
function AttributeSystem.ensure(entityId)
    local set = registry:Get(entityId)
    if set == nil then
        set = AttributeSet.new(entityId)
        registry:Set(entityId, set)
    end
    return set
end

--- 设置实体某来源的贡献
---@param entityId any
---@param sourceKey string
---@param contributions table<string, any>
function AttributeSystem.setSource(entityId, sourceKey, contributions)
    AttributeSystem.ensure(entityId):setSource(sourceKey, contributions)
end

--- 移除实体某来源
---@param entityId any
---@param sourceKey string
function AttributeSystem.removeSource(entityId, sourceKey)
    local set = registry:Get(entityId)
    if set ~= nil then
        set:removeSource(sourceKey)
    end
end

--------------------------------------------------------------------------------
-- 重算 / 取值
--------------------------------------------------------------------------------

--- 重算实体全部已定义属性，与缓存 diff 后把变化推同步
---@param entityId any
function AttributeSystem.recompute(entityId)
    local set = registry:Get(entityId)
    if set == nil then
        return
    end
    local agg      = set:aggregate()
    local results  = {}
    local visiting = {}
    local computeAttr

    -- 构造公式上下文：聚合变量 + A(name) 跨属性访问器
    local function buildCtx()
        local ctx = {}
        for k, v in pairs(agg) do
            ctx[k] = v
        end
        ctx.A = function(attrName)
            return computeAttr(attrName)
        end
        return setmetatable(ctx, ZERO_MT)
    end

    computeAttr = function(name)
        local got = results[name]
        if got ~= nil then
            return got
        end
        if visiting[name] then
            error("[AttributeSystem] 属性公式循环引用: " .. tostring(name), 2)
        end
        local expr = definitions:Get(name)
        if expr == nil then
            error("[AttributeSystem] 引用了未定义属性: " .. tostring(name), 2)
        end
        visiting[name] = true
        local v = Formula.evaluate(expr, buildCtx())
        visiting[name] = nil
        results[name] = v
        return v
    end

    definitions:ForEach(function(name)
        computeAttr(name)
    end)

    -- diff：仅推变化的属性
    for name, v in pairs(results) do
        local old = set:getCached(name)
        if old == nil or not (old == v) then
            set:setCached(name, v)
            Sync.push(entityId, name, v:toString())
        end
    end
    set:markClean()
end

--- 取属性最终值(脏则先重算)
---@param entityId any
---@param attrName string
---@return BigNumber value 实体/属性不存在时返回 0
function AttributeSystem.get(entityId, attrName)
    local set = registry:Get(entityId)
    if set == nil then
        return BigNumber.ZERO
    end
    if set:isDirty() then
        AttributeSystem.recompute(entityId)
    end
    return set:getCached(attrName) or BigNumber.ZERO
end

--------------------------------------------------------------------------------
-- 跨实体瞬时公式
--------------------------------------------------------------------------------

--- 以 me/target/ally 上下文求一条瞬时公式(技能伤害等;不缓存不同步)
---@param expr string 公式串
---@param context table { self?:any, target?:any, ally?:any } 各角色实体 id
---@return BigNumber
function AttributeSystem.evaluate(expr, context)
    context = context or {}
    local function accessor(id)
        return function(attrName)
            if id == nil then
                error("[AttributeSystem] evaluate 访问了不存在的实体引用", 2)
            end
            return AttributeSystem.get(id, attrName)
        end
    end
    local ctx = setmetatable({
        me     = accessor(context.self),
        target = accessor(context.target),
        ally   = accessor(context.ally),
    }, ZERO_MT)
    return Formula.evaluate(expr, ctx)
end

--------------------------------------------------------------------------------
-- 销毁
--------------------------------------------------------------------------------

--- 移除实体的属性数据并解除同步关联
---@param entityId any
function AttributeSystem.remove(entityId)
    if registry:Remove(entityId) then
        Sync.unregister(entityId)
    end
end

return AttributeSystem
