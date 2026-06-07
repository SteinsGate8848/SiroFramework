---
--- HelloServer —— 服务端业务模块模板（复制改名即可，不要直接注册本文件）
---
--- ━━━ 复制后必做（缺一不可）━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
--- ① 文件改名：复制到 Business/Server/ 下，文件名改成 XxxServer.lua
--- ② 全文替换：所有 "HelloServer" → "XxxServer"（含 ---@class、Module.define、return）
--- ③ 占位替换：所有 `--[[TODO ...]]` 改成真实内容，否则只是空 table
--- ④ 删除未用：注释行 `-- local Xxx = ...` 是"按需取用"，没用到的整行删掉
--- ⑤ 注册装配：在 Business/Server/ServerBootstrap.lua 加
---            ServerBootstrap:MMReg("Script.Business.Server.XxxServer")
--- ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
---
--- 服务端模块只实现服务端钩子：OnServerStart / OnServerStop / OnClientReady。
--- 不要写客户端钩子——本模块只在服务端实例化。

-- ── 必备（每个模块都要）─────────────────────────────────────────────
local M      = require("Script.System.Kernel.M")
local Module = M.Module
local Log    = M.Log

-- ── 按需取用（用到才解开注释，没用的整行删掉，不要留死代码）─────────
-- local Dict       = M.Dictionary                                  -- per-pc 状态
-- local GameEvents = M.GameEvents                                  -- 订阅引擎事件
-- local Msg        = require("Script.Business.Shared.XxxMessages") -- 网络消息名常量
-- local SaveModule = M.SaveModule                                  -- 玩家存档门面
-- local Backpack   = M.BackpackModule                              -- V2 背包查询门面

---@class HelloServer : Module
local HelloServer = Module.define("HelloServer")

--------------------------------------------------------------------------------
-- 生命周期
--------------------------------------------------------------------------------

--- 服务端启动：注册订阅、初始化 per-pc 容器
--- 【勿在此向客户端发任何消息】（客户端 handler 尚未注册，消息会丢）
function HelloServer:OnServerStart()
    Log.Info("[HelloServer] start")
    -- self.byPC = Dict.new()
    -- self:On(GameEvents.GameMode.PlayerExit, self.OnPlayerExit)
    -- self:OnNet(Msg.C2S_DoSomething, self.OnDoSomething)
end

--- 客户端就绪：每个客户端 Lua 框架就绪后按客户端各回调一次（服务端专用）
--- ★ 服务端给某客户端的初始/per-client 状态推送写在这里——绝不写在 OnServerStart
---@param pc APlayerController 已就绪的客户端
function HelloServer:OnClientReady(pc)
    -- self.byPC:Set(pc, { --[[TODO 改成真实初始数据]] })
    -- self:ToClient(pc, Msg.S2C_InitState, { --[[TODO 改成真实初始 payload]] })
end

--- 服务端停止：清理资源（订阅/网络监听由框架自动注销，无需手写 Off）
function HelloServer:OnServerStop()
    Log.Info("[HelloServer] stop")
end

--------------------------------------------------------------------------------
-- 业务方法（自定义；命名建议 On* 表示回调）
--
-- 通知型 handler 签名 (self, info)；不需要 return：
--   ---@param info GameMode_PlayerExit_Payload
--   function HelloServer:OnPlayerExit(info) ... info.controller ... end
--
-- 改值/否决型 handler 签名 (self, value, extra)；必须 return（不 return = 透传种子）：
--   ---@param canUse boolean
--   ---@param extra  BackpackV2_CanUseItem_Extra
--   ---@return boolean
--   function HelloServer:OnCanUseItem(canUse, extra)
--       if isLocked(extra.itemDefineId) then return false end
--       return canUse
--   end
--
-- 所有事件的 payload/extra 类型见 Script/Framework/Event/GameEvents.lua 顶部。
--------------------------------------------------------------------------------

-- ---@param info GameMode_PlayerExit_Payload
-- function HelloServer:OnPlayerExit(info)
--     self.byPC:Remove(info.controller)
-- end

-- ---@param sender APlayerController 发送方
-- ---@param payload table 客户端发来的负载
-- function HelloServer:OnDoSomething(sender, payload)
--     -- 校验，然后回执
--     -- self:ToClient(sender, Msg.S2C_Result, { --[[TODO 改成真实回执 payload]] })
-- end

return HelloServer
