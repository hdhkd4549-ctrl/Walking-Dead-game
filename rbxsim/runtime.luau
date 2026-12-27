--!nocheck
-- rbxsim runtime: a small stand-in for the Roblox client API, enough to load and drive BrandzHub in the Luau CLI.
-- It is NOT Roblox. Datatypes, Instances, signals, a frame scheduler and a few executor functions are simulated;
-- the game world and the "server" rules live in world.luau. Nothing here proves anything about the real game.
SIM = SIM or {}
local SIM = SIM
SIM.now = 0
SIM.frame = 0
SIM.errors = {}
SIM.calls = {}       -- remote calls the client sent: { t=, remote=, method=, n= }
SIM.prints = {}
SIM.quiet = true

local realPrint = print
SIM.realPrint = realPrint
local function simLog(kind, ...)
    local parts = table.pack(...)
    for i = 1, parts.n do parts[i] = tostring(parts[i]) end
    local line = table.concat(parts, " ", 1, parts.n)
    SIM.prints[#SIM.prints + 1] = kind .. " " .. line
    if not SIM.quiet then realPrint("[" .. kind .. "] " .. line) end
end
print = function(...) simLog("print", ...) end
warn = function(...) simLog("warn", ...) end

-- ============================================================================ typeof
local realTypeof = typeof
typeof = function(v)
    if type(v) == "table" then
        local mt = getmetatable(v)
        if type(mt) == "table" and rawget(mt, "__type") then return rawget(mt, "__type") end
    end
    return realTypeof(v)
end

-- ============================================================================ datatypes
local function readonlyType(name, getters, methods, ops)
    local mt = { __type = name }
    mt.__index = function(self, k)
        local g = getters[k]
        if g then return g(self) end
        local m = methods[k]
        if m then return m end
        error(tostring(k) .. " is not a valid member of " .. name, 2)
    end
    mt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to (" .. name .. ")", 2) end
    for k, v in pairs(ops or {}) do mt[k] = v end
    return mt
end

-- Vector3
local V3mt
local function V3(x, y, z) return setmetatable({ _x = x or 0, _y = y or 0, _z = z or 0 }, V3mt) end
local function isV3(v) return type(v) == "table" and getmetatable(v) == V3mt end
V3mt = readonlyType("Vector3", {
    X = function(s) return s._x end, Y = function(s) return s._y end, Z = function(s) return s._z end,
    Magnitude = function(s) return math.sqrt(s._x * s._x + s._y * s._y + s._z * s._z) end,
    Unit = function(s)
        local m = math.sqrt(s._x * s._x + s._y * s._y + s._z * s._z)
        if m == 0 then return V3(0 / 0, 0 / 0, 0 / 0) end
        return V3(s._x / m, s._y / m, s._z / m)
    end,
}, {
    Dot = function(a, b) return a._x * b._x + a._y * b._y + a._z * b._z end,
    Cross = function(a, b) return V3(a._y * b._z - a._z * b._y, a._z * b._x - a._x * b._z, a._x * b._y - a._y * b._x) end,
    Lerp = function(a, b, t) return V3(a._x + (b._x - a._x) * t, a._y + (b._y - a._y) * t, a._z + (b._z - a._z) * t) end,
    Abs = function(a) return V3(math.abs(a._x), math.abs(a._y), math.abs(a._z)) end,
    Floor = function(a) return V3(math.floor(a._x), math.floor(a._y), math.floor(a._z)) end,
    Min = function(a, b) return V3(math.min(a._x, b._x), math.min(a._y, b._y), math.min(a._z, b._z)) end,
    Max = function(a, b) return V3(math.max(a._x, b._x), math.max(a._y, b._y), math.max(a._z, b._z)) end,
    FuzzyEq = function(a, b, e) e = e or 1e-5 return (a - b).Magnitude <= e end,
}, {
    __add = function(a, b) return V3(a._x + b._x, a._y + b._y, a._z + b._z) end,
    __sub = function(a, b) return V3(a._x - b._x, a._y - b._y, a._z - b._z) end,
    __mul = function(a, b)
        if type(a) == "number" then return V3(b._x * a, b._y * a, b._z * a) end
        if type(b) == "number" then return V3(a._x * b, a._y * b, a._z * b) end
        return V3(a._x * b._x, a._y * b._y, a._z * b._z)
    end,
    __div = function(a, b)
        if type(b) == "number" then return V3(a._x / b, a._y / b, a._z / b) end
        return V3(a._x / b._x, a._y / b._y, a._z / b._z)
    end,
    __unm = function(a) return V3(-a._x, -a._y, -a._z) end,
    __eq = function(a, b) return a._x == b._x and a._y == b._y and a._z == b._z end,
    __tostring = function(a) return string.format("%g, %g, %g", a._x, a._y, a._z) end,
})
Vector3 = { new = V3, zero = V3(0, 0, 0), one = V3(1, 1, 1), xAxis = V3(1, 0, 0), yAxis = V3(0, 1, 0), zAxis = V3(0, 0, 1) }
SIM.isV3 = isV3

-- Vector2
local V2mt
local function V2(x, y) return setmetatable({ _x = x or 0, _y = y or 0 }, V2mt) end
V2mt = readonlyType("Vector2", {
    X = function(s) return s._x end, Y = function(s) return s._y end,
    Magnitude = function(s) return math.sqrt(s._x * s._x + s._y * s._y) end,
    Unit = function(s) local m = math.sqrt(s._x * s._x + s._y * s._y) return m == 0 and V2(0 / 0, 0 / 0) or V2(s._x / m, s._y / m) end,
}, {
    Dot = function(a, b) return a._x * b._x + a._y * b._y end,
    Lerp = function(a, b, t) return V2(a._x + (b._x - a._x) * t, a._y + (b._y - a._y) * t) end,
    Cross = function(a, b) return a._x * b._y - a._y * b._x end,
}, {
    __add = function(a, b) return V2(a._x + b._x, a._y + b._y) end,
    __sub = function(a, b) return V2(a._x - b._x, a._y - b._y) end,
    __mul = function(a, b)
        if type(a) == "number" then return V2(b._x * a, b._y * a) end
        if type(b) == "number" then return V2(a._x * b, a._y * b) end
        return V2(a._x * b._x, a._y * b._y)
    end,
    __div = function(a, b) if type(b) == "number" then return V2(a._x / b, a._y / b) end return V2(a._x / b._x, a._y / b._y) end,
    __unm = function(a) return V2(-a._x, -a._y) end,
    __eq = function(a, b) return a._x == b._x and a._y == b._y end,
    __tostring = function(a) return string.format("%g, %g", a._x, a._y) end,
})
Vector2 = { new = V2, zero = V2(0, 0), one = V2(1, 1), xAxis = V2(1, 0), yAxis = V2(0, 1) }

-- CFrame: position + 3x3 rotation (row-major m[1..9])
local CFmt
local function CF(px, py, pz, m)
    return setmetatable({ _p = V3(px, py, pz), _m = m or { 1, 0, 0, 0, 1, 0, 0, 0, 1 } }, CFmt)
end
local function mulRot(a, b)
    local r = {}
    for i = 0, 2 do
        for j = 0, 2 do
            r[i * 3 + j + 1] = a[i * 3 + 1] * b[j + 1] + a[i * 3 + 2] * b[3 + j + 1] + a[i * 3 + 3] * b[6 + j + 1]
        end
    end
    return r
end
local function rotV(m, v)
    return V3(m[1] * v._x + m[2] * v._y + m[3] * v._z, m[4] * v._x + m[5] * v._y + m[6] * v._z, m[7] * v._x + m[8] * v._y + m[9] * v._z)
end
local function transpose(m) return { m[1], m[4], m[7], m[2], m[5], m[8], m[3], m[6], m[9] } end
local function lookRot(eye, target, up)
    local f = target - eye
    if f.Magnitude < 1e-9 then return { 1, 0, 0, 0, 1, 0, 0, 0, 1 } end
    f = f.Unit
    up = up or V3(0, 1, 0)
    local r = f:Cross(up)
    if r.Magnitude < 1e-6 then r = f:Cross(V3(0, 0, 1)) end
    r = r.Unit
    local u = r:Cross(f)
    -- columns: right, up, back (= -look)
    return { r._x, u._x, -f._x, r._y, u._y, -f._y, r._z, u._z, -f._z }
end
CFmt = readonlyType("CFrame", {
    Position = function(s) return s._p end, p = function(s) return s._p end,
    X = function(s) return s._p._x end, Y = function(s) return s._p._y end, Z = function(s) return s._p._z end,
    LookVector = function(s) local m = s._m return V3(-m[3], -m[6], -m[9]) end,
    RightVector = function(s) local m = s._m return V3(m[1], m[4], m[7]) end,
    UpVector = function(s) local m = s._m return V3(m[2], m[5], m[8]) end,
    XVector = function(s) local m = s._m return V3(m[1], m[4], m[7]) end,
    YVector = function(s) local m = s._m return V3(m[2], m[5], m[8]) end,
    ZVector = function(s) local m = s._m return V3(m[3], m[6], m[9]) end,
    Rotation = function(s) return CF(0, 0, 0, s._m) end,
}, {
    Inverse = function(s)
        local t = transpose(s._m)
        local p = rotV(t, -s._p)
        return CF(p._x, p._y, p._z, t)
    end,
    ToWorldSpace = function(a, b) return a * b end,
    ToObjectSpace = function(a, b) return a:Inverse() * b end,
    PointToWorldSpace = function(a, v) return a * v end,
    PointToObjectSpace = function(a, v) return a:Inverse() * v end,
    VectorToWorldSpace = function(a, v) return rotV(a._m, v) end,
    VectorToObjectSpace = function(a, v) return rotV(transpose(a._m), v) end,
    Lerp = function(a, b, t)
        local p = a._p:Lerp(b._p, t)
        return CF(p._x, p._y, p._z, t < 0.5 and a._m or b._m)
    end,
    GetComponents = function(s)
        local m = s._m
        return s._p._x, s._p._y, s._p._z, m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9]
    end,
    components = function(s) return s:GetComponents() end,
    ToEulerAnglesXYZ = function(s)
        local m = s._m
        local y = math.asin(math.clamp(m[3], -1, 1))
        return math.atan2(-m[6], m[9]), y, math.atan2(-m[2], m[1])
    end,
    ToOrientation = function(s) local x, y, z = s:ToEulerAnglesXYZ() return x, y, z end,
    FuzzyEq = function(a, b, e) return (a._p - b._p).Magnitude <= (e or 1e-5) end,
}, {
    __mul = function(a, b)
        if isV3(b) then return a._p + rotV(a._m, b) end
        local p = a._p + rotV(a._m, b._p)
        return CF(p._x, p._y, p._z, mulRot(a._m, b._m))
    end,
    __add = function(a, v) local p = a._p + v return CF(p._x, p._y, p._z, a._m) end,
    __sub = function(a, v) local p = a._p - v return CF(p._x, p._y, p._z, a._m) end,
    __eq = function(a, b)
        if a._p ~= b._p then return false end
        for i = 1, 9 do if a._m[i] ~= b._m[i] then return false end end
        return true
    end,
    __tostring = function(s) return tostring(s._p) end,
})
local function rx(a) local c, s = math.cos(a), math.sin(a) return { 1, 0, 0, 0, c, -s, 0, s, c } end
local function ry(a) local c, s = math.cos(a), math.sin(a) return { c, 0, s, 0, 1, 0, -s, 0, c } end
local function rz(a) local c, s = math.cos(a), math.sin(a) return { c, -s, 0, s, c, 0, 0, 0, 1 } end
CFrame = {
    new = function(a, b, c, ...)
        if a == nil then return CF(0, 0, 0) end
        if isV3(a) then
            if isV3(b) then return CF(a._x, a._y, a._z, lookRot(a, b)) end
            return CF(a._x, a._y, a._z)
        end
        local rest = { ... }
        if #rest == 9 then return CF(a, b, c, rest) end
        return CF(a, b, c)
    end,
    lookAt = function(eye, target, up) return CF(eye._x, eye._y, eye._z, lookRot(eye, target, up)) end,
    Angles = function(x, y, z) return CF(0, 0, 0, mulRot(mulRot(rx(x or 0), ry(y or 0)), rz(z or 0))) end,
    fromOrientation = function(x, y, z) return CF(0, 0, 0, mulRot(mulRot(ry(y or 0), rx(x or 0)), rz(z or 0))) end,
    fromAxisAngle = function(_, a) return CF(0, 0, 0, ry(a or 0)) end,
    fromMatrix = function(p, r, u, b)
        b = b or r:Cross(u)
        return CF(p._x, p._y, p._z, { r._x, u._x, b._x, r._y, u._y, b._y, r._z, u._z, b._z })
    end,
    identity = CF(0, 0, 0),
}
CFrame.fromEulerAnglesXYZ = CFrame.Angles
CFrame.fromEulerAnglesYXZ = CFrame.fromOrientation
SIM.isCF = function(v) return type(v) == "table" and getmetatable(v) == CFmt end

