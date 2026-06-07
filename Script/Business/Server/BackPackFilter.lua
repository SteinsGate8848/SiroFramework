---
--- BackPackFilter —— 服务端业务模块：拦截特定物品添加进背包
---
--- 演示 BackpackV2.CanAddItem（[S] Pipeline 改值/否决型）handler 的正确写法。
---
local M      = require("Script.System.Kernel.M")
local Module = M.Module
local Log    = M.Log

---@class BackPackFilter : Module
local BackPackFilter = Module.define("BackPackFilter")

--- 黑名单：物品 ID = 8310000 禁止添加
local BANNED_ITEM_ID = 8310000

--------------------------------------------------------------------------------
-- 生命周期
--------------------------------------------------------------------------------

function BackPackFilter:OnServerStart()
    Log.Info("[BackPackFilter] start")
    self:On(M.GameEvents.BackpackV2.CanAddItem, self.OnCanAddItem)
end

function BackPackFilter:OnServerStop()
    Log.Info("[BackPackFilter] stop")
end

--------------------------------------------------------------------------------
-- 业务方法
--------------------------------------------------------------------------------

--- 拦截添加请求；返回 0 = 不允许，返回 allow（透传）= 不否决
--- handler 是 Pipeline 风格：第一个参数是引擎默认允许数量（种子），第二个是附加 payload
---@param allow number 引擎默认允许添加数量（种子）
---@param extra BackpackV2_CanAddItem_Extra
---@return number actualAllow 最终允许数量
function BackPackFilter:OnCanAddItem(allow, extra)
    if extra.itemId == BANNED_ITEM_ID then
        Log.Info(string.format("[BackPackFilter] uid=%s 拦截物品 %d", tostring(extra.uid), extra.itemId))
        return 0
    end
    Log.Info(string.format("[BackPackFilter] uid=%s 放行物品 %d x %d", tostring(extra.uid), extra.itemId, extra.count))
    return allow  -- 透传种子（等价于不 return；显式写出更清晰）
end

return BackPackFilter
