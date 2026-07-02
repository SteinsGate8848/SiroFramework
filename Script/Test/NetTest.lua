---
--- NetTest —— Net 系统自测（纯断言，mock 平台实现）
---
--- 运行（项目根目录）：lua Script/Test/NetTest.lua
--- 覆盖：接收分发(复用 NotifyEvent) / ToServer / ToClient / ToAllClients
---       / 可靠性默认与显式 / OffOwner
---

do
    local entry = (arg and arg[0]) or ""
    local root = entry:match("^(.-)Script[/\\]Test[/\\]")
    if root and root ~= "" then
        package.path = package.path .. ";" .. root .. "?.lua"
    end
    package.path = package.path .. ";./?.lua"
end

local NetSystem = require("Script.Core.Net.NetSystem")
local Network = require("Script.Core.Net.Network")

local Pass, Fail = 0, 0
local function Check(Name, Cond, Detail)
    if Cond then Pass = Pass + 1; print(string.format("  [PASS] %s", Name))
    else Fail = Fail + 1; print(string.format("  [FAIL] %s  %s", Name, Detail or "")) end
end
local function CheckEq(Name, Actual, Expected)
    Check(Name, Actual == Expected, string.format("(期望 %s, 实得 %s)", tostring(Expected), tostring(Actual)))
end

-- mock 平台实现：记录所有发送
local sends = {}
Network.Bind({
    SendToServer = function(d, m, p, r) sends[#sends + 1] = { dir = "S", msg = m, payload = p, reliable = r } end,
    SendToClient = function(c, d, m, p, r) sends[#sends + 1] = { dir = "C", to = c, msg = m, payload = p, reliable = r } end,
    LocalController = function() return "localPC" end,
    AllControllers = function() return { "pc1", "pc2" } end,
})

--------------------------------------------------------------------------------
print("== 1. 接收分发（复用 NotifyEvent）==")
do
    local net = NetSystem.new()
    local gotSender, gotPayload
    net:On("C2S_Buy", function(sender, payload) gotSender, gotPayload = sender, payload end, self)
    net:ReceiveOnServer("senderPC", "C2S_Buy", { gemId = 1 })
    CheckEq("服务器接收：sender 透传", gotSender, "senderPC")
    CheckEq("服务器接收：payload 透传", gotPayload.gemId, 1)

    local clientGot
    net:On("S2C_Result", function(payload) clientGot = payload.ok end, self)
    net:ReceiveOnClient("S2C_Result", { ok = true })
    CheckEq("客户端接收：payload 透传", clientGot, true)
end

--------------------------------------------------------------------------------
print("== 2. 发送：ToServer / ToClient / ToAllClients ==")
do
    sends = {}
    local net = NetSystem.new()

    net:ToServer("C2S_Buy", { gemId = 9 })
    CheckEq("ToServer 发出 1 条", #sends, 1)
    CheckEq("方向为 S", sends[1].dir, "S")
    CheckEq("默认可靠", sends[1].reliable, true)

    sends = {}
    net:ToClient("pcX", "S2C_Hi", { v = 1 })
    CheckEq("ToClient 目标正确", sends[1].to, "pcX")

    sends = {}
    net:ToAllClients("S2C_Notice", { msg = "hi" })
    CheckEq("ToAllClients 广播给全部控制器", #sends, 2)
    Check("两条都是发往客户端", sends[1].dir == "C" and sends[2].dir == "C")
end

--------------------------------------------------------------------------------
print("== 3. 可靠性枚举 ==")
do
    sends = {}
    local net = NetSystem.new()
    net:ToServer("C2S_Move", { x = 1 }, net.Reliability.Unreliable)
    CheckEq("显式不可靠 -> reliable=false", sends[1].reliable, false)
    sends = {}
    net:ToServer("C2S_Move", { x = 1 }, net.Reliability.Reliable)
    CheckEq("显式可靠 -> reliable=true", sends[1].reliable, true)
end

--------------------------------------------------------------------------------
print("== 4. OffOwner 跨消息清理 ==")
do
    local net = NetSystem.new()
    local owner = {}
    local hits = 0
    net:On("M1", function() hits = hits + 1 end, owner)
    net:On("M2", function() hits = hits + 1 end, owner)
    net:OffOwner(owner)
    net:ReceiveOnClient("M1", {})
    net:ReceiveOnClient("M2", {})
    CheckEq("OffOwner 后不再收到", hits, 0)
end

--------------------------------------------------------------------------------
print(string.format("\n==== Net 自测结果: %d 通过, %d 失败 ====", Pass, Fail))
if Fail > 0 and os and os.exit then
    os.exit(1)
end
