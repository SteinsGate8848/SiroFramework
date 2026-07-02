---
--- ClientBootstrap —— 客户端组装根
---
--- 客户端进程唯一操作容器的地方：核心层 + 客户端业务清单 → 声明事件 → 校验。
---

local IOC = require("Script.Core.IOC.IOC")
local Bootstrap = require("Script.App.Bootstrap")

local ClientBootstrap = {}

--- 组装客户端容器
---@return IOC container
function ClientBootstrap.Build()
    local container = IOC.new()
    Bootstrap.RegisterCore(container)
    container:LoadConfig(require("Script.App.ClientManifest"))
    Bootstrap.DefineEvents(container)
    container:Validate()
    return container
end

return ClientBootstrap
