---
--- DelegateBridgeTest —— 委托桥自测（mock 引擎委托）
---
--- 运行（项目根目录）：lua Script/Test/DelegateBridgeTest.lua
--- 用 mock 多播委托验证：引擎触发委托 -> 转发到 EventCenter -> 业务订阅收到；反注册后不再转发。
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
local DelegateBridge = require("Script.Framework.DelegateBridge")

local Pass, Fail = 0, 0
local function Check(Name, Cond, Detail)
    if Cond then Pass = Pass + 1; print(string.format("  [PASS] %s", Name))
    else Fail = Fail + 1; print(string.format("  [FAIL] %s  %s", Name, Detail or "")) end
end
local function CheckEq(Name, Actual, Expected)
    Check(Name, Actual == Expected, string.format("(期望 %s, 实得 %s)", tostring(Expected), tostring(Actual)))
end

--- mock 引擎多播委托：Add/Remove + Fire(模拟引擎触发)
local function newDelegate()
    local cbs = {}
    return {
        Add = function(_, cb) cbs[#cbs + 1] = cb end,
        Remove = function(_, cb)
            for i = #cbs, 1, -1 do if cbs[i] == cb then table.remove(cbs, i) end end
        end,
        Fire = function(_, ...) for i = 1, #cbs do cbs[i](...) end end,
    }
end

print("== DelegateBridge 转发 ==")
do
    -- mock 一个带 Buff 委托字段的引擎实例
    local inst = {
        UGC_BuffAttachedDelegate = newDelegate(),
        UGC_BuffDetachedDelegate = newDelegate(),
    }

    local center = EventCenter.new()
    center:Define(GameEvents.Buff.Attached, EventCenter.Kind.Notify)
    center:Define(GameEvents.Buff.Detached, EventCenter.Kind.Notify)

    local attached
    center:On(GameEvents.Buff.Attached, function(info) attached = info.buffName end, self)

    local unbind = DelegateBridge.Bind(inst, DelegateBridge.Maps.Buff, center)

    -- 引擎触发委托 -> 应转发到 EventCenter
    inst.UGC_BuffAttachedDelegate:Fire("Burning")
    CheckEq("引擎委托触发 -> 转发为事件 + payload 规整", attached, "Burning")

    -- 反注册后不再转发
    unbind()
    attached = nil
    inst.UGC_BuffAttachedDelegate:Fire("Frozen")
    CheckEq("反注册后不再转发", attached, nil)
end

print("== 缺失委托字段安全跳过 ==")
do
    local inst = {} -- 没有任何委托字段
    local center = EventCenter.new()
    center:Define(GameEvents.Buff.Attached, EventCenter.Kind.Notify)
    center:Define(GameEvents.Buff.Detached, EventCenter.Kind.Notify)
    local ok = pcall(function()
        local unbind = DelegateBridge.Bind(inst, DelegateBridge.Maps.Buff, center)
        unbind()
    end)
    Check("实例缺委托字段时不报错（跳过 + Warn）", ok)
end

print(string.format("\n==== DelegateBridge 自测结果: %d 通过, %d 失败 ====", Pass, Fail))
if Fail > 0 and os and os.exit then
    os.exit(1)
end
