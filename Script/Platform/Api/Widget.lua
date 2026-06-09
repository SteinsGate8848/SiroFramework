---
--- Widget —— UI 控件能力（平台无关抽象,类比 Unity 的 Canvas/Graphics）
---
--- 角色：定义"加载 UI 类 / 创建控件 / 加入视口 / 设可见性"的抽象。本身不碰引擎。
---       可见性用本抽象自己的语义枚举(Visibility),由实现映射到引擎枚举(ESlateVisibility)。
---
--- 与 UISystem 的分工：
---   Widget(本文件) = 控件操作:建/挂/显隐(平台相关:UMG? 别的 UI 框架?)
---   UISystem       = UI 逻辑:路径拼接/生命周期(平台无关,调 Widget)

---@class Widget
local Widget = {}

--- 平台无关的可见性语义枚举(实现层映射到引擎枚举)
---@enum WidgetVisibility
Widget.Visibility = {
    Visible   = "visible",
    Collapsed = "collapsed",
    Hidden    = "hidden",
}

---@type WidgetImpl|nil
local impl = nil

---@return WidgetImpl
local function need()
    if impl == nil then
        error("[Widget] 未绑定平台实现,请在启动时调 Widget.bind(OasisWidget)", 3)
    end
    return impl
end

--- 绑定平台实现(启动时调用一次)
---@param implementation WidgetImpl 平台实现(如 OasisWidget)
function Widget.bind(implementation)
    impl = implementation
end

--- 按路径加载 UI 类
---@param path string 资源路径(含 _C 后缀)
---@return any class UI 类对象
function Widget.loadClass(path)
    return need().loadClass(path)
end

--- 创建控件实例
---@param controller any 拥有者 PlayerController
---@param class any UI 类对象
---@return any widget 控件实例
function Widget.create(controller, class)
    return need().create(controller, class)
end

--- 加入视口
---@param widget any 控件实例
---@param zOrder number 层级
function Widget.addToViewport(widget, zOrder)
    return need().addToViewport(widget, zOrder)
end

--- 设置可见性
---@param widget any 控件实例
---@param visibility WidgetVisibility 语义可见性(Widget.Visibility.*)
function Widget.setVisibility(widget, visibility)
    return need().setVisibility(widget, visibility)
end

--- 销毁控件实例(从视口/父级卸载,之后丢弃引用由 GC 回收)
---@param widget any 控件实例
function Widget.destroy(widget)
    return need().destroy(widget)
end

return Widget
