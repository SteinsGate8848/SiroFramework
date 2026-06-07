---
--- ModuleManager —— 模块注册与生命周期调度（框架的"调度"角色）
---
--- 职责分工：
---   Bootstrap     装配：Register 所有具体业务 Module 类（唯一认识具体模块的地方）
---   Anchor        点火：在 GameState 等锚点的 BeginPlay/EndPlay 调 StartAll/StopAll
---   ModuleManager 调度：实例化模块、按端 _start/_stop、提供跨模块查找
---
--- 承载方式：纯 Lua 模块挂单一锚点（模块是普通 Lua 对象，由本管理器实例化并持有）。
---   若将来需要"每模块绑独立 Actor/独立复制域"，只需改本文件的实例化方式。
---
--- 风格：单例模块（参考 Net），遵循 Core 校验/注解/分段规范。

local LogSystem        = require("Script.System.LogSystem")
local NetSystem        = require("Script.System.NetSystem")
local ArrayList  = require("Script.System.Utils.Collections.ArrayList")
local Dictionary = require("Script.System.Utils.Collections.Dictionary")

-- 框架内部"客户端就绪"握手消息名（业务勿用）。
-- 客户端 StartAll 完成（所有 OnNet handler 已注册）后发出；服务端据此回调 OnClientReady。
local READY_MSG = "__FrameworkClientReady"

---@class ModuleManager
local ModuleManager = {}

---@type ArrayList Module[] 已注册的模块类（class() 产物），按注册顺序
local registeredClasses = ArrayList.new("table")
---@type ArrayList Module[] 已启动的模块实例，按启动顺序
local instances = ArrayList.new("table")
---@type Dictionary 名称(string) -> Module 实例，供跨模块查找
local instanceByName = Dictionary.new("string")
local started = false

--------------------------------------------------------------------------------
-- 装配（由 Bootstrap 调用）
--------------------------------------------------------------------------------

--- 注册一个模块类（class("X", Module) 的返回值），注册顺序即启动顺序，StopAll 时逆序停止
---@param moduleClass Module 模块类（须可 .new() 实例化）
function ModuleManager.Register(moduleClass)
    if type(moduleClass) ~= "table" or type(moduleClass.new) ~= "function" then
        error("[ModuleManager:Register] 参数必须是 class() 模块类（需含 .new）", 2)
    end
    if started then
        error("[ModuleManager:Register] 已 StartAll，禁止再注册（请在 Bootstrap 装配阶段注册）", 2)
    end
    registeredClasses:Add(moduleClass)
    LogSystem.Debug("[ModuleManager] 注册模块", moduleClass.__cname or "?")
end

--------------------------------------------------------------------------------
-- 点火 / 熄火（由锚点 Actor 生命周期调用）
--------------------------------------------------------------------------------

--- 实例化并启动所有已注册模块，按端分流由各模块的 _start 完成
---@param isServer boolean 当前是否服务器（一般传 UGCGameSystem.IsServer()）
function ModuleManager.StartAll(isServer)
    if started then return end
    started = true
    LogSystem.Info("[ModuleManager] 点火：启动", registeredClasses:Size(), "个模块",
        isServer and "(Server)" or "(Client)")
    registeredClasses:ForEach(function(cls)
        local inst = cls.new()
        instances:Add(inst)
        instanceByName:Set(inst.name, inst)
        inst:_start(isServer)
    end)
    LogSystem.Info("[ModuleManager] 启动完成")

    -- 就绪握手：解决服务端/客户端初始化顺序竞态
    if isServer then
        -- 服务端：监听客户端就绪，到达后按客户端回调 OnClientReady
        NetSystem.On(READY_MSG, function(senderController)
            ModuleManager._onClientReady(senderController)
        end, ModuleManager)
    else
        -- 客户端：此刻所有 OnNet handler 已注册，通知服务端"我已就绪"
        NetSystem.ToServer(READY_MSG)
        -- 客户端就绪屏障：所有模块 OnClientStart 已执行完
        instances:ForEach(function(inst) inst:OnReady() end)
        LogSystem.Info("[ModuleManager] 客户端就绪，已发送握手")
    end
end

--- 收到某客户端的就绪握手，按客户端回调所有模块的 OnClientReady（仅服务端触发）
---@param playerController APlayerController 已就绪的客户端
function ModuleManager._onClientReady(playerController)
    LogSystem.Info("[ModuleManager] 客户端就绪握手 ->", tostring(playerController))
    instances:ForEach(function(inst) inst:OnClientReady(playerController) end)
end

--- 逆序停止所有模块并完整复位（锚点 EndPlay 调用）
--- ★ 同时清空已注册类，使下一轮 BeginPlay 的 RegisterAll 能干净重注册（应对关卡重载）
function ModuleManager.StopAll()
    LogSystem.Info("[ModuleManager] 熄火：逆序停止", instances:Size(), "个模块")
    for i = instances:Size(), 1, -1 do
        instances:Get(i):_stop()
    end
    NetSystem.OffOwner(ModuleManager) -- 注销就绪握手监听
    instances:Clear()
    instanceByName:Clear()
    registeredClasses:Clear()
    started = false
end

--------------------------------------------------------------------------------
-- 查找（跨模块协作；优先用事件/网络解耦，确需直接引用时才用）
--------------------------------------------------------------------------------

--- 按模块名获取已启动的实例
---@param name string 模块名（默认即类名）
---@return Module|nil inst 模块实例；未找到返回 nil
function ModuleManager.Get(name)
    return instanceByName:Get(name)
end

--- 是否已启动
---@return boolean started 是否已 StartAll
function ModuleManager.IsStarted()
    return started
end

return ModuleManager
