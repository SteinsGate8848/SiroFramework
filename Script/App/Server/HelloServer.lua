---
--- HelloServer —— 服务端 HelloWorld：综合演示 IOC + 事件系统
---
--- IOC：命名注入 Greeter（业务）与 EventCenter（核心），自己不碰容器。
--- 事件：
---   · Request（否决型）：订阅 Hello.CanGreet，对 "banned" 投否决票
---   · Notify（通知型）：问候成功后广播 Hello.Greeted，本地订阅者收到
--- 用 Class 系统，与 Core 各模块写法一致。
---
--- class/Descriptor/BeanNames/AppEvents 由 Prelude 全局提供，无需 require。
---

--- 注入依赖契约：字段名即 :DependenceInject 的别名；标注后 IDE 对 deps.xxx 自动补全、拼错告警
---@class HelloServerDeps
---@field greeter Greeter 问候服务
---@field events EventCenter 事件中心
---@field configTable ConfigTable 配置中心
---@field configTable ConfigTable 配置中心

---@class HelloServer
---@field _greeter Greeter
---@field _events EventCenter
local HelloServer = class("HelloServer")

---@param deps HelloServerDeps
function HelloServer:ctor(deps)
    self._greeter = deps.greeter
    self._events = deps.events
	self._configTable = deps.configTable
end

--- 启动玩法
function HelloServer:Start()
    -- 否决型事件：策略——禁止问候 "banned"
    self._events:On(AppEvents.Hello.CanGreet, function(allow, extra)
        if extra.name == "banned" then
            return false
        end
        return allow -- 不改判，透传
    end, self)

    -- 通知型事件：本地订阅"问候已发出"
    self._events:On(AppEvents.Hello.Greeted, function(info)
        print("[HelloServer] 广播问候: " .. info.msg)
    end, self)

    -- 业务流程：逐个名字先问"能否问候"(Request)，允许则生成并广播(Notify)
    for _, name in ipairs({ "Alice", "banned", "Bob" }) do
        local allowed = self._events:Emit(AppEvents.Hello.CanGreet, true, { name = name })
        if allowed then
            self._events:Emit(AppEvents.Hello.Greeted, { name = name, msg = self._greeter:Greet(name) })
        else
            print("[HelloServer] 策略拒绝问候: " .. name)
        end
    end
	local values = self._configTable
	for _,v in ipairs(values.GetRows(ConfigTables.Mob)) do
		Log:Info("%s信息",v.MobName)
	end
end

--- 卸载：退订本模块在事件中心的全部订阅（owner=self），由 scope:Dispose() 自动回调
function HelloServer:OnDispose()
    self._events:OffOwner(self)
end

HelloServer.Desc = Descriptor.new(BeanNames.Server.HelloServer)
    :Factory(HelloServer.new)          -- 命名注入下工厂只收 deps 表，Class.new 直接转发给 ctor
    :Singleton()
    :DependenceInject({
        greeter = BeanNames.Server.Greeter,
		configTable = BeanNames.Core.ConfigTable,
        events  = BeanNames.Core.EventCenter
    })

return HelloServer
