---
--- ConfigModuleTest —— 配置表数据中心 + 业务模块自测（mock ConfigTable）
---
--- 运行（项目根目录）：lua Script/Test/ConfigModuleTest.lua
--- 覆盖：
---   1. TableDataCenter 按 ConfigTables 定义建索引（单级 key / 复合 key / 无 key 按 row）
---   2. key 字段缺失时降级用 row 键，且同表只警告一次
---   3. 四个业务模块经数据中心按配置规则正确读取
---

-- 业务模块不再显式 require 样板依赖，测试先装载 Prelude（与 Bootstrap 生产路径一致）
require("Script.App.Prelude")

local IOC = require("Script.Core.IOC.IOC")
local Log = require("Script.Core.Log.Log")
local ConfigTable = require("Script.Platform.Api.ConfigTable")
local OasisConfigTable = require("Script.Platform.Oasis.OasisConfigTable")
local TableDataCenter = require("Script.Core.Config.TableDataCenter")
local PlayerAttributeModule = require("Script.TableData.Attribute.PlayerAttributeModule")
local MobAttributeModule = require("Script.TableData.Attribute.MobAttributeModule")
local SkillAttributeModule = require("Script.TableData.Attribute.SkillAttributeModule")
local WaveSpawnerModule = require("Script.TableData.Spawner.WaveSpawnerModule")

local Pass, Fail = 0, 0
local function Check(Name, Cond, Detail)
    if Cond then Pass = Pass + 1; print(string.format("  [PASS] %s", Name))
    else Fail = Fail + 1; print(string.format("  [FAIL] %s  %s", Name, Detail or "")) end
end
local function CheckEq(Name, Actual, Expected)
    Check(Name, Actual == Expected, string.format("(期望 %s, 实得 %s)", tostring(Expected), tostring(Actual)))
end

--- 桩：纯 Lua 环境无引擎全局，这里注入最小 UGCGameSystem，
--- 走绿洲实现的真实路径：GetUGCResourcesFullPath（相对->全路径）-> GetTableData 读表。
--- 行数据按表定义的相对路径(ConfigTables.*.path)组织，桩把全路径映射回相对路径取数据。
local ROWS = {
    [ConfigTables.Player.path] = {
        { Level = "Level1", Attrs = { HP = {}, Attack = {}, HPMax = {}, Defence = {} } },
    },
    [ConfigTables.Mob.path] = {
        { MobName = "Slime", Level = "Level1", Attrs = { HP = {}, Attack = {}, HPMax = {}, Defence = {} } },
        { MobName = "Slime", Level = "Level2", Attrs = { HP = {}, Attack = {}, HPMax = {}, Defence = {} } },
    },
    [ConfigTables.Skill.path] = {
        { SkillClassName = "Fireball", Attrs = { ["抛体数量"] = {}, ["持续时间"] = {}, ["发生概率"] = {} } },
    },
    [ConfigTables.WaveSpawner.path] = {
        { Level = "Level1", WaveInfo = { waves = 3 } },
    },
}
UGCGameSystem = {
    GetUGCResourcesFullPath = function(rel) return "FULL://" .. rel end,
    GetTableData = function(fullPath) return ROWS[(fullPath:gsub("^FULL://", ""))] end,
    GetTableDataByRowName = function(fullPath, rowId)
        return (ROWS[(fullPath:gsub("^FULL://", ""))] or {})[rowId]
    end,
}

-- 绑定绿洲实现（与 Bootstrap 生产路径一致）
ConfigTable.Bind(OasisConfigTable)

-- 组装容器（核心层 + 数据中心 + 四个配置模块）
local c = IOC.new()
c:RegisterBean(BeanNames.Core.Log, Log)
c:RegisterBean(BeanNames.Core.ConfigTable, ConfigTable)
c:Register(Descriptor.new(BeanNames.Core.TableData)
    :Factory(function(deps) return TableDataCenter.new(deps, ConfigTables) end)
    :Singleton()
    :DependenceInject({ config = BeanNames.Core.ConfigTable, Log = BeanNames.Core.Log }))
c:Register(PlayerAttributeModule.Desc)
c:Register(MobAttributeModule.Desc)
c:Register(SkillAttributeModule.Desc)
c:Register(WaveSpawnerModule.Desc)
c:Validate()

