---
--- AppEvents —— 本示例应用的业务事件
---
--- 位置：Script/Config/Event —— 配置项统一放 Script/Config，按子文件夹分类。
--- 与 Framework/GameEvents（绿洲引擎事件）区分：那是引擎产生的事件，本表是应用自定义。
--- 两者都经同一个 EventCenter，类型声明方式一致。
---

local EventCenter = require("Script.Core.Event.EventCenter")

---@class AppEvents
local AppEvents = {
    Hello = {
        Greeted  = "Hello.Greeted",  -- (notify)  问候已发出 -> { name, msg }
        CanGreet = "Hello.CanGreet", -- (request) 能否问候(否决型) value=allow, extra { name }
    },
}

--- 类型声明清单：{ 事件名, 类型 }，由 Bootstrap 统一 Define
AppEvents.Definitions = {
    { AppEvents.Hello.Greeted,  EventCenter.Kind.Notify },
    { AppEvents.Hello.CanGreet, EventCenter.Kind.Request },
}

return AppEvents
