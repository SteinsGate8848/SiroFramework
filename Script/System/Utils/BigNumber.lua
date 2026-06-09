---
--- BigNumber —— 大数值类型（尾数+指数，break_infinity 风格）
---
--- 风格：class 化值类型，运算符重载。遵循 lt-tree 注解/分段规范。
--- 定位：System 基建，零引擎依赖。供属性系统做大数值计算与字符串序列化。
---
--- ─── 为什么需要它 ───────────────────────────────────────────────────────
---   Lua 的 number 是 double，超过 ~9e15(2^53) 即丢精度。放置/数值膨胀类
---   动辄 1e100 起步，必须自研大数：内部存 尾数 m(1<=|m|<10 或 0) + 指数 e(整数)，
---   有效精度约 15 位，量级可达 ~1e(1e308)。
---
--- ─── 表示与序列化 ───────────────────────────────────────────────────────
---   m: 规范化尾数(double)，符号即数值符号    e: 指数(整数值 double)
---   toString() → 规范字符串 "1.23e45"(服务端/传输/存档用，精确还原)
---   abbr()     → 带单位缩写(客户端显示用，可传自定义后缀表)
---
--- ─── 精度契约(重要) ────────────────────────────────────────────────────
---   有效精度 ≈ 15 位十进制(double 尾数上限)，与 break_infinity 等同。
---   加减时两操作数量级相差 ≤16 个数量级 → 小值被完整保留且 IEEE 正确舍入；
---   相差 >16 → 小值被丢弃(那几位塞不进 double 尾数)。这是"尾数+指数"的固有
---   权衡，非 bug：游戏公式里相加的项量级相近，丢弃的永远是相对噪声(1e30 + 5)。
---   若确需 >15 位精度，需改用 double-double 尾数(~31 位)或任意精度。
---
--- ─── 运算符重载(load 公式可直接用 + - * / ^ < <= ==) ───────────────────
---   元方法会把另一操作数(number/string)自动 coerce 成 BigNumber，
---   故配置公式里写 `atk * 2 + str` 无需为大数做任何特殊处理。
---
--- 用法：
---   local BN = require("Script.System.Utils.BigNumber")
---   local a = BN.fromString("1.5e30")
---   local b = a * 2 + 1000          -- 运算符直接用
---   print(b:toString())             -- "3e30"
---   archive = b:toString()          -- 存档/同步：字符串
---   local c = BN.fromString(archive)-- 读回

local class = require("Script.System.Utils.Class")

local floor = math.floor
local abs   = math.abs
local log   = math.log

--- 以 10 为底的对数
---@param x number
---@return number
local function log10(x)
    return log(x, 10)
end

---@class BigNumber 大数值；尾数 m + 指数 e
---@field m number 规范化尾数(1<=|m|<10 或 0)
---@field e number 指数(整数值)
---@field new fun(m?:number, e?:number):BigNumber 由尾数/指数构造(自动规范化)
local BigNumber = class("BigNumber")

--- 规范化：调整 m 到 [1,10)，把多余量级并入 e；0 统一为 m=0,e=0
---@param b BigNumber
---@return BigNumber b 原对象(已规范化)
local function normalize(b)
    if b.m == 0 then
        b.e = 0
        return b
    end
    local d = floor(log10(abs(b.m)))
    b.m = b.m / (10 ^ d)
    b.e = b.e + d
    -- 浮点误差兜底：确保严格落在 [1,10)
    if abs(b.m) >= 10 then
        b.m = b.m / 10
        b.e = b.e + 1
    elseif abs(b.m) < 1 then
        b.m = b.m * 10
        b.e = b.e - 1
    end
    return b
end

--- 构造函数：传入原始尾数/指数后规范化
---@param m number|nil 尾数(默认 0)
---@param e number|nil 指数(默认 0)
function BigNumber:ctor(m, e)
    self.m = m or 0
    self.e = e or 0
    normalize(self)
end

--------------------------------------------------------------------------------
-- 构造器 / 转换
--------------------------------------------------------------------------------

