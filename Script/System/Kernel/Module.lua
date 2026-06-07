---
--- Module —— 业务功能模块基类（框架的控制反转点 + 约束契约）
---
--- 风格：用 Core 的 class() 工厂；依赖引擎能力（经 Net）故属 Framework 层。
--- 角色：所有业务功能继承本类，实现框架规定的生命周期钩子；框架（ModuleManager）
---       在锚点 Actor 的 BeginPlay/EndPlay 时机回调这些钩子（IoC）。
---
--- 双端对称：同一个模块在服务器与客户端各自实例化，框架按 IsServer() 只调对应钩子：
---   - 服务端逻辑写 OnServerStart / OnServerStop
---   - 客户端逻辑写 OnClientStart / OnClientStop
--- 业务无需自己判断 IsServer，也无需手动注销监听（_stop 自动清理）。
---
--- ============================ 生命周期时序 ============================
--- 服务端：  OnServerStart ──(每个客户端就绪)──> OnClientReady(pc) ...     ──> OnServerStop
--- 客户端：  OnClientStart ──> OnReady ────────────────────────────────── ──> OnClientStop
---
--- 钩子选用速查：
---   OnServerStart   服务端一次性初始化、注册 C2S 的 OnNet。【勿在此向客户端发消息】
---   OnClientStart   客户端注册 S2C 的 OnNet；可向服务端 ToServer（服务端已先就绪）。
---   OnClientReady(pc) 服务端：某客户端就绪后按客户端各触发一次。
---   OnReady         客户端：本端所有模块 OnClientStart 都跑完后的屏障。
---   OnServerStop / OnClientStop  停止清理（网络/本地事件订阅由框架自动注销）。
---
--- ★ 就绪握手（解决"服务端先跑完、客户端 handler 未注册就被发消息"的竞态）：
---   客户端 StartAll 完成后会自动向服务端发一次就绪握手；服务端据此回调 OnClientReady。
---   规则：**服务端给某客户端发的初始 / per-client 状态，写在 OnClientReady(pc)，
---        不要写在 OnServerStart**——此刻该客户端的 OnNet handler 一定已注册，消息不丢。
---   重连（UGC_PlayerReconnectedEvent）后客户端会重发握手，OnClientReady 再触发一次。
---   注意：引擎的 UGC_InitializationCompleteEvent 是引擎层 [S] 信号，不保证客户端 Lua
---        handler 已注册，不能替代本握手。
--- =====================================================================
---
--- 用法（推荐：Module.define 一行搞定，省去 require class 的仪式）：
---   local Module = require("Script.Framework.Module.Module")
---   local GemModule = Module.define("GemModule")
---
---   function GemModule:OnServerStart()
---       self:OnNet("C2S_BuyGem", self.OnBuy)     -- 注册（停止时自动注销）
---   end
---   function GemModule:OnBuy(sender, payload)    -- 服务器 handler: (发送者, 负载)
---       self:ToClient(sender, "S2C_BuyResult", { ok = true })
---   end
---
---   function GemModule:OnClientStart()
---       self:OnNet("S2C_BuyResult", self.OnResult)
---       self:ToServer("C2S_BuyGem", { gemId = 1 })
---   end
---   function GemModule:OnResult(payload) ... end -- 客户端 handler: (负载)
---   return GemModule

local class    = require("Script.System.Utils.Class")
local NetSystem      = require("Script.System.NetSystem")
local EventSystem = require("Script.System.EventSystem")
local LogSystem      = require("Script.System.LogSystem")

---@class Module
---@field name string 模块名
---@field started boolean 是否已启动
---@field _isServer boolean 本实例所在端（启动时由框架注入）
---@field new fun(name?:string):Module
local Module = class("Module")

--- 可靠性枚举透传，业务可用 self.Reliability.Unreliable
Module.Reliability = NetSystem.Reliability

--------------------------------------------------------------------------------
-- 私有辅助
--------------------------------------------------------------------------------

--- 校验 handler 是函数（公开 OnNet/On 入口共用）
---@param fn any 待校验的回调
---@param context string 调用上下文（拼入错误信息）
local function _checkHandler(fn, context)
    if type(fn) ~= "function" then
        error(string.format("[Module%s] handler must be a function, got '%s'", context, type(fn)), 3)
    end
end

--- 把方法形式回调包成普通回调（自动注入 self）
---@param self Module 模块实例
---@param fn fun(self:Module, ...):any 方法形式的回调
---@return fun(...):any wrapped 普通形式的回调
local function _bindSelf(self, fn)
    return function(...) return fn(self, ...) end
end

--------------------------------------------------------------------------------
-- 构造 / 工厂
--------------------------------------------------------------------------------

--- 定义一个业务模块类（推荐写法，省去 require class + class("X", Module) 的仪式）
--- 等价于 `class(name, parent or Module)`，但业务无需 require Core/Class
---@param name string 类名（同 class 的 className）
---@param parent table|nil 父类（默认 Module）
---@return Module cls 新的模块类
function Module.define(name, parent)
    return class(name, parent or Module)
end

--- 构造函数（一般不覆写；初始化逻辑放生命周期钩子里）
---@param name string|nil 模块名，缺省取类名
function Module:ctor(name)
    self.name = name or self.__cname
    self.started = false
    self._isServer = false
end

--------------------------------------------------------------------------------
-- 生命周期钩子（业务覆写，默认空实现；由框架调用，业务勿主动调）
--------------------------------------------------------------------------------

--- 服务端启动（仅服务器调用）
function Module:OnServerStart() end

--- 客户端启动（仅客户端调用）
function Module:OnClientStart() end

--- 服务端停止（仅服务器调用）
function Module:OnServerStop() end

