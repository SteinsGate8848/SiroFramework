---
--- BeanNames —— IOC Bean 名称常量（按架构层级分类）
---
--- 位置：Script/Config/IOC —— 配置项统一放 Script/Config，按子文件夹分类。
--- 改名只动一处，引用可被编辑器追踪/补全，按层级一目了然。
--- 命名约定：常量值带层级前缀（如 "Core.Log"），全局唯一，日志可见所属层级。
---
--- 依赖方向（只能从上往下）：业务(Server/Client) ──▶ 核心(Core)
---
---@class BeanNames
local BeanNames = {
    --- 核心层：框架基建，C/S 共用
    Core = {
        Log         = "Core.Log",
        EventCenter = "Core.EventCenter",
        NetSystem   = "Core.NetSystem",
        ConfigTable = "Core.ConfigTable",
        TableData   = "Core.TableData",   -- 配置表数据中心（TableDataCenter）
    },

    --- 业务层 · 服务端：只在服务端容器注册
    Server = {
        Greeter        = "Server.Greeter",
        HelloServer    = "Server.HelloServer",
        -- 配置表业务模块（对应 Asset/Data/Table/Customized）
        PlayerAttribute = "Server.PlayerAttribute",
        MobAttribute    = "Server.MobAttribute",
        SkillAttribute  = "Server.SkillAttribute",
        WaveSpawner     = "Server.WaveSpawner",
    },

    --- 业务层 · 客户端：只在客户端容器注册
    Client = {
        HelloClient = "Client.HelloClient",
    },
}

return BeanNames
