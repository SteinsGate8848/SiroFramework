---
--- Condition —— 条件分支 DSL（声明即执行）
---
--- 风格：class 化模块，遵循 Core 注解/分段规范。
--- 定位：Core 基建，零引擎依赖。把命令式 if/else 写成可读的链式分支：
---       When(条件):Then(成立时做):Else(否则做)
---
--- 设计要点（为"新人也能读懂"服务）：
---   - When 直接吃布尔，取反在调用处自行 not，不需要 Inverse 之类的翻转开关
---   - Then/Else 接收无参闭包，所需上下文由闭包自行捕获，无需手动传 self/参数
---   - 声明即执行：Then/Else 在条件匹配时当场运行，没有需要记得调用的 Exec/Run
---   - 每次 When 都是独立实例，无共享状态，天然可重入/可嵌套
---   - 分支动作用 pcall 兜底，单个分支出错不会带崩主流程（记 Log:Error）
---
--- 用法：
---   Condition.When(not registry:ContainsKey(name))
---       :Then(function() registry:Add(name, value) end)
---       :Else(function() Log:Warn("已存在 %s", name) end)
---

---@class Condition 条件分支链：When 给条件，Then/Else 给分支动作，声明即执行
---@field _cond boolean 条件结果（已归一化为 true/false）
---@field new fun(condition:boolean):Condition
local Condition = require("Script.Core.Class")("Condition")
local Log = require("Script.Core.Log.Log")

--- 构造函数（一般通过 Condition.When 进入）
---@param condition boolean 条件
function Condition:ctor(condition)
    self._cond = condition and true or false
end

--- 入口：给定一个布尔条件，开启一条分支链
---@param condition boolean 条件（需要取反请在调用处自行 not）
---@return Condition chain 分支链
function Condition.When(condition)
    return Condition.new(condition)
end

--- 安全执行分支动作：pcall 兜底，出错记日志而不抛出
---@param action fun() 分支动作闭包
local function SafeExec(action)
    if type(action) ~= "function" then
        return
    end
    local ok, err = pcall(action)
    if not ok then
        Log:Error("Condition 分支执行出错: %s", err)
    end
end

--- 条件成立时，立即执行 action
---@param action fun() 动作闭包
---@return Condition self
function Condition:Then(action)
    if self._cond then
        SafeExec(action)
    end
    return self
end

--- 条件不成立时，立即执行 action
---@param action fun() 动作闭包
---@return Condition self
function Condition:Else(action)
    if not self._cond then
        SafeExec(action)
    end
    return self
end

return Condition