--- 客户端停止（仅客户端调用）
function Module:OnClientStop() end

--- 客户端就绪：服务端专用钩子，每个客户端 Lua 框架就绪后按客户端各回调一次
--- ★ 服务端给某客户端发的初始 / per-client 状态应写在这里，而非 OnServerStart
---@param playerController APlayerController 已就绪的客户端
function Module:OnClientReady(playerController) end

--- 客户端就绪屏障：客户端专用钩子，所有 client 模块的 OnClientStart 都执行完后回调一次
--- 适合放"依赖其他模块已启动"的客户端初始化（OnClientStart 阶段别的模块可能还没起）
function Module:OnReady() end

--------------------------------------------------------------------------------
-- 框架内部驱动（由 ModuleManager 调用，业务勿调）
--------------------------------------------------------------------------------

--- 启动模块：按端分流到 OnServerStart / OnClientStart
---@param isServer boolean 当前是否服务器
function Module:_start(isServer)
    if self.started then return end
    self.started = true
    self._isServer = isServer and true or false
    LogSystem.Info("[Module] 启动", self.name, self._isServer and "(Server)" or "(Client)")
    if self._isServer then
        self:OnServerStart()
    else
        self:OnClientStart()
    end
end

--- 停止模块：按端分流到 OnServerStop / OnClientStop，并自动注销所有网络/本地事件监听
function Module:_stop()
    if not self.started then return end
    self.started = false
    LogSystem.Info("[Module] 停止", self.name, self._isServer and "(Server)" or "(Client)")
    if self._isServer then
        self:OnServerStop()
    else
        self:OnClientStop()
    end
    -- 托管清理：注销本模块注册过的所有网络消息与本地事件，杜绝悬挂回调/引用泄漏
    NetSystem.OffOwner(self)
    EventSystem.Default():OffOwner(self)
end

--------------------------------------------------------------------------------
-- 托管通信（业务统一通过 self: 调用，不直接接触 Net）
--------------------------------------------------------------------------------

--- 注册网络消息处理器，owner 自动绑为本模块，_stop 时统一注销
--- 回调以方法形式调用（自动注入 self）：服务器端 (self, sender, payload)，客户端 (self, payload)
---@param msgName string 消息名
---@param fn fun(self:Module, ...):any 处理函数（通常写 self.XxxHandler）
function Module:OnNet(msgName, fn)
    _checkHandler(fn, ":OnNet")
    NetSystem.On(msgName, _bindSelf(self, fn), self)
end

--- 注销本模块对某网络消息的处理器
---@param msgName string 消息名
function Module:OffNet(msgName)
    NetSystem.Off(msgName, self)
end

--- 客户端 → 服务器（在客户端钩子中调用）
---@param msgName string 消息名
---@param payload any|nil 单一负载（建议 table）
---@param reliability NetReliability|nil 默认可靠
function Module:ToServer(msgName, payload, reliability)
    NetSystem.ToServer(msgName, payload, reliability)
end

--- 服务器 → 指定客户端（在服务端钩子中调用）
---@param playerController APlayerController 目标客户端
---@param msgName string 消息名
---@param payload any|nil 单一负载
---@param reliability NetReliability|nil 默认可靠
function Module:ToClient(playerController, msgName, payload, reliability)
    NetSystem.ToClient(playerController, msgName, payload, reliability)
end

--- 服务器 → 所有客户端（在服务端钩子中调用）
---@param msgName string 消息名
---@param payload any|nil 单一负载
---@param reliability NetReliability|nil 默认可靠
function Module:ToAllClients(msgName, payload, reliability)
    NetSystem.ToAllClients(msgName, payload, reliability)
end

--------------------------------------------------------------------------------
-- 托管本地事件（同端、同步、进程内；走 Core 的 EventSystem 共享实例）
-- 与网络通信对称：On/Off/Emit 对本地事件，OnNet/OffNet/ToXxx 对跨端消息。
-- owner 自动绑为本模块，_stop 时随 OffOwner 一并清理。
--------------------------------------------------------------------------------

--- 订阅本地事件，回调以方法形式调用（自动注入 self）：(self, ...Emit 透传的参数)
---@param eventName string 事件名
---@param fn fun(self:Module, ...):any 处理函数（通常写 self.XxxHandler）
function Module:On(eventName, fn)
    _checkHandler(fn, ":On")
    EventSystem.Default():On(eventName, _bindSelf(self, fn), self)
end

--- 注销本模块对某本地事件的订阅
---@param eventName string 事件名
function Module:Off(eventName)
    EventSystem.Default():Off(eventName, self)
end

--- 触发本地事件（同端广播给所有订阅者）
---@param eventName string 事件名
---@param ... any 透传给订阅者的参数
---@return number count 被调用的订阅者数量
function Module:Emit(eventName, ...)
    return EventSystem.Default():Emit(eventName, ...)
end

--- 归约/管道式触发本地事件（否决/改值型；订阅者返回值有意义，见 EventSystem:Pipeline）
--- ★ handler 不 return 等于透传种子值（"对 value 没意见"），不会把 value 写成 nil
---@param eventName string 事件名
---@param value any 种子值
---@param ... any 透传给订阅者的附加参数
---@return any value 归约后的最终值
function Module:Pipeline(eventName, value, ...)
    return EventSystem.Default():Pipeline(eventName, value, ...)
end

--- 历史名：与 Pipeline 等价，保留以兼容（新代码建议用 Pipeline）
---@param eventName string 事件名
---@param value any 种子值
---@param ... any 透传给订阅者的附加参数
---@return any value 归约后的最终值
function Module:EmitRequest(eventName, value, ...)
    return EventSystem.Default():Pipeline(eventName, value, ...)
end

return Module
