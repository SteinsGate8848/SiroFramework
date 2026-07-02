---
--- ConfigTables —— 配置表定义（TableDataCenter 的数据源清单）
---
--- 位置：Script/Config/Table —— 配置项统一放 Script/Config，按子文件夹分类。
---
--- 每张表一条定义，格式：{ path = "Asset/xxx", key = "字段名" 或 { "字段名1", "字段名2" } }
---   · path：相对 Asset 目录的表路径（绿洲实现会用 GetUGCResourcesFullPath 解析成全路径再读表）
---   · key ：可选，建索引规则。TableDataCenter 初始化时按它遍历建字典：
---       - "字段名"           → 单级索引：字段值 -> 行
---       - {"字段1","字段2"}  → 复合索引（逐级嵌套）：字段1值 -> 字段2值 -> 行，适合同一字段有重复值的表
---       - 不配置             → 整表直接用 row 键
---     某行缺 key 字段时该行降级用 row 键，并对该表警告一次。
---
--- 业务模块引用本定义（如 ConfigTables.Player）而非裸字符串，改名一处、可补全。
---

---@class TableConfigEntry
---@field path string 相对 Asset 目录的表路径
---@field key string|string[]|nil 建索引的行内字段名（数组为复合键逐级嵌套）；nil 表示用表的 row 键

---@class ConfigTables
local ConfigTables = {
    Player      = { path = "Asset/Data/Table/Customized/Player/PlayerAttributeConfig",    key = "Level" },
    -- Mob 表同一 MobName 跨等级有多行，用复合键：MobName -> Level -> 行
    Mob         = { path = "Asset/Data/Table/Customized/Mob/MobAttributeConfig",          key = { "MobName", "Level" } },
    Skill       = { path = "Asset/Data/Table/Customized/Skill/SkillAttributeConfig",      key = "SkillClassName" },
    WaveSpawner = { path = "Asset/Data/Table/Customized/MobSpawner/WaveMobSpawnerConfig", key = "Level" },
}

return ConfigTables
