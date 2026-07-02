---
--- IOCTest —— IOC 容器自测脚本（纯断言，无第三方测试框架）
---
--- 运行：在项目根目录（SiroFramework）执行
---   lua Script/Test/IOCTest.lua
--- 或用 luajit。脚本会自动把项目根加入 package.path，可从任意目录运行。
---
--- 覆盖：链式声明 / LoadConfig 批量 / 懒构造 / 单例同一性 / 瞬态差异 /
---       三层依赖装配 / 菱形依赖不误报 / 循环依赖报错 / 重名拒绝 /
---       HasBean / RemoveBean / 出错后容器仍可用
---

--------------------------------------------------------------------------------
-- 引导：把项目根加入 package.path，使 require("Script.Core...") 可解析
--------------------------------------------------------------------------------
do
    local entry = (arg and arg[0]) or ""
    -- 从脚本路径反推项目根（去掉 Script/Test/IOCTest.lua 这段后缀）
    local root = entry:match("^(.-)Script[/\\]Test[/\\]")
    if root and root ~= "" then
        package.path = package.path .. ";" .. root .. "?.lua"
    end
    package.path = package.path .. ";./?.lua"
end

local IOC = require("Script.Core.IOC.IOC")
local Descriptor = require("Script.Core.IOC.Descriptor")

--------------------------------------------------------------------------------
-- 极简断言器
--------------------------------------------------------------------------------
local Pass, Fail = 0, 0

---@param Name string 用例名
---@param Cond boolean 断言条件
---@param Detail string|nil 失败时补充信息
local function Check(Name, Cond, Detail)
    if Cond then
        Pass = Pass + 1
        print(string.format("  [PASS] %s", Name))
    else
        Fail = Fail + 1
        print(string.format("  [FAIL] %s  %s", Name, Detail or ""))
    end
end

---@param Name string 用例名
---@param Actual any 实际值
---@param Expected any 期望值
local function CheckEq(Name, Actual, Expected)
    Check(Name, Actual == Expected,
        string.format("(期望 %s, 实得 %s)", tostring(Expected), tostring(Actual)))
end

--------------------------------------------------------------------------------
-- 1. RegisterBean + GetBean + 重名拒绝
--------------------------------------------------------------------------------
print("== 1. RegisterBean / GetBean / 重名 ==")
do
    local c = IOC.new()
    c:RegisterBean("Conf", { v = 1 })
    CheckEq("RegisterBean 后能取回", c:GetBean("Conf").v, 1)

    c:RegisterBean("Conf", { v = 2 }) -- 重名应被拒绝（打印 Warn）
    CheckEq("重名注册被拒绝, 保留原值", c:GetBean("Conf").v, 1)

    CheckEq("未注册的 Bean 解析为 nil", c:GetBean("Nope"), nil)
end

--------------------------------------------------------------------------------
-- 2. 懒实例化 + 单例同一性
--------------------------------------------------------------------------------
print("== 2. 懒构造 / 单例 ==")
do
    local c = IOC.new()
    local Calls = 0
    c:RegisterSingleton("Lazy", function()
        Calls = Calls + 1
        return {}
    end)
    CheckEq("注册时工厂未被调用", Calls, 0)

    local s1 = c:Resolve("Lazy")
    CheckEq("首次解析构造一次", Calls, 1)

    local s2 = c:Resolve("Lazy")
    CheckEq("单例二次解析不再构造", Calls, 1)
    Check("单例两次解析为同一实例", s1 == s2)
end

--------------------------------------------------------------------------------
-- 3. 瞬态生命周期
--------------------------------------------------------------------------------
print("== 3. 瞬态 ==")
do
    local c = IOC.new()
    local Calls = 0
    c:RegisterTransient("T", function()
        Calls = Calls + 1
        return {}
    end)
    local t1 = c:Resolve("T")
    local t2 = c:Resolve("T")
    Check("瞬态两次解析为不同实例", t1 ~= t2)
    CheckEq("瞬态每次解析都构造", Calls, 2)
end

--------------------------------------------------------------------------------
-- 4. 三层依赖自动装配
--------------------------------------------------------------------------------
print("== 4. 三层依赖装配 ==")
do
    local c = IOC.new()
    c:RegisterSingleton("C", function() return { name = "C" } end)
    c:RegisterSingleton("B", function(depC) return { name = "B", c = depC } end, { "C" })
    c:RegisterSingleton("A", function(depB) return { name = "A", b = depB } end, { "B" })

    local a = c:Resolve("A")
    CheckEq("A 注入到 B", a.b.name, "B")
    CheckEq("B 注入到 C", a.b.c.name, "C")
end

