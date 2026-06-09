---
--- Sync —— 属性值同步能力（平台无关抽象）
---
--- 角色：定义"把服务端算出的属性值(字符串)同步到客户端"的抽象。本身不碰引擎。
---       绿洲实现(OasisSync)用 UE 复制变量(蓝图组件 + RepLazyProperty)落地。
---
--- ─── 为什么值是字符串 ──────────────────────────────────────────────────
---   属性是大数值(BigNumber)，超出 float/double 精度，故传输/存档统一走
---   BigNumber:toString() 字符串，客户端 fromString 还原。
---
--- ─── 实体身份(entityId) ────────────────────────────────────────────────
---   System 用抽象 entityId 标识实体(玩家=uid，怪物=业务分配 id)，不碰 UObject。
---   业务在实体生成时调 register(entityId, actor) 关联引擎对象；OasisSync 据此
---   把 entityId → actor → 蓝图组件 解析出来再复制。未 register 的实体 push 静默跳过。
---
--- 与 AttributeSystem 的分工：
---   Sync(本文件)    = 同步管道:把值推到客户端(平台相关:UE 复制? 别的?)
---   AttributeSystem = 计算大脑:公式求值/重算后调 Sync.push(平台无关)

---@class Sync
local Sync = {}

---@type SyncImpl|nil
local impl = nil

--- 取实现,未绑定则报错
---@return SyncImpl
local function need()
    if impl == nil then
        error("[Sync] 未绑定平台实现,请在启动时调 Sync.bind(OasisSync)", 3)
    end
    return impl
end

--- 绑定平台实现(启动时调用一次)
---@param implementation SyncImpl 平台实现(如 OasisSync)
function Sync.bind(implementation)
    impl = implementation
end

--------------------------------------------------------------------------------
-- 实体注册（entityId ↔ 平台句柄）：业务/接线层调，System 不调
--------------------------------------------------------------------------------

--- 关联实体 id 与引擎对象(实体生成时调)
---@param entityId any 抽象实体 id(玩家 uid / 怪物业务 id)
---@param target any 平台对象(如 Actor)
function Sync.register(entityId, target)
    return need().register(entityId, target)
end

--- 解除关联(实体销毁时调)
---@param entityId any
function Sync.unregister(entityId)
    return need().unregister(entityId)
end

--------------------------------------------------------------------------------
-- 服务端：推送
--------------------------------------------------------------------------------

--- 推送单个属性值到该实体的客户端([S])
---@param entityId any
---@param key string 属性名
---@param value string 属性值(BigNumber:toString() 字符串)
function Sync.push(entityId, key, value)
    return need().push(entityId, key, value)
end

--- 批量推送([S])
---@param entityId any
---@param values table<string, string> 属性名 → 值字符串
function Sync.pushAll(entityId, values)
    return need().pushAll(entityId, values)
end

--------------------------------------------------------------------------------
-- 客户端：订阅 / 读取
--------------------------------------------------------------------------------

--- 订阅属性变更(客户端收到复制时回调)([C])
---@param handler fun(entityId:any, key:string, value:string) 回调
function Sync.subscribe(handler)
    return need().subscribe(handler)
end

--- 读取某实体某属性的当前客户端值([C])
---@param entityId any
---@param key string
---@return string|nil value 字符串值(无则 nil)
function Sync.getValue(entityId, key)
    return need().getValue(entityId, key)
end

return Sync
