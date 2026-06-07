---
--- Console —— 控制台输出能力（平台无关抽象,类比 Unity 的 Debug）
---
--- 角色：定义"把一行字符串打印出去"的抽象。本身不碰引擎。
---       运行时由平台实现(OasisConsole)通过 Console.bind() 注入。
---
--- 平台无关性：未 bind 时 fallback 到 Lua 标准库 `print`(平台无关),所以即使
---            删掉 Platform/Oasis/,LogSystem 依然能输出(走 print),不会崩。
---
--- 与 LogSystem 的分工：
---   Console(本文件) = 输出管道:一行字符串往哪写(平台相关:ugcprint? 文件? 网络?)
---   LogSystem       = 日志逻辑:分级/序列化/格式化(平台无关,最终调 Console.write)

---@class Console
local Console = {}

---@type ConsoleImpl|nil 当前绑定的平台实现
local impl = nil

--- 绑定平台实现(启动时调用一次)
---@param implementation ConsoleImpl 平台实现(如 OasisConsole)
function Console.bind(implementation)
    impl = implementation
end

--- 输出一行字符串;未 bind 时回退到标准 print
---@param line string 已格式化的整行
function Console.write(line)
    if impl then
        impl.write(line)
    else
        print(line)
    end
end

return Console
