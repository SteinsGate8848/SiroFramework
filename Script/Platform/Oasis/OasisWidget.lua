---
--- OasisWidget —— Widget 能力的绿洲实现（平台相关,移植时替换）
---
--- 角色：把控件操作落到绿洲的 UE.LoadClass / UserWidget / ESlateVisibility 上。
---       这是**唯一**出现 UE./UserWidget/ESlateVisibility 的 UI 文件。
---       负责把抽象的 Widget.Visibility 语义枚举映射到引擎 ESlateVisibility。
---
--- 接口契约(WidgetImpl)：loadClass / create / addToViewport / setVisibility / destroy

local Widget = require("Script.Platform.Api.Widget")

---@class WidgetImpl
---@class OasisWidget : WidgetImpl
local OasisWidget = {}

-- 抽象可见性 → 引擎 ESlateVisibility 映射(惰性取,避免加载期引擎枚举未就绪)
local function slateVisibility(visibility)
    if visibility == Widget.Visibility.Visible then
        return ESlateVisibility.Visible
    elseif visibility == Widget.Visibility.Hidden then
        return ESlateVisibility.Hidden
    end
    return ESlateVisibility.Collapsed
end

--- 按路径加载 UI 类
---@param path string
---@return any class
function OasisWidget.loadClass(path)
    return UE.LoadClass(path)
end

--- 创建控件实例
---@param controller any 拥有者 PlayerController
---@param class any
---@return any widget
function OasisWidget.create(controller, class)
    return UserWidget.NewWidgetObjectBP(controller, class)
end

--- 加入视口
---@param widget any
---@param zOrder number
function OasisWidget.addToViewport(widget, zOrder)
    widget:AddToViewport(zOrder)
end

--- 设置可见性
---@param widget any
---@param visibility WidgetVisibility
function OasisWidget.setVisibility(widget, visibility)
    widget:SetVisibility(slateVisibility(visibility))
end

--- 销毁控件实例：从父级(视口)卸载;无效实例直接跳过
---@param widget any
function OasisWidget.destroy(widget)
    if widget == nil then return end
    if UE ~= nil and UE.IsValid ~= nil and not UE.IsValid(widget) then
        return
    end
    widget:RemoveFromParent()
end

return OasisWidget
