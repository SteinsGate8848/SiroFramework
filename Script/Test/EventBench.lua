---
--- EventBench —— 事件系统 / Net 性能测试
---
--- 运行（项目根目录）：lua Script/Test/EventBench.lua
--- 基准期间静默 Log，排除 I/O 干扰；耗时用 os.clock()（CPU 时间）。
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
local EventCenter = require("Script.Core.Event.EventCenter")
local NetSystem = require("Script.Core.Net.NetSystem")
local Network = require("Script.Core.Net.Network")
local Log = require("Script.Core.Log.Log")

Log.print = function() end -- 静默日志

local clock = os.clock

---@param Name string
---@param Iters number
---@param Fn fun(i:number)
local function Bench(Name, Iters, Fn)
    collectgarbage("collect")
    local T0 = clock()
    for i = 1, Iters do Fn(i) end
    local Dt = clock() - T0
    if Dt <= 0 then
        print(string.format("  %-32s %9d 次   耗时过短", Name, Iters)); return
    end
    print(string.format("  %-32s %9d 次  %8.2f ms  %9.1f ns/op  %12.0f ops/s",
        Name, Iters, Dt * 1000, Dt / Iters * 1e9, Iters / Dt))
end

local EMIT_ITERS = 2000000
local ROUTE_ITERS = 2000000
local SUB_ITERS = 500000

print(string.format("==== 事件/Net 性能测试 (%s) ====\n", _VERSION))

--------------------------------------------------------------------------------
print("== 1. 分发（3 个订阅者）==")
do
    local notify = NotifyEvent.new()
    for k = 1, 3 do notify:On(function() end, "s" .. k) end
    Bench("NotifyEvent:Emit", EMIT_ITERS, function() notify:Emit(1, 2) end)

    local request = RequestEvent.new()
    for k = 1, 3 do request:On(function(v) return v end, "s" .. k) end
    Bench("RequestEvent:Emit(折叠)", EMIT_ITERS, function() request:Emit(0) end)
end

--------------------------------------------------------------------------------
print("== 2. EventCenter 路由开销 ==")
do
    local center = EventCenter.new()
    center:Define("E", EventCenter.Kind.Notify)
    for k = 1, 3 do center:On("E", function() end, "s" .. k) end
    Bench("EventCenter:Emit(名字路由)", ROUTE_ITERS, function() center:Emit("E", 1) end)
end

--------------------------------------------------------------------------------
print("== 3. 订阅/退订 ==")
do
    local e = NotifyEvent.new()
    Bench("On + Off 往返", SUB_ITERS, function()
        local token = e:On(function() end)
        e:Off(token)
    end)
end

--------------------------------------------------------------------------------
print("== 4. Net 接收分发（复用 NotifyEvent）==")
do
    Network.Bind({
        SendToServer = function() end, SendToClient = function() end,
        LocalController = function() return nil end, AllControllers = function() return {} end,
    })
    local net = NetSystem.new()
    net:On("S2C_Msg", function(payload) end, "h")
    Bench("NetSystem:ReceiveOnClient", EMIT_ITERS, function() net:ReceiveOnClient("S2C_Msg", 1) end)
end

print("\n==== 测试完成 ====")