-- UDim / UDim2
local UDmt, UD2mt
local function UD(s, o) return setmetatable({ _s = s or 0, _o = o or 0 }, UDmt) end
UDmt = readonlyType("UDim", { Scale = function(s) return s._s end, Offset = function(s) return s._o end }, {}, {
    __add = function(a, b) return UD(a._s + b._s, a._o + b._o) end,
    __sub = function(a, b) return UD(a._s - b._s, a._o - b._o) end,
    __eq = function(a, b) return a._s == b._s and a._o == b._o end,
    __tostring = function(a) return string.format("%g, %g", a._s, a._o) end,
})
UDim = { new = UD }
local function UD2(xs, xo, ys, yo) return setmetatable({ _x = UD(xs, xo), _y = UD(ys, yo) }, UD2mt) end
UD2mt = readonlyType("UDim2", {
    X = function(s) return s._x end, Y = function(s) return s._y end, Width = function(s) return s._x end, Height = function(s) return s._y end,
}, {
    Lerp = function(a, b, t)
        return UD2(a._x._s + (b._x._s - a._x._s) * t, a._x._o + (b._x._o - a._x._o) * t, a._y._s + (b._y._s - a._y._s) * t, a._y._o + (b._y._o - a._y._o) * t)
    end,
}, {
    __add = function(a, b) return UD2(a._x._s + b._x._s, a._x._o + b._x._o, a._y._s + b._y._s, a._y._o + b._y._o) end,
    __sub = function(a, b) return UD2(a._x._s - b._x._s, a._x._o - b._x._o, a._y._s - b._y._s, a._y._o - b._y._o) end,
    __eq = function(a, b) return a._x == b._x and a._y == b._y end,
    __tostring = function(a) return "{" .. tostring(a._x) .. "}, {" .. tostring(a._y) .. "}" end,
})
UDim2 = {
    new = function(a, b, c, d)
        if type(a) == "table" then return setmetatable({ _x = a, _y = b }, UD2mt) end
        return UD2(a, b, c, d)
    end,
    fromOffset = function(x, y) return UD2(0, x or 0, 0, y or 0) end,
    fromScale = function(x, y) return UD2(x or 0, 0, y or 0, 0) end,
}

-- Color3
local C3mt
local function C3(r, g, b) return setmetatable({ _r = r or 0, _g = g or 0, _b = b or 0 }, C3mt) end
C3mt = readonlyType("Color3", { R = function(s) return s._r end, G = function(s) return s._g end, B = function(s) return s._b end }, {
    Lerp = function(a, b, t) return C3(a._r + (b._r - a._r) * t, a._g + (b._g - a._g) * t, a._b + (b._b - a._b) * t) end,
    ToHSV = function(c)
        local r, g, b = c._r, c._g, c._b
        local mx, mn = math.max(r, g, b), math.min(r, g, b)
        local d, h = mx - mn, 0
        if d > 0 then
            if mx == r then h = ((g - b) / d) % 6 elseif mx == g then h = (b - r) / d + 2 else h = (r - g) / d + 4 end
            h = h / 6
        end
        return h, mx == 0 and 0 or d / mx, mx
    end,
    ToHex = function(c) return string.format("%02X%02X%02X", math.floor(c._r * 255 + 0.5), math.floor(c._g * 255 + 0.5), math.floor(c._b * 255 + 0.5)) end,
}, {
    __eq = function(a, b) return a._r == b._r and a._g == b._g and a._b == b._b end,
    __tostring = function(a) return string.format("%g, %g, %g", a._r, a._g, a._b) end,
})
Color3 = {
    new = C3,
    fromRGB = function(r, g, b) return C3((r or 0) / 255, (g or 0) / 255, (b or 0) / 255) end,
    fromHSV = function(h, s, v)
        local i = math.floor(h * 6)
        local f = h * 6 - i
        local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
        i = i % 6
        if i == 0 then return C3(v, t, p) elseif i == 1 then return C3(q, v, p) elseif i == 2 then return C3(p, v, t)
        elseif i == 3 then return C3(p, q, v) elseif i == 4 then return C3(t, p, v) end
        return C3(v, p, q)
    end,
    fromHex = function(h)
        h = string.gsub(h, "#", "")
        return C3(tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255)
    end,
}
Color3.toHSV = function(c) return c:ToHSV() end

-- plain value types: stored fields, read-only
local function plainType(name, ctor)
    local mt = { __type = name }
    mt.__index = function(s, k)
        local v = rawget(s, "_f")[k]
        if v == nil and not rawget(s, "_f")._open then error(tostring(k) .. " is not a valid member of " .. name, 2) end
        return v
    end
    mt.__newindex = function(s, k, v)
        if rawget(s, "_f")._mutable then rawget(s, "_f")[k] = v return end
        error(tostring(k) .. " cannot be assigned to", 2)
    end
    return function(...)
        local f = ctor(...)
        return setmetatable({ _f = f }, mt)
    end
end
ColorSequenceKeypoint = { new = plainType("ColorSequenceKeypoint", function(t, c) return { Time = t, Value = c } end) }
NumberSequenceKeypoint = { new = plainType("NumberSequenceKeypoint", function(t, v, e) return { Time = t, Value = v, Envelope = e or 0 } end) }
ColorSequence = { new = plainType("ColorSequence", function(a, b)
    if type(a) == "table" and typeof(a) ~= "Color3" then return { Keypoints = a } end
    return { Keypoints = { ColorSequenceKeypoint.new(0, a), ColorSequenceKeypoint.new(1, b or a) } }
end) }
NumberSequence = { new = plainType("NumberSequence", function(a, b)
    if type(a) == "table" then return { Keypoints = a } end
    return { Keypoints = { NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b or a) } }
end) }
NumberRange = { new = plainType("NumberRange", function(a, b) return { Min = a, Max = b or a } end) }
Rect = { new = plainType("Rect", function(a, b, c, d)
    if type(a) == "table" then return { Min = a, Max = b, Width = b.X - a.X, Height = b.Y - a.Y } end
    return { Min = V2(a, b), Max = V2(c, d), Width = (c or 0) - (a or 0), Height = (d or 0) - (b or 0) }
end) }
TweenInfo = { new = plainType("TweenInfo", function(t, style, dir, rep, rev, delay)
    return { Time = t or 1, EasingStyle = style, EasingDirection = dir, RepeatCount = rep or 0, Reverses = rev or false, DelayTime = delay or 0 }
end) }
RaycastParams = { new = plainType("RaycastParams", function() return { _mutable = true, _open = true, FilterDescendantsInstances = {}, IgnoreWater = false } end) }
OverlapParams = { new = plainType("OverlapParams", function() return { _mutable = true, _open = true, FilterDescendantsInstances = {} } end) }
PhysicalProperties = { new = plainType("PhysicalProperties", function(d, f, e) return { Density = d, Friction = f, Elasticity = e } end) }
BrickColor = {
    new = plainType("BrickColor", function(n) return { Name = tostring(n), Color = C3(0.5, 0.5, 0.5) } end),
}
BrickColor.Random = function() return BrickColor.new("Random") end
Font = { new = plainType("Font", function(f, w, s) return { Family = f, Weight = w, Style = s } end) }
Font.fromEnum = function(e) return Font.new(tostring(e)) end
Font.fromName = function(n) return Font.new(n) end
Ray = { new = plainType("Ray", function(o, d) return { Origin = o, Direction = d } end) }
Random = { new = function(seed)
    local state = seed or 1
    local r = {}
    local function nxt() state = (state * 1103515245 + 12345) % 2147483648 return state / 2147483648 end
    function r:NextNumber(a, b) a, b = a or 0, b or 1 return a + (b - a) * nxt() end
    function r:NextInteger(a, b) return a + math.floor(nxt() * (b - a + 1)) end
    return r
end }
DateTime = { now = function()
    local t = os.time()
    return setmetatable({ UnixTimestamp = t, UnixTimestampMillis = t * 1000 }, { __index = {
        FormatLocalTime = function() return "sim" end, FormatUniversalTime = function() return "sim" end,
        ToIsoDate = function() return "2026-12-26T00:00:00Z" end,
    } })
end }
DateTime.fromUnixTimestamp = function(t) local d = DateTime.now() d.UnixTimestamp = t return d end

