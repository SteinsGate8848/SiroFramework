---
--- OasisBind —— 平台装配：把绿洲实现(Oasis*)绑定到能力抽象(Api)
---
--- 角色：六边形架构的"接线"——启动时把每个 Platform/Api 抽象绑定到 Platform/Oasis 实现。
---       这是**全工程唯一**决定"当前跑在绿洲平台"的地方。
---
--- 移植换平台 = 复制本文件为 UnityBind.lua,把 Oasis* 换成 Unity*,
---            再把 M.lua 顶部的 require("Script.Platform.OasisBind") 改成 UnityBind。
---            System/ 与 Platform/Api/ 一行不改。

local M = {}

--- 把全部绿洲实现 bind 到对应能力抽象(由 M 容器在加载时调用一次)
function M.bindAll()
    require("Script.Platform.Api.Network").bind(require("Script.Platform.Oasis.OasisNetwork"))
    require("Script.Platform.Api.Console").bind(require("Script.Platform.Oasis.OasisConsole"))
    require("Script.Platform.Api.Storage").bind(require("Script.Platform.Oasis.OasisStorage"))
    require("Script.Platform.Api.Inventory").bind(require("Script.Platform.Oasis.OasisInventory"))
    require("Script.Platform.Api.Widget").bind(require("Script.Platform.Oasis.OasisWidget"))
    require("Script.Platform.Api.Player").bind(require("Script.Platform.Oasis.OasisPlayer"))
    require("Script.Platform.Api.Sync").bind(require("Script.Platform.Oasis.OasisSync"))
    require("Script.Platform.Api.Config").bind(require("Script.Platform.Oasis.OasisConfig"))
end

return M
