---
--- AttributeConfig —— 属性系统配置（代码版配置类，纯数据）
---
--- 所在层：Script/Config/ —— **代码版配置**专属目录，集中放所有"写在 Lua 里的配置类"。
---   ⚠ 区别于 M.Config(Platform.Api.Config)：那个是读**引擎配置表**(运行时数据资产)的能力；
---     本目录是**代码里写死**的配置(公式串/表路径/列映射等)，改参只动这里。
---
--- 角色：集中放属性系统的可调参数——有哪些属性公式、读哪些引擎配置表、
---       表的列如何映射到来源贡献。纯数据、零逻辑(注册逻辑在 AttributeProfile)。
---
--- ─── 引擎配置表 schema(需你在编辑器建对应表) ──────────────────────────
---   AttrClass  rowName=classId → BaseAtk BaseHp BaseDef AtkGrowth HpGrowth DefGrowth
---   AttrEquip  rowName=itemId  → AtkFlat AtkPct HpFlat HpPct DefFlat DefPct
---   AttrBuff   rowName=buffId  → AtkFlat AtkPct HpFlat HpPct DefFlat DefPct
---              (buff/药水与装备同列集:填 *Flat=固定值加成,填 *Pct=百分比加成,只填用到的)
---
--- ─── 公式可用变量(各来源按名求和后的聚合值) ────────────────────────────
---   baseAtk/baseHp/baseDef  职业基础   atkFlat/hpFlat/defFlat  等级成长+装备/ buff 平加
---   atkPct/hpPct/defPct      装备/ buff 百分比

---@class AttributeConfig
local AttributeConfig = {}

-- 引擎配置表路径(相对 Asset 目录;由 M.Config 读取)
AttributeConfig.CLASS_PATH = "Data/Table/AttrClass"
AttributeConfig.EQUIP_PATH = "Data/Table/AttrEquip"
AttributeConfig.BUFF_PATH  = "Data/Table/AttrBuff"

-- 属性名 → 公式串(全公式驱动)
AttributeConfig.FORMULAS = {
    Atk   = "(baseAtk + atkFlat) * (1 + atkPct)",
    MaxHP = "(baseHp + hpFlat) * (1 + hpPct)",
    Def   = "(baseDef + defFlat) * (1 + defPct)",
}

-- 职业基础列映射：贡献名 → AttrClass 列名
AttributeConfig.CLASS_FIELDS = {
    baseAtk = "BaseAtk", baseHp = "BaseHp", baseDef = "BaseDef",
}

-- 装备/buff 修饰列映射(平加 + 百分比)：贡献名 → 列名(两表共用)
-- 一条只填用到的列即"区分"固定值(*Flat) / 百分比(*Pct)；未填按 0 计。
AttributeConfig.MODIFIER_FIELDS = {
    atkFlat = "AtkFlat", atkPct = "AtkPct",
    hpFlat  = "HpFlat",  hpPct  = "HpPct",
    defFlat = "DefFlat", defPct = "DefPct",
}

return AttributeConfig
