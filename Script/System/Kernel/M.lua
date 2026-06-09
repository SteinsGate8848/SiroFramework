---
--- M —— 框架依赖容器（单一访问点）
---
--- 角色：把所有"高频跨边界依赖"集中导出,业务/Blueprint 通过 M.Xxx 访问。
--- 目的：
---   - 业务层零字符串字面量：原 `require("Script.x.y.Z")` 改为 `M.Z`
---   - IDE 友好：常量字段访问支持补全/跳转/typo 报警
---   - 重构友好：文件移动只改本表一处,业务无感知
---
--- 架构(三层)：
---   System/        平台无关服务(NetSystem/LogSystem/...)与内核(Module/M)、工具(Class/Collections)
---   Platform/Api/  平台能力抽象(Network/Console/Storage/Inventory/Widget)
---   Platform/Oasis 绿洲实现;启动时由 OasisBind 绑定到 Api(见下方第一行)
---
--- 用法：
---   local M = require("Script.System.Kernel.M")
---   local Module = M.Module
---   local Log    = M.LogSystem   -- 新名;旧名 M.Log 仍可用(别名)
---
--- 新增依赖：在对应分区加一行 `M.Xxx = require("...")` + 补 ---@field。
---
---@class M
---@field class             fun(name:string, super?:table):table 类工厂
---@field Dictionary        Dictionary 字典集合
---@field ArrayList         ArrayList 数组集合
---@field Queue             Queue 队列
---@field Stack             Stack 栈
---@field BigNumber         BigNumber 大数值类型(尾数+指数)
---@field EventSystem       EventSystem 本地事件总线
---@field LogSystem         LogSystem 日志
---@field Formula           Formula 配置公式引擎(load 编译+缓存+沙箱)
---@field AttributeSystem   AttributeSystem 属性系统(大数值/公式驱动/同步)
---@field AttributeLoader   AttributeLoader 属性来源装载通用组件(schema 无关)
---@field NetSystem         NetSystem 网络协议层
---@field ArchiveSystem     ArchiveSystem 玩家存档
---@field BackpackSystem    BackpackSystem 背包查询
---@field UISystem          UISystem UI 模块基类
---@field GameEvents        GameEvents 游戏事件名常量表
---@field Config            Config 配置表读取能力(平台无关)
---@field Sync              Sync 属性同步能力(register 接线用,平台无关)
---@field Module            Module 模块基类
---@field ModuleManager     ModuleManager 模块管理器
---@field DelegateBridge    DelegateBridge 委托桥(引擎委托→EventSystem)
---@field EngineEventBridge EngineEventBridge 引擎事件桥
---@field Log               LogSystem 【别名】= LogSystem
---@field EventBus          EventSystem 【别名】= EventSystem
---@field Net               NetSystem 【别名】= NetSystem
---@field SaveModule        ArchiveSystem 【别名】= ArchiveSystem
---@field BackpackModule    BackpackSystem 【别名】= BackpackSystem
---@field UIModule          UISystem 【别名】= UISystem

local M = {}

-- ── Utils（纯无关基础设施）──────────────────────────────────────
M.class      = require("Script.System.Utils.Class")
M.Dictionary = require("Script.System.Utils.Collections.Dictionary")
M.ArrayList  = require("Script.System.Utils.Collections.ArrayList")
M.Queue      = require("Script.System.Utils.Collections.Queue")
M.Stack      = require("Script.System.Utils.Collections.Stack")
M.BigNumber  = require("Script.System.Utils.BigNumber")

-- ── System（平台无关服务）──────────────────────────────────────
M.EventSystem    = require("Script.System.EventSystem")
M.LogSystem      = require("Script.System.LogSystem")
M.Formula        = require("Script.System.Attribute.Formula")
M.AttributeSystem = require("Script.System.Attribute.AttributeSystem")
M.AttributeLoader = require("Script.System.Attribute.AttributeLoader")
M.NetSystem      = require("Script.System.NetSystem")
M.ArchiveSystem  = require("Script.System.ArchiveSystem")
M.BackpackSystem = require("Script.System.BackpackSystem")
M.UISystem       = require("Script.System.UISystem")
M.GameEvents     = require("Script.System.GameEvents")

-- ── Platform 能力（无 System 包装的直用能力）─────────────────────
M.Config = require("Script.Platform.Api.Config")
M.Sync   = require("Script.Platform.Api.Sync")

-- ── Kernel ─────────────────────────────────────────────────────
M.Module        = require("Script.System.Kernel.Module")
M.ModuleManager = require("Script.System.Kernel.ModuleManager")

-- ── Event 桥（引擎事件接入）────────────────────────────────────
M.DelegateBridge    = require("Script.System.Event.DelegateBridge")
M.EngineEventBridge = require("Script.System.Event.EngineEventBridge")

-- ── 旧键名别名（向后兼容;新代码请用上面的新名）──────────────────
M.Log            = M.LogSystem
M.EventBus       = M.EventSystem
M.Net            = M.NetSystem
M.SaveModule     = M.ArchiveSystem
M.BackpackModule = M.BackpackSystem
M.UIModule       = M.UISystem

return M
