--!nocheck
-- Fake Roblox for Brandz Hub tests. Runs in the plain `luau` CLI.
-- Virtual time, coroutine scheduler, instances, signals, datatypes, services and executor functions.
-- Everything here is an assumption about Roblox; game behaviour lives in world.lua.

MOCK = {}
local M = MOCK
local realTypeof = typeof
local realOs = os
M.t = 0
M.dt = 1 / 30
M.epoch = 1798200000 -- 2026-12-25 ~12:00 UTC
M.errors, M.warnings = {}, {}
M.files, M.clip, M.queued, M.teleports, M.taps, M.http = {}, nil, {}, {}, 0, {}
M.unknownProps = {}
math.randomseed(getfenv(0).SEED or 7)

local function warnOnce(key, msg)
    if not M.warnings[key] then
        M.warnings[key] = true
        M.warnings[#M.warnings + 1] = msg
    end
end
M.warnOnce = warnOnce

-- ---------------------------------------------------------------------------
-- type tags
-- ---------------------------------------------------------------------------
local TYPE = setmetatable({}, { __mode = "k" })
function typeof(v)
    local t = TYPE[v]
    if t then return t end
    if type(v) == "table" then
        local mt = getmetatable(v)
        if type(mt) == "table" and rawget(mt, "__type") then return rawget(mt, "__type") end
    end
    return realTypeof(v)
end
M.typeof = typeof

-- ---------------------------------------------------------------------------
-- datatypes
-- ---------------------------------------------------------------------------
local V3 = {}
V3.__type = "Vector3"
local v3new
local v3methods = {}
V3.__index = function(v, k)
    if k == "Magnitude" then return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z) end
    if k == "Unit" then
        local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
        if m == 0 then return v3new(0 / 0, 0 / 0, 0 / 0) end
        return v3new(v.X / m, v.Y / m, v.Z / m)
    end
    if k == "x" then return v.X elseif k == "y" then return v.Y elseif k == "z" then return v.Z end
    local f = v3methods[k]
    if f then return f end
    error(tostring(k) .. " is not a valid member of Vector3", 2)
end
V3.__newindex = function() error("Vector3 is read-only", 2) end
v3new = function(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3) end
local function isV3(v) return getmetatable(v) == V3 end
V3.__add = function(a, b) return v3new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V3.__sub = function(a, b) return v3new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V3.__mul = function(a, b)
    if type(a) == "number" then return v3new(a * b.X, a * b.Y, a * b.Z) end
    if type(b) == "number" then return v3new(a.X * b, a.Y * b, a.Z * b) end
    return v3new(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3.__div = function(a, b)
    if type(b) == "number" then return v3new(a.X / b, a.Y / b, a.Z / b) end
    return v3new(a.X / b.X, a.Y / b.Y, a.Z / b.Z)
end
V3.__unm = function(a) return v3new(-a.X, -a.Y, -a.Z) end
V3.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
V3.__tostring = function(v) return string.format("%g, %g, %g", v.X, v.Y, v.Z) end
function v3methods.Dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
function v3methods.Cross(a, b) return v3new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end
function v3methods.Lerp(a, b, t) return a + (b - a) * t end
function v3methods.FuzzyEq(a, b, eps) return (a - b).Magnitude <= (eps or 1e-5) end
function v3methods.Abs(a) return v3new(math.abs(a.X), math.abs(a.Y), math.abs(a.Z)) end
function v3methods.Max(a, b) return v3new(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z)) end
function v3methods.Min(a, b) return v3new(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z)) end
Vector3 = { new = v3new, zero = v3new(0, 0, 0), one = v3new(1, 1, 1), xAxis = v3new(1, 0, 0), yAxis = v3new(0, 1, 0), zAxis = v3new(0, 0, 1) }

local V2 = {}
V2.__type = "Vector2"
local v2new
V2.__index = function(v, k)
    if k == "Magnitude" then return math.sqrt(v.X * v.X + v.Y * v.Y) end
    if k == "Unit" then
        local m = math.sqrt(v.X * v.X + v.Y * v.Y)
        return v2new(v.X / m, v.Y / m)
    end
    if k == "Dot" then return function(a, b) return a.X * b.X + a.Y * b.Y end end
    if k == "Lerp" then return function(a, b, t) return a + (b - a) * t end end
    if k == "x" then return v.X elseif k == "y" then return v.Y end
    error(tostring(k) .. " is not a valid member of Vector2", 2)
end
v2new = function(x, y) return setmetatable({ X = x or 0, Y = y or 0 }, V2) end
V2.__add = function(a, b) return v2new(a.X + b.X, a.Y + b.Y) end
V2.__sub = function(a, b) return v2new(a.X - b.X, a.Y - b.Y) end
V2.__mul = function(a, b)
    if type(a) == "number" then return v2new(a * b.X, a * b.Y) end
    if type(b) == "number" then return v2new(a.X * b, a.Y * b) end
    return v2new(a.X * b.X, a.Y * b.Y)
end
V2.__div = function(a, b)
    if type(b) == "number" then return v2new(a.X / b, a.Y / b) end
    return v2new(a.X / b.X, a.Y / b.Y)
end
V2.__unm = function(a) return v2new(-a.X, -a.Y) end
V2.__eq = function(a, b) return a.X == b.X and a.Y == b.Y end
V2.__tostring = function(v) return string.format("%g, %g", v.X, v.Y) end
Vector2 = { new = v2new, zero = v2new(0, 0), one = v2new(1, 1) }

-- CFrame: position p and rotation rows r (3x3, row major)
local CF = {}
CF.__type = "CFrame"
local cfmethods = {}
local function cfraw(x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22)
    return setmetatable({ _x = x, _y = y, _z = z,
        _r00 = r00, _r01 = r01, _r02 = r02, _r10 = r10, _r11 = r11, _r12 = r12, _r20 = r20, _r21 = r21, _r22 = r22 }, CF)
end
local function isCF(v) return getmetatable(v) == CF end
CF.__index = function(c, k)
    if k == "Position" or k == "p" then return v3new(c._x, c._y, c._z) end
    if k == "X" then return c._x elseif k == "Y" then return c._y elseif k == "Z" then return c._z end
    if k == "LookVector" or k == "lookVector" then return v3new(-c._r02, -c._r12, -c._r22) end
    if k == "RightVector" then return v3new(c._r00, c._r10, c._r20) end
    if k == "UpVector" then return v3new(c._r01, c._r11, c._r21) end
    if k == "XVector" then return v3new(c._r00, c._r10, c._r20) end
    if k == "YVector" then return v3new(c._r01, c._r11, c._r21) end
    if k == "ZVector" then return v3new(c._r02, c._r12, c._r22) end
    if k == "Rotation" then return cfraw(0, 0, 0, c._r00, c._r01, c._r02, c._r10, c._r11, c._r12, c._r20, c._r21, c._r22) end
    local f = cfmethods[k]
    if f then return f end
    error(tostring(k) .. " is not a valid member of CFrame", 2)
end
CF.__newindex = function() error("CFrame is read-only", 2) end
local function cfmul(a, b)
    return cfraw(
        a._r00 * b._x + a._r01 * b._y + a._r02 * b._z + a._x,
        a._r10 * b._x + a._r11 * b._y + a._r12 * b._z + a._y,
        a._r20 * b._x + a._r21 * b._y + a._r22 * b._z + a._z,
        a._r00 * b._r00 + a._r01 * b._r10 + a._r02 * b._r20, a._r00 * b._r01 + a._r01 * b._r11 + a._r02 * b._r21, a._r00 * b._r02 + a._r01 * b._r12 + a._r02 * b._r22,
        a._r10 * b._r00 + a._r11 * b._r10 + a._r12 * b._r20, a._r10 * b._r01 + a._r11 * b._r11 + a._r12 * b._r21, a._r10 * b._r02 + a._r11 * b._r12 + a._r12 * b._r22,
        a._r20 * b._r00 + a._r21 * b._r10 + a._r22 * b._r20, a._r20 * b._r01 + a._r21 * b._r11 + a._r22 * b._r21, a._r20 * b._r02 + a._r21 * b._r12 + a._r22 * b._r22)
end
local function cfpoint(a, v)
    return v3new(a._r00 * v.X + a._r01 * v.Y + a._r02 * v.Z + a._x, a._r10 * v.X + a._r11 * v.Y + a._r12 * v.Z + a._y, a._r20 * v.X + a._r21 * v.Y + a._r22 * v.Z + a._z)
end
local function cfvec(a, v)
    return v3new(a._r00 * v.X + a._r01 * v.Y + a._r02 * v.Z, a._r10 * v.X + a._r11 * v.Y + a._r12 * v.Z, a._r20 * v.X + a._r21 * v.Y + a._r22 * v.Z)
end
CF.__mul = function(a, b)
    if isCF(b) then return cfmul(a, b) end
    if isV3(b) then return cfpoint(a, b) end
    error("bad CFrame multiplication", 2)
end
CF.__add = function(a, v) return cfraw(a._x + v.X, a._y + v.Y, a._z + v.Z, a._r00, a._r01, a._r02, a._r10, a._r11, a._r12, a._r20, a._r21, a._r22) end
CF.__sub = function(a, v) return cfraw(a._x - v.X, a._y - v.Y, a._z - v.Z, a._r00, a._r01, a._r02, a._r10, a._r11, a._r12, a._r20, a._r21, a._r22) end
CF.__eq = function(a, b)
    for _, k in ipairs({ "_x", "_y", "_z", "_r00", "_r01", "_r02", "_r10", "_r11", "_r12", "_r20", "_r21", "_r22" }) do
        if a[k] ~= b[k] then return false end
    end
    return true
end
CF.__tostring = function(c)
    return string.format("%g, %g, %g, %g, %g, %g, %g, %g, %g, %g, %g, %g", c._x, c._y, c._z, c._r00, c._r01, c._r02, c._r10, c._r11, c._r12, c._r20, c._r21, c._r22)
end
function cfmethods.Inverse(c)
    -- rotation transpose
    local r00, r01, r02, r10, r11, r12, r20, r21, r22 = c._r00, c._r10, c._r20, c._r01, c._r11, c._r21, c._r02, c._r12, c._r22
    local x = -(r00 * c._x + r01 * c._y + r02 * c._z)
    local y = -(r10 * c._x + r11 * c._y + r12 * c._z)
    local z = -(r20 * c._x + r21 * c._y + r22 * c._z)
    return cfraw(x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22)
end
function cfmethods.ToObjectSpace(a, b) return cfmul(cfmethods.Inverse(a), b) end
function cfmethods.ToWorldSpace(a, b) return cfmul(a, b) end
function cfmethods.PointToWorldSpace(a, v) return cfpoint(a, v) end
function cfmethods.PointToObjectSpace(a, v) return cfpoint(cfmethods.Inverse(a), v) end
function cfmethods.VectorToWorldSpace(a, v) return cfvec(a, v) end
function cfmethods.VectorToObjectSpace(a, v) return cfvec(cfmethods.Inverse(a), v) end
function cfmethods.GetComponents(c) return c._x, c._y, c._z, c._r00, c._r01, c._r02, c._r10, c._r11, c._r12, c._r20, c._r21, c._r22 end
cfmethods.components = cfmethods.GetComponents
function cfmethods.Lerp(a, b, t)
    local src = t < 0.5 and a or b
    return cfraw(a._x + (b._x - a._x) * t, a._y + (b._y - a._y) * t, a._z + (b._z - a._z) * t,
        src._r00, src._r01, src._r02, src._r10, src._r11, src._r12, src._r20, src._r21, src._r22)