print("== TableDataCenter 数据中心 ==")
do
    ---@type TableDataCenter
    local tables = c:Resolve(BeanNames.Core.TableData)
    Check("单级 key 的表按字段值索引", tables:GetRow(ConfigTables.Player, "Level1") ~= nil)
    CheckEq("复合 key 的表按键路径索引", tables:GetRow(ConfigTables.Mob, "Slime", "Level2").Level, "Level2")
    local group = tables:GetGroup(ConfigTables.Mob, "Slime")
    Check("复合 key 按前缀取子索引", group ~= nil and group.Level1 ~= nil and group.Level2 ~= nil)
    Check("复合 key 路径不存在返回 nil", tables:GetRow(ConfigTables.Mob, "Ghost", "Level1") == nil)
    CheckEq("GetRows 返回原始行数", #tables:GetRows(ConfigTables.Mob), 2)
    local iterated = 0
    tables:ForEach(ConfigTables.Skill, function() iterated = iterated + 1 end)
    CheckEq("ForEach 遍历索引", iterated, 1)
    local ok = pcall(function() tables:GetRow({ path = "未登记的表" }, 1) end)
    Check("未登记的表定义直接抛错", not ok)
end

print("== TableDataCenter key 缺失降级 ==")
do
    -- 单独构造一个数据中心：ItemID 键，第 2 行缺该字段 -> 降级用 row 键，且只警告一次
    local warns = 0
    local SpyLog = setmetatable({ Warn = function(_, ...) warns = warns + 1 end }, { __index = Log })
    local demoDef = { Demo = { path = "Demo/Table", key = "ItemID" } }
    local mockConfig = {
        GetRows = function(_)
            return {
                { ItemID = "item_a" },
                { Name = "缺 ItemID 的行 1" },
                { Name = "缺 ItemID 的行 2" },
            }
        end,
    }
    local center = TableDataCenter.new({ config = mockConfig, Log = SpyLog }, demoDef)
    CheckEq("有 key 字段的行按字段索引", center:GetRow(demoDef.Demo, "item_a").ItemID, "item_a")
    Check("缺 key 字段的行降级用 row 键", center:GetRow(demoDef.Demo, 2) ~= nil and center:GetRow(demoDef.Demo, 3) ~= nil)
    CheckEq("同表 key 缺失只警告一次", warns, 1)

    -- 无 key 的表：整表用 row 键
    local rawDef = { Raw = { path = "Demo/RawTable" } }
    local rawCenter = TableDataCenter.new({ config = mockConfig, Log = SpyLog }, rawDef)
    Check("无 key 的表按 row 键索引", rawCenter:GetRow(rawDef.Raw, 1) ~= nil and rawCenter:GetRow(rawDef.Raw, 3) ~= nil)
end

print("== 配置表业务模块 ==")
do
    local player = c:Resolve(BeanNames.Server.PlayerAttribute)
    local prow = player:Get("Level1")
    Check("PlayerAttribute 取到 Level1 行", prow ~= nil)
    Check("玩家属性含 HP", prow ~= nil and prow.Attrs.HP ~= nil)

    local mob = c:Resolve(BeanNames.Server.MobAttribute)
    CheckEq("MobAttribute 按名+等级取 Slime", mob:GetByNameAndLevel("Slime", "Level1").MobName, "Slime")
    CheckEq("MobAttribute 同名多等级共存", mob:GetByNameAndLevel("Slime", "Level2").Level, "Level2")
    Check("MobAttribute 等级不存在返回 nil", mob:GetByNameAndLevel("Slime", "LevelX") == nil)

    local skill = c:Resolve(BeanNames.Server.SkillAttribute)
    local srow = skill:Get("Fireball")
    Check("SkillAttribute 取到 Fireball", srow ~= nil)
    Check("技能属性含 抛体数量", srow ~= nil and srow.Attrs["抛体数量"] ~= nil)
    CheckEq("SkillAttribute GetAll 行数", #skill:GetAll(), 1)

    local wave = c:Resolve(BeanNames.Server.WaveSpawner)
    CheckEq("WaveSpawner 取 Level1 波次", wave:GetWave("Level1").WaveInfo.waves, 3)
    Check("WaveSpawner 不存在等级返回 nil", wave:GetWave("LevelX") == nil)
end

print(string.format("\n==== 配置模块自测结果: %d 通过, %d 失败 ====", Pass, Fail))
if Fail > 0 and os and os.exit then
    os.exit(1)
end