--------------------------------------------------------------------------------
-- 5. 菱形依赖：共享单例，不误报为环
--------------------------------------------------------------------------------
print("== 5. 菱形依赖 ==")
do
    local c = IOC.new()
    c:RegisterSingleton("D", function() return {} end)
    c:RegisterSingleton("B", function(d) return { d = d } end, { "D" })
    c:RegisterSingleton("C", function(d) return { d = d } end, { "D" })
    c:RegisterSingleton("A", function(b, cc) return { b = b, c = cc } end, { "B", "C" })

    local a = c:Resolve("A")
    Check("菱形依赖不误报为环", a ~= nil)
    Check("共享依赖 D 为同一单例实例", a.b.d == a.c.d)
end

--------------------------------------------------------------------------------
-- 6. 循环依赖：抛错 + 链路信息 + 出错后栈清空且仍可用
--------------------------------------------------------------------------------
print("== 6. 循环依赖 ==")
do
    local c = IOC.new()
    c:RegisterSingleton("A", function(b) return { b = b } end, { "B" })
    c:RegisterSingleton("B", function(a) return { a = a } end, { "A" })

    local ok, err = pcall(function() return c:Resolve("A") end)
    Check("循环依赖应抛错", not ok)
    Check("错误信息含依赖链 A → B → A",
        (not ok) and type(err) == "string" and err:find("A → B → A", 1, true) ~= nil,
        tostring(err))
    CheckEq("出错后 Resolving 栈已清空", #c.Resolving, 0)

    c:RegisterSingleton("Healthy", function() return { ok = true } end)
    Check("出错后容器仍可正常解析", c:Resolve("Healthy").ok == true)
end

--------------------------------------------------------------------------------
-- 7. 链式 Descriptor + LoadConfig 批量声明式配置
--------------------------------------------------------------------------------
print("== 7. Descriptor 链式 + LoadConfig ==")
do
    local c = IOC.new()
    c:LoadConfig({
        Descriptor.new("Logger")
            :Factory(function() return { kind = "logger" } end)
            :Singleton(),
        Descriptor.new("Repo")
            :Factory(function(log) return { kind = "repo", log = log } end)
            :Singleton()
            :DependsOn("Logger"),
    })
    local repo = c:Resolve("Repo")
    CheckEq("LoadConfig 注册成功", repo.kind, "repo")
    CheckEq("链式声明的依赖被装配", repo.log.kind, "logger")
end

--------------------------------------------------------------------------------
-- 8. HasBean / RemoveBean
--------------------------------------------------------------------------------
print("== 8. HasBean / RemoveBean ==")
do
    local c = IOC.new()
    c:RegisterBean("X", {})
    Check("HasBean 命中已注册", c:HasBean("X"))

    c:RemoveBean("X")
    Check("移除后 HasBean 为假", not c:HasBean("X"))
    CheckEq("移除后解析为 nil", c:Resolve("X"), nil)

    c:RemoveBean("Ghost") -- 不存在，打印 Warn，不应崩溃
    Check("移除不存在的 Bean 不报错", true)
end

--------------------------------------------------------------------------------
-- 9. 容器隔离：两个 IOC.new() 互不影响
--------------------------------------------------------------------------------
print("== 9. 容器隔离 ==")
do
    local c1 = IOC.new()
    local c2 = IOC.new()
    c1:RegisterBean("Only1", {})
    Check("c1 注册不泄漏到 c2", not c2:HasBean("Only1"))
end

--------------------------------------------------------------------------------
-- 9b. 命名注入（:Inject，按名取、顺序无关、参数恒为 1）
--------------------------------------------------------------------------------
print("== 9b. 命名注入 ==")
do
    local c = IOC.new()
    c:RegisterSingleton("Dep1", function() return { tag = "d1" } end)
    c:RegisterSingleton("Dep2", function() return { tag = "d2" } end)
    c:Register(Descriptor.new("Svc")
        :Factory(function(deps) return { a = deps.first, b = deps.second } end)
        :DependenceInject({ first = "Dep1", second = "Dep2" }))

    local svc = c:Resolve("Svc")
    CheckEq("命名注入：deps.first 装配正确", svc.a.tag, "d1")
    CheckEq("命名注入：deps.second 装配正确", svc.b.tag, "d2")
    Check("命名注入：Validate 通过", pcall(function() c:Validate() end))

    -- 命名注入的缺失依赖也能被 Validate 查出
    local c2 = IOC.new()
    c2:Register(Descriptor.new("Bad")
        :Factory(function(deps) end)
        :DependenceInject({ x = "Nope" }))
    local ok, err = pcall(function() c2:Validate() end)
    Check("命名注入：缺失依赖被 Validate 查出", not ok)
    Check("报错含缺失项 Nope", (not ok) and type(err) == "string" and err:find("Nope", 1, true) ~= nil)
end

--------------------------------------------------------------------------------
-- 10. Validate 依赖校验
--------------------------------------------------------------------------------
print("== 10. Validate 依赖校验 ==")
do
    -- 正常图：校验通过
    local c = IOC.new()
    c:RegisterSingleton("A", function(b) return { b = b } end, { "B" })
    c:RegisterSingleton("B", function() return {} end)
    Check("完整依赖图 Validate 通过", pcall(function() c:Validate() end))

    -- 缺失依赖：A 依赖未注册的 B
    local c2 = IOC.new()
    c2:RegisterSingleton("A", function(b) return { b = b } end, { "Missing" })
    local ok, err = pcall(function() c2:Validate() end)
    Check("缺失依赖 Validate 报错", not ok)
    Check("报错含缺失项名", (not ok) and type(err) == "string" and err:find("Missing", 1, true) ~= nil)

    -- 循环依赖：A<->B，启动期即检出（不需构造）
    local c3 = IOC.new()
    c3:RegisterSingleton("A", function(b) return {} end, { "B" })
    c3:RegisterSingleton("B", function(a) return {} end, { "A" })
    Check("循环依赖 Validate 报错", not pcall(function() c3:Validate() end))

    -- 环闭合在中间节点：A -> B -> C -> B（B、C 互依，经 A 进入）
    local c4 = IOC.new()
    c4:RegisterSingleton("A", function(b) return {} end, { "B" })
    c4:RegisterSingleton("B", function(c) return {} end, { "C" })
    c4:RegisterSingleton("C", function(b) return {} end, { "B" })
    local okV, errV = pcall(function() c4:Validate() end)
    Check("中间节点成环 Validate 报错", not okV)
    -- 链路起点受遍历顺序影响，B↔C 环的两种旋转都接受
    Check("中间环链路体现 B↔C 成环",
        (not okV) and type(errV) == "string"
        and (errV:find("B → C → B", 1, true) ~= nil or errV:find("C → B → C", 1, true) ~= nil))

    -- 运行期 Resolve 同样能检出中间环
    local okR, errR = pcall(function() c4:Resolve("A") end)
    Check("中间节点成环 Resolve 报错", not okR)
    Check("Resolve 环链路含 A → B → C → B",
        (not okR) and type(errR) == "string" and errR:find("A → B → C → B", 1, true) ~= nil)
end

--------------------------------------------------------------------------------
-- 11. CreateScope 作用域
--------------------------------------------------------------------------------
print("== 11. CreateScope 作用域 ==")
do
    local root = IOC.new()
    root:RegisterSingleton("Shared", function() return { tag = "root-shared" } end)

    local scope = root:CreateScope()
    scope:RegisterSingleton("Local", function(shared) return { shared = shared } end, { "Shared" })

    -- 子作用域能解析自身 Bean，且其依赖回退到父级共享单例
    local localBean = scope:Resolve("Local")
    CheckEq("作用域 Bean 的父级依赖被装配", localBean.shared.tag, "root-shared")
    Check("作用域内能解析父级 Bean", scope:Resolve("Shared") ~= nil)
    Check("父级单例跨作用域同一实例", root:Resolve("Shared") == scope:Resolve("Shared"))

    -- 作用域私有 Bean 不泄漏到父
    Check("父容器看不到作用域私有 Bean", not root:HasBean("Local"))

    -- Dispose 后作用域清空，父不受影响
    scope:Dispose()
    Check("Dispose 后作用域私有 Bean 消失", not scope.Registry:ContainsKey("Local"))
    Check("Dispose 不影响父容器", root:HasBean("Shared"))
end

--------------------------------------------------------------------------------
-- 11b. Dispose -> OnDispose 清理副作用（模块退订事件）
--------------------------------------------------------------------------------
print("== 11b. Dispose -> OnDispose 清理 ==")
do
    local EventCenter = require("Script.Core.Event.EventCenter")
    local root = IOC.new()
    local center = EventCenter.new()
    center:Define("Tick", EventCenter.Kind.Notify)
    root:RegisterBean("Center", center) -- 核心层共享，跨 Scope 长存

    local scope = root:CreateScope()
    local hits = 0
    -- 模块：订阅共享 EventCenter（owner=self），OnDispose 退订
    scope:Register(Descriptor.new("Mod")
        :Factory(function(deps)
            local mod = { c = deps.c }
            mod.OnDispose = function(s) s.c:OffOwner(s) end
            deps.c:On("Tick", function() hits = hits + 1 end, mod)
            return mod
        end)
        :DependenceInject({ c = "Center" }))

    scope:Resolve("Mod")
    center:Emit("Tick")
    CheckEq("Dispose 前事件触发模块", hits, 1)

    scope:Dispose() -- 应回调 Mod:OnDispose -> OffOwner(self)
    center:Emit("Tick")
    CheckEq("Dispose 后死模块不再被触发", hits, 1)
    Check("共享 EventCenter 上该 owner 已无订阅", not center:HasHandler("Tick"))
end

--------------------------------------------------------------------------------
-- 汇总
--------------------------------------------------------------------------------
print(string.format("\n==== IOC 自测结果: %d 通过, %d 失败 ====", Pass, Fail))
if Fail > 0 and os and os.exit then
    os.exit(1)
end
