---
--- ClientManifest —— 客户端业务注册清单
---
--- 唯一 require 所有客户端业务类的地方。新增客户端 Bean 加一行即可。
---

return {
    require("Script.App.Client.HelloClient").Desc,
}
