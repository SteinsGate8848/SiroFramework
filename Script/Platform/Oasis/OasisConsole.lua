---
--- OasisConsole —— Console 能力的绿洲实现（平台相关,移植时替换）
---
--- 角色：把日志输出落到绿洲的 `ugcprint`(无则回退标准 print)。
---       这是**唯一**出现 ugcprint 的日志文件。移植 = 写个 UnityConsole 实现 write 即可。
---
--- 接口契约(ConsoleImpl)：write(line)

---@class ConsoleImpl
---@class OasisConsole : ConsoleImpl
local OasisConsole = {}

--- 输出一行字符串(优先 ugcprint,无则标准 print)
---@param line string 已格式化的整行
function OasisConsole.write(line)
    if ugcprint then
        ugcprint(line)
    else
        print(line)
    end
end

return OasisConsole
