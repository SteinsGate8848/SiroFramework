---
--- ServerBootstrap —— 服务端业务组合根：装配 Business/Server 下的业务模块
---
--- 角色：业务侧的"装配"边界，与框架 Bootstrap 平级但分家。
---   - 框架 Bootstrap 只认识 Modules/；本文件只认识服务端业务（Business/Server/）。
---   - 依赖方向：业务 → 模块 → 框架。框架/模块绝不反向 require 业务。
---   - 同样只做"注册"，不做"启动"；启动由锚点统一调 ModuleManager.StartAll。
---
--- 接线：在 UGCGameState:ReceiveBeginPlay 中，仅服务端调用本文件的 RegisterAll
---       （客户端业务由将来的 Business/Client/ClientBootstrap 负责）。

local M             = require("Script.System.Kernel.M")
local ModuleManager = M.ModuleManager
local Log           = M.Log

---@class ServerBootstrap
local ServerBootstrap = {}

--- 注册全部服务端业务模块。新增服务端业务 = 在此加一行 Register（开闭原则）。
function ServerBootstrap.RegisterAll()
    Log.Info("[ServerBootstrap] 开始装配服务端业务")
    ServerBootstrap:MMReg("Script.Business.Server.BackPackFilter")
    ServerBootstrap:MMReg("Script.Business.Server.AttributeServer")
    Log.Info("[ServerBootstrap] 服务端业务装配完成")
end

function ServerBootstrap:MMReg(Path)
    ModuleManager.Register(require(Path))
end

return ServerBootstrap
