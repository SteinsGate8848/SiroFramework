---
--- ServerBootstrap —— 服务端组装根
---
--- 服务端进程唯一操作容器的地方：核心层 + 服务端业务清单 → 声明事件 → 校验。
---

local IOC = require("Script.Core.IOC.IOC")
local Bootstrap = require("Script.App.Bootstrap")

local ServerBootstrap = {}

--- 组装服务端容器
---@return IOC container
function ServerBootstrap.Build()
    local container = IOC.new()
    Bootstrap.RegisterCore(container)
    container:LoadConfig(require("Script.App.ServerManifest"))
    Bootstrap.DefineEvents(container)
    container:Validate()
    return container
end

return ServerBootstrap
