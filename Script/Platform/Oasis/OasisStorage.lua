---
--- OasisStorage —— Storage 能力的绿洲实现（平台相关,移植时替换）
---
--- 角色：把存档读写落到绿洲 UGCPlayerStateSystem 上。
---       这是**唯一**出现 UGCPlayerStateSystem 的存档文件。
---
--- 接口契约(StorageImpl)：read(uid)->table|nil / write(uid, data)
---
--- 注意(沿用绿洲限制)：单玩家存档 256KB 上限;发结算数据后再 write 会丢档。

---@class StorageImpl
---@class OasisStorage : StorageImpl
local OasisStorage = {}

--- 读取整张存档表
---@param uid number 玩家 UID
---@return table|nil data 存档表(无则 nil,由上层兜底为空表)
function OasisStorage.read(uid)
    return UGCPlayerStateSystem.GetPlayerArchiveData(uid)
end

--- 写入整张存档表
---@param uid number 玩家 UID
---@param data table 存档表
function OasisStorage.write(uid, data)
    UGCPlayerStateSystem.SavePlayerArchiveData(uid, data)
end

return OasisStorage