--- 由原生 number 构造(规范化吸收量级，支持任意 double)
---@param n number
---@return BigNumber
function BigNumber.fromNumber(n)
    return BigNumber.new(n, 0)
end

--- 由字符串构造：接受 "1.23e45" 规范式，或普通数字串
---@param s string
---@return BigNumber
function BigNumber.fromString(s)
    local mantStr, expStr = string.match(s, "^%s*([^eE]+)[eE](.+)%s*$")
    if mantStr ~= nil then
        return BigNumber.new(tonumber(mantStr), tonumber(expStr))
    end
    local n = tonumber(s)
    if n == nil then
        error("[BigNumber] 无法解析字符串: " .. tostring(s), 2)
    end
    return BigNumber.new(n, 0)
end

--- 把任意输入(BigNumber/number/string)归一为 BigNumber；供元方法吸收操作数
---@param x BigNumber|number|string
---@return BigNumber
local function coerce(x)
    if getmetatable(x) == BigNumber then
        return x
    end
    local t = type(x)
    if t == "number" then
        return BigNumber.new(x, 0)
    end
    if t == "string" then
        return BigNumber.fromString(x)
    end
    error("[BigNumber] 无法转换为 BigNumber: " .. tostring(x), 2)
end

BigNumber.coerce = coerce

--- 转回原生 number(量级过大时可能溢出为 inf，仅作显示/插值兜底)
---@return number
function BigNumber:toNumber()
    return self.m * (10 ^ self.e)
end

--- 是否为 0
---@return boolean
function BigNumber:isZero()
    return self.m == 0
end

--- 克隆
---@return BigNumber
function BigNumber:clone()
    return BigNumber.new(self.m, self.e)
end

--------------------------------------------------------------------------------
-- 序列化 / 显示
--------------------------------------------------------------------------------

--- 规范字符串(服务端/传输/存档用，可精确还原)
---@return string
function BigNumber:toString()
    if self.m == 0 then
        return "0"
    end
    return string.format("%.15ge%.0f", self.m, self.e)
end

--- 带单位缩写(客户端显示用)；小数量级直接出整数，否则按千进位取后缀
---@param suffixes string[]|nil 后缀表(下标 1=千,2=百万... 缺省回退科学计数)
---@param frac number|nil 小数位(默认 2)
---@return string
function BigNumber:abbr(suffixes, frac)
    if self.m == 0 then
        return "0"
    end
    frac = frac or 2
    if self.e < 3 then
        return string.format("%.0f", self:toNumber())
    end
    local group  = floor(self.e / 3)
    local within = self.e - (group * 3)
    local mant   = self.m * (10 ^ within)
    local suffix = suffixes and suffixes[group]
    if suffix == nil then
        suffix = string.format("e%.0f", self.e)
        mant   = self.m
    end
    return string.format("%." .. frac .. "f%s", mant, suffix)
end

--------------------------------------------------------------------------------
-- 算术(均返回新实例，不改操作数)
--------------------------------------------------------------------------------

--- 加
---@param a BigNumber|number|string
---@param b BigNumber|number|string
---@return BigNumber
function BigNumber.__add(a, b)
    a, b = coerce(a), coerce(b)
    if a.m == 0 then return b:clone() end
    if b.m == 0 then return a:clone() end
    if a.e < b.e then
        a, b = b, a
    end
    local diff = a.e - b.e
    if diff > 16 then
        return a:clone()
    end
    return BigNumber.new(a.m + b.m / (10 ^ diff), a.e)
end

--- 取负
---@param a BigNumber
---@return BigNumber
function BigNumber.__unm(a)
    return BigNumber.new(-a.m, a.e)
end

--- 减
---@param a BigNumber|number|string
---@param b BigNumber|number|string
---@return BigNumber
function BigNumber.__sub(a, b)
    a, b = coerce(a), coerce(b)
    return a + (-b)
end

--- 乘
---@param a BigNumber|number|string
---@param b BigNumber|number|string
---@return BigNumber
function BigNumber.__mul(a, b)
    a, b = coerce(a), coerce(b)
    return BigNumber.new(a.m * b.m, a.e + b.e)