end
function cfmethods.ToEulerAnglesXYZ(c)
    local y = math.asin(math.clamp(c._r02, -1, 1))
    local x = math.atan2(-c._r12, c._r22)
    local z = math.atan2(-c._r01, c._r00)
    return x, y, z
end
function cfmethods.ToOrientation(c) return cfmethods.ToEulerAnglesXYZ(c) end
cfmethods.ToEulerAnglesYXZ = cfmethods.ToEulerAnglesXYZ
local function lookAt(pos, target, up)
    up = up or v3new(0, 1, 0)
    local f = target - pos
    if f.Magnitude < 1e-9 then return cfraw(pos.X, pos.Y, pos.Z, 1, 0, 0, 0, 1, 0, 0, 0, 1) end
    f = f.Unit
    local r = v3methods.Cross(f, up)
    if r.Magnitude < 1e-6 then r = v3methods.Cross(f, v3new(0, 0, 1)) end
    r = r.Unit
    local u = v3methods.Cross(r, f)
    -- columns: right, up, back(-f)
    return cfraw(pos.X, pos.Y, pos.Z, r.X, u.X, -f.X, r.Y, u.Y, -f.Y, r.Z, u.Z, -f.Z)
end
local function angles(rx, ry, rz)
    local cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    local X = cfraw(0, 0, 0, 1, 0, 0, 0, cx, -sx, 0, sx, cx)
    local Y = cfraw(0, 0, 0, cy, 0, sy, 0, 1, 0, -sy, 0, cy)
    local Z = cfraw(0, 0, 0, cz, -sz, 0, sz, cz, 0, 0, 0, 1)
    return cfmul(cfmul(X, Y), Z)
end
CFrame = {}
function CFrame.new(a, b, c, ...)
    if a == nil then return cfraw(0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1) end
    if isV3(a) then
        if isV3(b) then return lookAt(a, b) end
        return cfraw(a.X, a.Y, a.Z, 1, 0, 0, 0, 1, 0, 0, 0, 1)
    end
    local rest = { ... }
    if #rest == 9 then return cfraw(a, b, c, table.unpack(rest)) end
    if #rest == 4 then
        local qx, qy, qz, qw = rest[1], rest[2], rest[3], rest[4]
        return cfraw(a, b, c, 1 - 2 * (qy * qy + qz * qz), 2 * (qx * qy - qz * qw), 2 * (qx * qz + qy * qw),
            2 * (qx * qy + qz * qw), 1 - 2 * (qx * qx + qz * qz), 2 * (qy * qz - qx * qw),
            2 * (qx * qz - qy * qw), 2 * (qy * qz + qx * qw), 1 - 2 * (qx * qx + qy * qy))
    end
    return cfraw(a, b or 0, c or 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)
end
CFrame.lookAt = lookAt
CFrame.Angles = angles
CFrame.fromEulerAnglesXYZ = angles
CFrame.fromEulerAnglesYXZ = function(rx, ry, rz) return cfmul(cfmul(angles(0, ry, 0), angles(rx, 0, 0)), angles(0, 0, rz)) end
CFrame.fromOrientation = CFrame.fromEulerAnglesYXZ
CFrame.fromAxisAngle = function(axis, a)
    local u = axis.Unit
    local c, s, t = math.cos(a), math.sin(a), 1 - math.cos(a)
    return cfraw(0, 0, 0, t * u.X * u.X + c, t * u.X * u.Y - s * u.Z, t * u.X * u.Z + s * u.Y,
        t * u.X * u.Y + s * u.Z, t * u.Y * u.Y + c, t * u.Y * u.Z - s * u.X,
        t * u.X * u.Z - s * u.Y, t * u.Y * u.Z + s * u.X, t * u.Z * u.Z + c)
end
CFrame.identity = CFrame.new()
M.isCF, M.isV3 = isCF, isV3

local C3 = { __type = "Color3" }
C3.__index = function(c, k)
    if k == "r" then return c.R elseif k == "g" then return c.G elseif k == "b" then return c.B end
    if k == "Lerp" then return function(a, b, t) return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end end
    if k == "ToHSV" then return function(a) return 0, 0, math.max(a.R, a.G, a.B) end end
    if k == "ToHex" then return function(a) return string.format("%02x%02x%02x", a.R * 255, a.G * 255, a.B * 255) end end
    error(tostring(k) .. " is not a valid member of Color3", 2)
end
C3.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end
C3.__tostring = function(c) return string.format("%g, %g, %g", c.R, c.G, c.B) end
Color3 = {}
function Color3.new(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, C3) end
function Color3.fromRGB(r, g, b) return Color3.new((r or 0) / 255, (g or 0) / 255, (b or 0) / 255) end
function Color3.fromHSV(h, s, v) return Color3.new(v, v * (1 - s), v * (1 - s * h)) end
function Color3.fromHex(h) return Color3.new(1, 1, 1) end

local UD = { __type = "UDim" }
UD.__index = UD
UD.__add = function(a, b) return UDim.new(a.Scale + b.Scale, a.Offset + b.Offset) end
UD.__eq = function(a, b) return a.Scale == b.Scale and a.Offset == b.Offset end
UDim = { new = function(s, o) return setmetatable({ Scale = s or 0, Offset = o or 0 }, UD) end }
local UD2 = { __type = "UDim2" }
UD2.__index = function(u, k)
    if k == "Width" then return u.X elseif k == "Height" then return u.Y end
    if k == "Lerp" then
        return function(a, b, t)
            return UDim2.new(a.X.Scale + (b.X.Scale - a.X.Scale) * t, a.X.Offset + (b.X.Offset - a.X.Offset) * t,
                a.Y.Scale + (b.Y.Scale - a.Y.Scale) * t, a.Y.Offset + (b.Y.Offset - a.Y.Offset) * t)
        end
    end
    return nil
end
UD2.__add = function(a, b) return UDim2.new(a.X.Scale + b.X.Scale, a.X.Offset + b.X.Offset, a.Y.Scale + b.Y.Scale, a.Y.Offset + b.Y.Offset) end
UD2.__sub = function(a, b) return UDim2.new(a.X.Scale - b.X.Scale, a.X.Offset - b.X.Offset, a.Y.Scale - b.Y.Scale, a.Y.Offset - b.Y.Offset) end
UD2.__eq = function(a, b) return a.X == b.X and a.Y == b.Y end
UDim2 = {}
function UDim2.new(xs, xo, ys, yo)
    if getmetatable(xs) == UD then return setmetatable({ X = xs, Y = xo }, UD2) end
    return setmetatable({ X = UDim.new(xs, xo), Y = UDim.new(ys, yo) }, UD2)
end
function UDim2.fromOffset(x, y) return UDim2.new(0, x or 0, 0, y or 0) end
function UDim2.fromScale(x, y) return UDim2.new(x or 0, 0, y or 0, 0) end

local function opaque(typeName, fields)
    local mt = { __type = typeName }
    mt.__index = function(t, k) return rawget(t, "_f")[k] end
    return function(...)
        local o = setmetatable({ _f = fields and fields(...) or { ... } }, mt)
        return o
    end
end
TweenInfo = { new = opaque("TweenInfo", function(time, style, dir, rep, rev, delay) return { Time = time or 1, EasingStyle = style, EasingDirection = dir, RepeatCount = rep or 0, Reverses = rev or false, DelayTime = delay or 0 } end) }
ColorSequence = { new = opaque("ColorSequence", function(a) return { Keypoints = type(a) == "table" and a or {} } end) }
ColorSequenceKeypoint = { new = opaque("ColorSequenceKeypoint", function(t, c) return { Time = t, Value = c } end) }
NumberSequence = { new = opaque("NumberSequence", function(a) return { Keypoints = type(a) == "table" and a or {} } end) }
NumberSequenceKeypoint = { new = opaque("NumberSequenceKeypoint", function(t, v) return { Time = t, Value = v } end) }
NumberRange = { new = opaque("NumberRange", function(a, b) return { Min = a, Max = b or a } end) }
Rect = { new = opaque("Rect", function(...) return {} end) }
PhysicalProperties = { new = opaque("PhysicalProperties", function(...) return {} end) }
Font = { new = opaque("Font", function(f) return { Family = f } end), fromEnum = opaque("Font", function(f) return { Family = f } end) }
Ray = { new = opaque("Ray", function(o, d) return { Origin = o, Direction = d } end) }
Region3 = { new = opaque("Region3", function(a, b) return { Min = a, Max = b } end) }
BrickColor = {}
do
    local mt = { __type = "BrickColor" }
    mt.__index = function(t, k) return rawget(t, "_f")[k] end
    mt.__eq = function(a, b) return a.Name == b.Name end
    local function bc(name) return setmetatable({ _f = { Name = tostring(name or "Medium stone grey"), Color = Color3.new(0.6, 0.6, 0.6), Number = 194 } }, mt) end
    BrickColor.new = bc
    BrickColor.Random = function() return bc("Bright red") end
    for _, n in ipairs({ "White", "Black", "Red", "Blue", "Green", "Yellow", "Gray" }) do BrickColor[n] = function() return bc(n) end end
end
local function paramsObj(typeName, defaults)
    return {
        new = function()
            local o = {}
            for k, v in pairs(defaults) do o[k] = v end
            return setmetatable(o, { __type = typeName })
        end,
    }
end
RaycastParams = paramsObj("RaycastParams", { FilterDescendantsInstances = {}, IgnoreWater = false })
OverlapParams = paramsObj("OverlapParams", { FilterDescendantsInstances = {}, MaxParts = 0 })
Random = {
    new = function(seed)
        local s = seed or 1
        local function nxt()
            s = (s * 1103515245 + 12345) % 2147483648
            return s / 2147483648
        end
        return setmetatable({
            NextNumber = function(_, a, b) a, b = a or 0, b or 1 return a + (b - a) * nxt() end,
            NextInteger = function(_, a, b) return a + math.floor((b - a + 1) * nxt()) end,
        }, { __type = "Random" })
    end,
}
DateTime = {
    now = function()
        local ts = M.epoch + M.t
        return setmetatable({ UnixTimestamp = math.floor(ts), UnixTimestampMillis = math.floor(ts * 1000),
            FormatUniversalTime = function(_, fmt) return realOs.date("!%Y-%m-%d %H:%M:%S", math.floor(ts)) end,
            ToIsoDate = function() return realOs.date("!%Y-%m-%dT%H:%M:%SZ", math.floor(ts)) end }, { __type = "DateTime" })
    end,
    fromUnixTimestamp = function(ts) return setmetatable({ UnixTimestamp = ts }, { __type = "DateTime" }) end,
}

