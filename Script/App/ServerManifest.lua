---
--- ServerManifest —— 服务端业务注册清单
---
--- 唯一 require 所有服务端业务类的地方。新增服务端 Bean 加一行即可。
---

return {
    require("Script.App.Server.Greeter").Desc,
    require("Script.App.Server.HelloServer").Desc,
    -- 表格数据序列化模块（Script/TableData，按大功能分）
    require("Script.TableData.Attribute.PlayerAttributeModule").Desc,
    require("Script.TableData.Attribute.MobAttributeModule").Desc,
    require("Script.TableData.Attribute.SkillAttributeModule").Desc,
    require("Script.TableData.Spawner.WaveSpawnerModule").Desc,
}
