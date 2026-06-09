---
--- UISystem —— UI 模块基类（平台无关大脑）
---
--- 角色：提供 UI 预制体路径拼接、可见性切换、**按名登记的控件生命周期**等通用入口;
---       具体界面继承本类实现。所有引擎控件操作委托给 Platform.Api.Widget
---       (由 OasisWidget 落到 UMG)。
---
--- 平台无关验证：本文件只 require Class + Dictionary + Widget(抽象),无任何 UE./UWidget。
---
--- ─── 控件登记表（省去业务手动置 nil）────────────────────────────────────
---   LoadUIBySlot 创建控件后,自动以 Name 登记到 self.tWidgets。业务无需自己持有引用:
---     self:LoadUIBySlot(pc, "Shop", "ShopPanel", 10)   -- 创建并登记
---     self:GetUI("ShopPanel")                          -- 随时按名取回
---     self:DestroyUI("ShopPanel")                      -- 销毁并自动从登记表移除
---     self:DestroyAll()                                -- 退出时一键清场
---   销毁即从表中删除,引用随之释放,GC 可回收——业务不再需要 self.xxx = nil。

local class      = require("Script.System.Utils.Class")
local Dictionary = require("Script.System.Utils.Collections.Dictionary")
local Widget     = require("Script.Platform.Api.Widget")

---@class UISystem
---@field name string 界面名
---@field tWidgets Dictionary 控件登记表(name → widget)
---@field FullPath string 预制体根路径
local UISystem = class("UISystem")
UISystem.FullPath = "Asset/Blueprint/Prefabs/UI/"

--- 构造函数
---@param name string 界面名
function UISystem:ctor(name)
    self.name = name
    self.tWidgets = Dictionary.new("string")
end

--- 取(惰性创建)本界面的控件登记表;兼容子类未调用父类 ctor 的情况
---@return Dictionary widgets name → widget
function UISystem:widgets()
    if self.tWidgets == nil then
        self.tWidgets = Dictionary.new("string")
    end
    return self.tWidgets
end

--- 设置控件可见性
---@param widget any 目标控件
---@param visibility WidgetVisibility 语义可见性(Widget.Visibility.*)
function UISystem:SetVisibility(widget, visibility)
    Widget.setVisibility(widget, visibility)
end

--- 按相对路径加载 UI 预制体,加入视口(默认折叠),并以 Name 登记
--- 若同名控件已登记,先销毁旧的再创建,避免引用丢失导致的泄漏。
---@param controller any 拥有者 PlayerController
---@param RelativePath string UI 资源在 FullPath 下的相对子目录
---@param Name string 蓝图类名(同时作为文件名、类名与登记键)
---@param z number 视口层级(zOrder)
---@return any widget 创建的控件实例
function UISystem:LoadUIBySlot(controller, RelativePath, Name, z)
    self:DestroyUI(Name)
    local path = UISystem.FullPath .. RelativePath .. "/" .. Name .. "." .. Name .. "_C"
    local cls = Widget.loadClass(path)
    local widget = Widget.create(controller, cls)
    Widget.addToViewport(widget, z)
    Widget.setVisibility(widget, Widget.Visibility.Collapsed)
    self:widgets():Set(Name, widget)
    return widget
end

--- 按名取已登记的控件(未登记返回 nil)
---@param name string 控件名(同 LoadUIBySlot 的 Name)
---@return any|nil widget
function UISystem:GetUI(name)
    return self:widgets():Get(name)
end

--- 按名销毁控件:从视口卸载并从登记表移除(未登记则空操作)
---@param name string 控件名(同 LoadUIBySlot 的 Name)
function UISystem:DestroyUI(name)
    local widget = self:widgets():Get(name)
    if widget == nil then
        return
    end
    Widget.destroy(widget)
    self:widgets():Remove(name)
end

--- 销毁本界面登记的所有控件并清空登记表(界面退出时一键清场)
function UISystem:DestroyAll()
    self:widgets():ForEach(function(_, widget)
        Widget.destroy(widget)
    end)
    self:widgets():Clear()
end

return UISystem