-- Enum: any Enum.Type.Item exists
do
    local items = {}
    local enumTypes = {}
    local EI = { __type = "EnumItem" }
    EI.__index = function(t, k) return rawget(t, "_f")[k] end
    EI.__tostring = function(t) return "Enum." .. t.EnumType .. "." .. t.Name end
    local ET = { __type = "Enum" }
    ET.__index = function(et, name)
        if name == "GetEnumItems" then
            return function()
                local out = {}
                for _, it in pairs(items[rawget(et, "_n")] or {}) do out[#out + 1] = it end
                return out
            end
        end
        local tn = rawget(et, "_n")
        items[tn] = items[tn] or {}
        local it = items[tn][name]
        if not it then
            local n = 0
            for _ in pairs(items[tn]) do n = n + 1 end
            it = setmetatable({ _f = { Name = name, EnumType = tn, Value = n } }, EI)
            items[tn][name] = it
        end
        return it
    end
    Enum = setmetatable({}, {
        __index = function(_, tn)
            local et = enumTypes[tn]
            if not et then
                et = setmetatable({ _n = tn }, ET)
                enumTypes[tn] = et
            end
            return et
        end,
    })
end

-- ---------------------------------------------------------------------------
-- scheduler
-- ---------------------------------------------------------------------------
local queue = {}   -- { co=, at=, args=, n= }
local deferred = {}
local waitingSignal = setmetatable({}, { __mode = "k" })
M.dead = setmetatable({}, { __mode = "k" })
local function reportError(co, err)
    local tb = debug.traceback(co, tostring(err))
    M.errors[#M.errors + 1] = tb
    if M.printErrors ~= false and #M.errors <= 40 then print("[thread error] " .. tb) end
end
local function resume(co, ...)
    if coroutine.status(co) ~= "suspended" or M.dead[co] then return end
    local ok, err = coroutine.resume(co, ...)
    if not ok then reportError(co, err) end
end
M.resume = resume
local function schedule(co, at, ...)
    queue[#queue + 1] = { co = co, at = at, args = table.pack(...) }
end
M.schedule = schedule

local function spawnFn(fn, ...)
    if type(fn) == "thread" then
        resume(fn, ...)
        return fn
    end
    local co = coroutine.create(fn)
    resume(co, ...)
    return co
end

-- The farm tick must never wait (handoff rule): count every wait or server call made from inside it.
M.tickYields = {}
function M.noteYield(kind)
    for level = 2, 40 do
        local src, line, name = debug.info(level, "sln")
        if not src then break end
        if src == "hub" and name == "farmTick" then
            local key = kind .. " from farmTick"
            for l2 = 2, level do
                local s2, ln2 = debug.info(l2, "sl")
                if s2 == "hub" then key = key .. " (hub:" .. tostring(ln2) .. ")" break end
            end
            M.tickYields[key] = (M.tickYields[key] or 0) + 1
            return
        end
    end
end
local function yieldFor(seconds)
    M.noteYield("wait")
    local co = coroutine.running()
    local start = M.t
    seconds = math.max(seconds or 0, 0)
    schedule(co, M.t + math.max(seconds, 1e-6))
    coroutine.yield()
    return M.t - start
end

task = {}
function task.spawn(fn, ...) return spawnFn(fn, ...) end
function task.defer(fn, ...)
    local co = type(fn) == "thread" and fn or coroutine.create(fn)
    deferred[#deferred + 1] = { co = co, args = table.pack(...) }
    return co
end
function task.delay(t, fn, ...)
    local co = type(fn) == "thread" and fn or coroutine.create(fn)
    schedule(co, M.t + math.max(t or 0, 0), ...)
    return co
end
function task.wait(t) return yieldFor(t) end
function task.cancel(co) M.dead[co] = true end
function task.synchronize() end
function task.desynchronize() end
wait = function(t) local e = yieldFor(t or 0.03) return e, M.t end
spawn = function(fn) task.defer(fn) end
delay = function(t, fn) task.delay(t, fn) end
tick = function() return M.epoch + M.t end
time = function() return M.t end
elapsedTime = function() return M.t end

os = {
    clock = function() return M.t end,
    time = function(tt) if tt then return realOs.time(tt) end return math.floor(M.epoch + M.t) end,
    date = function(fmt, tt) return realOs.date(fmt, tt or math.floor(M.epoch + M.t)) end,
    difftime = realOs.difftime,
}

local function runDeferred()
    local guard = 0
    while #deferred > 0 and guard < 50 do
        guard = guard + 1
        local list = deferred
        deferred = {}
        for _, d in ipairs(list) do resume(d.co, table.unpack(d.args, 1, d.args.n)) end
    end
end
M.runDeferred = runDeferred

local function runDue()
    -- resume everything due by now (in order of time); threads scheduled now for "now" run next frame
    local due, keep = {}, {}
    for _, e in ipairs(queue) do
        if e.at <= M.t + 1e-9 then due[#due + 1] = e else keep[#keep + 1] = e end
    end
    queue = keep
    table.sort(due, function(a, b) return a.at < b.at end)
    for _, e in ipairs(due) do resume(e.co, table.unpack(e.args, 1, e.args.n)) end
    runDeferred()
end

-- ---------------------------------------------------------------------------
-- signals
-- ---------------------------------------------------------------------------
local SignalMT = { __type = "RBXScriptSignal" }
SignalMT.__index = SignalMT
local ConnMT = { __type = "RBXScriptConnection" }
ConnMT.__index = ConnMT
function ConnMT:Disconnect()
    self.Connected = false
    local s = self._sig
    if s then
        for i, c in ipairs(s._conns) do
            if c == self then table.remove(s._conns, i) break end
        end
    end
end
ConnMT.disconnect = ConnMT.Disconnect
local function newSignal(name)
    return setmetatable({ _conns = {}, _waiting = {}, _name = name }, SignalMT)
end
M.newSignal = newSignal
function SignalMT:Connect(fn)
    local c = setmetatable({ Connected = true, _fn = fn, _sig = self }, ConnMT)
    self._conns[#self._conns + 1] = c
    return c
end
SignalMT.connect = SignalMT.Connect
function SignalMT:Once(fn)
    local c
    c = self:Connect(function(...)
        c:Disconnect()
        fn(...)
    end)
    return c
end
function SignalMT:ConnectParallel(fn) return self:Connect(fn) end
function SignalMT:Wait()
    M.noteYield("Signal:Wait")
    local co = coroutine.running()
    self._waiting[#self._waiting + 1] = co
    return coroutine.yield()
end
function SignalMT:Fire(...)
    if #self._conns > 0 then
        local list = table.clone(self._conns)
        for _, c in ipairs(list) do
            if c.Connected then
                local co = coroutine.create(c._fn)
                resume(co, ...)
            end
        end
    end
    if #self._waiting > 0 then
        local w = self._waiting
        self._waiting = {}
        for _, co in ipairs(w) do resume(co, ...) end
    end
end
M.fire = function(sig, ...) sig:Fire(...) end

-- ---------------------------------------------------------------------------
-- instances
-- ---------------------------------------------------------------------------
local P = setmetatable({}, { __mode = "k" }) -- private data per instance
M.P = P
local InstMT = { __type = "Instance" }
local Super = {
    Instance = false,
    PVInstance = "Instance", BasePart = "PVInstance", Part = "BasePart", MeshPart = "BasePart", UnionOperation = "BasePart",
    WedgePart = "BasePart", TrussPart = "BasePart", Seat = "Part", VehicleSeat = "BasePart", SpawnLocation = "Part", Terrain = "BasePart",
    Model = "PVInstance", WorldRoot = "Model", Workspace = "WorldRoot", Actor = "Model", Tool = "BackpackItem", BackpackItem = "Instance",
    Accessory = "Instance", Hat = "Accessory",
    Humanoid = "Instance", Animator = "Instance", AnimationTrack = "Instance", Animation = "Instance",
    Folder = "Instance", Configuration = "Instance", Camera = "PVInstance",
    ValueBase = "Instance", IntValue = "ValueBase", NumberValue = "ValueBase", StringValue = "ValueBase", BoolValue = "ValueBase",
    ObjectValue = "ValueBase", Vector3Value = "ValueBase", CFrameValue = "ValueBase", Color3Value = "ValueBase", BrickColorValue = "ValueBase",
    RemoteEvent = "BaseRemoteEvent", BaseRemoteEvent = "Instance", UnreliableRemoteEvent = "BaseRemoteEvent", RemoteFunction = "Instance",
    BindableEvent = "Instance", BindableFunction = "Instance",
    LuaSourceContainer = "Instance", BaseScript = "LuaSourceContainer", Script = "BaseScript", LocalScript = "Script", ModuleScript = "LuaSourceContainer",
    GuiBase = "Instance", GuiBase2d = "GuiBase", GuiObject = "GuiBase2d", Frame = "GuiObject", ScrollingFrame = "GuiObject",
    TextLabel = "GuiObject", TextButton = "GuiButton", GuiButton = "GuiObject", ImageButton = "GuiButton", ImageLabel = "GuiObject", TextBox = "GuiObject",
    CanvasGroup = "GuiObject", ViewportFrame = "GuiObject", VideoFrame = "GuiObject",
    LayerCollector = "GuiBase2d", ScreenGui = "LayerCollector", BillboardGui = "LayerCollector", SurfaceGui = "LayerCollector",
    UIComponent = "Instance", UICorner = "UIComponent", UIStroke = "UIComponent", UIGradient = "UIComponent", UIListLayout = "UIComponent",
    UIPadding = "UIComponent", UIScale = "UIComponent", UIGridLayout = "UIComponent", UIAspectRatioConstraint = "UIComponent", UISizeConstraint = "UIComponent",
    UITextSizeConstraint = "UIComponent",
    Highlight = "Instance", SelectionBox = "Instance", BoxHandleAdornment = "Instance",
    PostEffect = "Instance", BlurEffect = "PostEffect", ColorCorrectionEffect = "PostEffect", BloomEffect = "PostEffect", SunRaysEffect = "PostEffect",
    Atmosphere = "Instance", Sky = "Instance", Clouds = "Instance",
    Sound = "Instance", SoundGroup = "Instance",
    BodyMover = "Instance", BodyVelocity = "BodyMover", BodyGyro = "BodyMover", BodyPosition = "BodyMover", BodyForce = "BodyMover",
    Attachment = "Instance", Weld = "JointInstance", WeldConstraint = "Instance", Motor6D = "JointInstance", JointInstance = "Instance",
    LinearVelocity = "Instance", AlignPosition = "Instance", AlignOrientation = "Instance",
    ProximityPrompt = "Instance", ClickDetector = "Instance", TouchTransmitter = "Instance",
    ParticleEmitter = "Instance", Trail = "Instance", Beam = "Instance", Fire = "Instance", Smoke = "Instance", Sparkles = "Instance",
    PointLight = "Light", SpotLight = "Light", SurfaceLight = "Light", Light = "Instance", Decal = "Instance", Texture = "Decal",
    SpecialMesh = "Instance", Explosion = "Instance",
    Player = "Instance", Backpack = "Instance", PlayerGui = "BasePlayerGui", BasePlayerGui = "Instance", PlayerScripts = "Instance",
    StarterGear = "Instance", Team = "Instance", Teams = "Instance",
    DataModel = "Instance", ServiceProvider = "Instance",
}
local function isA(class, want)
    local c = class
    while c do
        if c == want then return true end
        c = Super[c]
        if c == false then return false end
    end
    return want == "Instance"
end
M.isAClass = isA

local function gui2d(class) return isA(class, "GuiObject") end
local Defaults = {
    Instance = { Archivable = true },
    BasePart = { Size = v3new(4, 1, 2), Transparency = 0, CanCollide = true, Anchored = false, Massless = false, CanTouch = true, CanQuery = true,
        Reflectance = 0, LocalTransparencyModifier = 0, CastShadow = true, Locked = false },
    Model = {},
    Humanoid = { Health = 100, MaxHealth = 100, WalkSpeed = 16, JumpPower = 50, JumpHeight = 7.2, UseJumpPower = true, HipHeight = 2,
        Sit = false, PlatformStand = false, AutoRotate = true, DisplayName = "", AutoJumpEnabled = true, NameDisplayDistance = 100,
        HealthDisplayDistance = 100, BreakJointsOnDeath = true, RequiresNeck = true, MoveDirection = v3new(0, 0, 0), FloorMaterial = "Air" },
    GuiObject = { Visible = true, BackgroundTransparency = 0, BorderSizePixel = 1, ZIndex = 1, LayoutOrder = 0, Rotation = 0,
        ClipsDescendants = false, Active = false, Selectable = false },
    TextLabel = { Text = "Label", TextSize = 14, TextWrapped = false, RichText = false, TextScaled = false, TextTransparency = 0, MaxVisibleGraphemes = -1 },
    TextButton = { Text = "Button", TextSize = 14, AutoButtonColor = true, TextTransparency = 0, Modal = false },
    TextBox = { Text = "", TextSize = 14, PlaceholderText = "", ClearTextOnFocus = true, TextEditable = true, MultiLine = false },
    ScrollingFrame = { ScrollingEnabled = true, ScrollBarThickness = 12 },
    LayerCollector = { Enabled = true, ResetOnSpawn = true },
    ScreenGui = { DisplayOrder = 0, IgnoreGuiInset = false },
    BillboardGui = { AlwaysOnTop = false, MaxDistance = math.huge, LightInfluence = 1 },
    UIScale = { Scale = 1 },
    UIGradient = { Rotation = 0, Enabled = true },
    UIStroke = { Thickness = 1, Transparency = 0, Enabled = true },
    IntValue = { Value = 0 }, NumberValue = { Value = 0 }, StringValue = { Value = "" }, BoolValue = { Value = false },
    Vector3Value = { Value = v3new() },
    Tool = { ToolTip = "", Enabled = true, RequiresHandle = true, CanBeDropped = true, ManualActivationOnly = false },
    Camera = { FieldOfView = 70 },
    Sound = { Volume = 0.5, Looped = false, Playing = false, SoundId = "", TimePosition = 0, PlaybackSpeed = 1, IsPlaying = false },
    Sky = { MoonTextureId = "rbxasset://sky/moon.jpg", SunTextureId = "", StarCount = 3000, CelestialBodiesShown = true },
    ProximityPrompt = { ActionText = "Interact", ObjectText = "", HoldDuration = 0, MaxActivationDistance = 10, Enabled = true, RequiresLineOfSight = true },
    ClickDetector = { MaxActivationDistance = 32 },
    Highlight = { FillTransparency = 0.5, OutlineTransparency = 0, Enabled = true },
    BlurEffect = { Size = 24, Enabled = true },
    Animator = {},
    Player = { AccountAge = 400, MembershipType = nil, Neutral = false, CameraMaxZoomDistance = 128, CameraMinZoomDistance = 0.5 },
    BodyVelocity = { MaxForce = v3new(4000, 4000, 4000), P = 1250, Velocity = v3new() },
    BodyGyro = { MaxTorque = v3new(4000, 0, 4000), P = 3000, D = 500 },
    VehicleSeat = { MaxSpeed = 25, Torque = 10, Throttle = 0, Steer = 0, TurnSpeed = 1 },
    Seat = { Disabled = false },
    ParticleEmitter = { Enabled = true }, Trail = { Enabled = true }, Beam = { Enabled = true }, Fire = { Enabled = true }, Smoke = { Enabled = true },
    Light = { Enabled = true, Brightness = 1, Range = 8 },
    Decal = { Transparency = 0, Texture = "" },
    Team = { AutoAssignable = true },
}
local function classDefault(class, k)
    local c = class
    while c do
        local d = Defaults[c]
        if d and d[k] ~= nil then return d[k], true end
        c = Super[c]
        if c == false then break end
    end
    local d = Defaults.Instance
    if d[k] ~= nil then return d[k], true end
    return nil, false
end

local EventNames = {}
for _, n in ipairs({ "Changed", "ChildAdded", "ChildRemoved", "DescendantAdded", "DescendantRemoving", "AncestryChanged", "Destroying",
    "AttributeChanged", "Died", "HealthChanged", "StateChanged", "Running", "Jumping", "Touched", "TouchEnded", "Activated", "Deactivated",
    "Equipped", "Unequipped", "MouseButton1Click", "MouseButton1Down", "MouseButton1Up", "MouseButton2Click", "MouseButton2Down", "MouseButton2Up",
    "MouseEnter", "MouseLeave", "MouseMoved", "InputBegan", "InputChanged", "InputEnded", "FocusLost", "Focused", "TouchTap", "TouchLongPress",
    "CharacterAdded", "CharacterRemoving", "CharacterAppearanceLoaded", "PlayerAdded", "PlayerRemoving", "Idled", "OnClientEvent", "OnServerEvent",
    "Event", "Triggered", "TriggerEnded", "PromptButtonHoldBegan", "PromptButtonHoldEnded", "MouseClick", "RightMouseClick", "Completed", "Ended",
    "Stopped", "DidLoop", "KeyframeReached", "Loaded", "AnimationPlayed", "Seated", "MoveToFinished", "FreeFalling", "GettingUp", "Climbing",
    "Strafing", "Swimming", "PlatformStanding", "FallingDown", "Ragdoll", "Chatted", "OnTeleport", "Played", "Paused", "Resumed",
    "SelectionGained", "SelectionLost", "ReturnPressedFromOnScreenKeyboard", "PlayerMembershipChanged" }) do
    EventNames[n] = true
end

local Methods = {}
local function priv(i) return P[i] end
M.priv = priv

local function fullName(i)
    local parts, cur = {}, i
    while cur do
        local p = P[cur]
        if p.class == "DataModel" then break end
        table.insert(parts, 1, p.props.Name)
        cur = p.parent
    end
    return table.concat(parts, ".")
end

local function getSignal(i, name)
    local p = P[i]
    local s = p.signals[name]
    if not s then
        s = newSignal(name)
        p.signals[name] = s
    end
    return s
end
M.signal = getSignal
local function fireIf(i, name, ...)
    local p = P[i]
    local s = p and p.signals[name]
    if s then s:Fire(...) end
end
M.fireIf = fireIf

local function propChanged(i, k)
    local p = P[i]
    if p.signals.Changed then p.signals.Changed:Fire(k) end
    local ps = p.propSignals and p.propSignals[k]
    if ps then ps:Fire() end
end

-- GUI geometry: computed on read
local function viewport()
    local cam = M.camera
    return cam and P[cam].props.ViewportSize or v2new(800, 400)
end
local function absSize(i)
    local p = P[i]
    if isA(p.class, "ScreenGui") or isA(p.class, "PlayerGui") or p.class == "Folder" or p.class == "CoreGui" or p.class == "BasePlayerGui" then
        return viewport()
    end
    if not gui2d(p.class) then
        if p.parent then return absSize(p.parent) end
        return viewport()
    end
    local size = p.props.Size or UDim2.new()
    local parentSize = p.parent and absSize(p.parent) or viewport()
    return v2new(parentSize.X * size.X.Scale + size.X.Offset, parentSize.Y * size.Y.Scale + size.Y.Offset)
end
local function absPos(i)
    local p = P[i]
    if not gui2d(p.class) then return v2new(0, 0) end
    local pos = p.props.Position or UDim2.new()
    local parentPos = (p.parent and gui2d(P[p.parent].class)) and absPos(p.parent) or v2new(0, 0)
    local parentSize = p.parent and absSize(p.parent) or viewport()
    local me = absSize(i)
    local ap = p.props.AnchorPoint or v2new(0, 0)
    return v2new(parentPos.X + parentSize.X * pos.X.Scale + pos.X.Offset - me.X * ap.X, parentPos.Y + parentSize.Y * pos.Y.Scale + pos.Y.Offset - me.Y * ap.Y)
end

local computed = {}
computed.AbsoluteSize = function(i) return absSize(i) end
computed.AbsolutePosition = function(i) return absPos(i) end
computed.AbsoluteContentSize = function(i) return v2new(100, 100) end
computed.TextBounds = function(i)
    local p = P[i]
    local text = tostring(p.props.Text or "")
    return v2new(#text * (p.props.TextSize or 14) * 0.5, p.props.TextSize or 14)
end
computed.ClassName = function(i) return P[i].class end
computed.Parent = function(i) return P[i].parent end
computed.Position = function(i)
    local p = P[i]
    if isA(p.class, "BasePart") then return (p.props.CFrame or CFrame.new()).Position end
    return p.props.Position
end
computed.Orientation = function(i)
    local p = P[i]
    if isA(p.class, "BasePart") then return v3new(0, 0, 0) end
    return p.props.Orientation
end
computed.CFrame = function(i)
    local p = P[i]
    if isA(p.class, "BasePart") then return p.props.CFrame or CFrame.new() end
    return p.props.CFrame
end
computed.Character = function(i) return P[i].props.Character end
computed.DistributedGameTime = function(i) if P[i].class == "Workspace" then return M.t + 5400 end return nil end

local function newInstance(class, parent)
    local i = setmetatable({}, InstMT)
    TYPE[i] = "Instance"
    P[i] = { class = class, props = { Name = class }, children = {}, parent = nil, signals = {}, attrs = {}, destroyed = false }
    if isA(class, "BasePart") then
        P[i].props.CFrame = CFrame.new()
        P[i].props.AssemblyLinearVelocity = v3new()
        P[i].props.AssemblyAngularVelocity = v3new()
        P[i].props.Velocity = v3new()
        P[i].props.Color = Color3.new(0.6, 0.6, 0.6)
    end
    if gui2d(class) then
        P[i].props.Size = UDim2.new()
        P[i].props.Position = UDim2.new()
        P[i].props.AnchorPoint = v2new(0, 0)
        P[i].props.BackgroundColor3 = Color3.new(1, 1, 1)
        P[i].props.TextColor3 = Color3.new(0, 0, 0)
    end
    if parent then i.Parent = parent end
    return i
end
M.newInstance = newInstance

local function setParent(i, newParent)
    local p = P[i]
    if p.destroyed then error("The Parent property of " .. p.props.Name .. " is locked", 3) end
    local old = p.parent
    if old == newParent then return end
    if newParent and (newParent == i or (function()
        local c = newParent
        while c do if c == i then return true end c = P[c].parent end
        return false
    end)()) then error("Attempt to set parent of " .. p.props.Name .. " to itself or a descendant", 3) end
    if old then
        local op = P[old]
        for idx, c in ipairs(op.children) do
            if c == i then table.remove(op.children, idx) break end
        end
        -- DescendantRemoving on old ancestors
        local cur = old
        while cur do
            local s = P[cur].signals.DescendantRemoving
            if s then s:Fire(i) end
            cur = P[cur].parent
        end
        fireIf(old, "ChildRemoved", i)
    end
    p.parent = newParent
    if newParent then
        local np = P[newParent]
        np.children[#np.children + 1] = i
    end
    propChanged(i, "Parent")
    fireIf(i, "AncestryChanged", i, newParent)
    if newParent then
        fireIf(newParent, "ChildAdded", i)
        -- DescendantAdded for i and its descendants on every ancestor that listens
        local listeners = {}
        local cur = newParent
        while cur do
            local s = P[cur].signals.DescendantAdded
            if s then listeners[#listeners + 1] = s end
            cur = P[cur].parent
        end
        if #listeners > 0 then
            local all = { i }
            for _, d in ipairs(i:GetDescendants()) do all[#all + 1] = d end
            for _, s in ipairs(listeners) do
                for _, d in ipairs(all) do s:Fire(d) end
            end
        end
    end
    if M.onReparent then M.onReparent(i, old, newParent) end
end

InstMT.__index = function(i, k)
    local p = P[i]
    if not p then return nil end
    local m = Methods[k]
    if m then
        local cls = Methods.__class[k]
        if not cls or isA(p.class, cls) then return m end
    end
    local cf = computed[k]
    if cf then
        local v = cf(i)
        if v ~= nil then return v end
    end
    local v = p.props[k]
    if v ~= nil then return v end
    if EventNames[k] then return getSignal(i, k) end
    local d, found = classDefault(p.class, k)
    if found then return d end
    for _, c in ipairs(p.children) do
        if P[c].props.Name == k then return c end
    end
    if p.service then
        local r = p.service[k]
        if r ~= nil then return r end
    end
    M.unknownProps[p.class .. "." .. tostring(k)] = (M.unknownProps[p.class .. "." .. tostring(k)] or 0) + 1
    return nil
end
InstMT.__newindex = function(i, k, v)
    local p = P[i]
    if k == "Parent" then return setParent(i, v) end
    if k == "ClassName" then error("ClassName is read-only", 2) end
    if isA(p.class, "BasePart") then
        if k == "Position" then
            local c = p.props.CFrame
            local old = c
            p.props.CFrame = c - c.Position + v
            if M.onMove then M.onMove(i, old, p.props.CFrame) end
            propChanged(i, "Position")
            propChanged(i, "CFrame")
            return
        elseif k == "CFrame" then
            if not isCF(v) then error("bad CFrame value", 2) end
            local old = p.props.CFrame
            p.props.CFrame = v
            if M.onMove then M.onMove(i, old, v) end
            propChanged(i, "CFrame")
            return
        elseif k == "Orientation" then
            return
        end
    end
    if p.class == "Humanoid" then
        if k == "Health" then
            local maxh = p.props.MaxHealth or 100
            local old = p.props.Health or 100
            v = math.clamp(v, 0, maxh)
            p.props.Health = v
            if v ~= old then
                propChanged(i, "Health")
                fireIf(i, "HealthChanged", v)
            end
            if v <= 0 and old > 0 then fireIf(i, "Died") end
            return
        elseif k == "MaxHealth" then
            p.props.MaxHealth = v
            if (p.props.Health or 100) > v then p.props.Health = v end
            propChanged(i, k)
            return
        end
    end
    if k == "Name" then v = tostring(v) end
    local old = p.props[k]
    p.props[k] = v
    if old ~= v then
        propChanged(i, k)
        if k == "Value" and isA(p.class, "ValueBase") then end
    end
end
InstMT.__tostring = function(i) return P[i] and P[i].props.Name or "Instance" end

Methods.__class = {}
local function method(name, fn, cls)
    Methods[name] = fn
    if cls then Methods.__class[name] = cls end
end
method("IsA", function(self, c) return isA(P[self].class, c) end)
method("FindFirstChild", function(self, name, rec)
    for _, c in ipairs(P[self].children) do
        if P[c].props.Name == name then return c end
    end
    if rec then
        for _, c in ipairs(P[self].children) do
            local r = c:FindFirstChild(name, true)
            if r then return r end
        end
    end
    return nil
end)
method("FindFirstChildOfClass", function(self, cls)
    for _, c in ipairs(P[self].children) do
        if P[c].class == cls then return c end
    end
    return nil
end)
method("FindFirstChildWhichIsA", function(self, cls, rec)
    for _, c in ipairs(P[self].children) do
        if isA(P[c].class, cls) then return c end
    end
    if rec then
        for _, c in ipairs(P[self].children) do
            local r = c:FindFirstChildWhichIsA(cls, true)
            if r then return r end
        end
    end
    return nil
end)
method("FindFirstAncestor", function(self, name)
    local cur = P[self].parent
    while cur do
        if P[cur].props.Name == name then return cur end
        cur = P[cur].parent
    end
    return nil
end)
method("FindFirstAncestorOfClass", function(self, cls)
    local cur = P[self].parent
    while cur do
        if P[cur].class == cls then return cur end
        cur = P[cur].parent
    end
    return nil
end)
method("FindFirstAncestorWhichIsA", function(self, cls)
    local cur = P[self].parent
    while cur do
        if isA(P[cur].class, cls) then return cur end
        cur = P[cur].parent
    end
    return nil
end)
-- PROFILE = true: how many objects the hub walks, per line of the hub (finds scans that are too heavy for a phone)
M.prof = {}
local function profAdd(kind, n)
    if not getfenv(0).PROFILE then return end
    for level = 3, 6 do
        local src, line = debug.info(level, "sl")
        if src == "hub" then
            local key = kind .. " hub:" .. tostring(line)
            local e = M.prof[key] or { calls = 0, nodes = 0 }
            e.calls, e.nodes = e.calls + 1, e.nodes + n
            M.prof[key] = e
            return
        end
    end
end
function M.profReport(seconds, top)
    local list = {}
    for k, e in pairs(M.prof) do list[#list + 1] = { k = k, calls = e.calls, nodes = e.nodes } end
    table.sort(list, function(a, b) return a.nodes > b.nodes end)
    for i = 1, math.min(top or 15, #list) do
        local e = list[i]
        print(string.format("PROF %-28s calls/s %7.1f  objects/s %9.0f", e.k, e.calls / seconds, e.nodes / seconds))
    end
end
method("GetChildren", function(self)
    local c = table.clone(P[self].children)
    profAdd("GetChildren", #c)
    return c
end)
method("GetDescendants", function(self)
    local out = {}
    local function walk(i)
        for _, c in ipairs(P[i].children) do
            out[#out + 1] = c
            walk(c)
        end
    end
    walk(self)
    profAdd("GetDescendants", #out)
    return out
end)
method("IsDescendantOf", function(self, anc)
    local cur = P[self].parent
    while cur do
        if cur == anc then return true end
        cur = P[cur].parent
    end
    return false
end)
method("IsAncestorOf", function(self, d) return d:IsDescendantOf(self) end)
method("GetFullName", function(self) return fullName(self) end)
method("Destroy", function(self)
    local p = P[self]
    if p.destroyed then return end
    fireIf(self, "Destroying")
    for _, c in ipairs(table.clone(p.children)) do c:Destroy() end
    if p.parent then setParent(self, nil) end
    p.destroyed = true
    for _, s in pairs(p.signals) do
        for _, c in ipairs(table.clone(s._conns)) do c.Connected = false end
        s._conns = {}
    end
end)
method("Remove", function(self) setParent(self, nil) end)
method("ClearAllChildren", function(self) for _, c in ipairs(table.clone(P[self].children)) do c:Destroy() end end)
method("Clone", function(self)
    local p = P[self]
    local n = newInstance(p.class)
    for k, v in pairs(p.props) do P[n].props[k] = v end
    for k, v in pairs(p.attrs) do P[n].attrs[k] = v end
    for _, c in ipairs(p.children) do
        local cc = c:Clone()
        cc.Parent = n
    end
    return n
end)
method("WaitForChild", function(self, name, timeout)
    local t0 = M.t
    while true do
        local c = self:FindFirstChild(name)
        if c then return c end
        if timeout and M.t - t0 >= timeout then return nil end
        if not coroutine.isyieldable() then error("WaitForChild outside a thread: " .. name) end
        task.wait()
    end
end)
method("GetAttributes", function(self) return table.clone(P[self].attrs) end)
method("GetAttribute", function(self, k) return P[self].attrs[k] end)
method("SetAttribute", function(self, k, v)
    P[self].attrs[k] = v
    fireIf(self, "AttributeChanged", k)
end)
method("GetAttributeChangedSignal", function(self, k) return getSignal(self, "Attr_" .. k) end)
method("GetPropertyChangedSignal", function(self, k)
    local p = P[self]
    p.propSignals = p.propSignals or {}
    local s = p.propSignals[k]
    if not s then
        s = newSignal(k)
        p.propSignals[k] = s
    end
    return s
end)
method("GetTags", function(self) return {} end)
method("HasTag", function(self) return false end)
method("AddTag", function(self) end)
method("GetDebugId", function(self) return tostring(self) end)
-- PVInstance
local function firstPart(self)
    local p = P[self]
    if p.props.PrimaryPart and P[p.props.PrimaryPart] and P[p.props.PrimaryPart].parent then return p.props.PrimaryPart end
    return self:FindFirstChildWhichIsA("BasePart", true)
end
method("GetPivot", function(self)
    local p = P[self]
    if isA(p.class, "BasePart") then return p.props.CFrame end
    if p.props.WorldPivot then return p.props.WorldPivot end
    local fp = firstPart(self)
    if fp then return P[fp].props.CFrame end
    return CFrame.new()
end)
method("PivotTo", function(self, cf)
    local p = P[self]
    if isA(p.class, "BasePart") then self.CFrame = cf return end
    local cur = self:GetPivot()
    local delta = cf * cur:Inverse()
    for _, d in ipairs(self:GetDescendants()) do
        if isA(P[d].class, "BasePart") then d.CFrame = delta * P[d].props.CFrame end
    end
    if p.props.WorldPivot then p.props.WorldPivot = cf end
end)
method("SetPrimaryPartCFrame", function(self, cf) self:PivotTo(cf) end)
method("GetPrimaryPartCFrame", function(self) return self:GetPivot() end)
-- axis-aligned box around the parts of a model (rotation ignored, enough for the tests)
local function partsBox(self)
    local lo, hi
    for _, d in ipairs(self:GetDescendants()) do
        if isA(P[d].class, "BasePart") then
            local c, sz = P[d].props.CFrame.Position, P[d].props.Size or v3new(1, 1, 1)
            local a, b = c - sz / 2, c + sz / 2
            lo = lo and v3new(math.min(lo.X, a.X), math.min(lo.Y, a.Y), math.min(lo.Z, a.Z)) or a
            hi = hi and v3new(math.max(hi.X, b.X), math.max(hi.Y, b.Y), math.max(hi.Z, b.Z)) or b
        end
    end
    if not lo then return self:GetPivot(), v3new(0, 0, 0) end
    return CFrame.new((lo + hi) / 2), hi - lo
end
method("DistanceFromCharacter", function(self, pos)
    local c = P[self].props.Character
    local r = c and c:FindFirstChild("HumanoidRootPart")
    if not r then return 0 end
    return (r.Position - pos).Magnitude
end, "Player")
method("GetBoundingBox", function(self) return partsBox(self) end)
method("GetExtentsSize", function(self) local _, size = partsBox(self) return size end)
method("MoveTo", function(self, pos) self:PivotTo(CFrame.new(pos)) end)
method("BreakJoints", function(self) end)
method("GetConnectedParts", function(self) return {} end, "BasePart")
method("GetTouchingParts", function(self) return {} end, "BasePart")
method("ApplyImpulse", function(self) end, "BasePart")
method("SetNetworkOwner", function(self) end, "BasePart")
method("GetNetworkOwner", function(self) return nil end, "BasePart")
-- Humanoid
method("EquipTool", function(self, tool)
    local char = P[self].parent
    if not (tool and char) then return end
    for _, c in ipairs(char:GetChildren()) do
        if c:IsA("Tool") and c ~= tool then
            local plr = M.playerOf and M.playerOf(char)
            c.Parent = plr and plr:FindFirstChildOfClass("Backpack") or nil
        end
    end
    tool.Parent = char
    fireIf(tool, "Equipped")
end, "Humanoid")
method("UnequipTools", function(self)
    local char = P[self].parent
    if not char then return end
    local plr = M.playerOf and M.playerOf(char)
    for _, c in ipairs(char:GetChildren()) do
        if c:IsA("Tool") then c.Parent = plr and plr:FindFirstChildOfClass("Backpack") or nil end
    end
end, "Humanoid")
method("ChangeState", function(self, st) P[self].state = st end, "Humanoid")
method("GetState", function(self) return P[self].state or Enum.HumanoidStateType.Running end, "Humanoid")
method("SetStateEnabled", function(self) end, "Humanoid")
method("GetStateEnabled", function(self) return true end, "Humanoid")
method("Move", function(self, dir) P[self].props.MoveDirection = dir end, "Humanoid")
method("MoveTo", function(self, pos) P[self].moveTo = pos end, "Humanoid")
method("TakeDamage", function(self, d) self.Health = self.Health - d end, "Humanoid")
method("LoadAnimation", function(self, anim) return M.newTrack() end)
method("GetPlayingAnimationTracks", function(self) return P[self].tracks or {} end)
method("GetAppliedDescription", function(self) return newInstance("HumanoidDescription") end, "Humanoid")
-- Tool
method("Activate", function(self)
    fireIf(self, "Activated")
    if M.onActivate then M.onActivate(self) end
end, "Tool")
method("Deactivate", function(self) fireIf(self, "Deactivated") end, "Tool")
-- Sound
method("Play", function(self)
    local p = P[self]
    if p.class == "Sound" then
        p.props.Playing, p.props.IsPlaying = true, true
        return
    end
    if p.tweenPlay then return p.tweenPlay() end
end)
method("Stop", function(self) P[self].props.Playing = false end, "Sound")
method("Pause", function(self) P[self].props.Playing = false end, "Sound")
method("Resume", function(self) P[self].props.Playing = true end, "Sound")
-- Values
-- Remotes: routed through the namecall hook
local function routed(name)
    return function(self, ...) return M.namecall(self, name, ...) end
end
method("FireServer", routed("FireServer"), "BaseRemoteEvent")
method("InvokeServer", routed("InvokeServer"), "RemoteFunction")
method("Fire", function(self, ...) getSignal(self, "Event"):Fire(...) end, "BindableEvent")
method("Invoke", function(self, ...)
    local cb = P[self].props.OnInvoke
    if cb then return cb(...) end
end, "BindableFunction")
-- ProximityPrompt
method("InputHoldBegin", function(self) end, "ProximityPrompt")
method("InputHoldEnd", function(self) end, "ProximityPrompt")
-- Camera
method("WorldToViewportPoint", function(self, pos)
    local cam = P[self].props.CFrame or CFrame.new()
    local rel = cam:PointToObjectSpace(pos)
    local vp = P[self].props.ViewportSize or v2new(800, 400)
    if rel.Z >= 0 then return v3new(-1, -1, rel.Z), false end
    local f = (vp.Y / 2) / math.tan(math.rad((P[self].props.FieldOfView or 70) / 2))
    local x = vp.X / 2 + rel.X / -rel.Z * f
    local y = vp.Y / 2 - rel.Y / -rel.Z * f
    return v3new(x, y, -rel.Z), x >= 0 and y >= 0 and x <= vp.X and y <= vp.Y
end, "Camera")
method("WorldToScreenPoint", function(self, pos) return self:WorldToViewportPoint(pos) end, "Camera")
method("ViewportPointToRay", function(self, x, y) return Ray.new(v3new(), v3new(0, 0, -1)) end, "Camera")
method("ScreenPointToRay", function(self, x, y) return Ray.new(v3new(), v3new(0, 0, -1)) end, "Camera")
-- Workspace
method("Raycast", function(self, origin, dir, params) return nil end, "Workspace")
method("FindPartOnRay", function(self) return nil, v3new() end, "Workspace")
method("FindPartOnRayWithIgnoreList", function(self) return nil, v3new() end, "Workspace")
method("GetPartBoundsInRadius", function(self) return {} end, "Workspace")
method("GetPartBoundsInBox", function(self) return {} end, "Workspace")
method("GetServerTimeNow", function(self) return M.epoch + M.t end, "Workspace")
-- GUI
method("TweenPosition", function(self, pos) self.Position = pos return true end, "GuiObject")
method("TweenSize", function(self, size) self.Size = size return true end, "GuiObject")
method("TweenSizeAndPosition", function(self, size, pos) self.Size, self.Position = size, pos return true end, "GuiObject")
method("CaptureFocus", function(self) end, "TextBox")
method("ReleaseFocus", function(self) end, "TextBox")
method("IsFocused", function(self) return false end, "TextBox")

-- Player
method("GetMouse", function(self)
    local p = P[self]
    if not p.mouse then
        local mouse = newInstance("Mouse")
        P[mouse].props.Hit = CFrame.new()
        P[mouse].props.X, P[mouse].props.Y = 400, 200
        for _, n in ipairs({ "Button1Down", "Button1Up", "Button2Down", "Button2Up", "Move", "KeyDown", "KeyUp", "WheelForward", "WheelBackward" }) do
            P[mouse].props[n] = newSignal(n)
        end
        p.mouse = mouse
    end
    return p.mouse
end, "Player")
method("Kick", function(self, msg) M.kicked = msg or true end, "Player")
method("GetRankInGroup", function() return 0 end, "Player")
method("IsInGroup", function() return false end, "Player")
method("IsFriendsWith", function() return false end, "Player")
method("LoadCharacter", function() end, "Player")
method("GetNetworkPing", function() return 0.08 end, "Player")
Super.Mouse = "Instance"

-- animation tracks
function M.newTrack(props)
    local tr = newInstance("AnimationTrack")
    local pp = P[tr].props
    pp.Length, pp.Speed, pp.Looped, pp.IsPlaying, pp.Priority = 0.5, 1, false, true, Enum.AnimationPriority.Action
    for k, v in pairs(props or {}) do pp[k] = v end
    return tr
end
method("AdjustSpeed", function(self, s) P[self].props.Speed = s end, "AnimationTrack")

-- Instance.new
Instance = {}
function Instance.new(class, parent)
    if type(class) ~= "string" then error("Instance.new: class name expected", 2) end
    if Super[class] == nil and class ~= "HumanoidDescription" and class ~= "Sound" then warnOnce("cls" .. class, "Instance.new of unknown class " .. class) end
    return newInstance(class, parent)
end
Instance.fromExisting = function(i) return i:Clone() end

-- ---------------------------------------------------------------------------
-- the DataModel and services
-- ---------------------------------------------------------------------------
local game = newInstance("DataModel")
P[game].props.Name = "Game"
M.game = game
local services = {}
local function service(class, name, extra)
    local s = newInstance(class)
    P[s].props.Name = name or class
    P[s].service = extra or {}
    P[s].parent = game
    table.insert(P[game].children, s)
    services[class] = s
    if name and name ~= class then services[name] = s end
    return s
end
M.services = services

local ws = service("Workspace", "Workspace")
M.workspace = ws
P[ws].props.Gravity = 196.2
P[ws].props.FallenPartsDestroyHeight = -500
P[ws].props.StreamingEnabled = true
local cam = newInstance("Camera", ws)
cam.Name = "Camera"
P[cam].props.ViewportSize = v2new(800, 400)
P[cam].props.CFrame = CFrame.new(0, 50, 50)
P[cam].props.CameraType = Enum.CameraType.Custom
M.camera = cam
P[ws].props.CurrentCamera = cam
workspace = ws
Workspace = ws

local RunService = service("RunService", "Run Service")
P[RunService].service = {
    IsStudio = function() return false end, IsClient = function() return true end, IsServer = function() return false end,
    IsRunning = function() return true end, Set3dRenderingEnabled = function(_, v) M.render3d = v end,
    BindToRenderStep = function(_, name, prio, fn) M.renderBinds[name] = fn end,
    UnbindFromRenderStep = function(_, name) M.renderBinds[name] = nil end,
}
M.renderBinds = {}
M.Heartbeat = newSignal("Heartbeat")
M.RenderStepped = newSignal("RenderStepped")
M.Stepped = newSignal("Stepped")
M.PreSimulation = newSignal("PreSimulation")
M.PostSimulation = newSignal("PostSimulation")
P[RunService].props.Heartbeat = M.Heartbeat
P[RunService].props.RenderStepped = M.RenderStepped
P[RunService].props.Stepped = M.Stepped
P[RunService].props.PreSimulation = M.PreSimulation
P[RunService].props.PostSimulation = M.PostSimulation
P[RunService].props.PreRender = M.RenderStepped

local Players = service("Players", "Players")
P[Players].props.MaxPlayers = 12
P[Players].service = {
    GetPlayers = function(self)
        local out = {}
        for _, c in ipairs(P[self].children) do if P[c].class == "Player" then out[#out + 1] = c end end
        return out
    end,
    GetPlayerFromCharacter = function(self, char)
        for _, c in ipairs(P[self].children) do if P[c].class == "Player" and P[c].props.Character == char then return c end end
        return nil
    end,
    GetPlayerByUserId = function(self, id)
        for _, c in ipairs(P[self].children) do if P[c].class == "Player" and P[c].props.UserId == id then return c end end
        return nil
    end,
    GetUserIdFromNameAsync = function(_, name) return 1000 + #name end,
    GetNameFromUserIdAsync = function(_, id) return "User" .. tostring(id) end,
    GetFriendsAsync = function() return { GetCurrentPage = function() return {} end, IsFinished = true } end,
}
M.Players = Players
function M.playerOf(char)
    for _, c in ipairs(P[Players].children) do
        if P[c].class == "Player" and P[c].props.Character == char then return c end
    end
    return nil
end

service("TweenService", "TweenService")
P[services.TweenService].service = {
    Create = function(_, inst, info, goal)
        local tw = newInstance("Tween")
        local tp = P[tw]
        tp.props.PlaybackState = Enum.PlaybackState.Begin
        tp.tweenPlay = function()
            for k, v in pairs(goal) do pcall(function() inst[k] = v end) end
            tp.props.PlaybackState = Enum.PlaybackState.Completed
            local time = (info and info.Time) or 1
            task.delay(time, function() fireIf(tw, "Completed", Enum.PlaybackState.Completed) end)
        end
        P[tw].service = { Cancel = function() end, Pause = function() end }
        return tw
    end,
    GetValue = function(_, a) return a end,
}
Super.Tween = "Instance"

local UIS = service("UserInputService", "UserInputService")
P[UIS].props.TouchEnabled = true
P[UIS].props.KeyboardEnabled = false
P[UIS].props.MouseEnabled = false
P[UIS].props.GamepadEnabled = false
P[UIS].props.MouseIconEnabled = true
P[UIS].props.MouseBehavior = Enum.MouseBehavior.Default
P[UIS].service = {
    GetMouseLocation = function() return v2new(400, 200) end,
    IsKeyDown = function(_, k) return M.keysDown[k] == true end,
    IsMouseButtonPressed = function() return false end,
    GetFocusedTextBox = function() return nil end,
    GetKeysPressed = function() return {} end,
    GetLastInputType = function() return Enum.UserInputType.Touch end,
    GetMouseDelta = function() return v2new(0, 0) end,
}
M.keysDown = {}
for _, n in ipairs({ "InputBegan", "InputChanged", "InputEnded", "JumpRequest", "TouchStarted", "TouchEnded", "TouchMoved", "WindowFocused", "WindowFocusReleased", "TextBoxFocused", "TextBoxFocusReleased", "LastInputTypeChanged" }) do
    P[UIS].props[n] = newSignal(n)
end

local RS = service("ReplicatedStorage", "ReplicatedStorage")
M.ReplicatedStorage = RS
local Http = service("HttpService", "HttpService")
local TeleportService = service("TeleportService", "TeleportService")
P[TeleportService].service = {
    Teleport = function(_, placeId, plr) M.teleports[#M.teleports + 1] = { place = placeId } end,
    TeleportToPlaceInstance = function(_, placeId, job, plr) M.teleports[#M.teleports + 1] = { place = placeId, job = job } end,
    TeleportAsync = function(_, placeId) M.teleports[#M.teleports + 1] = { place = placeId } end,
    GetLocalPlayerTeleportData = function() return nil end,
}
local Lighting = service("Lighting", "Lighting")
for k, v in pairs({ ClockTime = 14, Brightness = 2, FogEnd = 100000, FogStart = 0, GlobalShadows = true, Ambient = Color3.new(0.5, 0.5, 0.5),
    OutdoorAmbient = Color3.new(0.5, 0.5, 0.5), ExposureCompensation = 0, EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1 }) do
    P[Lighting].props[k] = v
end
local sky = newInstance("Sky", Lighting)
sky.Name = "Sky"
local VU = service("VirtualUser", "VirtualUser")
P[VU].service = {
    CaptureController = function() M.taps = M.taps + 1 end,
    ClickButton1 = function() M.taps = M.taps + 1 end,
    ClickButton2 = function() M.taps = M.taps + 1 end,
    Button1Down = function() M.taps = M.taps + 1 end, Button1Up = function() M.taps = M.taps + 1 end,
    Button2Down = function() M.taps = M.taps + 1 end, Button2Up = function() M.taps = M.taps + 1 end,
    SetKeyDown = function() M.taps = M.taps + 1 end, SetKeyUp = function() M.taps = M.taps + 1 end,
    TypeKey = function() M.taps = M.taps + 1 end, MoveMouse = function() M.taps = M.taps + 1 end,
}
local VIM = service("VirtualInputManager", "VirtualInputManager")
P[VIM].service = {
    SendMouseButtonEvent = function() M.taps = M.taps + 1 end,
    SendKeyEvent = function() M.taps = M.taps + 1 end,
    SendTouchEvent = function() M.taps = M.taps + 1 end,
    SendMouseMoveEvent = function() M.taps = M.taps + 1 end,
}
local CoreGui = service("CoreGui", "CoreGui")
local CollectionService = service("CollectionService", "CollectionService")
P[CollectionService].service = {
    GetTagged = function() return {} end, HasTag = function() return false end, AddTag = function() end, RemoveTag = function() end,
    GetInstanceAddedSignal = function() return newSignal("x") end, GetInstanceRemovedSignal = function() return newSignal("x") end,
}
service("SoundService", "SoundService")
local Stats = service("Stats", "Stats")
P[Stats].service = { GetTotalMemoryUsageMb = function() return 900 end }
service("Teams", "Teams")
service("StarterGui", "StarterGui")
P[services.StarterGui].service = { SetCore = function() end, GetCore = function() return nil end, SetCoreGuiEnabled = function() end }
service("StarterPlayer", "StarterPlayer")
service("ContextActionService", "ContextActionService")
P[services.ContextActionService].service = { BindAction = function() end, UnbindAction = function() end }
service("GuiService", "GuiService")
P[services.GuiService].service = { GetGuiInset = function() return v2new(0, 36), v2new(0, 0) end }
service("MarketplaceService", "MarketplaceService")
P[services.MarketplaceService].service = {
    GetProductInfo = function() return { Name = "Blox Fruits" } end,
    UserOwnsGamePassAsync = function() return false end,
}
service("TextChatService", "TextChatService")
service("Chat", "Chat")
service("PathfindingService", "PathfindingService")
service("ProximityPromptService", "ProximityPromptService")
service("LogService", "LogService")
service("ScriptContext", "ScriptContext")
service("NetworkClient", "NetworkClient")
service("BadgeService", "BadgeService")
service("GroupService", "GroupService")
service("PhysicsService", "PhysicsService")
local ugs = newInstance("UserGameSettings")
P[ugs].props.MasterVolume = 1
P[ugs].props.SavedQualityLevel = Enum.SavedQualitySetting.Automatic
Super.UserGameSettings = "Instance"
function UserSettings()
    return { GetService = function(_, n) return ugs end }
end
settings = function()
    return { Rendering = { QualityLevel = Enum.QualityLevel.Automatic }, Network = {}, Physics = {} }
end

local gameProps = P[game].props
gameProps.PlaceId = 4442272183
gameProps.GameId = 994732206
gameProps.JobId = "a1b2c3d4-1111-2222-3333-444455556666"
gameProps.PlaceVersion = 3101
gameProps.CreatorId = 4372130
gameProps.PrivateServerId = ""
P[game].service = {
    GetService = function(_, name)
        local s = services[name]
        if not s then
            s = service(name, name)
            warnOnce("svc" .. name, "GetService of unmodelled service " .. name)
        end
        return s
    end,
    FindService = function(_, name) return services[name] end,
    IsLoaded = function() return true end,
    HttpGet = function(_, url)
        M.http[#M.http + 1] = url
        if M.onHttpGet then return M.onHttpGet(url) end
        return ""
    end,
    HttpGetAsync = function(self, url) return P[game].service.HttpGet(self, url) end,
    GetObjects = function() return {} end,
    BindToClose = function() end,
}
P[game].props.Loaded = newSignal("Loaded")
P[game].props.Workspace = ws
P[game].props.Players = Players
P[game].props.Lighting = Lighting
P[game].props.ReplicatedStorage = RS
getfenv(1).game = game
getfenv(1).Game = game

-- HttpService: JSON
local function jsonEncode(v)
    local t = type(v)
    if v == nil then return "null" end
    if t == "boolean" then return tostring(v) end
    if t == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return "null" end
        if math.floor(v) == v and math.abs(v) < 1e15 then return string.format("%d", v) end
        return string.format("%.14g", v)
    end
    if t == "string" then
        return '"' .. v:gsub('[%c"\\]', function(c)
            if c == '"' then return '\\"' elseif c == "\\" then return "\\\\" elseif c == "\n" then return "\\n" elseif c == "\r" then return "\\r" elseif c == "\t" then return "\\t" end
            return string.format("\\u%04x", string.byte(c))
        end) .. '"'
    end
    if t == "table" and getmetatable(v) == nil then
        local n = #v
        local count = 0
        for _ in pairs(v) do count = count + 1 end
        if count == 0 then return "[]" end
        if n > 0 and count == n then
            local parts = {}
            for i = 1, n do parts[i] = jsonEncode(v[i]) end
            return "[" .. table.concat(parts, ",") .. "]"
        end
        local parts = {}
        for k, val in pairs(v) do
            if type(k) == "string" or type(k) == "number" then
                parts[#parts + 1] = jsonEncode(tostring(k)) .. ":" .. jsonEncode(val)
            end
        end
        table.sort(parts)
        return "{" .. table.concat(parts, ",") .. "}"
    end
    return "null"
end
local function jsonDecode(s)
    local pos = 1
    local function ws_()
        local _, e = string.find(s, "^[ \n\r\t]*", pos)
        pos = e + 1
    end
    local value
    local function str()
        pos = pos + 1
        local out = {}
        while true do
            local c = string.sub(s, pos, pos)
            if c == "" then error("JSON: unterminated string") end
            if c == '"' then pos = pos + 1 break end
            if c == "\\" then
                local n = string.sub(s, pos + 1, pos + 1)
                local map = { n = "\n", r = "\r", t = "\t", b = "\b", f = "\f", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }
                if n == "u" then
                    local hex = string.sub(s, pos + 2, pos + 5)
                    out[#out + 1] = utf8.char(tonumber(hex, 16))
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
    value = function()
        ws_()
        local c = string.sub(s, pos, pos)
        if c == "{" then
            pos = pos + 1
            local obj = {}
            ws_()
            if string.sub(s, pos, pos) == "}" then pos = pos + 1 return obj end
            while true do
                ws_()
                if string.sub(s, pos, pos) ~= '"' then error("JSON: key expected at " .. pos) end
                local k = str()
                ws_()
                if string.sub(s, pos, pos) ~= ":" then error("JSON: colon expected") end
                pos = pos + 1
                obj[k] = value()
                ws_()
                local d = string.sub(s, pos, pos)
                pos = pos + 1
                if d == "}" then return obj end
                if d ~= "," then error("JSON: comma expected at " .. pos) end
            end
        elseif c == "[" then
            pos = pos + 1
            local arr = {}
            ws_()
            if string.sub(s, pos, pos) == "]" then pos = pos + 1 return arr end
            while true do
                arr[#arr + 1] = value()
                ws_()
                local d = string.sub(s, pos, pos)
                pos = pos + 1
                if d == "]" then return arr end
                if d ~= "," then error("JSON: comma expected in array") end
            end
        elseif c == '"' then
            return str()
        elseif string.sub(s, pos, pos + 3) == "true" then pos = pos + 4 return true
        elseif string.sub(s, pos, pos + 4) == "false" then pos = pos + 5 return false
        elseif string.sub(s, pos, pos + 3) == "null" then pos = pos + 4 return nil
        else
            local num = string.match(s, "^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
            if not num or num == "" then error("JSON: unexpected '" .. c .. "' at " .. pos) end
            pos = pos + #num
            return tonumber(num)
        end
    end
    if type(s) ~= "string" then error("JSONDecode: string expected") end
    local v = value()
    ws_()
    if pos <= #s then error("JSON: trailing data at " .. pos) end
    return v
end
M.jsonEncode, M.jsonDecode = jsonEncode, jsonDecode
local guidN = 0
P[Http].service = {
    JSONEncode = function(_, v) return jsonEncode(v) end,
    JSONDecode = function(_, s) return jsonDecode(s) end,
    GenerateGUID = function(_, braces)
        guidN = guidN + 1
        local g = string.format("%08x-0000-4000-8000-%012x", 0x1234abcd + guidN, guidN)
        return braces == false and g or "{" .. g .. "}"
    end,
    UrlEncode = function(_, s) return s end,
    GetAsync = function(_, url) return "{}" end,
    PostAsync = function() return "{}" end,
    RequestAsync = function() return { StatusCode = 200, Body = "{}", Success = true } end,
}

-- require for ModuleScripts
local realRequire = require
function require(m)
    if typeof(m) == "Instance" then
        local p = P[m]
        if p.module ~= nil then
            if type(p.module) == "function" then return p.module() end
            return p.module
        end
        error("Requested module experienced an error while loading: " .. fullName(m), 2)
    end
    return realRequire(m)
end

-- ---------------------------------------------------------------------------
-- remotes and the namecall hook
-- ---------------------------------------------------------------------------
M.hook = nil
M.ncmStack = {}
M.gameCalling = 0
M.calls = {} -- every remote call that reached the server: { remote=, method=, args=, t=, byGame= }
M.HANG = {}
local function realCall(self, method, ...)
    local args = table.pack(...)
    local entry = { remote = self, method = method, args = args, t = M.t, byGame = M.gameCalling > 0 }
    M.calls[#M.calls + 1] = entry
    if #M.calls > 4000 then table.remove(M.calls, 1) end
    if method == "FireServer" then
        if M.onFire then M.onFire(self, entry, ...) end
        return nil
    end
    if method == "InvokeServer" then
        M.noteYield("InvokeServer " .. tostring((...)))
        if not M.onInvoke then return nil end
        local res = table.pack(M.onInvoke(self, entry, ...))
        if res[1] == M.HANG then
            if coroutine.isyieldable() then coroutine.yield() end -- never resumed
            return nil
        end
        if type(res[1]) == "table" and res[1].delay and getmetatable(res[1]) == M.DELAY then
            task.wait(res[1].delay)
            return table.unpack(res[1].values, 1, res[1].values.n)
        end
        return table.unpack(res, 1, res.n)
    end
end
M.DELAY = {}
function M.delayed(seconds, ...)
    return setmetatable({ delay = seconds, values = table.pack(...) }, M.DELAY)
end
function M.namecall(self, method, ...)
    if M.hook then
        table.insert(M.ncmStack, method)
        local res = table.pack(pcall(M.hook, self, ...))
        table.remove(M.ncmStack)
        if not res[1] then error(res[2], 2) end
        return table.unpack(res, 2, res.n)
    end
    return realCall(self, method, ...)
end
-- the game's own scripts calling a remote
function M.asGame(fn, ...)
    M.gameCalling = M.gameCalling + 1
    local ok, err = pcall(fn, ...)
    M.gameCalling = M.gameCalling - 1
    if not ok then error(err, 2) end
end

-- ---------------------------------------------------------------------------
-- executor functions (Delta-like)
-- ---------------------------------------------------------------------------
M.genv = {}
function getgenv() return M.genv end
function getrenv() return getfenv(0) end
function hookmetamethod(obj, name, fn)
    if name ~= "__namecall" then return function() end end
    local prev = M.hook
    M.hook = fn
    return function(self, ...)
        local method = M.ncmStack[#M.ncmStack]
        if prev then return prev(self, ...) end
        return realCall(self, method, ...)
    end
end
function getnamecallmethod() return M.ncmStack[#M.ncmStack] end
function checkcaller() return M.gameCalling == 0 end
function newcclosure(f) return f end
function iscclosure() return false end
function islclosure() return true end
function identifyexecutor() return "Delta", "2.0" end
getexecutorname = identifyexecutor
function writefile(name, data)
    if type(name) ~= "string" then error("writefile: bad name") end
    M.files[name] = tostring(data)
end
function appendfile(name, data) M.files[name] = (M.files[name] or "") .. tostring(data) end
function readfile(name)
    local d = M.files[name]
    if d == nil then error("readfile: file does not exist: " .. tostring(name)) end
    return d
end
function isfile(name) return M.files[name] ~= nil end
function delfile(name) M.files[name] = nil end
function isfolder(name) return M.folders and M.folders[name] or false end
function makefolder(name) M.folders = M.folders or {} M.folders[name] = true end
function listfiles(folder)
    local out = {}
    for k in pairs(M.files) do out[#out + 1] = k end
    return out
end
function setclipboard(s) M.clip = tostring(s) end
toclipboard = setclipboard
function request(req)
    M.http[#M.http + 1] = req.Url
    if M.onRequest then return M.onRequest(req) end
    return { StatusCode = 200, Body = "{}", Success = true, Headers = {} }
end
http_request = request
function queue_on_teleport(s) M.queued[#M.queued + 1] = s end
function sethiddenproperty(obj, k, v) M.hidden = M.hidden or {} M.hidden[k] = v end
function gethiddenproperty(obj, k) return M.hidden and M.hidden[k] end
function firetouchinterest(a, b, n) M.touches = (M.touches or 0) + 1 if M.onTouch then M.onTouch(a, b, n) end end
function fireproximityprompt(p) M.prompts = (M.prompts or 0) + 1 if M.onPrompt then M.onPrompt(p) end end
function fireclickdetector(c) M.clicks = (M.clicks or 0) + 1 end
function setfpscap(n) M.fpscap = n end
function gethui()
    if not M.hui then
        M.hui = newInstance("Folder")
        P[M.hui].props.Name = "HiddenUI"
        P[M.hui].parent = CoreGui
        table.insert(P[CoreGui].children, M.hui)
    end
    return M.hui
end
function getconnections() return {} end
function cloneref(x) return x end
function getrawmetatable(x) return getmetatable(x) end
function setreadonly() end
-- isnetworkowner / debug.getupvalues: absent by default (unknown on the real Delta build)
-- clipboard etc are present

-- ---------------------------------------------------------------------------
-- stepping time
-- ---------------------------------------------------------------------------
M.preFrame, M.postFrame = {}, {}
function M.frameStep()
    local dt = M.dt
    M.t = M.t + dt
    for _, f in ipairs(M.preFrame) do f(dt) end
    runDue()
    M.Stepped:Fire(M.t, dt)
    M.RenderStepped:Fire(dt)
    for _, fn in pairs(M.renderBinds) do pcall(fn, dt) end
    runDeferred()
    M.Heartbeat:Fire(dt)
    runDeferred()
    for _, f in ipairs(M.postFrame) do f(dt) end
end
function M.step(seconds)
    local n = math.max(1, math.floor(seconds / M.dt + 0.5))
    for _ = 1, n do M.frameStep() end
end
-- run fn as a thread and step until it finishes or the time runs out
function M.runUntil(cond, maxSeconds)
    local t0 = M.t
    while not cond() do
        if M.t - t0 > maxSeconds then return false end
        M.frameStep()
    end
    return true
end

function M.inst(class, name, parent, props)
    local i = newInstance(class)
    P[i].props.Name = name or class
    for k, v in pairs(props or {}) do i[k] = v end
    if parent then i.Parent = parent end
    return i
end
function M.part(name, parent, pos, size, props)
    local p = M.inst("Part", name, nil, props)
    p.Size = size or v3new(2, 2, 1)
    p.CFrame = CFrame.new(pos or v3new())
    p.Anchored = true
    if parent then p.Parent = parent end
    return p
end
-- a character or mob: Model + HumanoidRootPart + Head + Humanoid(+Animator)
function M.rig(name, parent, pos, hp)
    local m = M.inst("Model", name)
    local root = M.part("HumanoidRootPart", m, pos, v3new(2, 2, 1))
    root.Transparency = 1
    root.Anchored = false
    M.part("Head", m, pos + v3new(0, 2, 0), v3new(1, 1, 1)).Anchored = false
    M.part("UpperTorso", m, pos + v3new(0, 0.5, 0), v3new(2, 1, 1)).Anchored = false
    M.part("LeftFoot", m, pos + v3new(-0.5, -2.5, 0), v3new(1, 0.4, 1)).Anchored = false
    local hum = M.inst("Humanoid", "Humanoid", m)
    hum.MaxHealth = hp or 100
    hum.Health = hp or 100
    M.inst("Animator", "Animator", hum)
    P[m].props.PrimaryPart = root
    if parent then m.Parent = parent end
    return m
end
-- moves a whole rig (the server or physics moving it, never seen as a client write)
function M.placeRig(m, cf)
    local root = m:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local cur = P[root].props.CFrame
    local delta = cf * cur:Inverse()
    for _, d in ipairs(m:GetDescendants()) do
        if isA(P[d].class, "BasePart") then P[d].props.CFrame = delta * P[d].props.CFrame end
    end
end

function M.lines(text)
    local out = {}
    for l in string.gmatch(text or "", "[^\n]+") do out[#out + 1] = l end
    return out
end
function M.report(title)
    local ny = 0
    for k, n in pairs(M.tickYields) do ny = ny + n print("   farm tick waited: " .. k .. " x" .. n) end
    print(string.format("== %s | time %.0fs | thread errors %d | unknown classes/services %d | farm tick waits %d", title, M.t, #M.errors, #M.warnings, ny))
    print("METRIC farm_tick_waits = " .. ny)
    for i, w in ipairs(M.warnings) do if i <= 10 then print("   warn: " .. w) end end
end
