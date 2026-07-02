---
--- EventTest —— 事件系统自测（纯断言）
---
--- 运行（项目根目录）：lua Script/Test/EventTest.lua
--- 覆盖：Notify 多播 / Request 折叠 / Delegate 单播 / EventCenter 路由与类型
---       / 未声明报错 / OffOwner 跨事件清理 / 快照安全（handler 内退订自己）
---

do
    local entry = (arg and arg[0]) or ""
    local root = entry:match("^(.-)Script[/\\]Test[/\\]")
    if root and root ~= "" then
        package.path = package.path .. ";" .. root .. "?.lua"
    end
    package.path = package.path .. ";./?.lua"
end

local NotifyEvent = require("Script.Core.Event.NotifyEvent")
local RequestEvent = require("Script.Core.Event.RequestEvent")
local DelegateEvent = require("Script.Core.Event.DelegateEvent")
local EventCenter = require("Script.Core.Event.EventCenter")

local Pass, Fail = 0, 0
local function Check(Name, Cond, Detail)
    if Cond then
        Pass = Pass + 1
        print(string.format("  [PASS] %s", Name))
    else
        Fail = Fail + 1
        print(string.format("  [FAIL] %s  %s", Name, Detail or ""))
    end
end
local function CheckEq(Name, Actual, Expected)
    Check(Name, Actual == Expected, string.format("(期望 %s, 实得 %s)", tostring(Expected), tostring(Actual)))
end

--------------------------------------------------------------------------------
print("== 1. NotifyEvent 多播 ==")
do
    local e = NotifyEvent.new()
    local hits = 0
    e:On(function(n) hits = hits + n end, "a")
    e:On(function(n) hits = hits + n end, "b")
    local count = e:Emit(10)
    CheckEq("两个订阅者都被调用", hits, 20)
    CheckEq("Emit 返回调用数", count, 2)

    e:Off("a")
    hits = 0
    e:Emit(5)
    CheckEq("Off 后只剩一个", hits, 5)
end

--------------------------------------------------------------------------------
print("== 2. RequestEvent 折叠 ==")
do
    local e = RequestEvent.new()
    e:On(function(v) return v + 10 end, "a")
    e:On(function(v) return v * 2 end, "b")
    -- 两个 handler 都改值；迭代顺序不保证，故结果为 (0+10)*2=20 或 (0*2)+10=10
    local result = e:Emit(0)
    CheckEq("折叠：两个改值 handler 都参与", (result == 20 or result == 10), true)

    -- 透传：handler 返回 nil 不改 value
    local e2 = RequestEvent.new()
    e2:On(function(v) if false then return 999 end end, "x") -- 不 return
    e2:On(function(v) return v end, "y")
    CheckEq("不 return 等于透传，不写成 nil", e2:Emit(7), 7)

    -- 否决：value=true，任一返回 false 即否决
    local e3 = RequestEvent.new()
    e3:On(function(allow) return allow end, "p")
    e3:On(function(allow) return false end, "q")
    CheckEq("否决型：任一 false 即 false", e3:Emit(true), false)
end

--------------------------------------------------------------------------------
print("== 3. DelegateEvent 单播 ==")
do
    local e = DelegateEvent.new()
    e:On(function() return "first" end, "a")
    e:On(function() return "second" end, "b") -- 覆盖式
    CheckEq("单播只保留最后一个", e:Emit(), "second")
    Check("HasHandler 为真", e:HasHandler())

    e:Off("b")
    CheckEq("退订后 Emit 返回 nil", e:Emit(), nil)
end

--------------------------------------------------------------------------------
print("== 4. EventCenter 路由与类型 ==")
do
    local center = EventCenter.new()
    center:Define("Player.Died", EventCenter.Kind.Notify)
    center:Define("Pawn.TakeDamage", EventCenter.Kind.Request)
    center:Define("UI.Query", EventCenter.Kind.Delegate)

    local got
    center:On("Player.Died", function(info) got = info.uid end, self)
    center:Emit("Player.Died", { uid = 42 })
    CheckEq("Notify 经中心分发", got, 42)

    center:On("Pawn.TakeDamage", function(dmg) return dmg - 30 end, self)
    CheckEq("Request 经中心折叠", center:Emit("Pawn.TakeDamage", 100), 70)

    center:On("UI.Query", function() return "answer" end, self)
    CheckEq("Delegate 经中心返回", center:Emit("UI.Query"), "answer")
end

--------------------------------------------------------------------------------
print("== 5. 未声明事件 fail fast ==")
do
    local center = EventCenter.new()
    local ok = pcall(function() center:Emit("Nope") end)
    Check("Emit 未声明事件应报错", not ok)
    local ok2 = pcall(function() center:On("Nope", function() end) end)
    Check("On 未声明事件应报错", not ok2)

    center:Define("Dup", EventCenter.Kind.Notify)
    center:Define("Dup", EventCenter.Kind.Notify) -- 重复声明 -> Warn，不报错
    Check("重复 Define 不报错（仅警告）", true)
end

--------------------------------------------------------------------------------
print("== 6. OffOwner 跨事件清理 ==")
do
    local center = EventCenter.new()
    center:Define("E1", EventCenter.Kind.Notify)
    center:Define("E2", EventCenter.Kind.Notify)
    local owner = {}
    center:On("E1", function() end, owner)
    center:On("E2", function() end, owner)
    center:OffOwner(owner)
    Check("OffOwner 后 E1 无订阅", not center:HasHandler("E1"))
    Check("OffOwner 后 E2 无订阅", not center:HasHandler("E2"))
end

--------------------------------------------------------------------------------
print("== 7. 快照安全：handler 内退订自己 ==")
do
    local e = NotifyEvent.new()
    local n = 0
    e:On(function() n = n + 1; e:Off("self1") end, "self1")
    e:On(function() n = n + 1 end, "self2")
    e:Emit() -- self1 在派发中退订自己，不应影响本次派发
    CheckEq("快照派发：本次仍调用 2 个", n, 2)
    n = 0
    e:Emit() -- 第二次 self1 已退订
    CheckEq("下次派发只剩 1 个", n, 1)
end

--------------------------------------------------------------------------------
print(string.format("\n==== 事件系统自测结果: %d 通过, %d 失败 ====", Pass, Fail))
if Fail > 0 and os and os.exit then
    os.exit(1)
end
