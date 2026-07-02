---
--- MobAttributeModule —— 怪物属性配置模块（对应 MobAttributeConfig 表）
---
--- 注入 TableDataCenter，按 MobName / Level 提供怪物属性配置读取
--- （Mob 表在 ConfigTables 里配置了复合键 key={"MobName","Level"}，
---   嵌套索引 MobName -> Level -> 行 由数据中心初始化时建好，本模块纯查询）。
--- 刷怪时用它取对应怪物的 HP/Attack/HPMax/Defence 配置去应用。
---
--- class/Descriptor/BeanNames/ConfigTables 由 Prelude 全局提供，无需 require。
---

--- 一行怪物属性配置（对应表列）
---@class MobAttributeRow
---@field MobName string 怪物名（表里也可能是 bool 占位，按实际填充）
---@field Attrs table<string, table> 属性名 -> 属性配置
---@field Level string 等级标识

---@class MobAttributeModuleDeps
---@field tables TableDataCenter 配置表数据中心
---@field Log Log 日志

---@class MobAttributeModule
---@field _tables TableDataCenter
local MobAttributeModule = class("MobAttributeModule")

---@param deps MobAttributeModuleDeps
function MobAttributeModule:ctor(deps)
	self._tables = deps.tables
	self.Log = deps.Log
end

--- 取某怪物名 + 等级的属性配置
---@param mobName string 怪物名
---@param level string 等级标识
---@return MobAttributeRow|nil
function MobAttributeModule:GetByNameAndLevel(mobName, level)
	local row = self._tables:GetRow(ConfigTables.Mob, mobName, level)
	if row == nil then
		self.Log:Warn("找不到关卡%s中的怪物%s的属性配置", tostring(level), tostring(mobName))
	end
	return row
end

--- 取某怪物名全部等级的属性配置（Level -> 行）
---@param mobName string 怪物名
---@return table<string, MobAttributeRow>|nil
function MobAttributeModule:GetByName(mobName)
	return self._tables:GetGroup(ConfigTables.Mob, mobName)
end

MobAttributeModule.Desc = Descriptor
		.new(BeanNames.Server.MobAttribute)
		:Factory(MobAttributeModule.new)
		:Singleton()
		:DependenceInject(
		{
			tables = BeanNames.Core.TableData,
			Log = BeanNames.Core.Log
		})

return MobAttributeModule
