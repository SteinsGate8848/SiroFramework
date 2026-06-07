---
--- Bootstrap —— 框架组合根（composition root）：只装配可复用的「模块」（Modules/）
---
--- 角色：装配。只做"注册"，不做"启动"。
---   - 这里只 require `Modules/` 下的可复用模块并交给 ModuleManager。
---   - 框架核心（Net/Module/ModuleManager）一律只依赖抽象，不认识任何具体模块。
---   - **业务层（Business/）由其自己的组合根装配**（见 Business/Server/ServerBootstrap），
---     本文件不 require、不认识任何业务代码——依赖方向：业务 → 模块 → 框架。
---   - 启动时机交给锚点（GameState）的 BeginPlay，本文件不负责"何时开始"。
---
--- 接线：锚点 UGCGameState:ReceiveBeginPlay 中先调本文件 RegisterAll 装配框架模块，
---       再调业务组合根装配业务（按端），最后 ModuleManager.StartAll 点火。
---       具体接线见 Script/Blueprint/UGCGameState.lua（业务 require 边只在那里，不在本文件）。
---
--- 双端对称：两端都执行 RegisterAll（注册同一批模块），由模块的 _start 按端分流。

local M             = require("Script.System.Kernel.M")
local ModuleManager = M.ModuleManager
local Log           = M.Log

---@class Bootstrap
local Bootstrap = {}

--- 注册全部可复用模块。新增模块 = 在此加一行 Register（开闭原则）。业务不在这里。
function Bootstrap.RegisterAll()
    -- 平台装配:把绿洲实现(Oasis*)绑定到能力抽象(Api),早于任何 System 运行调用
    -- 移植换平台只改这一行 OasisBind → UnityBind,System/ 与 Platform/Api/ 一行不动
    require("Script.Platform.OasisBind").bindAll()
    Log.Info("[Bootstrap] 开始装配框架模块")
    -- ModuleManager.Register(M.XxxModule) -- 在此按需注册 Modules/ 下的可复用模块
    Log.Info("[Bootstrap] 框架模块装配完成")
end

return Bootstrap
