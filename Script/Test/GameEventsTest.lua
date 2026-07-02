---
--- GameEventsTest —— 绿洲事件表自测
---
--- 运行（项目根目录）：lua Script/Test/GameEventsTest.lua
--- 重点验证类型映射：notify/多播委托 -> Notify，request -> Request，单播委托 -> Delegate
---

do
    local entry = (arg and arg[0]) or ""
    local root = entry:match("^(.-)Script[/\\]Test[/\\]")
    if root and root ~= "" then
        package.path = package.path .. ";" .. root .. "?.lua"
    end
    package.path = package.path .. ";./?.lua"
end

local EventCenter = require("Script.Core.Event.EventCenter")
local GameEvents = require("Script.Framework.GameEvents")

local Pass, Fail = 0, 0
local function Check(Name, Cond, Detail)
    if Cond then Pass = Pass + 1; print(string.format("  [PASS] %s", Name))
    else Fail = Fail + 1; print(string.format("  [FAIL] %s  %s", Name, Detail or "")) end
end
local function CheckEq(Name, Actual, Expected)
    Check(Name, Actual == Expected, string.format("(期望 %s, 实得 %s)", tostring(Expected), tostring(Actual)))
end

local center = EventCenter.new()
GameEvents.DefineAll(center)

print("== 1. notify 事件（多播无返回）==")
do
    local got
    center:On(GameEvents.GameMode.PlayerLogin, function(p) got = p.uid end, self)
    center:Emit(GameEvents.GameMode.PlayerLogin, { uid = 7 })
    CheckEq("notify 透传 payload", got, 7)
end

print("== 2. request 事件（折叠有返回）==")
do
    center:On(GameEvents.PlayerController.PickupItem, function(allow) return false end, self)
    CheckEq("request 否决生效", center:Emit(GameEvents.PlayerController.PickupItem, true), false)

    center:On(GameEvents.PlayerPawn.TakeDamageOverride, function(dmg) return dmg * 0.5 end, self)
    CheckEq("request 改值生效", center:Emit(GameEvents.PlayerPawn.TakeDamageOverride, 100), 50)
end

print("== 3. 多播委托 -> Notify（可多个订阅者）==")
do
    local n = 0
    center:On(GameEvents.Character.HPChanged, function() n = n + 1 end, "a")
    center:On(GameEvents.Character.HPChanged, function() n = n + 1 end, "b")
    center:Emit(GameEvents.Character.HPChanged, { hp = 1, hpChanged = -1 })
    CheckEq("多播委托允许多个订阅者", n, 2)
end

print("== 4. 单播委托 -> Delegate（覆盖式）==")
do
    center:On(GameEvents.BackpackV2.ItemInstanceDataChange, function() return "first" end, "o1")
    center:On(GameEvents.BackpackV2.ItemInstanceDataChange, function() return "second" end, "o2")
    CheckEq("单播委托只保留最后一个", center:Emit(GameEvents.BackpackV2.ItemInstanceDataChange), "second")
end

print("== 5. 全量声明无遗漏（抽样）==")
do
    Check("GameMode.PlayerKilled 已声明", center:HasHandler(GameEvents.GameMode.PlayerKilled) == false) -- 已声明但无订阅 -> false 不报错
    -- 若未声明，On 会报错；用 pcall 验证已声明
    local ok = pcall(function() center:On(GameEvents.Vehicle.Enter, function() end, self) end)
    Check("Vehicle.Enter 已声明（可订阅）", ok)
    local ok2 = pcall(function() center:On(GameEvents.BackpackV2.CanUseItem, function() end, self) end)
    Check("BackpackV2.CanUseItem 已声明（可订阅）", ok2)
end

print(string.format("\n==== 绿洲事件表自测结果: %d 通过, %d 失败 ====", Pass, Fail))
if Fail > 0 and os and os.exit then
    os.exit(1)
end
