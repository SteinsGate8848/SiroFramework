---
--- OasisSync —— Sync 能力的绿洲实现（平台相关,移植时替换）
---
--- 角色：把属性值用 UE 属性复制传给客户端。落地到一个**自备蓝图组件**：
---   组件挂在每个需外显属性的角色/怪物上，带一个复制(Lazy)字符串变量 RepAttrData。
---   服务端：把该实体所有属性打成 blob 串写入 RepAttrData → RepLazyProperty 触发复制。
---   客户端：组件 OnRep_RepAttrData 调 dispatchFromComponent → 解析 blob → 触发订阅。
---
--- ─── 你需要在编辑器建的组件契约 ────────────────────────────────────────
---   ActorComponent 蓝图，含：
---     · RepAttrData : FString，复制(Lazy) + RepNotify(OnRep_RepAttrData)
---     · OnRep_RepAttrData(self) 里转发一行：
---         require("Script.Platform.Oasis.OasisSync").dispatchFromComponent(self)
---     · (可选) EntityId 字段：怪物在生成时写入，供客户端解析实体 id；
---       玩家可不填，回退用 owner → uid。
---   建好后把组件**蓝图类路径**填入下方 COMPONENT_CLASS_PATH。
---
--- 接口契约(SyncImpl)：register / unregister / push / pushAll / subscribe / getValue
---   全部 nil 安全：实体未 register 或组件未解析到时静默跳过。

---@class SyncImpl
---@class OasisSync : SyncImpl
local OasisSync = {}

-- ⚠ 建好蓝图组件后填这里(右键 Copy Reference 得到完整类路径，含 _C 后缀)
local COMPONENT_CLASS_PATH = ""
-- 复制字符串变量名(需与蓝图一致)
local REP_PROPERTY = "RepAttrData"
-- (可选)组件上的实体 id 字段名
local ENTITY_ID_FIELD = "EntityId"

---@type table<any, any> entityId → actor(服务端)
local entityActors = {}
---@type table<any, table<string,string>> entityId → {key→valueStr}(服务端累计 blob)
local blobs = {}
---@type fun(entityId:any, key:string, value:string)[] 客户端订阅者
local handlers = {}
---@type table<any, table<string,string>> entityId → {key→valueStr}(客户端最新值)
local clientValues = {}
-- 组件类(惰性加载缓存)
local compClassCache = nil

--- 惰性加载组件类
---@return any|nil
local function compClass()
    if compClassCache == nil and COMPONENT_CLASS_PATH ~= "" and UE ~= nil then
        compClassCache = UE.LoadClass(COMPONENT_CLASS_PATH)
    end
    return compClassCache
end

--- actor → 属性复制组件；链路任一步失败返回 nil
---@param actor any
---@return any|nil
local function resolveComponent(actor)
    if actor == nil or UGCActorComponentUtility == nil then
        return nil
    end
    local cls = compClass()
    if cls == nil then
        return nil
    end
    local comps = UGCActorComponentUtility.GetComponentsByClass(actor, cls)
    if comps == nil then
        return nil
    end
    return comps[1]
end

--- {key→val} → "k1=v1;k2=v2"
---@param map table<string,string>
---@return string
local function serializeBlob(map)
    local parts = {}
    for k, v in pairs(map) do
        parts[#parts + 1] = k .. "=" .. v
    end
    return table.concat(parts, ";")
end

--- "k1=v1;k2=v2" → {key→val}
---@param s string|nil
---@return table<string,string>
local function parseBlob(s)
    local map = {}
    if s == nil or s == "" then
        return map
    end
    for pair in string.gmatch(s, "[^;]+") do
        local k, v = string.match(pair, "^(.-)=(.*)$")
        if k ~= nil then
            map[k] = v
        end
    end
    return map
end

--- 把实体当前 blob 写入组件并触发复制
---@param entityId any
local function flush(entityId)
    local comp = resolveComponent(entityActors[entityId])
    if comp == nil then
        return
    end
    comp[REP_PROPERTY] = serializeBlob(blobs[entityId] or {})
    if UnrealNetwork ~= nil then
        UnrealNetwork.RepLazyProperty(comp, REP_PROPERTY)
    end
end

--------------------------------------------------------------------------------
-- 实体注册
--------------------------------------------------------------------------------

---@param entityId any
---@param actor any
function OasisSync.register(entityId, actor)
    entityActors[entityId] = actor
end

---@param entityId any
function OasisSync.unregister(entityId)
    entityActors[entityId] = nil
    blobs[entityId] = nil
end

--------------------------------------------------------------------------------
-- 服务端：推送
--------------------------------------------------------------------------------

---@param entityId any
---@param key string
---@param value string
function OasisSync.push(entityId, key, value)
    local map = blobs[entityId]
    if map == nil then
        map = {}
        blobs[entityId] = map
    end
    map[key] = value
    flush(entityId)
end

---@param entityId any
---@param values table<string,string>
function OasisSync.pushAll(entityId, values)
    local map = blobs[entityId]
    if map == nil then
        map = {}
        blobs[entityId] = map
    end
    for k, v in pairs(values) do
        map[k] = v
    end
    flush(entityId)
end

--------------------------------------------------------------------------------
-- 客户端：订阅 / 读取 / 接收
--------------------------------------------------------------------------------

---@param handler fun(entityId:any, key:string, value:string)
function OasisSync.subscribe(handler)
    handlers[#handlers + 1] = handler
end

---@param entityId any
---@param key string
---@return string|nil
function OasisSync.getValue(entityId, key)
    local m = clientValues[entityId]
    return m and m[key] or nil
end

--- 从组件解析实体 id：优先组件 EntityId 字段，否则 owner → uid
---@param comp any
---@return any|nil
local function entityIdOfComponent(comp)
    local id = comp[ENTITY_ID_FIELD]
    if id ~= nil then
        return id
    end
    if UGCActorComponentUtility ~= nil and UGCGameSystem ~= nil then
        local owner = UGCActorComponentUtility.GetOwner(comp)
        if owner ~= nil then
            return UGCGameSystem.GetUIDByPlayerPawn(owner)
                or UGCGameSystem.GetUIDByPlayerController(owner)
        end
    end
    return nil
end

--- 客户端组件 OnRep_RepAttrData 调进来：解析整包并触发订阅
---@param comp any 属性复制组件
function OasisSync.dispatchFromComponent(comp)
    if comp == nil then
        return
    end
    local entityId = entityIdOfComponent(comp)
    local map = parseBlob(comp[REP_PROPERTY])
    clientValues[entityId] = map
    for i = 1, #handlers do
        for k, v in pairs(map) do
            handlers[i](entityId, k, v)
        end
    end
end

return OasisSync
