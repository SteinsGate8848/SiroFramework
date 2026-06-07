---
--- NetSystem —— 网络协议层（平台无关大脑）
---
--- 角色：消息名注册/分发/路由的纯逻辑。它**不碰引擎**——所有真实收发都委托给
---       Platform.Api.Network(抽象能力),由后者转发到当前平台实现(OasisNetwork)。
---
--- 平台无关验证：本文件只 require Collections + Network(抽象),无任何 UGCxxx/UnrealNetwork。
---              删掉 Platform/Oasis/ 后,本文件仍能 require 并跑单元测试(bind 一个 mock Network)。
---
--- 数据模型：双层字典
---   handlers : Dictionary< msgName(string) -> bucket >
---   bucket   : Dictionary< owner(any)     -> fn >
--- 同 (msgName, owner) 重复注册即覆盖(每 owner 每消息至多一个 handler)。
---
--- 接线：蓝图 PlayerController 的 ServerRPC_Dispatch/ClientRPC_Dispatch 转发到
---       NetSystem.ReceiveOnServer/ReceiveOnClient(见 OasisNetwork 文件头)。
---
--- 用法：
---   NetSystem.On("C2S_BuyGem", fn, self)          -- 注册
---   NetSystem.ToServer("C2S_BuyGem", { gemId=1 }) -- 客户端→服务器
---   NetSystem.ToClient(pc, "S2C_Result", {...})   -- 服务器→指定客户端
---   NetSystem.ToAllClients("S2C_Notice", {...})   -- 服务器→所有客户端
---   NetSystem.ToServer("C2S_Move", pos, NetSystem.Reliability.Unreliable) -- 不可靠

local Dictionary = require("Script.System.Utils.Collections.Dictionary")
local ArrayList  = require("Script.System.Utils.Collections.ArrayList")
local Network    = require("Script.Platform.Api.Network")

---@class NetSystem
local NetSystem = {}

--- 可靠性枚举
---@enum NetReliability
NetSystem.Reliability = {
    Reliable   = 1, -- 可靠有序:保证送达,开销大,用于关键逻辑(购买/结算)
    Unreliable = 2, -- 不可靠:丢包不重发,开销小,用于高频可丢弃数据(位置/表现)
}

-- 蓝图侧统一入口 RPC 名(协议约定,平台无关)
local SERVER_DISPATCH = "ServerRPC_Dispatch"
local CLIENT_DISPATCH = "ClientRPC_Dispatch"

-- 无 owner 注册时的占位键(Dictionary 不允许 nil 键)
local ANON = {}

---@type Dictionary msgName(string) -> bucket(Dictionary: owner -> fn)
local handlers = Dictionary.new("string")

--------------------------------------------------------------------------------
-- 私有
--------------------------------------------------------------------------------

--- 校验消息名为非空字符串
---@param msgName any 待校验值
---@param context string 调用上下文
local function checkMsgName(msgName, context)
    if type(msgName) ~= "string" or msgName == "" then
        error(string.format("[NetSystem%s] msgName must be a non-empty string, got '%s'",
            context, type(msgName)), 3)
    end
end

--- 校验 handler 为函数
---@param fn any 待校验值
---@param context string 调用上下文
local function checkHandler(fn, context)
    if type(fn) ~= "function" then
        error(string.format("[NetSystem%s] handler must be a function, got '%s'",
            context, type(fn)), 3)
    end
end

--- 可靠性枚举 → bool(给 Network 用)
---@param reliability NetReliability|nil
---@return boolean reliable nil 视为可靠
local function isReliable(reliability)
    return reliability ~= NetSystem.Reliability.Unreliable
end

--------------------------------------------------------------------------------
-- 注册 / 注销（接收端）
--------------------------------------------------------------------------------

