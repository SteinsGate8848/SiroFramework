---
--- SkillAttributeModule —— 技能属性配置模块（对应 SkillAttributeConfig 表）
---
--- 注入 TableDataCenter，按 SkillClassName 提供技能属性配置读取
--- （Skill 表在 ConfigTables 里配置了 key="SkillClassName"，索引由数据中心初始化时建好）。
--- 技能属性含：抛体数量 / 持续时间 / 发生概率 / 范围缩放 / 单次叠加层数。
---
--- class/Descriptor/BeanNames/ConfigTables 由 Prelude 全局提供，无需 require。
---

--- 一行技能属性配置（对应表列）
---@class SkillAttributeRow
---@field SkillClassName string 技能类名
---@field Attrs table<string, table> 属性名 -> 属性配置（抛体数量/持续时间/发生概率/范围缩放/单次叠加层数）

---@class SkillAttributeModuleDeps
---@field tables TableDataCenter 配置表数据中心
---@field Log Log 日志

---@class SkillAttributeModule
---@field _tables TableDataCenter
local SkillAttributeModule = class("SkillAttributeModule")

---@param deps SkillAttributeModuleDeps
function SkillAttributeModule:ctor(deps)
	self._tables = deps.tables
	self.Log = deps.Log
end

--- 取某技能类名的属性配置
---@param skillClassName string 技能类名
---@return SkillAttributeRow|nil
function SkillAttributeModule:Get(skillClassName)
	return self._tables:GetRow(ConfigTables.Skill, skillClassName)
end

--- 取全部技能属性配置
---@return SkillAttributeRow[]
function SkillAttributeModule:GetAll()
	return self._tables:GetRows(ConfigTables.Skill)
end

SkillAttributeModule.Desc = Descriptor.new(BeanNames.Server.SkillAttribute)
									  :Factory(SkillAttributeModule.new)
									  :Singleton()
									  :DependenceInject({
															tables = BeanNames.Core.TableData,
															Log = BeanNames.Core.Log
														})

return SkillAttributeModule
