---
--- NetSystem —— 网络协议层（消息名注册 / 分发 / 路由）
---
--- 风格：class 化模块（用 Default() 取进程级共享实例），遵循 Core 注解/分段规范。
--- 定位：平台无关的"协议大脑"。发送委托给 Network 抽象；接收分发**复用 NotifyEvent**
---       ——按消息名持有一个 NotifyEvent，收到消息即多播给订阅者。不重复造分发逻辑。
---
--- 与本地事件的统一：本地事件走 EventCenter，网络消息走 NetSystem，底层同为 Event 语义；
---   差别只在 NetSystem 的发送端跨网络（ToServer/ToClient/ToAllClients）。
---
--- 接线：蓝图 PlayerController 的 ServerRPC/ClientRPC 派发转发到
---       ReceiveOnServer / ReceiveOnClient（见平台实现说明）。
---
--- 用法：
---   local net = NetSystem.Default()
---   net:On("C2S_Buy", function(sender, payload) ... end, self)   -- 服务器侧接收
---   net:ToServer("C2S_Buy", { gemId = 1 })                       -- 客户端 → 服务器
---   net:ToAllClients("S2C_Notice", { msg = "hi" })               -- 服务器 → 全体
---   net:ToServer("C2S_Move", pos, net.Reliability.Unreliable)    -- 不可靠（高频可丢）
---

local class = require("Script.Core.Class")
local Dictionary = require("Script.Core.Collections.Dictionary")
local NotifyEvent = require("Script.Core.Event.NotifyEvent")
local Network = require("Script.Core.Net.Network")

---@class NetSystem 网络协议层
---@field _events Dictionary msgName -> NotifyEvent（接收分发，复用事件抽象）
---@field new fun():NetSystem
local NetSystem = class("NetSystem")

--- 可靠性枚举
---@class NetSystem.Reliability
---@field Reliable number 可靠有序：保证送达，开销大（购买/结算）
---@field Unreliable number 不可靠：丢包不重发，开销小（位置/表现）
NetSystem.Reliability = {
    Reliable   = 1,
    Unreliable = 2,
}

-- 蓝图侧统一入口 RPC 名（协议约定，平台无关）
local SERVER_DISPATCH = "ServerRPC_Dispatch"
local CLIENT_DISPATCH = "ClientRPC_Dispatch"

--- 可靠性枚举 → bool（nil 视为可靠）
---@param reliability number|nil
---@return boolean
local function isReliable(reliability)
    return reliability ~= NetSystem.Reliability.Unreliable
end

--- 构造函数
function NetSystem:ctor()
    self._events = Dictionary.new("string")
end

--------------------------------------------------------------------------------
-- 注册 / 注销（接收端，复用 NotifyEvent）
--------------------------------------------------------------------------------

--- 注册消息处理器；同一 (msgName, owner) 重复注册即覆盖
---@param msgName string 消息名
---@param fn fun(...):any 服务器侧 (sender, payload)，客户端侧 (payload)
---@param owner any|nil 持有者，建议传 self
---@return any owner 实际 owner
function NetSystem:On(msgName, fn, owner)
    local event = self._events:GetOrAdd(msgName, function() return NotifyEvent.new() end)
    return event:On(fn, owner)
end

--- 注销某消息的某 owner
---@param msgName string 消息名
---@param owner any 持有者
function NetSystem:Off(msgName, owner)
    local event = self._events:Get(msgName)
    if event then
        event:Off(owner)
    end
end

--- 注销某 owner 在所有消息上的处理器（对象销毁时一次清理）
---@param owner any 持有者
function NetSystem:OffOwner(owner)
    if owner == nil then return end
    self._events:ForEach(function(_, event)
        event:Off(owner)
    end)
end

--- 派发到已注册处理器（内部）
---@param msgName string 消息名
---@param ... any 透传参数
---@return number count 被调用处理器数
function NetSystem:_Dispatch(msgName, ...)
    local event = self._events:Get(msgName)
    if event == nil then return 0 end
    return event:Emit(...)
end

--------------------------------------------------------------------------------
-- 接收入口（蓝图 Dispatch 转发到这里）
--------------------------------------------------------------------------------

--- 服务器收到客户端消息
---@param sender any 发来消息的客户端控制器
---@param msgName string 消息名
---@param payload any 负载
function NetSystem:ReceiveOnServer(sender, msgName, payload)
    self:_Dispatch(msgName, sender, payload)
end

--- 客户端收到服务器消息
---@param msgName string 消息名
---@param payload any 负载
function NetSystem:ReceiveOnClient(msgName, payload)
    self:_Dispatch(msgName, payload)
end

--------------------------------------------------------------------------------
-- 发送（委托给 Network 抽象，不碰引擎）
--------------------------------------------------------------------------------

--- 客户端 → 服务器
---@param msgName string 消息名
---@param payload any|nil 负载（建议 table）
---@param reliability number|nil 缺省可靠
function NetSystem:ToServer(msgName, payload, reliability)
    Network.SendToServer(SERVER_DISPATCH, msgName, payload, isReliable(reliability))
end

--- 服务器 → 指定客户端
---@param controller any 目标客户端
---@param msgName string 消息名
---@param payload any|nil 负载
---@param reliability number|nil 缺省可靠
function NetSystem:ToClient(controller, msgName, payload, reliability)
    Network.SendToClient(controller, CLIENT_DISPATCH, msgName, payload, isReliable(reliability))
end

--- 服务器 → 所有客户端
---@param msgName string 消息名
---@param payload any|nil 负载
---@param reliability number|nil 缺省可靠
function NetSystem:ToAllClients(msgName, payload, reliability)
    local reliable = isReliable(reliability)
    local all = Network.AllControllers()
    for i = 1, #all do
        if all[i] then
            Network.SendToClient(all[i], CLIENT_DISPATCH, msgName, payload, reliable)
        end
    end
end

--------------------------------------------------------------------------------
-- 进程级共享实例
--------------------------------------------------------------------------------

---@type NetSystem|nil
local _default = nil

--- 获取进程级共享的 NetSystem（懒创建）
---@return NetSystem
function NetSystem.Default()
    if _default == nil then
        _default = NetSystem.new()
    end
    return _default
end

return NetSystem
