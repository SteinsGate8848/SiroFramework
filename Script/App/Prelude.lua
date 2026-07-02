---
--- Prelude —— 业务层全局预载（消除样板 require）
---
--- 业务 Bean 过去每个文件都要重复 5~6 行固定 require（class/Descriptor/BeanNames/...）。
--- 本文件在被 require 时把这批高频模块装进全局，业务文件直接用全局名即可，无需显式 require。
---
--- 装载时机：Bootstrap 文件头 require 本文件 —— 早于任何 Manifest 对业务模块的 require。
--- 独立跑测试（绕开 Bootstrap 直接 require 业务模块）时，测试文件需先 require 本文件。
---
--- 注意：仅收录"业务层人人都用"的模块。低频依赖仍走显式 require，保持依赖可见。
---

--- Lua OOP 基建：local Xxx = class("Xxx")
class = require("Script.Core.Class")

--- IOC 注册描述符：Xxx.Desc = Descriptor.new(...)
Descriptor = require("Script.Core.IOC.Descriptor")

--- 常用集合
Dictionary = require("Script.Core.Collections.Dictionary")
ArrayList  = require("Script.Core.Collections.ArrayList")

--- 配置项（Script/Config，按子文件夹分类）
BeanNames    = require("Script.Config.IOC.BeanNames")
AppEvents    = require("Script.Config.Event.AppEvents")
ConfigTables = require("Script.Config.Table.ConfigTables")
--日志
Log = require("Script.Core.Log.Log")
return true
