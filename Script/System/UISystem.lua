---
--- UISystem —— UI 模块基类（平台无关大脑）
---
--- 角色：提供 UI 预制体路径拼接、可见性切换等通用入口;具体界面继承本类实现。
---       所有引擎控件操作委托给 Platform.Api.Widget(由 OasisWidget 落到 UMG)。
---
--- 平台无关验证：本文件只 require Class + Widget(抽象),无任何 UE./UWidget。
---
--- ★ 修复：原 UIModule:LoadUIBySlot 引用了未定义全局 playerController/zOrder(运行时报错)。
---   现改为 controller 显式参数传入、z 用形参、并返回创建的控件。

local class  = require("Script.System.Utils.Class")
local Widget = require("Script.Platform.Api.Widget")

---@class UISystem
---@field name string 界面名
---@field FullPath string 预制体根路径
local UISystem = class("UISystem")
UISystem.FullPath = "Asset/Blueprint/Prefabs/UI/"

--- 构造函数
---@param name string 界面名
function UISystem:ctor(name)
    self.name = name
end

--- 设置控件可见性
---@param widget any 目标控件
---@param visibility WidgetVisibility 语义可见性(Widget.Visibility.*)
function UISystem:SetVisibility(widget, visibility)
    Widget.setVisibility(widget, visibility)
end

--- 按相对路径加载 UI 预制体并加入视口(默认折叠)
---@param controller any 拥有者 PlayerController
---@param RelativePath string UI 资源在 FullPath 下的相对子目录
---@param Name string 蓝图类名(同时作为文件名与类名)
---@param z number 视口层级(zOrder)
---@return any widget 创建的控件实例
function UISystem:LoadUIBySlot(controller, RelativePath, Name, z)
    local path = UISystem.FullPath .. RelativePath .. "/" .. Name .. "." .. Name .. "_C"
    local cls = Widget.loadClass(path)
    local widget = Widget.create(controller, cls)
    Widget.addToViewport(widget, z)
    Widget.setVisibility(widget, Widget.Visibility.Collapsed)
    return widget
end

return UISystem