--- 注册消息处理器;同一 (msgName, owner) 重复注册会覆盖
---@param msgName string 消息名
---@param fn fun(...):any 回调;服务器侧 (senderController, payload),客户端侧 (payload)
---@param owner any|nil 持有者,建议传 self
function NetSystem.On(msgName, fn, owner)
    checkMsgName(msgName, ":On")
    checkHandler(fn, ":On")
    local bucket = handlers:GetOrAdd(msgName, function() return Dictionary.new() end)
    bucket:Set(owner or ANON, fn)
end

--- 注销消息处理器
---@param msgName string 消息名
---@param owner any|nil 持有者;nil 时清空该消息所有处理器
function NetSystem.Off(msgName, owner)
    checkMsgName(msgName, ":Off")
    local bucket = handlers:Get(msgName)
    if not bucket then return end
    if owner == nil then
        handlers:Remove(msgName)
        return
    end
    bucket:Remove(owner)
    if bucket:IsEmpty() then
        handlers:Remove(msgName)
    end
end

--- 注销某 owner 的所有处理器(对象销毁时一次清理,Module:_stop 依赖它)
---@param owner any 持有者;nil 直接返回
function NetSystem.OffOwner(owner)
    if owner == nil then return end
    local emptied = ArrayList.new("string")
    handlers:ForEach(function(msgName, bucket)
        bucket:Remove(owner)
        if bucket:IsEmpty() then emptied:Add(msgName) end
    end)
    emptied:ForEach(function(msgName) handlers:Remove(msgName) end)
end

--- 派发到已注册处理器(内部)
---@param msgName string 消息名
---@param ... any 透传参数
---@return number count 被调用处理器数
function NetSystem._dispatch(msgName, ...)
    local bucket = handlers:Get(msgName)
    if not bucket then return 0 end
    local fns = bucket:GetValues() -- 快照:允许 handler 内 Off 自己
    for i = 1, #fns do
        fns[i](...)
    end
    return #fns
end

--------------------------------------------------------------------------------
-- 接收入口（蓝图 Dispatch 转发到这里）
--------------------------------------------------------------------------------

--- 服务器收到客户端消息(在 PlayerController:ServerRPC_Dispatch 转发)
---@param senderController any 发来消息的客户端
---@param msgName string 消息名
---@param payload any 负载
function NetSystem.ReceiveOnServer(senderController, msgName, payload)
    NetSystem._dispatch(msgName, senderController, payload)
end

--- 客户端收到服务器消息(在 PlayerController:ClientRPC_Dispatch 转发)
---@param msgName string 消息名
---@param payload any 负载
function NetSystem.ReceiveOnClient(msgName, payload)
    NetSystem._dispatch(msgName, payload)
end

--------------------------------------------------------------------------------
-- 发送（委托给 Network 抽象,不碰引擎）
--------------------------------------------------------------------------------

--- 客户端 → 服务器
---@param msgName string 消息名
---@param payload any|nil 负载(建议 table)
---@param reliability NetReliability|nil 缺省可靠
function NetSystem.ToServer(msgName, payload, reliability)
    checkMsgName(msgName, ":ToServer")
    Network.sendToServer(SERVER_DISPATCH, msgName, payload, isReliable(reliability))
end

--- 服务器 → 指定客户端
---@param playerController any 目标客户端
---@param msgName string 消息名
---@param payload any|nil 负载
---@param reliability NetReliability|nil 缺省可靠
function NetSystem.ToClient(playerController, msgName, payload, reliability)
    checkMsgName(msgName, ":ToClient")
    Network.sendToClient(playerController, CLIENT_DISPATCH, msgName, payload, isReliable(reliability))
end

--- 服务器 → 所有客户端
---@param msgName string 消息名
---@param payload any|nil 负载
---@param reliability NetReliability|nil 缺省可靠
function NetSystem.ToAllClients(msgName, payload, reliability)
    checkMsgName(msgName, ":ToAllClients")
    local reliable = isReliable(reliability)
    local all = Network.allControllers()
    for i = 1, #all do
        local pc = all[i]
        if pc then
            Network.sendToClient(pc, CLIENT_DISPATCH, msgName, payload, reliable)
        end
    end
end

return NetSystem
