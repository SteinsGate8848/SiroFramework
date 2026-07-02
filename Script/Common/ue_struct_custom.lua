-- auto exported UStruct while compiling 

-- sorted by struct name asc 

---@class UGCTemplateRowStruct_MobAttributeConfig
---@field MobName bool
---@field Attrs bool

---@class PawnAttrStruct
---@field 角色属性 PawnAttrEnum
---@field 值 float
---@field 值类型 AttrValueTypeEnum

---@class SkillAttrStruct
---@field 技能属性 SkillAttrEnum
---@field 属性值 float
---@field 属性类型 AttrValueTypeEnum

---@class UGCTemplateRowStruct_PlayerAttributeConfig
---@field Attrs table<FName,PawnAttrStruct>
---@field Level LevelEnum

---@class WaveStruct
---@field MobActor UClass
---@field Number int32
---@field Delay float
---@field SpawnLocRange FVector
---@field SpawnLoc FVector
---@field SimultaneouslyNumber int32

