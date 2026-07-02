---
--- PlayerAttributeModule —— 玩家属性配置模块（对应 PlayerAttributeConfig 表）
---
--- 注入 TableDataCenter，按 Level 提供类型化的玩家属性配置读取
--- （Player 表在 ConfigTables 里配置了 key="Level"，索引由数据中心初始化时建好）。
--- 业务（如玩家登录时）用它取该等级的 HP/Attack/HPMax/Defence 配置去应用。
---
--- class/Descriptor/BeanNames/ConfigTables 由 Prelude 全局提供，无需 require。
---

--- 一行玩家属性配置（对应表列）
---@class PlayerAttributeRow
---@field Level string 等级标识，如 "Level1"
---@field Attrs table<string, table> 属性名 -> 属性配置（HP/Attack/HPMax/Defence）

---@class PlayerAttributeModuleDeps
---@field tables TableDataCenter 配置表数据中心
---@field Log Log 日志

---@class PlayerAttributeModule
---@field _tables TableDataCenter
local PlayerAttributeModule = class("PlayerAttributeModule")

---@param deps PlayerAttributeModuleDeps
function PlayerAttributeModule:ctor(deps)
	self._tables = deps.tables
	self.Log = deps.Log
end

--- 取某等级的玩家属性配置
---@param level string 等级标识
---@return PlayerAttributeRow|nil
function PlayerAttributeModule:Get(level)
	return self._tables:GetRow(ConfigTables.Player, level)
end

PlayerAttributeModule.Desc = Descriptor.new(BeanNames.Server.PlayerAttribute)
									   :Factory(PlayerAttributeModule.new)
									   :Singleton()
									   :DependenceInject({
															 tables = BeanNames.Core.TableData,
															 Log = BeanNames.Core.Log
														 })

return PlayerAttributeModule
