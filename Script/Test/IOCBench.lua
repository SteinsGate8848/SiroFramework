---
--- IOCBench —— IOC 容器性能测试
---
--- 约束：注册一律使用 Descriptor 链式声明 + IOC:Register（不使用 RegisterBean/
---       RegisterFactory 等便捷糖）。
---
--- 运行：在项目根目录（SiroFramework）执行
---   lua Script/Test/IOCBench.lua
---
--- 说明：基准期间会静默 Log（Log.print 置空），以排除 string.format + 控制台 I/O
---       的干扰，只测容器自身逻辑。耗时用 os.clock()（CPU 时间）。
---

--------------------------------------------------------------------------------
-- 引导：把项目根加入 package.path
--------------------------------------------------------------------------------
do
    local entry = (arg and arg[0]) or ""
    local root = entry:match("^(.-)Script[/\\]Test[/\\]")
    if root and root ~= "" then
        package.path = package.path .. ";" .. root .. "?.lua"
    end
    package.path = package.path .. ";./?.lua"
end

local IOC = require("Script.Core.IOC.IOC")
local Descriptor = require("Script.Core.IOC.Descriptor")
local Log = require("Script.Core.Log.Log")

-- 静默日志：排除 I/O 干扰
Log.print = function() end

--------------------------------------------------------------------------------
-- 规模参数（按机器性能可调）
--------------------------------------------------------------------------------
local REG_N = 20000      -- 注册 / 冷解析 的 Bean 数量
local WARM_ITERS = 2000000 -- 热解析（单例缓存命中）迭代
local TRANS_ITERS = 500000 -- 瞬态解析迭代
local CHAIN_ITERS = 100000 -- 依赖链解析迭代

local clock = os.clock

--- 计时并打印一行结果
---@param Name string 用例名
---@param Iters number 迭代次数
---@param Fn fun(i:number) 被测闭包
local function Bench(Name, Iters, Fn)
    collectgarbage("collect")
    local T0 = clock()
    for i = 1, Iters do
        Fn(i)
    end
    local Dt = clock() - T0
    if Dt <= 0 then
        print(string.format("  %-30s %9d 次   耗时过短, 请增大迭代次数", Name, Iters))
        return
    end
    print(string.format("  %-30s %9d 次  %8.2f ms  %9.1f ns/op  %13.0f ops/s",
        Name, Iters, Dt * 1000, Dt / Iters * 1e9, Iters / Dt))
end

print(string.format("==== IOC 性能测试 (%s) ====", _VERSION))
print(string.format("规模: REG_N=%d  WARM=%d  TRANS=%d  CHAIN=%d\n",
    REG_N, WARM_ITERS, TRANS_ITERS, CHAIN_ITERS))

-- 预生成名称，避免在热循环里做字符串拼接干扰测量
local Names = {}
for i = 1, REG_N do
    Names[i] = "Bean" .. i
end

--------------------------------------------------------------------------------
-- 1. 注册阶段（仅 Descriptor 方式）
--------------------------------------------------------------------------------
print("== 1. 注册 ==")

local Descs = {}
Bench("构造 Descriptor(链式)", REG_N, function(i)
    Descs[i] = Descriptor.new(Names[i])
        :Factory(function() return {} end)
        :Singleton()
end)

local Container = IOC.new()
Bench("Register 写入容器", REG_N, function(i)
    Container:Register(Descs[i])
end)

--------------------------------------------------------------------------------
-- 2. 解析阶段
--------------------------------------------------------------------------------
print("== 2. 解析 ==")

Bench("冷解析(单例首次构造)", REG_N, function(i)
    Container:Resolve(Names[i])
end)

Bench("热解析(单例缓存命中)", WARM_ITERS, function()
    Container:Resolve("Bean1")
end)

local TransContainer = IOC.new()
TransContainer:Register(
    Descriptor.new("Tr"):Factory(function() return {} end):Transient())
Bench("瞬态解析(每次构造)", TRANS_ITERS, function()
    TransContainer:Resolve("Tr")
end)

--------------------------------------------------------------------------------
-- 3. 依赖链解析（展示随深度的扩展性）
--------------------------------------------------------------------------------
print("== 3. 依赖链(瞬态, 每次重新装配) ==")

--- 构造一条 depth 层的瞬态依赖链 C1->C2->...->Cn
---@param Depth number 链深度
---@return IOC container
local function BuildChain(Depth)
    local C = IOC.new()
    for i = 1, Depth do
        local D = Descriptor.new("C" .. i):Transient()
        if i < Depth then
            D:Factory(function(NextDep) return { next = NextDep } end):DependsOn("C" .. (i + 1))
        else
            D:Factory(function() return {} end)
        end
        C:Register(D)
    end
    return C
end

for _, Depth in ipairs({ 5, 10, 20, 40 }) do
    local C = BuildChain(Depth)
    Bench(string.format("依赖链 depth=%d", Depth), CHAIN_ITERS, function()
        C:Resolve("C1")
    end)
end

--------------------------------------------------------------------------------
-- 4. 内存占用
--------------------------------------------------------------------------------
print("== 4. 内存 ==")
do
    collectgarbage("collect")
    local Before = collectgarbage("count")
    local MemContainer = IOC.new()
    for i = 1, REG_N do
        MemContainer:Register(
            Descriptor.new("M" .. i):Factory(function() return {} end):Singleton())
    end
    collectgarbage("collect")
    local After = collectgarbage("count")
    local KB = After - Before
    print(string.format("  注册 %d 个单例描述符: 约 %.1f KB  (%.0f bytes/bean)",
        REG_N, KB, KB * 1024 / REG_N))
end

print("\n==== 测试完成 ====")
