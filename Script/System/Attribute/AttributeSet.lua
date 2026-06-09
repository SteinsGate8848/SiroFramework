---
--- AttributeSet —— 单实体属性容器
---
--- 风格：class 化，零引擎依赖。遵循 lt-tree 注解/分段规范。
--- 定位：属性系统的数据载体。持有一个实体的「各来源贡献 + 已算属性缓存 + 脏标记」。
---       不含公式逻辑(那是 AttributeSystem 的事)，只负责存储与按名聚合。
---
--- ─── 来源(source)与聚合 ────────────────────────────────────────────────
---   每个来源(装备/buff/等级/职业/基础...)是一袋「具名贡献」，值为 BigNumber：
---     setSource("equip", { atkFlat = 10, atkPct = 0.2 })
---     setSource("base",  { baseAtk = 50, level = 1 })
---   aggregate() 把所有来源**按贡献名求和** → { atkFlat=BN, atkPct=BN, baseAtk=BN, ... }
---   这组聚合值就是喂给属性公式的变量。
---
--- ─── 缓存与脏标记 ──────────────────────────────────────────────────────
---   来源变化 → bDirty=true；AttributeSystem 重算后写入 tCache 并 markClean。

local class      = require("Script.System.Utils.Class")
local Dictionary = require("Script.System.Utils.Collections.Dictionary")
local BigNumber  = require("Script.System.Utils.BigNumber")

---@class AttributeSet
---@field entityId any 实体 id
---@field tSources Dictionary sourceKey → { name→BigNumber } 各来源贡献
---@field tCache Dictionary attrName → BigNumber 已算属性缓存
---@field bDirty boolean 来源是否变更待重算
local AttributeSet = class("AttributeSet")

--- 构造函数
---@param entityId any 实体 id
function AttributeSet:ctor(entityId)
    self.entityId = entityId
    self.tSources = Dictionary.new("string")
    self.tCache   = Dictionary.new("string")
    self.bDirty   = true
end

--- 设置/替换一个来源的贡献(值统一 coerce 成 BigNumber)
---@param sourceKey string 来源键(如 "equip"/"base"/"buff:123")
---@param contributions table<string, any> 具名贡献(值可为 BigNumber/number/string)
function AttributeSet:setSource(sourceKey, contributions)
    local bag = {}
    for name, v in pairs(contributions) do
        bag[name] = BigNumber.coerce(v)
    end
    self.tSources:Set(sourceKey, bag)
    self.bDirty = true
end

--- 移除一个来源
---@param sourceKey string
function AttributeSet:removeSource(sourceKey)
    if self.tSources:Remove(sourceKey) then
        self.bDirty = true
    end
end

--- 把所有来源按贡献名求和 → name→BigNumber(供公式 ctx)
---@return table<string, BigNumber> agg
function AttributeSet:aggregate()
    local agg = {}
    self.tSources:ForEach(function(_, bag)
        for name, bn in pairs(bag) do
            local cur = agg[name]
            if cur == nil then
                agg[name] = bn
            else
                agg[name] = cur + bn
            end
        end
    end)
    return agg
end

--- 是否待重算
---@return boolean
function AttributeSet:isDirty()
    return self.bDirty
end

--- 标记已重算
function AttributeSet:markClean()
    self.bDirty = false
end

--- 读已算属性缓存
---@param attrName string
---@return BigNumber|nil
function AttributeSet:getCached(attrName)
    return self.tCache:Get(attrName)
end

--- 写已算属性缓存
---@param attrName string
---@param value BigNumber
function AttributeSet:setCached(attrName, value)
    self.tCache:Set(attrName, value)
end

return AttributeSet
