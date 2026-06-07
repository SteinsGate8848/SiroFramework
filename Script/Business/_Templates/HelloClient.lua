---
--- HelloClient —— 客户端业务模块模板（复制改名即可，不要直接注册本文件）
---
--- ━━━ 复制后必做（缺一不可）━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
--- ① 文件改名：复制到 Business/Client/ 下，文件名改成 XxxClient.lua
--- ② 全文替换：所有 "HelloClient" → "XxxClient"（含 ---@class、Module.define、return）
--- ③ 占位替换：所有 `--[[TODO ...]]` 改成真实内容，否则只是空 table
--- ④ 删除未用：注释行 `-- local Xxx = ...` 是"按需取用"，没用到的整行删掉
--- ⑤ 注册装配：在 Business/Client/ClientBootstrap.lua 加
---            ClientBootstrap:MMReg("Script.Business.Client.XxxClient")
--- ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
---
--- 客户端模块只实现客户端钩子：OnClientStart / OnClientStop / OnReady。
--- 不要写服务端钩子——本模块只在客户端实例化。

-- ── 必备（每个模块都要）─────────────────────────────────────────────
local M      = require("Script.System.Kernel.M")
local Module = M.Module
local Log    = M.Log

-- ── 按需取用（用到才解开注释，没用的整行删掉，不要留死代码）─────────
-- local GameEvents = M.GameEvents                                  -- 订阅引擎/输入事件
-- local Msg        = require("Script.Business.Shared.XxxMessages") -- 网络消息名常量

---@class HelloClient : Module
---@field localState table|nil 本地缓存（按需）
local HelloClient = Module.define("HelloClient")

--------------------------------------------------------------------------------
-- 生命周期
--------------------------------------------------------------------------------

--- 客户端启动：注册订阅，初始化本地状态
--- ★ 必须在任何 ToServer 之前完成 OnNet 注册
function HelloClient:OnClientStart()
    Log.Info("[HelloClient] start")
    self.localState = nil
    -- self:OnNet(Msg.S2C_InitState, self.OnInitState)
    -- self:OnNet(Msg.S2C_Update,    self.OnUpdate)
    -- self:On(GameEvents.PlayerController.OpenScope, self.OnOpenScope)
end

--- 客户端就绪屏障：所有客户端模块的 OnClientStart 都跑完后回调一次
--- 适合放"依赖其他模块已启动"的客户端初始化（不需要可删本函数）
function HelloClient:OnReady()
end

--- 客户端停止：清理资源（订阅/网络监听由框架自动注销）
function HelloClient:OnClientStop()
    Log.Info("[HelloClient] stop")
end

--------------------------------------------------------------------------------
-- 业务方法 / UI 入口
--
-- 通知型 handler 签名 (self, payload)：
--   ---@param info PC_Move_Payload
--   function HelloClient:OnMove(info) ... info.axis ... end
--
-- 改值/否决型 handler 签名 (self, value, extra)；必须 return（不 return = 透传种子）：
--   ---@param allow boolean
--   ---@return boolean
--   function HelloClient:OnFireCheck(allow)
--       if self.locked then return false end
--       return allow
--   end
--
-- 所有事件的 payload/extra 类型见 Script/Framework/Event/GameEvents.lua 顶部。
--------------------------------------------------------------------------------

-- ---@param payload table 服务端推送的初始状态
-- function HelloClient:OnInitState(payload)
--     self.localState = payload
--     self:Emit("HelloStateChanged", payload) -- 本地事件，UI 订阅
-- end

-- ---@param payload table 状态增量
-- function HelloClient:OnUpdate(payload)
--     for k, v in pairs(payload) do self.localState[k] = v end
--     self:Emit("HelloStateChanged", payload)
-- end

-- ---@param arg any 操作参数
-- function HelloClient:RequestDoSomething(arg)
--     self:ToServer(Msg.C2S_DoSomething, { arg = arg })
-- end

return HelloClient
