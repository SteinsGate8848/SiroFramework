---
--- LogSystem —— 纯 Lua 日志层（带 Table / 集合类美化打印）
---
--- 风格：单例模块，遵循 Core 校验/注解/分段规范。
--- 定位：Core 基建，零引擎依赖（可移植）。输出经一个**可替换的 sink**，
---       默认自动选用全局 `ugcprint`（绿洲环境），否则回退到标准 `print`——
---       因此本文件不 require 任何引擎 API，搬到普通 Lua 工程也能跑。
---
--- 能力：
---   - 分级：DEBUG / INFO / WARN / ERROR，按 SetLevel 过滤（默认 INFO，DEBUG 被抑制）。
---   - 变参：LogSystem.Info("[Tag]", x, tbl, ...)，每个非字符串参数自动序列化。
---   - 美化打印：嵌套 table、数组、以及本项目集合类（ArrayList/Dictionary/Queue/Stack）
---     与任意 class() 实例（按 __cname 识别），带缩进、循环引用保护、深度限制。
---   - 对 userdata（引擎 UObject 等）只取 tostring，绝不递归，避免误触引擎对象。
---
--- 用法：
---   local LogSystem = require("Script.System.LogSystem")
---   LogSystem.Info("[Bootstrap] 注册模块", moduleName)
---   LogSystem.Debug("[EventBus] payload =", payload)   -- payload 为 table 时自动展开
---   print(LogSystem.Dump(someDictionary))              -- 单独取序列化字符串

local Console = require("Script.Platform.Api.Console")

---@class LogSystem
local LogSystem = {}

--------------------------------------------------------------------------------
-- 常量 / 模块内状态
--------------------------------------------------------------------------------

--- 日志级别
---@enum LogLevel
LogSystem.Level = {
    DEBUG = 1,
    INFO  = 2,
    WARN  = 3,
    ERROR = 4,
}

local LEVEL_TAG = { [1] = "DEBUG", [2] = "INFO", [3] = "WARN", [4] = "ERROR" }

-- 序列化默认参数
local MAX_DEPTH = 6
local INDENT    = "  "

-- 当前最小输出级别（低于此级别的被抑制）
local _minLevel = LogSystem.Level.INFO

-- 自定义输出 sink；nil 表示走 Console 抽象(平台无关,由平台实现决定最终去向)
---@type fun(line:string)|nil
local _sink = nil

--- 输出一行：自定义 sink 优先,否则走 Console 抽象(平台无关)
---@param line string 已格式化的整行
local function output(line)
    if _sink then
        _sink(line)
    else
        Console.write(line)
    end
end

--------------------------------------------------------------------------------
-- 配置
--------------------------------------------------------------------------------

--- 设置最小输出级别（低于此级别的日志被抑制）
---@param level LogLevel 目标级别（必须是 LogSystem.Level 之一）
function LogSystem.SetLevel(level)
    if type(level) ~= "number" or LEVEL_TAG[level] == nil then
        error("[LogSystem:SetLevel] level 必须是 LogSystem.Level 之一", 2)
    end
    _minLevel = level
end

--- 自定义输出 sink；传 nil 恢复默认解析
---@param fn fun(line:string)|nil 接收已格式化整行字符串的函数
function LogSystem.SetSink(fn)
    if fn ~= nil and type(fn) ~= "function" then
        error("[LogSystem:SetSink] sink 必须是函数或 nil", 2)
    end
    _sink = fn
end

--------------------------------------------------------------------------------
-- 序列化（Table / 集合类 / class 实例美化）
--------------------------------------------------------------------------------

--- 数组型 table 判定：键恰为 1..n 连续整数
---@param t table 待判定的 table
---@return number|boolean 数组长度 n（>0）或 false（非数组）
local function isArray(t)
    local n = 0
    for k in pairs(t) do
        if type(k) ~= "number" or k % 1 ~= 0 or k <= 0 then
            return false
        end
        if k > n then n = k end
    end
    for i = 1, n do
        if t[i] == nil then return false end
    end
    return n
end

--- 标量转可读字符串
--- ★ 字符串加引号便于与数字/布尔区分；userdata 仅 tostring，绝不递归
---@param v any 任意非 table 的值
---@return string s 可读字符串
local function scalar(v)
    local tv = type(v)
    if tv == "string" then
        return string.format("%q", v)
    elseif tv == "number" or tv == "boolean" or tv == "nil" then
        return tostring(v)
    elseif tv == "function" then
        return "<function>"
    elseif tv == "userdata" then
        local ok, s = pcall(tostring, v)
        return "<userdata:" .. (ok and s or "?") .. ">"
    elseif tv == "thread" then
        return "<thread>"
    end
    return tostring(v)
end

local serializeValue -- 前置声明（递归）

