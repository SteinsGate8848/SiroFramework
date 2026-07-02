---
--- Main —— 应用入口示例（C/S 各自组装、各自运行）
---
--- 演示：服务端与客户端是两个独立容器（各持一份核心层单例），
---       各自用 Composition Root 组装、解析根对象、启动；业务全程不碰容器。
---
--- 独立运行（项目根目录）：lua Script/App/Main.lua
--- 接入引擎时：删掉 package.path 那行；服务端进程跑 ServerBootstrap，客户端进程跑 ClientBootstrap。
---

package.path = package.path .. ";./?.lua"

local ServerBootstrap = require("Script.App.ServerBootstrap")
local ClientBootstrap = require("Script.App.ClientBootstrap")
local BeanNames = require("Script.Config.IOC.BeanNames")

print("===== 服务端 =====")
local server = ServerBootstrap.Build()
server:Resolve(BeanNames.Server.HelloServer):Start()

print("\n===== 客户端 =====")
local client = ClientBootstrap.Build()
client:Resolve(BeanNames.Client.HelloClient):Start()
