---
--- OasisPlayer —— Player 能力的绿洲实现（平台相关,移植时替换）
---
--- 角色：把玩家身份解析/状态查询落到绿洲全局库上：
---   身份：UGCGameSystem(UID↔Controller/Pawn/State/Key、全员、人数)
---   状态：UGCPlayerStateSystem(IsAlive/IsExit/GetTeamID,均按 PlayerKey)
---   位移：UGCPlayerControllerSystem.TeleportTo(按 Controller)
---   属性：UGCAttributeSystem(按 Pawn 作为 AttributeOwner)
--- 这是**唯一**出现上述绿洲玩家相关全局库的文件。
---
--- 接口契约(PlayerImpl)：见各函数；全部 nil 安全(解析失败返回 nil/0/-1/false/{})。

---@class PlayerImpl
---@class OasisPlayer : PlayerImpl
local OasisPlayer = {}

--- uid 规范化为 number；非法返回 nil
---@param uid number|string
---@return number|nil
local function toUid(uid)
    return tonumber(uid)
end

--------------------------------------------------------------------------------
-- 身份解析
--------------------------------------------------------------------------------

---@param uid number|string
---@return any|nil
function OasisPlayer.getController(uid)
    local n = toUid(uid)
    if n == nil or UGCGameSystem == nil then return nil end
    return UGCGameSystem.GetPlayerControllerByUID(n)
end

---@param uid number|string
---@return any|nil
function OasisPlayer.getPawn(uid)
    local n = toUid(uid)
    if n == nil or UGCGameSystem == nil then return nil end
    return UGCGameSystem.GetPlayerPawnByUID(n)
end

---@param uid number|string
---@return any|nil
function OasisPlayer.getState(uid)
    local n = toUid(uid)
    if n == nil or UGCGameSystem == nil then return nil end
    return UGCGameSystem.GetPlayerStateByUID(n)
end

---@param uid number|string
---@return number
function OasisPlayer.getPlayerKey(uid)
    local n = toUid(uid)
    if n == nil or UGCGameSystem == nil then return -1 end
    return UGCGameSystem.GetPlayerKeyByUID(n) or -1
end

---@param controller any
---@return number|nil
function OasisPlayer.getUid(controller)
    if controller == nil or UGCGameSystem == nil then return nil end
    return UGCGameSystem.GetUIDByPlayerController(controller)
end

---@return any[]
function OasisPlayer.getAllControllers()
    if UGCGameSystem == nil then return {} end
    return UGCGameSystem.GetAllPlayerController() or {}
end

---@return number[]
function OasisPlayer.getAllUids()
    if UGCGameSystem == nil then return {} end
    return UGCGameSystem.GetAllUID() or {}
end

---@param ignoreAI boolean
---@return number
function OasisPlayer.getCount(ignoreAI)
    if UGCGameSystem == nil then return 0 end
    return UGCGameSystem.GetPlayerNum(ignoreAI) or 0
end

--------------------------------------------------------------------------------
-- 生命周期 / 队伍
--------------------------------------------------------------------------------

---@param uid number|string
---@return boolean
function OasisPlayer.isOnline(uid)
    local pc = OasisPlayer.getController(uid)
    if pc == nil then return false end
    if UE ~= nil and UE.IsValid ~= nil then
        return UE.IsValid(pc) == true
    end
    return true
end

---@param uid number|string
---@return boolean
function OasisPlayer.isAlive(uid)
    if UGCPlayerStateSystem == nil then return false end
    local key = OasisPlayer.getPlayerKey(uid)
    if key == -1 then return false end
    return UGCPlayerStateSystem.IsAlive(key) == true
end

---@param uid number|string
---@return boolean
function OasisPlayer.isExited(uid)
    if UGCPlayerStateSystem == nil then return false end
    local key = OasisPlayer.getPlayerKey(uid)
    if key == -1 then return false end
    return UGCPlayerStateSystem.IsExit(key) == true
end

---@param uid number|string
---@return number
function OasisPlayer.getTeamId(uid)
    if UGCPlayerStateSystem == nil then return -1 end
    local key = OasisPlayer.getPlayerKey(uid)
    if key == -1 then return -1 end
    return UGCPlayerStateSystem.GetTeamID(key) or -1
end

--------------------------------------------------------------------------------
-- 位移
--------------------------------------------------------------------------------

---@param uid number|string
---@param x number
---@param y number
---@param z number
---@return boolean
function OasisPlayer.teleport(uid, x, y, z)
    local pc = OasisPlayer.getController(uid)
    if pc == nil or UGCPlayerControllerSystem == nil then return false end
    UGCPlayerControllerSystem.TeleportTo(pc, x, y, z)
    return true
end

--------------------------------------------------------------------------------
-- 通用属性（按 Pawn 作为 AttributeOwner）
--------------------------------------------------------------------------------

---@param uid number|string
---@param attrType any
---@return number
function OasisPlayer.getAttribute(uid, attrType)
    local pawn = OasisPlayer.getPawn(uid)
    if pawn == nil or attrType == nil or UGCAttributeSystem == nil then
        return 0
    end
    return UGCAttributeSystem.GetGameAttributeValue(pawn, attrType) or 0
end

---@param uid number|string
---@param attrType any
---@return number
function OasisPlayer.getAttributeMax(uid, attrType)
    local pawn = OasisPlayer.getPawn(uid)
    if pawn == nil or attrType == nil or UGCAttributeSystem == nil then
        return 0
    end
    return UGCAttributeSystem.GetGameAttributeValueMax(pawn, attrType) or 0
end

---@param uid number|string
---@param attrType any
---@param value number
---@return boolean
function OasisPlayer.setAttribute(uid, attrType, value)
    local pawn = OasisPlayer.getPawn(uid)
    if pawn == nil or attrType == nil or type(value) ~= "number" then
        return false
    end
    if UGCAttributeSystem == nil then return false end
    UGCAttributeSystem.SetGameAttributeValue(pawn, attrType, value)
    return true
end

---@param uid number|string
---@param attrType any
---@param value number
---@return boolean
function OasisPlayer.addAttribute(uid, attrType, value)
    local pawn = OasisPlayer.getPawn(uid)
    if pawn == nil or attrType == nil or type(value) ~= "number" then
        return false
    end
    if UGCAttributeSystem == nil then return false end
    UGCAttributeSystem.AddGameAttributeValue(pawn, attrType, value)
    return true
end

return OasisPlayer