--- 序列化映射体（已知非数组），返回多行字符串
---@param t table 待序列化的映射
---@param depth number 当前深度
---@param seen table 已访问 table 集合（防循环）
---@param pad string 外层缩进
---@param padInner string 内层缩进
---@return string s 序列化结果
local function serializeMap(t, depth, seen, pad, padInner)
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    if #keys == 0 then
        return "{}"
    end
    local parts = {}
    for _, k in ipairs(keys) do
        parts[#parts + 1] = string.format("%s%s = %s", padInner, tostring(k),
            serializeValue(t[k], depth + 1, seen))
    end
    return "{\n" .. table.concat(parts, ",\n") .. "\n" .. pad .. "}"
end

--- 序列化数组体（元素 1..n），返回多行字符串
---@param t table 待序列化的数组体
---@param n number 数组元素个数
---@param depth number 当前深度
---@param seen table 已访问 table 集合（防循环）
---@param pad string 外层缩进
---@param padInner string 内层缩进
---@return string s 序列化结果
local function serializeArray(t, n, depth, seen, pad, padInner)
    if n == 0 then
        return "[]"
    end
    local parts = {}
    for i = 1, n do
        parts[#parts + 1] = padInner .. serializeValue(t[i], depth + 1, seen)
    end
    return "[\n" .. table.concat(parts, ",\n") .. "\n" .. pad .. "]"
end

--- 递归序列化任意值（处理深度限制、循环引用、class 实例识别）
---@param v any 待序列化的值
---@param depth number 当前深度
---@param seen table 已访问 table 集合（防循环）
---@return string s 序列化结果
serializeValue = function(v, depth, seen)
    if type(v) ~= "table" then
        return scalar(v)
    end
    if seen[v] then
        return "<recursion>"
    end
    if depth >= MAX_DEPTH then
        return "{...}"
    end
    seen[v] = true

    local pad      = string.rep(INDENT, depth)
    local padInner = string.rep(INDENT, depth + 1)

    -- 识别 class() 实例：元表上带 __cname
    local mt = getmetatable(v)
    local cname = mt and rawget(mt, "__cname")

    local result
    if cname == "ArrayList" or cname == "Queue" or cname == "Stack" then
        -- 集合：底层数据存于 .datas（数组语义）
        local datas = rawget(v, "datas") or {}
        local n = rawget(v, "len") or #datas
        result = string.format("%s%s", cname, serializeArray(datas, n, depth, seen, pad, padInner))
    elseif cname == "Dictionary" then
        -- 字典：底层数据存于 .datas（映射语义）
        local datas = rawget(v, "datas") or {}
        result = string.format("%s%s", cname, serializeMap(datas, depth, seen, pad, padInner))
    elseif cname then
        -- 通用 class 实例：展开实例字段（方法在元表上，不会被 pairs 到）
        result = string.format("%s%s", cname, serializeMap(v, depth, seen, pad, padInner))
    else
        -- 普通 table：数组优先
        local n = isArray(v)
        if n then
            result = serializeArray(v, n, depth, seen, pad, padInner)
        else
            result = serializeMap(v, depth, seen, pad, padInner)
        end
    end

    seen[v] = nil
    return result
end

--- 把任意值序列化为可读字符串（公开；可单独使用）
---@param v any 待序列化的值
---@return string s 序列化结果
function LogSystem.Dump(v)
    return serializeValue(v, 0, {})
end

--------------------------------------------------------------------------------
-- 输出
--------------------------------------------------------------------------------

--- 把一个日志参数转为字符串：字符串原样，其它走序列化
---@param v any 任意日志参数
---@return string s 字符串化结果
local function argToString(v)
    if type(v) == "string" then
        return v
    end
    return LogSystem.Dump(v)
end

--- 内部统一输出：拼接参数并交给 sink
---@param level LogLevel 当前日志级别
---@param ... any 待拼接的参数
local function emit(level, ...)
    if level < _minLevel then
        return
    end
    local n = select("#", ...)
    local parts = {}
    for i = 1, n do
        parts[i] = argToString((select(i, ...)))
    end
    local line = string.format("[%s] %s", LEVEL_TAG[level], table.concat(parts, " "))
    output(line)
end

--- DEBUG 级日志（默认被抑制，SetLevel(LogSystem.Level.DEBUG) 后可见）
---@param ... any 待输出的参数（非字符串将自动序列化）
function LogSystem.Debug(...) emit(LogSystem.Level.DEBUG, ...) end

--- INFO 级日志
---@param ... any 待输出的参数（非字符串将自动序列化）
function LogSystem.Info(...) emit(LogSystem.Level.INFO, ...) end

--- WARN 级日志
---@param ... any 待输出的参数（非字符串将自动序列化）
function LogSystem.Warn(...) emit(LogSystem.Level.WARN, ...) end

--- ERROR 级日志
---@param ... any 待输出的参数（非字符串将自动序列化）
function LogSystem.Error(...) emit(LogSystem.Level.ERROR, ...) end

return LogSystem
