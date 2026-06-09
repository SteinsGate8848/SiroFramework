---
--- Formula —— 配置公式引擎（load 编译 + 缓存 + 沙箱）
---
--- 风格：单例模块，零引擎依赖。遵循 lt-tree 注解/分段规范。
--- 定位：属性系统的计算内核。把配置表里的公式字符串编译成可复用函数并缓存，
---       以运行期上下文(ctx)求值。所有算术走 BigNumber(大数值)。
---
--- ─── 设计(对应既定决策) ────────────────────────────────────────────────
---   全公式驱动：每个属性/技能数值都是一条配置公式串。
---   编译缓存  ：load 出的函数对象按"公式串"缓存，同串只编译一次。
---   仅算术    ：公式只含 + - * / ^ 与 max/min/abs/floor，无随机、无条件分支。
---   大数值    ：ctx 里的变量是 BigNumber，运算符重载使公式直接写 `atk*2+str`。
---
--- ─── 沙箱 ───────────────────────────────────────────────────────────────
---   chunk 的 _ENV 是一张 proxy：__index 只解析 ① 数学助手(max/min/abs/floor)
---   ② 当前 ctx 的变量/访问器；其余(os/io/require/load/_G)一律解析为 nil，
---   配合 load 的 "t" 模式(禁字节码)，配置写错或越权只会求值报错，炸不出沙箱。
---   ⚠ 公式作者是开发者(配置表)，非玩家；不防死循环这类 DoS。
---
--- ─── 上下文(ctx) ───────────────────────────────────────────────────────
---   ctx 是 name→value 的表，由 AttributeSystem 组装：
---     变量    ：源聚合值/基础值/已算属性，均为 BigNumber，如 baseAtk、level
---     访问器  ：跨实体函数，如 me("atk")、target("def")、ally("heal")
---   公式示例："me('atk') * (1 - target('def') / 100)"
---
--- 用法：
---   local Formula = require("Script.System.Attribute.Formula")
---   local fn = Formula.compile("baseAtk * (1 + level / 10)")
---   local v  = fn({ baseAtk = BN.fromNumber(50), level = BN.fromNumber(20) })
---   -- 或一步：Formula.evaluate(expr, ctx)

local BigNumber = require("Script.System.Utils.BigNumber")

---@class Formula
local Formula = {}

-- 公式串 → 已编译求值函数 的缓存
---@type table<string, fun(ctx:table):BigNumber>
local cache = {}

-- 沙箱内可用的数学助手(大数版)
local HELPERS = {
    max   = BigNumber.max,
    min   = BigNumber.min,
    abs   = BigNumber.abs,
    floor = BigNumber.floor,
}

--- 编译一条公式为可复用函数(按公式串缓存，同串只编译一次)
---@param expr string 公式字符串(算术表达式)
---@return fun(ctx:table):BigNumber fn 传入 ctx 求值，返回 BigNumber
function Formula.compile(expr)
    if type(expr) ~= "string" then
        error("[Formula] expr 必须是字符串", 2)
    end
    local cached = cache[expr]
    if cached ~= nil then
        return cached
    end

    -- 每条公式独享一份 env/proxy；__ctx 在求值前注入。
    -- 同串递归求值会覆写 __ctx，故属性自引用环必须由 AttributeSystem 拦截。
    local env = {}
    local proxy = setmetatable({}, {
        __index = function(_, key)
            local helper = HELPERS[key]
            if helper ~= nil then
                return helper
            end
            local ctx = env.__ctx
            if ctx ~= nil then
                return ctx[key]
            end
            return nil
        end,
    })

    local chunk, err = load("return " .. expr, "=formula", "t", proxy)
    if chunk == nil then
        error("[Formula] 编译失败: " .. expr .. " -> " .. tostring(err), 2)
    end

    local fn = function(ctx)
        env.__ctx = ctx
        local ok, res = pcall(chunk)
        env.__ctx = nil
        if not ok then
            error("[Formula] 求值失败: " .. expr .. " -> " .. tostring(res), 2)
        end
        -- 统一输出 BigNumber(常量公式可能返回原生 number)
        return BigNumber.coerce(res)
    end

    cache[expr] = fn
    return fn
end

--- 编译并立即以 ctx 求值
---@param expr string 公式字符串
---@param ctx table name→value 上下文(变量为 BigNumber，访问器为函数)
---@return BigNumber
function Formula.evaluate(expr, ctx)
    return Formula.compile(expr)(ctx)
end

--- 清空编译缓存(一般仅热重载配置时用)
function Formula.clearCache()
    cache = {}
end

return Formula
