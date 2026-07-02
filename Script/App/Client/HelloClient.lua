---
--- HelloClient —— 客户端 HelloWorld：综合演示 IOC + 事件系统（客户端侧）
---
--- IOC：命名注入 EventCenter，自己不碰容器。
--- 事件：订阅 Hello.Greeted（Notify）。真实 C/S 中这条 Emit 来自
---       NetSystem.ReceiveOnClient 收到服务器消息后的本地转发；此处本地模拟一次以演示订阅生效。
--- 用 Class 系统，与 Core 各模块写法一致。
---
--- class/Descriptor/BeanNames/AppEvents 由 Prelude 全局提供，无需 require。
---

---@class HelloClientDeps
---@field events EventCenter 事件中心

---@class HelloClient
---@field _events EventCenter
local HelloClient = class("HelloClient")

---@param deps HelloClientDeps
function HelloClient:ctor(deps)
    self._events = deps.events
end

--- 启动
function HelloClient:Start()
    self._events:On(AppEvents.Hello.Greeted, function(info)
        print("[HelloClient] UI 收到问候: " .. info.msg)
    end, self)

    -- 模拟：真实场景由 NetSystem.ReceiveOnClient(收到服务器消息) -> 本地 Emit 触发
    self._events:Emit(AppEvents.Hello.Greeted, { name = "Carol", msg = "Hello, Carol!" })
end

--- 卸载：退订本模块在事件中心的全部订阅（owner=self），由 scope:Dispose() 自动回调
function HelloClient:OnDispose()
    self._events:OffOwner(self)
end

HelloClient.Desc = Descriptor.new(BeanNames.Client.HelloClient)
    :Factory(HelloClient.new)
    :Singleton()
    :DependenceInject({
        events = BeanNames.Core.EventCenter,
    })

return HelloClient
