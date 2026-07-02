---
--- Bootstrap —— 组装根的共享部分（C/S 共用）
---
--- 核心层注册与事件声明对服务端、客户端是一样的，抽到这里复用；
--- 各端的 ServerBootstrap / ClientBootstrap 调用本helper后，再各自注册自己那侧的业务 Bean。
---
--- 注意：第一行 require Prelude —— 在任何 Manifest require 业务模块之前，
---       把 class/Descriptor/BeanNames 等高频模块装进全局，业务文件不再写样板 require。
---

require("Script.App.Prelude")

local Log = require("Script.Core.Log.Log")
local EventCenter = require("Script.Core.Event.EventCenter")
local NetSystem = require("Script.Core.Net.NetSystem")
local ConfigTable = require("Script.Platform.Api.ConfigTable")
local OasisConfigTable = require("Script.Platform.Oasis.OasisConfigTable")
local TableDataCenter = require("Script.Core.Config.TableDataCenter")

local Bootstrap = {}

--- 注册核心层 Bean（C/S 各自一份独立实例）
---@param container IOC
function Bootstrap.RegisterCore(container)
    container:RegisterBean(BeanNames.Core.Log, Log)
    container:RegisterBean(BeanNames.Core.EventCenter, EventCenter.new())
    container:RegisterBean(BeanNames.Core.NetSystem, NetSystem.new())
    -- 配置表读取能力：绑定绿洲实现（用 GetUGCResourcesFullPath 取全路径 + GetTableData 读表）
    ConfigTable.Bind(OasisConfigTable)
    container:RegisterBean(BeanNames.Core.ConfigTable, ConfigTable)
    -- 配置表数据中心：按 Script/Config/Table/ConfigTables.lua 的定义清单加载全部表并建索引
    container:Register(Descriptor.new(BeanNames.Core.TableData)
        :Factory(function(deps) return TableDataCenter.new(deps, ConfigTables) end)
        :Singleton()
        :DependenceInject({
            config = BeanNames.Core.ConfigTable,
            Log    = BeanNames.Core.Log,
        }))
end

--- 在本容器的 EventCenter 上声明业务事件类型
---@param container IOC
function Bootstrap.DefineEvents(container)
    local ec = container:Resolve(BeanNames.Core.EventCenter)
    for _, def in ipairs(AppEvents.Definitions) do
        ec:Define(def[1], def[2])
    end
end

return Bootstrap