-- Enum: Enum.Type.Item, created on first use, compared by identity
local enumTypes = {}
local EnumItemMt = { __type = "EnumItem" }
EnumItemMt.__index = function(s, k)
    if k == "IsA" then return function(_, n) return n == rawget(s, "EnumType")._name end end
    error(tostring(k) .. " is not a valid member of EnumItem", 2)
end
EnumItemMt.__tostring = function(s) return "Enum." .. rawget(s, "EnumType")._name .. "." .. rawget(s, "Name") end
local EnumTypeMt = { __type = "Enum" }
EnumTypeMt.__index = function(t, k)
    if k == "GetEnumItems" then
        return function(self)
            local out = {}
            for _, it in ipairs(rawget(self, "_list")) do out[#out + 1] = it end
            return out
        end
    end
    if k == "FromName" then return function(self, n) return self[n] end end
    local items = rawget(t, "_items")
    if not items[k] then
        local list = rawget(t, "_list")
        local it = setmetatable({ Name = k, Value = #list, EnumType = t }, EnumItemMt)
        items[k] = it
        list[#list + 1] = it
    end
    return items[k]
end
EnumTypeMt.__tostring = function(t) return rawget(t, "_name") end
Enum = setmetatable({}, { __index = function(_, k)
    if not enumTypes[k] then enumTypes[k] = setmetatable({ _name = k, _items = {}, _list = {} }, EnumTypeMt) end
    return enumTypes[k]
end, __type = "Enums" })
-- known lists the hub may enumerate
for _, n in ipairs({ "Unknown", "W", "A", "S", "D", "E", "F", "Q", "R", "LeftShift", "RightShift", "Space", "LeftControl", "RightControl", "Insert", "Delete", "Home", "End", "One", "Two", "Three", "Four", "F1", "F2", "F3", "F4", "X", "Z", "C", "V", "G", "H", "T", "Y", "U", "J", "K", "L", "M", "N", "B", "P", "O", "I" }) do local _ = Enum.KeyCode[n] end
for _, n in ipairs({ "Linear", "Quad", "Sine", "Back", "Quart", "Quint", "Bounce", "Elastic", "Exponential", "Circular", "Cubic" }) do local _ = Enum.EasingStyle[n] end
for _, n in ipairs({ "Dead", "Running", "Jumping", "Freefall", "Physics", "Ragdoll", "FallingDown", "PlatformStanding", "GettingUp", "Landed", "Seated", "Climbing", "Swimming", "None" }) do local _ = Enum.HumanoidStateType[n] end

-- ============================================================================ signals
local SignalMt = { __type = "RBXScriptSignal" }
SignalMt.__index = SignalMt
local ConnMt = { __type = "RBXScriptConnection" }
ConnMt.__index = function(c, k)
    if k == "Connected" then return rawget(c, "_on") end
    if k == "Disconnect" then return function(self) rawset(self, "_on", false) end end
    return nil
end
function SIM.signal() return setmetatable({ _conns = {}, _waiters = {} }, SignalMt) end
function SignalMt:Connect(fn)
    assert(type(fn) == "function", "Connect needs a function")
    local c = setmetatable({ _on = true, _fn = fn }, ConnMt)
    self._conns[#self._conns + 1] = c
    return c
end
SignalMt.connect = SignalMt.Connect
SignalMt.ConnectParallel = SignalMt.Connect
function SignalMt:Once(fn)
    local c
    c = self:Connect(function(...) c:Disconnect() fn(...) end)
    return c
end
function SignalMt:Wait()
    local co = coroutine.running()
    self._waiters[#self._waiters + 1] = co
    return coroutine.yield()
end
function SignalMt:Fire(...)
    local alive = {}
    for _, c in ipairs(self._conns) do if rawget(c, "_on") then alive[#alive + 1] = c end end
    self._conns = alive
    for _, c in ipairs(alive) do
        if rawget(c, "_on") then SIM.spawnThread(rawget(c, "_fn"), ...) end
    end
    local w = self._waiters
    self._waiters = {}
    for _, co in ipairs(w) do SIM.resume(co, ...) end
end
function SignalMt:Count()
    local n = 0
    for _, c in ipairs(self._conns) do if rawget(c, "_on") then n = n + 1 end end
    return n
end

-- ============================================================================ scheduler
local sleeping = {}   -- { co, wake }
local deferred = {}
function SIM.resume(co, ...)
    if coroutine.status(co) ~= "suspended" then return end
    local ok, err = coroutine.resume(co, ...)
    if not ok then
        local tb = debug.traceback(co, tostring(err))
        SIM.errors[#SIM.errors + 1] = tb
        if not SIM.quiet then realPrint("[thread error] " .. tb) end
    end
end
function SIM.spawnThread(fn, ...)
    local co = type(fn) == "thread" and fn or coroutine.create(fn)
    SIM.resume(co, ...)
    return co
end
local function sleep(t)
    local co = coroutine.running()
    local start = SIM.now
    sleeping[#sleeping + 1] = { co = co, wake = SIM.now + (t or 0), start = start, frame = SIM.frame }
    coroutine.yield()
    return SIM.now - start
end
task = {
    spawn = function(fn, ...) return SIM.spawnThread(fn, ...) end,
    defer = function(fn, ...)
        local co = type(fn) == "thread" and fn or coroutine.create(fn)
        deferred[#deferred + 1] = { co = co, args = table.pack(...) }
        return co
    end,
    delay = function(t, fn, ...)
        local args = table.pack(...)
        local co = coroutine.create(function() sleep(t) fn(table.unpack(args, 1, args.n)) end)
        SIM.resume(co)
        return co
    end,
    wait = function(t) return sleep(t) end,
    cancel = function(co)
        for i = #sleeping, 1, -1 do if sleeping[i].co == co then table.remove(sleeping, i) end end
        pcall(coroutine.close, co)
    end,
    synchronize = function() end, desynchronize = function() end,
}
wait = function(t) local d = sleep(t or 0.03) return d, SIM.now end
spawn = function(fn) task.defer(fn) end
delay = function(t, fn) task.delay(t, fn) end
tick = function() return 1798300000 + SIM.now end
time = function() return SIM.now end
elapsedTime = function() return SIM.now end

local realOs = os
os = setmetatable({
    clock = function() return SIM.now end,
    time = function(t) if t then return realOs.time(t) end return 1798300000 + math.floor(SIM.now) end,
}, { __index = realOs })
function SIM.unix() return 1798300000 + SIM.now end

function SIM.runThreads()
    -- deferred first, then every sleeper whose time came (a sleeper always waits at least to the next frame)
    local guard = 0
    while #deferred > 0 and guard < 50 do
        guard = guard + 1
        local d = deferred
        deferred = {}
        for _, e in ipairs(d) do SIM.resume(e.co, table.unpack(e.args, 1, e.args.n)) end
    end
    local due, keep = {}, {}
    for _, s in ipairs(sleeping) do
        if s.wake <= SIM.now + 1e-9 and s.frame ~= SIM.frame then due[#due + 1] = s else keep[#keep + 1] = s end
    end
    sleeping = keep
    for _, s in ipairs(due) do SIM.resume(s.co, SIM.now - s.start) end
end
function SIM.sleepers() return #sleeping end

-- ============================================================================ instances
local classParents = {
    BasePart = "PVInstance", Part = "BasePart", MeshPart = "BasePart", UnionOperation = "BasePart", WedgePart = "BasePart", TrussPart = "BasePart",
    SpawnLocation = "Part", Seat = "Part", VehicleSeat = "BasePart", Terrain = "BasePart",
    Model = "PVInstance", Workspace = "Model", Tool = "BackpackItem", BackpackItem = "Instance", Accessory = "Accoutrement", Accoutrement = "Instance",
    PVInstance = "Instance",
    GuiObject = "GuiBase2d", Frame = "GuiObject", ScrollingFrame = "GuiObject", TextLabel = "GuiObject", TextButton = "GuiButton",
    ImageLabel = "GuiObject", ImageButton = "GuiButton", TextBox = "GuiObject", GuiButton = "GuiObject", CanvasGroup = "GuiObject", ViewportFrame = "GuiObject",
    LayerCollector = "GuiBase2d", ScreenGui = "LayerCollector", BillboardGui = "LayerCollector", SurfaceGui = "LayerCollector", GuiBase2d = "GuiBase",
    GuiBase = "Instance",
    UIListLayout = "UIGridStyleLayout", UIGridLayout = "UIGridStyleLayout", UIGridStyleLayout = "UILayout", UILayout = "UIComponent",
    UICorner = "UIComponent", UIStroke = "UIComponent", UIPadding = "UIComponent", UIGradient = "UIComponent", UIScale = "UIComponent",
    UIAspectRatioConstraint = "UIConstraint", UISizeConstraint = "UIConstraint", UITextSizeConstraint = "UIConstraint", UIConstraint = "UIComponent",
    UIComponent = "Instance",
    IntValue = "ValueBase", NumberValue = "ValueBase", StringValue = "ValueBase", BoolValue = "ValueBase", ObjectValue = "ValueBase",
    Vector3Value = "ValueBase", CFrameValue = "ValueBase", Color3Value = "ValueBase", ValueBase = "Instance",
    RemoteEvent = "BaseRemoteEvent", UnreliableRemoteEvent = "BaseRemoteEvent", BaseRemoteEvent = "Instance", RemoteFunction = "Instance",
    LocalScript = "Script", Script = "BaseScript", BaseScript = "LuaSourceContainer", ModuleScript = "LuaSourceContainer", LuaSourceContainer = "Instance",
    Highlight = "Instance", BlurEffect = "PostEffect", ColorCorrectionEffect = "PostEffect", PostEffect = "Instance",
    Sky = "Instance", Atmosphere = "Instance", Folder = "Instance", Configuration = "Instance",
    Humanoid = "Instance", Animator = "Instance", Animation = "Instance", Sound = "Instance", Camera = "PVInstance",
    Attachment = "Instance", Weld = "JointInstance", Motor6D = "JointInstance", WeldConstraint = "Instance", JointInstance = "Instance",
    BodyVelocity = "BodyMover", BodyGyro = "BodyMover", BodyPosition = "BodyMover", BodyMover = "Instance",
    LinearVelocity = "Constraint", AlignPosition = "Constraint", AlignOrientation = "Constraint", Constraint = "Instance",
    ProximityPrompt = "Instance", ClickDetector = "Instance", Decal = "FaceInstance", Texture = "Decal", FaceInstance = "Instance",
    ParticleEmitter = "Instance", PointLight = "Light", SpotLight = "Light", Light = "Instance", SelectionBox = "Instance", BoxHandleAdornment = "Instance",
    Player = "Instance", Players = "Instance", Backpack = "Instance", PlayerGui = "BasePlayerGui", BasePlayerGui = "Instance", PlayerScripts = "Instance",
    StarterGui = "BasePlayerGui", BindableEvent = "Instance", BindableFunction = "Instance", Shirt = "Clothing", Pants = "Clothing", Clothing = "Instance",
    Beam = "Instance", Trail = "Instance", Explosion = "Instance", ForceField = "Instance", HumanoidDescription = "Instance",
}
local function isA(class, want)
    if want == "Instance" then return true end
    local c = class
    while c do
        if c == want then return true end
        c = classParents[c]
    end
    return false
end
SIM.isA = isA

local defaultsByClass = {
    BasePart = function() return { Size = V3(2, 2, 2), CFrame = CF(0, 0, 0), Anchored = false, CanCollide = true, CanTouch = true, CanQuery = true, Transparency = 0,
        Massless = false, AssemblyLinearVelocity = V3(0, 0, 0), AssemblyAngularVelocity = V3(0, 0, 0), Velocity = V3(0, 0, 0), Color = C3(0.6, 0.6, 0.6),
        Material = Enum.Material.Plastic, LocalTransparencyModifier = 0, Reflectance = 0, CastShadow = true, Locked = false } end,
    Humanoid = function() return { Health = 100, MaxHealth = 100, WalkSpeed = 16, JumpPower = 50, JumpHeight = 7.2, UseJumpPower = true, HipHeight = 2,
        AutoRotate = true, PlatformStand = false, Sit = false, Jump = false, MoveDirection = V3(0, 0, 0), DisplayName = "", RigType = Enum.HumanoidRigType.R15,
        FloorMaterial = Enum.Material.Plastic, BreakJointsOnDeath = true, RequiresNeck = true, EvaluateStateMachine = true, AutoJumpEnabled = true,
        NameDisplayDistance = 100, HealthDisplayDistance = 100, DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer } end,
    GuiObject = function() return { Size = UD2(0, 100, 0, 100), Position = UD2(0, 0, 0, 0), AnchorPoint = V2(0, 0), Visible = true, BackgroundTransparency = 0,
        BackgroundColor3 = C3(1, 1, 1), BorderSizePixel = 1, ZIndex = 1, LayoutOrder = 0, Active = false, ClipsDescendants = false, Rotation = 0,
        Text = "", TextColor3 = C3(0, 0, 0), TextSize = 14, TextTransparency = 0, Font = Enum.Font.SourceSans, TextWrapped = false, TextScaled = false,
        TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, RichText = false, Image = "", ImageColor3 = C3(1, 1, 1),
        ImageTransparency = 0, AutoButtonColor = true, Selectable = false, PlaceholderText = "", ClearTextOnFocus = true, CanvasSize = UD2(0, 0, 0, 0),
        CanvasPosition = V2(0, 0), ScrollBarThickness = 12, ScrollingEnabled = true, AutomaticSize = Enum.AutomaticSize.None, GroupTransparency = 0,
        AutomaticCanvasSize = Enum.AutomaticSize.None, TextEditable = true, MultiLine = false, Modal = false, SizeConstraint = Enum.SizeConstraint.RelativeXY,
        ScaleType = Enum.ScaleType.Stretch, SliceCenter = nil, BorderColor3 = C3(0, 0, 0), MaxVisibleGraphemes = -1, Interactable = true } end,
    LayerCollector = function() return { Enabled = true, ResetOnSpawn = true, ZIndexBehavior = Enum.ZIndexBehavior.Global, DisplayOrder = 0, IgnoreGuiInset = false,
        AlwaysOnTop = false, Size = UD2(0, 100, 0, 100), StudsOffset = V3(0, 0, 0), MaxDistance = math.huge, LightInfluence = 1, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets } end,
    ValueBase = function() return { Value = nil } end,
    IntValue = function() return { Value = 0 } end, NumberValue = function() return { Value = 0 } end, StringValue = function() return { Value = "" } end,
    BoolValue = function() return { Value = false } end,
    Tool = function() return { ToolTip = "", Enabled = true, RequiresHandle = true, CanBeDropped = true, Grip = CF(0, 0, 0), TextureId = "" } end,
    Camera = function() return { CFrame = CF(0, 20, 20), FieldOfView = 70, ViewportSize = V2(1280, 720), CameraType = Enum.CameraType.Custom,
        Focus = CF(0, 0, 0), NearPlaneZ = -0.1 } end,
    Model = function() return { PrimaryPart = nil, WorldPivot = CF(0, 0, 0) } end,
    Highlight = function() return { Enabled = true, FillTransparency = 0.5, OutlineTransparency = 0 } end,
    Sound = function() return { Volume = 0.5, Playing = false, Looped = false, SoundId = "", TimePosition = 0, IsLoaded = true, TimeLength = 1 } end,
    UIStroke = function() return { Thickness = 1, Transparency = 0, Color = C3(0, 0, 0), Enabled = true } end,
    UIListLayout = function() return { Padding = UD(0, 0), FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.Name,
        AbsoluteContentSize = V2(0, 0), HorizontalAlignment = Enum.HorizontalAlignment.Left, VerticalAlignment = Enum.VerticalAlignment.Top } end,
    UIGridLayout = function() return { CellSize = UD2(0, 100, 0, 100), CellPadding = UD2(0, 5, 0, 5), AbsoluteContentSize = V2(0, 0), SortOrder = Enum.SortOrder.Name } end,
    UIScale = function() return { Scale = 1 } end,
    Player = function() return { UserId = 1, DisplayName = "", AccountAge = 400, MembershipType = Enum.MembershipType.None, Team = nil, Neutral = true,
        CameraMaxZoomDistance = 400, CameraMinZoomDistance = 0.5, DevEnableMouseLock = true, SimulationRadius = 1000, MaximumSimulationRadius = 1000 } end,
    Lighting = function() return { Brightness = 2, ClockTime = 14, GlobalShadows = true, FogEnd = 100000, FogStart = 0, Ambient = C3(0.5, 0.5, 0.5),
        OutdoorAmbient = C3(0.5, 0.5, 0.5), ExposureCompensation = 0, TimeOfDay = "14:00:00" } end,
    BlurEffect = function() return { Size = 0, Enabled = true } end,
    Animation = function() return { AnimationId = "" } end,
    ProximityPrompt = function() return { HoldDuration = 0, MaxActivationDistance = 10, Enabled = true, ActionText = "", ObjectText = "", RequiresLineOfSight = true } end,
    ClickDetector = function() return { MaxActivationDistance = 32 } end,
}
local eventNames = {
    ChildAdded = true, ChildRemoved = true, DescendantAdded = true, DescendantRemoving = true, AncestryChanged = true, Changed = true, Destroying = true,
    AttributeChanged = true, MouseButton1Click = true, MouseButton1Down = true, MouseButton1Up = true, MouseButton2Click = true, MouseEnter = true,
    MouseLeave = true, InputBegan = true, InputChanged = true, InputEnded = true, Activated = true, FocusLost = true, Focused = true, Died = true,
    HealthChanged = true, StateChanged = true, Running = true, Touched = true, TouchEnded = true, Equipped = true, Unequipped = true, OnClientEvent = true,
    Event = true, Completed = true, CharacterAdded = true, CharacterRemoving = true, PlayerAdded = true, PlayerRemoving = true, Idled = true, Chatted = true,
    Heartbeat = true, Stepped = true, RenderStepped = true, PreRender = true, PreSimulation = true, PostSimulation = true, JumpRequest = true,
    TouchStarted = true, TouchMoved = true, TouchTap = true, WindowFocused = true, WindowFocusReleased = true, LastInputTypeChanged = true,
    Loaded = true, Ended = true, Played = true, DidLoop = true, Triggered = true, PromptTriggered = true, MouseClick = true, KeyDown = true,
    Button1Down = true, Button1Up = true, Button2Down = true, Move = true, OnTeleport = true, TeleportInitFailed = true, MoveToFinished = true,
    Seated = true, ReturnPressedFromOnScreenKeyboard = true, TextChanged = true, MenuOpened = true, MenuClosed = true, Close = true,
    InstanceAdded = true, InstanceRemoved = true, OnClientInvoke = true, AnimationPlayed = true, KeyframeReached = true, ServerTimeChanged = true,
}

local InstMt = { __type = "Instance" }
local methods = {}
local classGetters = {}
SIM.methods, SIM.classGetters = methods, classGetters

local nextId = 0
function SIM.newInstance(class, name, parent)
    nextId = nextId + 1
    local d = { ClassName = class, Name = name or class, Parent = nil, _children = {}, _attrs = {}, _sig = {}, _psig = {}, _asig = {}, _id = nextId, _props = {} }
    -- class defaults, walking up the class tree
    local chain, c = {}, class
    while c do table.insert(chain, 1, c) c = classParents[c] end
    for _, cl in ipairs(chain) do
        local f = defaultsByClass[cl]
        if f then for k, v in pairs(f()) do d._props[k] = v end end
    end
    local inst = setmetatable({ _d = d }, InstMt)
    if parent then inst.Parent = parent end
    return inst
end
local function D(inst) return rawget(inst, "_d") end
SIM.D = D
function SIM.isInstance(v) return type(v) == "table" and getmetatable(v) == InstMt end

local function sig(inst, name)
    local d = D(inst)
    local s = d._sig[name]
    if not s then s = SIM.signal() d._sig[name] = s end
    return s
end
SIM.sig = sig
function SIM.fire(inst, name, ...) local s = D(inst)._sig[name] if s then s:Fire(...) end end

-- 9.2i: properties only a Seat / VehicleSeat has; reading or writing them on another part errors as in Roblox
-- ('Occupant is not a valid member of Part "Workspace.Boats.Beast Hunter.VehicleSeat"', the user's in-game log)
SIM.seatOnly = { Occupant = true, Throttle = true, ThrottleFloat = true, Steer = true, SteerFloat = true, MaxSpeed = true,
    Torque = true, TurnSpeed = true, Disabled = true, HeadsUpDisplay = true }
local propOverMethod = { Humanoid = { Sit = true } } -- Humanoid.Sit is a property, Seat:Sit() a method
InstMt.__index = function(inst, k)
    local d = D(inst)
    if k == "Name" or k == "ClassName" or k == "Parent" then return d[k] end
    local pom = propOverMethod[d.ClassName]
    if pom and pom[k] then return d._props[k] end
    local m = methods[k]
    if m then return m end
    local cls = d.ClassName
    local c = cls
    while c do
        local g = classGetters[c]
        if g and g[k] then return g[k](inst, d) end
        c = classParents[c]
    end
    local v = d._props[k]
    if v ~= nil then return v end
    if eventNames[k] then return sig(inst, k) end
    for _, ch in ipairs(d._children) do if D(ch).Name == k then return ch end end
    if SIM.seatOnly[k] and isA(cls, "BasePart") and not (isA(cls, "Seat") or isA(cls, "VehicleSeat")) then
        error(k .. " is not a valid member of " .. cls .. ' "' .. methods.GetFullName(inst) .. '"', 2)
    end
    return nil
end
local function setParent(inst, parent)
    local d = D(inst)
    if d.destroyed and parent ~= nil then error("The Parent property of " .. d.Name .. " is locked", 3) end
    local old = d.Parent
    if old == parent then return end
    if parent ~= nil then
        local p = parent
        while p do
            if p == inst then error("Attempt to set parent of " .. d.Name .. " to itself or a descendant", 3) end
            p = D(p).Parent
        end
    end
    if old then
        local od = D(old)
        for i, ch in ipairs(od._children) do if ch == inst then table.remove(od._children, i) break end end
        SIM.fire(old, "ChildRemoved", inst)
        -- like Roblox: every instance of the moved subtree is reported to every old ancestor
        local subtree = { inst }
        for _, x in ipairs(methods.GetDescendants(inst)) do subtree[#subtree + 1] = x end
        local a = old
        while a do
            for _, x in ipairs(subtree) do SIM.fire(a, "DescendantRemoving", x) end
            a = D(a).Parent
        end
    end
    d.Parent = parent
    if parent then
        local pd = D(parent)
        pd._children[#pd._children + 1] = inst
        SIM.fire(parent, "ChildAdded", inst)
        local subtree = { inst }
        for _, x in ipairs(methods.GetDescendants(inst)) do subtree[#subtree + 1] = x end
        local a = parent
        while a do
            for _, x in ipairs(subtree) do SIM.fire(a, "DescendantAdded", x) end
            a = D(a).Parent
        end
    end
    SIM.fire(inst, "AncestryChanged", inst, parent)
    if SIM.onParent then SIM.onParent(inst, old, parent) end
end
local readOnly = { AbsoluteSize = true, AbsolutePosition = true, TextBounds = true, AbsoluteContentSize = true, ClassName = true }
InstMt.__newindex = function(inst, k, v)
    local d = D(inst)
    if k == "Parent" then setParent(inst, v) return end
    if readOnly[k] then error(k .. " is read-only", 2) end
    local cls = d.ClassName
    if SIM.seatOnly[k] and isA(cls, "BasePart") and not (isA(cls, "Seat") or isA(cls, "VehicleSeat")) then
        error(k .. " is not a valid member of " .. cls .. ' "' .. methods.GetFullName(inst) .. '"', 2)
    end
    local setter0 = SIM.setters[d.ClassName]
    -- a name that is a method on one class can be a property on another (Seat:Sit() vs Humanoid.Sit)
    if methods[k] and not (setter0 and setter0[k]) then error("cannot assign to method " .. k, 2) end
    if k == "Name" then
        d.Name = tostring(v)
    else
        local setter = SIM.setters[d.ClassName]
        if setter and setter[k] then setter[k](inst, d, v) else d._props[k] = v end
    end
    local ps = d._psig[k]
    if ps then ps:Fire() end
    SIM.fire(inst, "Changed", k)
end
InstMt.__tostring = function(inst) return D(inst).Name end
InstMt.__eq = rawequal
SIM.setters = {}

-- generic methods
function methods.IsA(inst, c) return isA(D(inst).ClassName, c) end
function methods.FindFirstChild(inst, name, rec)
    for _, ch in ipairs(D(inst)._children) do
        if D(ch).Name == name then return ch end
    end
    if rec then
        for _, ch in ipairs(D(inst)._children) do
            local f = methods.FindFirstChild(ch, name, true)
            if f then return f end
        end
    end
    return nil
end
function methods.FindFirstChildOfClass(inst, c)
    for _, ch in ipairs(D(inst)._children) do if D(ch).ClassName == c then return ch end end
    return nil
end
function methods.FindFirstChildWhichIsA(inst, c, rec)
    for _, ch in ipairs(D(inst)._children) do if isA(D(ch).ClassName, c) then return ch end end
    if rec then
        for _, ch in ipairs(D(inst)._children) do
            local f = methods.FindFirstChildWhichIsA(ch, c, true)
            if f then return f end
        end
    end
    return nil
end
function methods.FindFirstAncestor(inst, name)
    local p = D(inst).Parent
    while p do if D(p).Name == name then return p end p = D(p).Parent end
    return nil
end
function methods.FindFirstAncestorOfClass(inst, c)
    local p = D(inst).Parent
    while p do if D(p).ClassName == c then return p end p = D(p).Parent end
    return nil
end
function methods.FindFirstAncestorWhichIsA(inst, c)
    local p = D(inst).Parent
    while p do if isA(D(p).ClassName, c) then return p end p = D(p).Parent end
    return nil
end
function methods.FindFirstDescendant(inst, name) return methods.FindFirstChild(inst, name, true) end
function methods.WaitForChild(inst, name, timeout)
    local start = SIM.now
    while true do
        local c = methods.FindFirstChild(inst, name)
        if c then return c end
        if timeout and SIM.now - start >= timeout then return nil end
        if not timeout and SIM.now - start > 5 and not D(inst).waitWarned then
            D(inst).waitWarned = true
            warn("Infinite yield possible on " .. methods.GetFullName(inst) .. ":WaitForChild(\"" .. tostring(name) .. "\")")
        end
        if not coroutine.isyieldable() then return nil end
        sleep(0)
    end
end
function methods.GetChildren(inst)
    local out = {}
    for i, c in ipairs(D(inst)._children) do out[i] = c end
    return out
end
methods.getChildren = methods.GetChildren
function methods.GetDescendants(inst)
    local out = {}
    local function walk(x) for _, c in ipairs(D(x)._children) do out[#out + 1] = c walk(c) end end
    walk(inst)
    return out
end
function methods.IsDescendantOf(inst, anc)
    local p = D(inst).Parent
    while p do if p == anc then return true end p = D(p).Parent end
    return false
end
function methods.IsAncestorOf(inst, desc) return methods.IsDescendantOf(desc, inst) end
function methods.GetFullName(inst)
    local parts, x = {}, inst
    while x and D(x).ClassName ~= "DataModel" do table.insert(parts, 1, D(x).Name) x = D(x).Parent end
    return table.concat(parts, ".")
end
function methods.Destroy(inst)
    local d = D(inst)
    if d.destroyed then return end
    SIM.fire(inst, "Destroying")
    for _, c in ipairs(methods.GetChildren(inst)) do methods.Destroy(c) end
    setParent(inst, nil)
    d.destroyed = true
    for _, s in pairs(d._sig) do s._conns = {} end
end
methods.Remove = methods.Destroy
function methods.ClearAllChildren(inst) for _, c in ipairs(methods.GetChildren(inst)) do methods.Destroy(c) end end
function methods.Clone(inst)
    local d = D(inst)
    local c = SIM.newInstance(d.ClassName, d.Name)
    for k, v in pairs(d._props) do D(c)._props[k] = v end
    for k, v in pairs(d._attrs) do D(c)._attrs[k] = v end
    if d.moduleFn then D(c).moduleFn = d.moduleFn end
    for _, ch in ipairs(d._children) do local cc = methods.Clone(ch) cc.Parent = c end
    return c
end
function methods.GetAttribute(inst, k) return D(inst)._attrs[k] end
function methods.SetAttribute(inst, k, v)
    D(inst)._attrs[k] = v
    local s = D(inst)._asig[k]
    if s then s:Fire() end
    SIM.fire(inst, "AttributeChanged", k)
end
function methods.GetAttributes(inst) local o = {} for k, v in pairs(D(inst)._attrs) do o[k] = v end return o end
function methods.GetAttributeChangedSignal(inst, k)
    local d = D(inst)
    d._asig[k] = d._asig[k] or SIM.signal()
    return d._asig[k]
end
function methods.GetPropertyChangedSignal(inst, k)
    local d = D(inst)
    d._psig[k] = d._psig[k] or SIM.signal()
    return d._psig[k]
end
function methods.GetTags() return {} end
function methods.HasTag() return false end
function methods.AddTag() end
function methods.RemoveTag() end
function methods.GetActor() return nil end

-- parts and models
local function primary(model)
    local d = D(model)
    local p = d._props.PrimaryPart
    if p and D(p).Parent then return p end
    local hrp = methods.FindFirstChild(model, "HumanoidRootPart")
    if hrp and isA(D(hrp).ClassName, "BasePart") then return hrp end
    return methods.FindFirstChildWhichIsA(model, "BasePart", true)
end
SIM.primary = primary
function methods.GetPivot(inst)
    local cls = D(inst).ClassName
    if isA(cls, "BasePart") then return D(inst)._props.CFrame end
    local p = primary(inst)
    if p then return D(p)._props.CFrame end
    return D(inst)._props.WorldPivot or CF(0, 0, 0)
end
function methods.PivotTo(inst, cf)
    if isA(D(inst).ClassName, "BasePart") then inst.CFrame = cf return end
    local p = primary(inst)
    if not p then return end
    local delta = cf * D(p)._props.CFrame:Inverse()
    -- the primary part takes cf exactly: built from its own frame each time, a pivot moved every frame let rounding in
    -- Inverse() grow until the rotation shrank to nothing (Roblox keeps CFrames orthonormal)
    for _, x in ipairs(methods.GetDescendants(inst)) do
        if isA(D(x).ClassName, "BasePart") then x.CFrame = (x == p) and cf or (delta * D(x)._props.CFrame) end
    end
end
methods.SetPrimaryPartCFrame = methods.PivotTo
function methods.MoveTo(inst, pos)
    if D(inst).ClassName == "Humanoid" then
        D(inst).moveTarget = pos
        return
    end
    methods.PivotTo(inst, CF(pos._x, pos._y, pos._z))
end
function methods.GetBoundingBox(inst) return methods.GetPivot(inst), V3(4, 5, 2) end
function methods.GetExtentsSize() return V3(4, 5, 2) end
function methods.GetConnectedParts(inst) return { inst } end
function methods.GetTouchingParts() return {} end
function methods.GetMass() return 1 end
function methods.SetNetworkOwner() end
function methods.GetNetworkOwner() return nil end
function methods.BreakJoints() end
function methods.GetRootPart(inst) return inst end
function methods.ApplyImpulse() end
function methods.TranslateBy(inst, v) methods.PivotTo(inst, methods.GetPivot(inst) + v) end

-- humanoid
function methods.ChangeState(inst, st) D(inst).state = st end
function methods.GetState(inst) return D(inst).state or Enum.HumanoidStateType.Running end
function methods.SetStateEnabled() end
function methods.GetStateEnabled() return true end
function methods.TakeDamage(inst, n) inst.Health = math.max(0, inst.Health - n) end
function methods.Move(inst, dir) D(inst)._props.MoveDirection = dir end
function methods.EquipTool(inst, tool)
    local char = D(inst).Parent
    if not char then return end
    for _, c in ipairs(methods.GetChildren(char)) do if D(c).ClassName == "Tool" and c ~= tool then c.Parent = SIM.backpackOf and SIM.backpackOf(char) end end
    tool.Parent = char
    SIM.fire(tool, "Equipped")
end
function methods.UnequipTools(inst)
    local char = D(inst).Parent
    if not char then return end
    for _, c in ipairs(methods.GetChildren(char)) do
        if D(c).ClassName == "Tool" then c.Parent = SIM.backpackOf and SIM.backpackOf(char) SIM.fire(c, "Unequipped") end
    end
end
local function animTrack()
    local t = { Length = 1, Speed = 1, IsPlaying = false, Priority = Enum.AnimationPriority.Action, Looped = false, TimePosition = 0, WeightCurrent = 1 }
    t.Stopped, t.Ended, t.DidLoop, t.KeyframeReached = SIM.signal(), SIM.signal(), SIM.signal(), SIM.signal()
    function t:Play() self.IsPlaying = true end
    function t:Stop() self.IsPlaying = false end
    function t:AdjustSpeed(s) self.Speed = s end
    function t:AdjustWeight() end
    function t:GetMarkerReachedSignal() return SIM.signal() end
    return t
end
function methods.LoadAnimation() return animTrack() end
function methods.GetPlayingAnimationTracks() return {} end
function methods.GetAppliedDescription() return SIM.newInstance("HumanoidDescription") end
function methods.ApplyDescription() end
function methods.BuildRigFromAttachments() end
-- tool
function methods.Activate(inst)
    if D(inst).ClassName == "Tool" then
        SIM.fire(inst, "Activated")
        if SIM.onToolActivate then SIM.onToolActivate(inst) end
    end
end
function methods.Deactivate(inst) SIM.fire(inst, "Deactivated") end
-- remotes
function methods.FireServer(inst, ...)
    local d = D(inst)
    SIM.calls[#SIM.calls + 1] = { t = SIM.now, remote = inst, method = "FireServer", args = table.pack(...) }
    if d.server then
        local args = table.pack(...)
        local ok, err = pcall(d.server, table.unpack(args, 1, args.n))
        if not ok then SIM.serverErrors = (SIM.serverErrors or 0) + 1 SIM.lastServerError = err end
    end
end
function methods.InvokeServer(inst, ...)
    local d = D(inst)
    SIM.calls[#SIM.calls + 1] = { t = SIM.now, remote = inst, method = "InvokeServer", args = table.pack(...) }
    -- a real call waits one round trip
    if coroutine.isyieldable() and (SIM.ping or 0) > 0 then sleep(SIM.ping) end
    if d.server then return d.server(...) end
    return nil
end
function methods.FireAllClients() end
function methods.FireClient() end
function methods.Fire(inst, ...) SIM.fire(inst, "Event", ...) end
function methods.Invoke(inst, ...) local f = D(inst)._props.OnInvoke if f then return f(...) end end
-- sound / gui
function methods.Play(inst) D(inst)._props.Playing = true end
function methods.Stop(inst) D(inst)._props.Playing = false end
function methods.Pause(inst) D(inst)._props.Playing = false end
function methods.Resume() end
function methods.CaptureFocus(inst) SIM.fire(inst, "Focused") end
function methods.ReleaseFocus(inst, enter) SIM.fire(inst, "FocusLost", enter) end
function methods.IsFocused() return false end
function methods.TweenPosition(inst, pos) inst.Position = pos return true end
function methods.TweenSize(inst, size) inst.Size = size return true end
function methods.TweenSizeAndPosition(inst, size, pos) inst.Size = size inst.Position = pos return true end
function methods.ScrollToTop() end
-- player
function methods.DistanceFromCharacter(inst, pos)
    local ch = D(inst)._props.Character
    local hrp = ch and methods.FindFirstChild(ch, "HumanoidRootPart")
    if not hrp then return 0 end
    return (D(hrp)._props.CFrame._p - pos).Magnitude
end
function methods.Kick(inst, msg) SIM.kicked = msg or "kicked" end
function methods.GetMouse() return SIM.mouse end
function methods.GetNetworkPing() return SIM.ping or 0.05 end
function methods.IsInGroup() return false end
function methods.GetRankInGroup() return 0 end
function methods.GetRoleInGroup() return "Guest" end
function methods.LoadCharacter() if SIM.respawn then SIM.respawn() end end
function methods.GetFriendsOnline() return {} end
function methods.IsFriendsWith() return false end
function methods.GetJoinData() return {} end

-- GUI geometry: rough absolute sizes so layout code has numbers to work with
classGetters.GuiObject = {
    AbsoluteSize = function(inst, d)
        local s = d._props.Size
        local p = d.Parent
        local ps = V2(1280, 720)
        if p and isA(D(p).ClassName, "GuiObject") then ps = p.AbsoluteSize end
        return V2(math.max(0, s._x._s * ps._x + s._x._o), math.max(0, s._y._s * ps._y + s._y._o))
    end,
    AbsolutePosition = function(inst, d)
        local s = d._props.Position
        local p = d.Parent
        local ps, pp = V2(1280, 720), V2(0, 0)
        if p and isA(D(p).ClassName, "GuiObject") then ps, pp = p.AbsoluteSize, p.AbsolutePosition end
        return V2(pp._x + s._x._s * ps._x + s._x._o, pp._y + s._y._s * ps._y + s._y._o)
    end,
    AbsoluteRotation = function() return 0 end,
    TextBounds = function(inst, d) local t = tostring(d._props.Text or "") return V2(#t * (d._props.TextSize or 14) * 0.5, d._props.TextSize or 14) end,
    TextFits = function() return true end,
    AbsoluteCanvasSize = function(inst) return inst.AbsoluteSize end,
    AbsoluteWindowSize = function(inst) return inst.AbsoluteSize end,
    IsLoaded = function() return true end,
    ContentText = function(inst, d) return tostring(d._props.Text or "") end,
    GuiState = function() return Enum.GuiState.Idle end,
}
classGetters.LayerCollector = {
    AbsoluteSize = function() return V2(1280, 720) end,
    AbsolutePosition = function() return V2(0, 0) end,
}
classGetters.UIGridStyleLayout = {
    AbsoluteContentSize = function(inst, d)
        local p, h, w = d.Parent, 0, 0
        if p then
            for _, c in ipairs(D(p)._children) do
                if isA(D(c).ClassName, "GuiObject") and D(c)._props.Visible then
                    local s = c.AbsoluteSize
                    h = h + s._y
                    w = math.max(w, s._x)
                end
            end
        end
        return V2(w, h)
    end,
}
classGetters.BasePart = {
    Position = function(inst, d) return d._props.CFrame._p end,
    Orientation = function() return V3(0, 0, 0) end,
    Rotation = function() return V3(0, 0, 0) end,
    AssemblyRootPart = function(inst) return inst end,
    AssemblyMass = function() return 1 end,
    Mass = function() return 1 end,
    ReceiveAge = function() return 0 end,
    ResizeIncrement = function() return 1 end,
}
classGetters.Humanoid = {
    RootPart = function(inst, d) local p = d.Parent return p and methods.FindFirstChild(p, "HumanoidRootPart") end,
    SeatPart = function(inst, d) local sp = d.seatPart if sp and D(sp).Parent then return sp end return nil end,
}
classGetters.VehicleSeat = {
    Occupant = function(inst, d) local h = d.occupant if h and D(h).seatPart == inst and D(h).Parent then return h end return nil end,
    -- the occupant's controls (keyboard or phone joystick) write these on the client
    ThrottleFloat = function(inst, d) return d._props.ThrottleFloat or 0 end,
    SteerFloat = function(inst, d) return d._props.SteerFloat or 0 end,
    Throttle = function(inst, d) return d._props.Throttle or 0 end,
    MaxSpeed = function(inst, d) return d._props.MaxSpeed or 25 end,
    Torque = function(inst, d) return d._props.Torque or 10 end,
    TurnSpeed = function(inst, d) return d._props.TurnSpeed or 1 end,
}
classGetters.Seat = classGetters.VehicleSeat
function methods.Sit(seat, hum)
    local cls = D(seat).ClassName
    if not (isA(cls, "Seat") or isA(cls, "VehicleSeat")) then
        error("Sit is not a valid member of " .. cls .. ' "' .. methods.GetFullName(seat) .. '"', 2)
    end
    D(hum).seatPart = seat
    D(seat).occupant = hum
    local ch = D(hum).Parent
    local hrp = ch and methods.FindFirstChild(ch, "HumanoidRootPart")
    if hrp then hrp.CFrame = seat.CFrame + Vector3.new(0, 2, 0) end
end
classGetters.Model = {
    PrimaryPart = function(inst, d) return d._props.PrimaryPart or primary(inst) end,
}
classGetters.Camera = {
    CoordinateFrame = function(inst, d) return d._props.CFrame end,
}
classGetters.Player = {
    Character = function(inst, d) return d._props.Character end,
}
methods.WorldToViewportPoint = function(cam, pos)
    local cf = D(cam)._props.CFrame
    local rel = cf:PointToObjectSpace(pos)
    local onScreen = rel._z < 0
    local z = -rel._z
    if z == 0 then z = 1e-6 end
    local f = 360 / math.tan(math.rad(35))
    return V3(640 + rel._x / z * f, 360 - rel._y / z * f, z), onScreen
end
methods.WorldToScreenPoint = methods.WorldToViewportPoint
methods.ViewportPointToRay = function(cam, x, y) return Ray.new(D(cam)._props.CFrame._p, D(cam)._props.CFrame.LookVector * 1000) end
methods.ScreenPointToRay = methods.ViewportPointToRay
methods.GetPartsObscuringTarget = function() return {} end
SIM.setters.BasePart = {
    Position = function(inst, d, v) d._props.CFrame = CF(v._x, v._y, v._z, d._props.CFrame._m) end,
    Orientation = function() end,
    Rotation = function() end,
}
for _, c in ipairs({ "Part", "MeshPart", "UnionOperation", "WedgePart", "Seat", "SpawnLocation", "VehicleSeat", "TrussPart" }) do SIM.setters[c] = SIM.setters.BasePart end
SIM.setters.Humanoid = {
    Health = function(inst, d, v)
        local old = d._props.Health
        v = math.clamp(v, 0, d._props.MaxHealth)
        d._props.Health = v
        if v ~= old then SIM.fire(inst, "HealthChanged", v) end
        if v <= 0 and old > 0 then d.state = Enum.HumanoidStateType.Dead SIM.fire(inst, "Died") end
    end,
    -- Sit = false stands you up from a seat
    Sit = function(inst, d, v)
        d._props.Sit = v
        if not v and d.seatPart then
            local sp = d.seatPart
            d.seatPart = nil
            if D(sp).occupant == inst then D(sp).occupant = nil end
        end
        if not v and SIM.standUp then SIM.standUp(inst) end
    end,
}
SIM.setters.Player = {
    Character = function(inst, d, v) d._props.Character = v end,
}

-- ============================================================================ Instance global
Instance = {
    new = function(class, parent)
        assert(type(class) == "string", "Instance.new needs a class name")
        local inst = SIM.newInstance(class)
        if parent then inst.Parent = parent end
        return inst
    end,
    fromExisting = function(i) return methods.Clone(i) end,
}

-- ============================================================================ JSON (HttpService)
local function jsonEncode(v, seen)
    local t = type(v)
    if t == "nil" then return "null" end
    if t == "boolean" then return tostring(v) end
    if t == "number" then
        if v ~= v or v == math.huge or v == -math.huge then error("cannot encode non-finite number") end
        if v == math.floor(v) and math.abs(v) < 1e15 then return string.format("%d", v) end
        return string.format("%.14g", v)
    end
    if t == "string" then
        return '"' .. v:gsub('[%c"\\]', function(c)
            local map = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
            return map[c] or string.format("\\u%04x", string.byte(c))
        end) .. '"'
    end
    if t == "table" then
        seen = seen or {}
        if seen[v] then error("cyclic table") end
        seen[v] = true
        local out = {}
        if #v > 0 or next(v) == nil then
            for i = 1, #v do out[i] = jsonEncode(v[i], seen) end
            seen[v] = nil
            return "[" .. table.concat(out, ",") .. "]"
        end
        for k, val in pairs(v) do out[#out + 1] = jsonEncode(tostring(k)) .. ":" .. jsonEncode(val, seen) end
        seen[v] = nil
        return "{" .. table.concat(out, ",") .. "}"
    end
    error("cannot encode " .. t)
end
local function jsonDecode(s)
    local pos = 1
    local function ws() pos = s:find("[^ \t\r\n]", pos) or #s + 1 end
    local val
    local function str()
        pos = pos + 1
        local out = {}
        while true do
            local c = s:sub(pos, pos)
            if c == "" then error("unterminated string") end
            if c == '"' then pos = pos + 1 break end
            if c == "\\" then
                local n = s:sub(pos + 1, pos + 1)
                local map = { n = "\n", r = "\r", t = "\t", b = "\b", f = "\f", ["/"] = "/", ["\\"] = "\\", ['"'] = '"' }
                if n == "u" then
                    out[#out + 1] = utf8.char(tonumber(s:sub(pos + 2, pos + 5), 16))
                    pos = pos + 6
                else
                    out[#out + 1] = map[n] or n
                    pos = pos + 2
                end
            else
                out[#out + 1] = c
                pos = pos + 1
            end
        end
        return table.concat(out)
    end
    function val()
        ws()
        local c = s:sub(pos, pos)
        if c == "{" then
            pos = pos + 1
            local o = {}
            ws()
            if s:sub(pos, pos) == "}" then pos = pos + 1 return o end
            while true do
                ws()
                local k = str()
                ws()
                pos = pos + 1 -- :
                o[k] = val()
                ws()
                local d = s:sub(pos, pos)
                pos = pos + 1
                if d == "}" then return o end
            end
        elseif c == "[" then
            pos = pos + 1
            local a = {}
            ws()
            if s:sub(pos, pos) == "]" then pos = pos + 1 return a end
            while true do
                a[#a + 1] = val()
                ws()
                local d = s:sub(pos, pos)
                pos = pos + 1
                if d == "]" then return a end
            end
        elseif c == '"' then
            return str()
        elseif s:sub(pos, pos + 3) == "true" then pos = pos + 4 return true
        elseif s:sub(pos, pos + 4) == "false" then pos = pos + 5 return false
        elseif s:sub(pos, pos + 3) == "null" then pos = pos + 4 return nil
        end
        local num = s:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
        if not num or num == "" then error("bad json at " .. pos) end
        pos = pos + #num
        return tonumber(num)
    end
    return val()
end
SIM.jsonEncode, SIM.jsonDecode = jsonEncode, jsonDecode

-- ============================================================================ DataModel and services
game = SIM.newInstance("DataModel", "Game")
local gd = D(game)
gd._props.PlaceId = 0
gd._props.GameId = 0
gd._props.JobId = "00000000-sim0-0000-0000-000000000000"
gd._props.PlaceVersion = 1
gd._props.CreatorId = 0
gd._props.CreatorType = Enum.CreatorType.Group
local services = {}
local serviceClass = { Workspace = "Workspace" }
function methods.GetService(inst, name)
    if inst ~= game then error("GetService on non-DataModel") end
    if services[name] then return services[name] end
    local s = SIM.newInstance(serviceClass[name] or name, name)
    services[name] = s
    s.Parent = game
    if SIM.onService then SIM.onService(name, s) end
    return s
end
methods.FindService = methods.GetService
methods.service = methods.GetService
function methods.IsLoaded() return true end
function methods.HttpGet(inst, url)
    if SIM.http and SIM.http[url] then return SIM.http[url] end
    error("HttpGet blocked in rbxsim: " .. tostring(url))
end
methods.HttpGetAsync = methods.HttpGet
function methods.HttpPost() error("HttpPost blocked in rbxsim") end
function methods.BindToClose() end
function methods.GetObjects() return {} end
function methods.Shutdown() end
SIM.services = services
workspace = methods.GetService(game, "Workspace")
Workspace = workspace

-- service methods (routed by class name through generic methods table where the name is unique)
function methods.GetPlayers(inst) local o = {} for _, c in ipairs(D(inst)._children) do if D(c).ClassName == "Player" then o[#o + 1] = c end end return o end
function methods.GetPlayerFromCharacter(inst, ch)
    for _, p in ipairs(methods.GetPlayers(inst)) do if D(p)._props.Character == ch then return p end end
    return nil
end
function methods.GetPlayerByUserId(inst, id) for _, p in ipairs(methods.GetPlayers(inst)) do if D(p)._props.UserId == id then return p end end return nil end
function methods.GetUserIdFromNameAsync() return 1 end
function methods.GetNameFromUserIdAsync() return "simuser" end
function methods.GetUserThumbnailAsync() return "rbxasset://sim", true end
function methods.GetServerTimeNow() return SIM.unix() end
function methods.Raycast(inst, origin, dir) return SIM.raycast and SIM.raycast(origin, dir) or nil end
function methods.GetPartBoundsInRadius() return {} end
function methods.GetPartBoundsInBox() return {} end
function methods.GetPartsInPart() return {} end
function methods.FindPartOnRay() return nil end
function methods.FindPartOnRayWithIgnoreList() return nil end
function methods.FindPartOnRayWithWhitelist() return nil end
function methods.GetRealPhysicsFPS() return 60 end
function methods.Create(inst, target, info, goals) return SIM.tween(target, info, goals) end
function methods.GetValue(inst, a) if D(inst).ClassName == "TweenService" then return a end return D(inst)._props.Value or 50 end
function methods.JSONEncode(_, v) return jsonEncode(v) end
function methods.JSONDecode(_, s) return jsonDecode(s) end
function methods.GenerateGUID(_, braces)
    local g = string.format("%08x-%04x-%04x-%04x-%012x", math.random(0, 0x7fffffff), math.random(0, 0xffff), math.random(0, 0xffff), math.random(0, 0xffff), math.random(0, 0x7fffffff))
    return braces == false and g or "{" .. g .. "}"
end
function methods.UrlEncode(_, s) return (s:gsub("[^%w%-_%.~]", function(c) return string.format("%%%02X", string.byte(c)) end)) end
function methods.RequestAsync() error("HTTP blocked in rbxsim") end
function methods.GetTextSize(_, text, size) return V2(#tostring(text) * (size or 14) * 0.5, size or 14) end
function methods.GetTextBoundsAsync(_, p) return V2(100, 14) end
function methods.GetGuiInset() return V2(0, 36), V2(0, 0) end
function methods.GetMouseLocation() return V2(640, 360) end
function methods.GetMouseDelta() return V2(0, 0) end
SIM.keys = {}
function methods.IsKeyDown(_, k) return SIM.keys[k] == true end
-- VirtualInputManager: key events go into SIM.keyEvents (and SIM.onKey), held keys show in IsKeyDown
SIM.keyEvents = {}
function methods.SendKeyEvent(_, down, key)
    SIM.vimKeys = (SIM.vimKeys or 0) + 1
    SIM.keyEvents[#SIM.keyEvents + 1] = { down = down, key = key, t = SIM.now }
    SIM.keys[key] = down and true or nil
    if SIM.onKey then SIM.onKey(key, down) end
end
function methods.IsMouseButtonPressed() return false end
function methods.GetFocusedTextBox() return nil end
function methods.GetLastInputType() return Enum.UserInputType.MouseMovement end
function methods.GetKeysPressed() return {} end
function methods.GetMouseButtonsPressed() return {} end
function methods.GetConnectedGamepads() return {} end
function methods.GetStringForKeyCode(_, k) return tostring(k) end
function methods.CaptureController() end
function methods.ClickButton1() SIM.vuClicks = (SIM.vuClicks or 0) + 1 end
function methods.ClickButton2() SIM.vuClicks = (SIM.vuClicks or 0) + 1 end
function methods.Button1Down() SIM.vuClicks = (SIM.vuClicks or 0) + 1 end
function methods.Button1Up() end
function methods.Button2Down() end
function methods.Button2Up() end
function methods.SetKeyDown() end
function methods.SetKeyUp() end
function methods.SendMouseButtonEvent() SIM.vimClicks = (SIM.vimClicks or 0) + 1 end
function methods.SendMouseMoveEvent() end
function methods.SendTextInputCharacterEvent() end
function methods.Teleport(_, placeId) SIM.teleports = (SIM.teleports or 0) + 1 SIM.lastTeleport = placeId end
function methods.TeleportToPlaceInstance(_, placeId, job) SIM.teleports = (SIM.teleports or 0) + 1 SIM.lastTeleport = { placeId, job } end
function methods.TeleportAsync() SIM.teleports = (SIM.teleports or 0) + 1 end
function methods.GetLocalPlayerTeleportData() return nil end
function methods.PreloadAsync() end
function methods.GetTagged() return {} end
function methods.GetInstanceAddedSignal() return SIM.signal() end
function methods.GetInstanceRemovedSignal() return SIM.signal() end
function methods.GetTotalMemoryUsageMb() return 1500 end
function methods.GetMemoryUsageMbForTag() return 10 end
function methods.IsStudio() return false end
function methods.IsClient() return true end
function methods.IsServer() return false end
function methods.IsRunning() return true end
function methods.IsRunMode() return false end
function methods.Set3dRenderingEnabled(_, on) SIM.render3d = on end
function methods.BindToRenderStep(_, name, _, fn) SIM.renderBinds = SIM.renderBinds or {} SIM.renderBinds[name] = fn end
function methods.UnbindFromRenderStep(_, name) if SIM.renderBinds then SIM.renderBinds[name] = nil end end
function methods.SetCore() end
function methods.GetCore() return nil end
function methods.SetCoreGuiEnabled() end
function methods.GetCoreGuiEnabled() return true end
function methods.SetMenuIsOpen() end

SIM.onService = function(name, s)
    local p = D(s)._props
    if name == "UserInputService" then
        p.TouchEnabled, p.KeyboardEnabled, p.MouseEnabled, p.GamepadEnabled, p.AccelerometerEnabled = false, true, true, false, false
        p.MouseBehavior, p.MouseIconEnabled, p.ModalEnabled = Enum.MouseBehavior.Default, true, false
    elseif name == "Lighting" then
        for k, v in pairs(defaultsByClass.Lighting()) do p[k] = v end
    elseif name == "Workspace" then
        p.Gravity, p.DistributedGameTime, p.FallenPartsDestroyHeight, p.StreamingEnabled = 196.2, 0, -500, false
    elseif name == "GuiService" then
        p.MenuIsOpen, p.SelectedObject, p.TopbarInset = false, nil, Rect.new(0, 0, 1280, 36)
    elseif name == "Stats" then
        local net = SIM.newInstance("Folder", "Network", s)
        local ssi = SIM.newInstance("Folder", "ServerStatsItem", net)
        local dp = SIM.newInstance("NumberValue", "Data Ping", ssi)
        dp.Value = 50
        p.HeartbeatTimeMs, p.PhysicsReceiveKbps, p.DataReceiveKbps = 16, 10, 10
    end
end

UserSettings = function()
    local gs = SIM.newInstance("UserGameSettings", "UserGameSettings")
    D(gs)._props.SavedQualityLevel = Enum.SavedQualitySetting.Automatic
    D(gs)._props.MasterVolume = 1
    D(gs)._props.RotationType = Enum.RotationType.MovementRelative
    return setmetatable({}, { __index = function(_, k)
        if k == "GetService" then return function() return gs end end
        return nil
    end })
end
local settingsObj = setmetatable({}, { __index = function(_, k)
    return setmetatable({ QualityLevel = Enum.QualityLevel.Automatic, FrameRateManager = nil }, { __index = function() return nil end, __newindex = rawset })
end })
settings = function() return settingsObj end

-- ============================================================================ tweens (interpolated per frame)
SIM.tweens = {}
local function lerpAny(a, b, t)
    if type(a) == "number" and type(b) == "number" then return a + (b - a) * t end
    local ta = typeof(a)
    if ta ~= typeof(b) then return b end
    if ta == "Vector3" or ta == "Vector2" or ta == "CFrame" or ta == "UDim2" or ta == "Color3" then return a:Lerp(b, t) end
    return t >= 1 and b or a
end
function SIM.tween(target, info, goals)
    local tw = SIM.newInstance("Tween", "Tween")
    local d = D(tw)
    d.target, d.info, d.goals = target, info, goals
    d._props.PlaybackState = Enum.PlaybackState.Begin
    rawset(tw, "_tw", true)
    return tw
end
classParents.Tween = "TweenBase"
classParents.TweenBase = "Instance"
methods.Cancel = function(inst)
    local d = D(inst)
    d.playing = false
    for i, t in ipairs(SIM.tweens) do if t == inst then table.remove(SIM.tweens, i) break end end
    d._props.PlaybackState = Enum.PlaybackState.Cancelled
end
local basePlay = methods.Play
methods.Play = function(inst)
    local d = D(inst)
    if d.ClassName ~= "Tween" then return basePlay(inst) end
    d.start, d.from, d.playing = SIM.now, {}, true
    for k in pairs(d.goals) do d.from[k] = d.target[k] end
    d._props.PlaybackState = Enum.PlaybackState.Playing
    local dur = d.info.Time or 1
    if dur <= 0 then
        for k, v in pairs(d.goals) do d.target[k] = v end
        d.playing = false
        d._props.PlaybackState = Enum.PlaybackState.Completed
        SIM.fire(inst, "Completed", Enum.PlaybackState.Completed)
        return
    end
    -- a new tween on the same object replaces an older one on the same properties
    for i = #SIM.tweens, 1, -1 do
        local o = D(SIM.tweens[i])
        if o.target == d.target then
            local overlap = false
            for k in pairs(d.goals) do if o.goals[k] ~= nil then overlap = true end end
            if overlap then o.playing = false table.remove(SIM.tweens, i) end
        end
    end
    SIM.tweens[#SIM.tweens + 1] = inst
end
function SIM.stepTweens()
    local keep = {}
    for _, tw in ipairs(SIM.tweens) do
        local d = D(tw)
        if d.playing then
            local a = math.min((SIM.now - d.start) / math.max(d.info.Time or 1, 1e-6), 1)
            if D(d.target).destroyed then d.playing = false else
                for k, v in pairs(d.goals) do pcall(function() d.target[k] = lerpAny(d.from[k], v, a) end) end
                if a >= 1 then
                    d.playing = false
                    d._props.PlaybackState = Enum.PlaybackState.Completed
                    SIM.fire(tw, "Completed", Enum.PlaybackState.Completed)
                else
                    keep[#keep + 1] = tw
                end
            end
        end
    end
    SIM.tweens = keep
end

-- ============================================================================ executor functions
local genv = {}
SIM.genv = genv
-- the CLI freezes _G, so the executor environment is its own table that falls back to _G
setmetatable(genv, { __index = _G })
getgenv = function() return genv end
getrenv = function() return genv end
getfenv = getfenv
identifyexecutor = function() return "rbxsim", "1.0" end
getexecutorname = identifyexecutor
cloneref = function(x) return x end
gethui = function() return methods.GetService(game, "CoreGui") end
isnetworkowner = function(part)
    if not SIM.isInstance(part) then return false end
    if SIM.ownerOf then return SIM.ownerOf(part) == "client" end
    return true
end
sethiddenproperty = function(obj, prop, v) D(obj)._props[prop] = v return true end
gethiddenproperty = function(obj, prop) return D(obj)._props[prop] end
setclipboard = function(s) SIM.clipboard = s end
SIM.fs = {}
writefile = function(p, s) SIM.fs[p] = tostring(s) end
appendfile = function(p, s) SIM.fs[p] = (SIM.fs[p] or "") .. tostring(s) end
readfile = function(p) local s = SIM.fs[p] if s == nil then error("file not found: " .. p) end return s end
isfile = function(p) return SIM.fs[p] ~= nil end
isfolder = function(p) return SIM.fs[p .. "/"] ~= nil end
makefolder = function(p) SIM.fs[p .. "/"] = "" end
delfile = function(p) SIM.fs[p] = nil end
listfiles = function(p)
    local out = {}
    for k in pairs(SIM.fs) do if k:sub(1, #p + 1) == p .. "/" then out[#out + 1] = k end end
    return out
end
getcustomasset = function(p) return "rbxasset://sim/" .. p end
fireproximityprompt = function(pp) SIM.prompts = (SIM.prompts or 0) + 1 if SIM.onPrompt then SIM.onPrompt(pp) end end
fireclickdetector = function(cd) if SIM.onClick then SIM.onClick(cd) end end
firetouchinterest = function(a, b, n) if SIM.onTouch then SIM.onTouch(a, b, n) end end
setfpscap = function(n) SIM.fpscap = n end
-- hookmetamethod / getnamecallmethod / checkcaller / request / queue_on_teleport are left out on purpose:
-- the hub must run (gated) without them, and they have no meaning outside a real client.

-- require for ModuleScripts made by the world
local realRequire = require
require = function(m)
    if SIM.isInstance(m) then
        local d = D(m)
        if d.ClassName ~= "ModuleScript" then error("require: not a ModuleScript") end
        if d.moduleValue == nil then
            if not d.moduleFn then error("require: module " .. methods.GetFullName(m) .. " has no source in rbxsim") end
            d.moduleValue = d.moduleFn()
        end
        return d.moduleValue
    end
    return realRequire(m)
end

shared = {}

-- ============================================================================ frame loop
SIM.dt = 1 / 60
function SIM.step(dt)
    dt = dt or SIM.dt
    SIM.frame = SIM.frame + 1
    SIM.now = SIM.now + dt
    local rs = methods.GetService(game, "RunService")
    sig(rs, "Stepped"):Fire(SIM.now, dt)
    sig(rs, "PreSimulation"):Fire(dt)
    if SIM.physics then SIM.physics(dt) end
    sig(rs, "PostSimulation"):Fire(dt)
    sig(rs, "Heartbeat"):Fire(dt)
    if SIM.renderBinds then for _, fn in pairs(SIM.renderBinds) do SIM.spawnThread(fn, dt) end end
    sig(rs, "RenderStepped"):Fire(dt)
    sig(rs, "PreRender"):Fire(dt)
    if SIM.postFrame then for _, fn in ipairs(SIM.postFrame) do fn(dt) end end
    SIM.stepTweens()
    if SIM.server then SIM.server(dt) end
    SIM.runThreads()
end
function SIM.run(seconds)
    local n = math.floor(seconds / SIM.dt + 0.5)
    for _ = 1, n do SIM.step() end
end

-- 9.2h: internals for the area test files (rbxsim/t_<area>.luau)
SIM.methods, SIM.classGetters = methods, classGetters

-- [sim runtime: teleport]

-- [sim runtime: sea]

-- [sim runtime: hitting and farm]

-- [sim runtime: christmas]

-- [sim runtime: self test]

-- [sim runtime: compatibility]

-- [sim runtime: pvp and raid]
-- VirtualInputManager mouse moves are recorded in SIM.mouseMoves; with SIM.trackMouse on they also move the mouse
SIM.mouseMoves = {}
function methods.SendMouseMoveEvent(_, x, y)
    SIM.mouseMoves[#SIM.mouseMoves + 1] = { x = x, y = y, t = SIM.now }
    if SIM.trackMouse then SIM.mouseAt = V2(x, y) end
end
function methods.GetMouseLocation() return SIM.mouseAt or V2(640, 360) end
