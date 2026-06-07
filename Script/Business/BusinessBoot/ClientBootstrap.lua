---
--- ClientBootstrap —— 客户端业务组合根：装配 Business/Client 下的业务模块
---
--- 角色：与 Business/Server/ServerBootstrap 对称，仅在客户端 ReceiveBeginPlay 中被调用。
---   - 框架 Bootstrap 只认识 Modules/；本文件只认识客户端业务（Business/Client/）。
---   - 依赖方向：业务 → 模块 → 框架。框架/模块绝不反向 require 业务。
---   - 同样只做"注册"，不做"启动"；启动由锚点统一调 ModuleManager.StartAll。
---
--- 接线：在 UGCGameState:ReceiveBeginPlay 中，仅客户端调用本文件的 RegisterAll。

local M             = require("Script.System.Kernel.M")
local ModuleManager = M.ModuleManager
local Log           = M.Log

---@class ClientBootstrap
local ClientBootstrap = {}

--- 注册全部客户端业务模块。新增客户端业务 = 在此加一行 Register（开闭原则）。
function ClientBootstrap.RegisterAll()
    Log.Info("[ClientBootstrap] 开始装配客户端业务")
    -- ClientBootstrap:MMReg("Script.Business.Client.XxxClient")
    Log.Info("[ClientBootstrap] 客户端业务装配完成")
end

function ClientBootstrap:MMReg(Path)
    ModuleManager.Register(require(Path))
end

return ClientBootstrap
