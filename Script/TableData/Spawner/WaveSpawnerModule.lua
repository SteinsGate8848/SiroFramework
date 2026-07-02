---
--- WaveSpawnerModule —— 波次刷怪配置模块（对应 WaveMobSpawnerConfig 表）
---
--- 注入 TableDataCenter，按 Level 提供波次刷怪配置读取
--- （WaveSpawner 表在 ConfigTables 里配置了 key="Level"，索引由数据中心初始化时建好）。
--- 真实刷怪还需配合 MobAttributeModule（取怪物属性）与一个 Spawn 能力/事件（创建怪物）。
---
--- class/Descriptor/BeanNames/ConfigTables 由 Prelude 全局提供，无需 require。
---

--- 一行波次刷怪配置（对应表列）
---@class WaveMobSpawnerRow
---@field Level string 等级标识
---@field WaveInfo table 波次信息（结构由表定义，含每波怪物/数量/时机）

---@class WaveSpawnerModuleDeps
---@field tables TableDataCenter 配置表数据中心
---@field Log Log 日志

---@class WaveSpawnerModule
---@field _tables TableDataCenter
local WaveSpawnerModule = class("WaveSpawnerModule")

---@param deps WaveSpawnerModuleDeps
function WaveSpawnerModule:ctor(deps)
    self._tables = deps.tables
    self.Log = deps.Log
end

--- 取某等级的波次刷怪配置
---@param level string 等级标识
---@return WaveMobSpawnerRow|nil
function WaveSpawnerModule:GetWave(level)
	return self._tables:GetRow(ConfigTables.WaveSpawner, level)
end

WaveSpawnerModule.Desc = Descriptor.new(BeanNames.Server.WaveSpawner)
                                   :Factory(WaveSpawnerModule.new)
                                   :Singleton()
                                   :DependenceInject({
    tables = BeanNames.Core.TableData,
	Log = BeanNames.Core.Log
})

return WaveSpawnerModule