end

--- 除
---@param a BigNumber|number|string
---@param b BigNumber|number|string
---@return BigNumber
function BigNumber.__div(a, b)
    a, b = coerce(a), coerce(b)
    if b.m == 0 then
        error("[BigNumber] 除以 0", 2)
    end
    return BigNumber.new(a.m / b.m, a.e - b.e)
end

--- 幂(指数 n 为普通 number)：用对数避免尾数溢出
---@param a BigNumber|number|string
---@param n number 指数
---@return BigNumber
function BigNumber.__pow(a, n)
    a = coerce(a)
    if a.m == 0 then
        return BigNumber.new(0, 0)
    end
    local sign = 1
    if a.m < 0 then
        -- 负底数仅整数幂有意义，取符号后按正底数算
        if n % 1 == 0 and n % 2 ~= 0 then
            sign = -1
        end
    end
    local lv   = (log10(abs(a.m)) + a.e) * n
    local newE = floor(lv)
    local newM = (10 ^ (lv - newE)) * sign
    return BigNumber.new(newM, newE)
end

--------------------------------------------------------------------------------
-- 比较
--------------------------------------------------------------------------------

--- 三态比较：a<b 返回 -1，a==b 返回 0，a>b 返回 1
---@param a BigNumber
---@param b BigNumber
---@return number
local function cmp(a, b)
    local sa = (a.m > 0 and 1) or (a.m < 0 and -1) or 0
    local sb = (b.m > 0 and 1) or (b.m < 0 and -1) or 0
    if sa ~= sb then
        return (sa < sb) and -1 or 1
    end
    if sa == 0 then
        return 0
    end
    if a.e ~= b.e then
        local bigger = (a.e > b.e)
        if sa > 0 then
            return bigger and 1 or -1
        end
        return bigger and -1 or 1
    end
    if a.m > b.m then return 1 end
    if a.m < b.m then return -1 end
    return 0
end

--- 等于(仅两个 BigNumber 间触发)
---@param a BigNumber
---@param b BigNumber
---@return boolean
function BigNumber.__eq(a, b)
    return cmp(a, b) == 0
end

--- 小于
---@param a BigNumber|number|string
---@param b BigNumber|number|string
---@return boolean
function BigNumber.__lt(a, b)
    return cmp(coerce(a), coerce(b)) < 0
end

--- 小于等于
---@param a BigNumber|number|string
---@param b BigNumber|number|string
---@return boolean
function BigNumber.__le(a, b)
    return cmp(coerce(a), coerce(b)) <= 0
end

--- tostring 元方法(Log.Dump / print 用规范式)
---@param a BigNumber
---@return string
function BigNumber.__tostring(a)
    return a:toString()
end

--------------------------------------------------------------------------------
-- 静态工具(供公式沙箱注入：min/max/abs/floor 的大数版)
--------------------------------------------------------------------------------

--- 较大者
---@param a BigNumber|number|string
---@param b BigNumber|number|string
---@return BigNumber
function BigNumber.max(a, b)
    a, b = coerce(a), coerce(b)
    return (cmp(a, b) >= 0) and a or b
end

--- 较小者
---@param a BigNumber|number|string
---@param b BigNumber|number|string
---@return BigNumber
function BigNumber.min(a, b)
    a, b = coerce(a), coerce(b)
    return (cmp(a, b) <= 0) and a or b
end

--- 绝对值
---@param a BigNumber|number|string
---@return BigNumber
function BigNumber.abs(a)
    a = coerce(a)
    return BigNumber.new(abs(a.m), a.e)
end

--- 向下取整(量级 >=16 时本身即整数，原样返回)
---@param a BigNumber|number|string
---@return BigNumber
function BigNumber.floor(a)
    a = coerce(a)
    if a.e >= 16 or a.m == 0 then
        return a:clone()
    end
    return BigNumber.fromNumber(floor(a:toNumber()))
end

-- 常量
BigNumber.ZERO = BigNumber.new(0, 0)
BigNumber.ONE  = BigNumber.new(1, 0)

return BigNumber
