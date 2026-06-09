---
--- Player —— 玩家身份与状态能力（平台无关抽象，类比 Unity 的玩家访问层）
---
--- 角色：定义"按 UID 解析玩家对象(Controller/Pawn/State/Key) + 生命周期状态 +
---       队伍 + 传送 + 通用属性读写"的抽象。本身不碰引擎。
---       uid→各引擎对象的解析链、引擎方法调用全在实现(OasisPlayer)里。
---
--- 端：getPawn/getState/getKey/getTeamId/getAttribute 多为 [S+C]；
---     getController/teleport/setAttribute 等写操作或按 UID 取 Controller 仅 [S]。
---     具体端见各函数注解(沿用绿洲限制)。
---
--- 与其它能力分工：
---   Player(本文件)           = 玩家对象解析与基础状态(平台相关:绿洲 UGCGameSystem 等)
---   Inventory/Storage/Widget = 背包/存档/UI 各自的能力面
---
--- ⚠ 通用属性(getAttribute/setAttribute) 的 attrType 是**引擎属性枚举**——
---   这是本端口唯一会把引擎概念透出给调用方的地方。业务若要平台无关,应在上层
---   领域对象里把常用属性(血量/速度)包成语义方法,而非到处直接传枚举。

---@class Player
local Player = {}

---@type PlayerImpl|nil
local impl = nil

--- 取实现,未绑定则报错
---@return PlayerImpl
local function need()
    if impl == nil then
        error("[Player] 未绑定平台实现,请在启动时调 Player.bind(OasisPlayer)", 3)
    end
    return impl
end

--- 绑定平台实现(启动时调用一次)
---@param implementation PlayerImpl 平台实现(如 OasisPlayer)
function Player.bind(implementation)
    impl = implementation
end

--------------------------------------------------------------------------------
-- 身份解析（uid → 引擎对象 / 反查）
--------------------------------------------------------------------------------

--- 按 UID 取 PlayerController([S]：仅服务端能取任意玩家)
---@param uid number|string 玩家 UID
---@return any|nil controller 无效返回 nil
function Player.getController(uid)
    return need().getController(uid)
end

--- 按 UID 取 PlayerPawn([S+C]：客户端也能取敌人 Pawn)
---@param uid number|string
---@return any|nil pawn 无效返回 nil
function Player.getPawn(uid)
    return need().getPawn(uid)
end

--- 按 UID 取 PlayerState([S+C]：客户端仅得队友)
---@param uid number|string
---@return any|nil state 无效返回 nil
function Player.getState(uid)
    return need().getState(uid)
end

--- 按 UID 取 PlayerKey([S+C])
---@param uid number|string
---@return number playerKey 无效返回 -1
function Player.getPlayerKey(uid)
    return need().getPlayerKey(uid)
end

--- 反查：按 Controller 取 UID([S+C])
---@param controller any 玩家 Controller
---@return number|nil uid
function Player.getUid(controller)
    return need().getUid(controller)
end

--- 取全部 PlayerController([S+C]：客户端仅得自己)
---@return any[] controllers 取不到返回空表
function Player.getAllControllers()
    return need().getAllControllers()
end

--- 取全部在场 UID([S+C])
---@return number[] uids 取不到返回空表
function Player.getAllUids()
    return need().getAllUids()
end

--- 取玩家数量([S+C])
---@param ignoreAI boolean 是否忽略 AI
---@return number count
function Player.getCount(ignoreAI)
    return need().getCount(ignoreAI)
end

--------------------------------------------------------------------------------
-- 生命周期 / 队伍
--------------------------------------------------------------------------------

--- 该 UID 当前是否在线且 Controller 有效([S] 可靠)
---@param uid number|string
---@return boolean
function Player.isOnline(uid)
    return need().isOnline(uid)
end

--- 是否存活([S])
---@param uid number|string
---@return boolean
function Player.isAlive(uid)
    return need().isAlive(uid)
end

--- 是否已主动退出(非断线)([S])
---@param uid number|string
---@return boolean
function Player.isExited(uid)
    return need().isExited(uid)
end

--- 取队伍 ID([S+C])
---@param uid number|string
---@return number teamId 无效返回 -1
function Player.getTeamId(uid)
    return need().getTeamId(uid)
end

--------------------------------------------------------------------------------
-- 位移
--------------------------------------------------------------------------------

--- 传送到坐标([S])
---@param uid number|string
---@param x number
---@param y number
---@param z number
---@return boolean ok 玩家不可解析返回 false
function Player.teleport(uid, x, y, z)
    return need().teleport(uid, x, y, z)
end

--------------------------------------------------------------------------------
-- 通用属性（attrType 为引擎属性枚举，见文件头 ⚠ 注）
--------------------------------------------------------------------------------

--- 读通用属性值([S+C])
---@param uid number|string
---@param attrType any 引擎属性枚举(如 UGCNativeGameAttributeType.*)
---@return number value 不可解析返回 0
function Player.getAttribute(uid, attrType)
    return need().getAttribute(uid, attrType)
end

--- 读通用属性最大值([S+C])
---@param uid number|string
---@param attrType any 引擎属性枚举
---@return number value 不可解析返回 0
function Player.getAttributeMax(uid, attrType)
    return need().getAttributeMax(uid, attrType)
end

--- 写通用属性值([S]：自动同步客户端)
---@param uid number|string
---@param attrType any 引擎属性枚举
---@param value number 目标值
---@return boolean ok
function Player.setAttribute(uid, attrType, value)
    return need().setAttribute(uid, attrType, value)
end

--- 服务端累加通用属性值([S]：自动同步客户端)
---@param uid number|string
---@param attrType any 引擎属性枚举
---@param value number 增量
---@return boolean ok
function Player.addAttribute(uid, attrType, value)
    return need().addAttribute(uid, attrType, value)
end

return Player
