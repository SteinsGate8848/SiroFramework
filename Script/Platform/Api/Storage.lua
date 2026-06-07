---
--- Storage —— 玩家存档持久化能力（平台无关抽象,类比 Unity 的 PlayerPrefs）
---
--- 角色：定义"按 UID 整表读 / 整表写"的抽象。本身不碰引擎。
---       运行时由平台实现(OasisStorage)通过 Storage.bind() 注入。
---
--- 与 ArchiveSystem 的分工：
---   Storage(本文件) = 落盘管道:整表读写(平台相关:绿洲存档? 文件? 数据库?)
---   ArchiveSystem   = 缓存逻辑:per-UID 内存缓存/字段读写/自增(平台无关,调 Storage 落盘)

---@class Storage
local Storage = {}

---@type StorageImpl|nil
local impl = nil

--- 取实现,未绑定则报错
---@return StorageImpl
local function need()
    if impl == nil then
        error("[Storage] 未绑定平台实现,请在启动时调 Storage.bind(OasisStorage)", 3)
    end
    return impl
end

--- 绑定平台实现(启动时调用一次)
---@param implementation StorageImpl 平台实现(如 OasisStorage)
function Storage.bind(implementation)
    impl = implementation
end

--- 读取某 UID 的整张存档表
---@param uid number 玩家 UID
---@return table|nil data 存档表,无则 nil
function Storage.read(uid)
    return need().read(uid)
end

--- 写入某 UID 的整张存档表
---@param uid number 玩家 UID
---@param data table 存档表
function Storage.write(uid, data)
    return need().write(uid, data)
end

return Storage
