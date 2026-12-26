--!nocheck
-- Roblox value types for the simulator. Each value is a frozen table with raw component fields and a shared
-- metatable; the script environment's type/pairs/rawget wrappers make them behave like Roblox userdata.
local Sim = ...
local register = Sim.register
local T = {}
Sim.types = T

local sqrt, abs, floor, cos, sin, atan2, asin, acos, clamp = math.sqrt, math.abs, math.floor, math.cos, math.sin, math.atan2, math.asin, math.acos, math.clamp
local fmt = string.format

local function num(v, what, level)
    local n = tonumber(v)
    if n == nil then
        if v == nil then return 0 end
        error(fmt("invalid argument (%s: number expected, got %s)", what or "value", Sim.typeof(v)), (level or 2) + 1)
    end
    return n
end

local function g(n)
    -- Roblox prints with %g-like precision
    if n == floor(n) and abs(n) < 1e15 then return fmt("%d", n) end
    return fmt("%.6g", n)
end

-- No __metatable field here: table.freeze refuses tables with a protected metatable. The script environment's
-- getmetatable/setmetatable wrappers report these values as locked instead.
local function lockMeta(mt, typeName)
    mt.__type = typeName
    mt.__iter = function() error("attempt to iterate over a " .. typeName .. " value", 2) end
    mt.__len = function() error("attempt to get length of a " .. typeName .. " value", 2) end
    return mt
end

local function memberError(typeName, k, level)
    error(fmt("%s is not a valid member of %s", tostring(k), typeName), (level or 2) + 1)
end

local function isType(v, name) return Sim.typeRegistry[v] == name end
T.isType = isType

-- =========================================================================
-- Vector3
-- =========================================================================
local V3 = {}
local V3mt = lockMeta({}, "Vector3")
local function v3(x, y, z)
    local v = table.freeze(setmetatable({ X = x, Y = y, Z = z, x = x, y = y, z = z }, V3mt))
    register(v, "Vector3")
    return v
end
T.v3 = v3
V3mt.__index = function(self, k)
    if k == "Magnitude" or k == "magnitude" then
        return sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
    elseif k == "Unit" or k == "unit" then
        local m = sqrt(self.X * self.X + self.Y * self.Y + self.Z * self.Z)
        if m == 0 then return v3(0 / 0, 0 / 0, 0 / 0) end
        return v3(self.X / m, self.Y / m, self.Z / m)
    end
    local f = V3[k]
    if f then return f end
    memberError("Vector3", k)
end
V3mt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
local function asV3(v, op)
    if isType(v, "Vector3") then return v end
    error(fmt("attempt to perform arithmetic (%s) on Vector3 and %s", op, Sim.typeof(v)), 3)
end
V3mt.__add = function(a, b) a, b = asV3(a, "add"), asV3(b, "add") return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V3mt.__sub = function(a, b) a, b = asV3(a, "sub"), asV3(b, "sub") return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V3mt.__mul = function(a, b)
    if type(a) == "number" then return v3(b.X * a, b.Y * a, b.Z * a) end
    if type(b) == "number" then return v3(a.X * b, a.Y * b, a.Z * b) end
    if isType(a, "Vector3") and isType(b, "Vector3") then return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z) end
    error(fmt("attempt to perform arithmetic (mul) on %s and %s", Sim.typeof(a), Sim.typeof(b)), 2)
end
V3mt.__div = function(a, b)
    if type(b) == "number" then return v3(a.X / b, a.Y / b, a.Z / b) end
    if type(a) == "number" then return v3(a / b.X, a / b.Y, a / b.Z) end
    if isType(a, "Vector3") and isType(b, "Vector3") then return v3(a.X / b.X, a.Y / b.Y, a.Z / b.Z) end
    error(fmt("attempt to perform arithmetic (div) on %s and %s", Sim.typeof(a), Sim.typeof(b)), 2)
end
V3mt.__idiv = function(a, b)
    if type(b) == "number" then return v3(a.X // b, a.Y // b, a.Z // b) end
    return v3(a.X // b.X, a.Y // b.Y, a.Z // b.Z)
end
V3mt.__unm = function(a) return v3(-a.X, -a.Y, -a.Z) end
V3mt.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
V3mt.__tostring = function(a) return g(a.X) .. ", " .. g(a.Y) .. ", " .. g(a.Z) end
V3mt.__lt = function() error("attempt to compare Vector3 < Vector3", 2) end
V3mt.__le = function() error("attempt to compare Vector3 <= Vector3", 2) end

local function selfCheck(self, typeName, method)
    if not isType(self, typeName) then
        error(fmt("Expected ':' not '.' calling member function %s", method), 3)
    end
end
function V3.Dot(a, b) selfCheck(a, "Vector3", "Dot") b = asV3(b, "Dot") return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
function V3.Cross(a, b) selfCheck(a, "Vector3", "Cross") b = asV3(b, "Cross") return v3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end
function V3.Lerp(a, b, t) selfCheck(a, "Vector3", "Lerp") t = num(t, "alpha") return v3(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t, a.Z + (b.Z - a.Z) * t) end
function V3.FuzzyEq(a, b, eps) eps = eps or 1e-5 return abs(a.X - b.X) <= eps and abs(a.Y - b.Y) <= eps and abs(a.Z - b.Z) <= eps end
function V3.Max(a, ...) local x, y, z = a.X, a.Y, a.Z for _, o in ipairs({ ... }) do x, y, z = math.max(x, o.X), math.max(y, o.Y), math.max(z, o.Z) end return v3(x, y, z) end
function V3.Min(a, ...) local x, y, z = a.X, a.Y, a.Z for _, o in ipairs({ ... }) do x, y, z = math.min(x, o.X), math.min(y, o.Y), math.min(z, o.Z) end return v3(x, y, z) end
function V3.Abs(a) return v3(abs(a.X), abs(a.Y), abs(a.Z)) end
function V3.Floor(a) return v3(floor(a.X), floor(a.Y), floor(a.Z)) end
function V3.Ceil(a) return v3(math.ceil(a.X), math.ceil(a.Y), math.ceil(a.Z)) end
function V3.Sign(a) return v3(math.sign(a.X), math.sign(a.Y), math.sign(a.Z)) end
function V3.Angle(a, b, axis)
    local d = (a.X * b.X + a.Y * b.Y + a.Z * b.Z)
    local m = sqrt((a.X ^ 2 + a.Y ^ 2 + a.Z ^ 2) * (b.X ^ 2 + b.Y ^ 2 + b.Z ^ 2))
    if m == 0 then return 0 end
    local ang = acos(clamp(d / m, -1, 1))
    if axis then
        local c = V3.Cross(a, b)
        if c.X * axis.X + c.Y * axis.Y + c.Z * axis.Z < 0 then ang = -ang end
    end
    return ang
end

local Vector3 = {}
function Vector3.new(x, y, z) return v3(num(x, "x"), num(y, "y"), num(z, "z")) end
Vector3.zero = v3(0, 0, 0)
Vector3.one = v3(1, 1, 1)
Vector3.xAxis = v3(1, 0, 0)
Vector3.yAxis = v3(0, 1, 0)
Vector3.zAxis = v3(0, 0, 1)
function Vector3.FromNormalId(id) local n = id and id.Name or "Front" local m = { Right = v3(1, 0, 0), Top = v3(0, 1, 0), Back = v3(0, 0, 1), Left = v3(-1, 0, 0), Bottom = v3(0, -1, 0), Front = v3(0, 0, -1) } return m[n] end
function Vector3.FromAxis(id) local n = id and id.Name or "X" local m = { X = v3(1, 0, 0), Y = v3(0, 1, 0), Z = v3(0, 0, 1) } return m[n] end
T.Vector3 = table.freeze(Vector3)

-- =========================================================================
-- Vector2
-- =========================================================================
local V2 = {}
local V2mt = lockMeta({}, "Vector2")
local function v2(x, y)
    local v = table.freeze(setmetatable({ X = x, Y = y, x = x, y = y }, V2mt))
    register(v, "Vector2")
    return v
end
T.v2 = v2
V2mt.__index = function(self, k)
    if k == "Magnitude" or k == "magnitude" then return sqrt(self.X * self.X + self.Y * self.Y)
    elseif k == "Unit" or k == "unit" then
        local m = sqrt(self.X * self.X + self.Y * self.Y)
        if m == 0 then return v2(0 / 0, 0 / 0) end
        return v2(self.X / m, self.Y / m)
    end
    local f = V2[k]
    if f then return f end
    memberError("Vector2", k)
end
V2mt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
local function asV2(v, op)
    if isType(v, "Vector2") then return v end
    error(fmt("attempt to perform arithmetic (%s) on Vector2 and %s", op, Sim.typeof(v)), 3)
end
V2mt.__add = function(a, b) a, b = asV2(a, "add"), asV2(b, "add") return v2(a.X + b.X, a.Y + b.Y) end
V2mt.__sub = function(a, b) a, b = asV2(a, "sub"), asV2(b, "sub") return v2(a.X - b.X, a.Y - b.Y) end
V2mt.__mul = function(a, b)
    if type(a) == "number" then return v2(b.X * a, b.Y * a) end
    if type(b) == "number" then return v2(a.X * b, a.Y * b) end
    if isType(a, "Vector2") and isType(b, "Vector2") then return v2(a.X * b.X, a.Y * b.Y) end
    error(fmt("attempt to perform arithmetic (mul) on %s and %s", Sim.typeof(a), Sim.typeof(b)), 2)
end
V2mt.__div = function(a, b)
    if type(b) == "number" then return v2(a.X / b, a.Y / b) end
    if isType(a, "Vector2") and isType(b, "Vector2") then return v2(a.X / b.X, a.Y / b.Y) end
    error(fmt("attempt to perform arithmetic (div) on %s and %s", Sim.typeof(a), Sim.typeof(b)), 2)
end
V2mt.__unm = function(a) return v2(-a.X, -a.Y) end
V2mt.__eq = function(a, b) return a.X == b.X and a.Y == b.Y end
V2mt.__tostring = function(a) return g(a.X) .. ", " .. g(a.Y) end
function V2.Dot(a, b) selfCheck(a, "Vector2", "Dot") b = asV2(b, "Dot") return a.X * b.X + a.Y * b.Y end
function V2.Cross(a, b) selfCheck(a, "Vector2", "Cross") return a.X * b.Y - a.Y * b.X end
function V2.Lerp(a, b, t) selfCheck(a, "Vector2", "Lerp") t = num(t, "alpha") return v2(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t) end
function V2.FuzzyEq(a, b, eps) eps = eps or 1e-5 return abs(a.X - b.X) <= eps and abs(a.Y - b.Y) <= eps end
function V2.Max(a, ...) local x, y = a.X, a.Y for _, o in ipairs({ ... }) do x, y = math.max(x, o.X), math.max(y, o.Y) end return v2(x, y) end
function V2.Min(a, ...) local x, y = a.X, a.Y for _, o in ipairs({ ... }) do x, y = math.min(x, o.X), math.min(y, o.Y) end return v2(x, y) end
function V2.Abs(a) return v2(abs(a.X), abs(a.Y)) end
function V2.Floor(a) return v2(floor(a.X), floor(a.Y)) end
function V2.Ceil(a) return v2(math.ceil(a.X), math.ceil(a.Y)) end
function V2.Sign(a) return v2(math.sign(a.X), math.sign(a.Y)) end
function V2.Angle(a, b, signed)
    local ang = atan2(a.X * b.Y - a.Y * b.X, a.X * b.X + a.Y * b.Y)
    if signed then return ang end
    return abs(ang)
end
local Vector2 = {}
function Vector2.new(x, y) return v2(num(x, "x"), num(y, "y")) end
Vector2.zero = v2(0, 0)
Vector2.one = v2(1, 1)
Vector2.xAxis = v2(1, 0)
Vector2.yAxis = v2(0, 1)
T.Vector2 = table.freeze(Vector2)

-- =========================================================================
-- CFrame (rotation matrix rows r00..r22, position x y z)
-- =========================================================================
local CF = {}
local CFmt = lockMeta({}, "CFrame")
local function cf(x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22)
    local c = table.freeze(setmetatable({ X = x, Y = y, Z = z, x = x, y = y, z = z,
        _r = { r00, r01, r02, r10, r11, r12, r20, r21, r22 } }, CFmt))
    register(c, "CFrame")
    return c
end
T.cf = cf
local function R(c) return c._r end

CFmt.__index = function(self, k)
    local r = self._r
    if k == "Position" or k == "p" then return v3(self.X, self.Y, self.Z)
    elseif k == "LookVector" or k == "lookVector" then return v3(-r[3], -r[6], -r[9])
    elseif k == "RightVector" or k == "rightVector" then return v3(r[1], r[4], r[7])
    elseif k == "UpVector" or k == "upVector" then return v3(r[2], r[5], r[8])
    elseif k == "XVector" then return v3(r[1], r[4], r[7])
    elseif k == "YVector" then return v3(r[2], r[5], r[8])
    elseif k == "ZVector" then return v3(r[3], r[6], r[9])
    elseif k == "Rotation" then return cf(0, 0, 0, r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9])
    end
    local f = CF[k]
    if f then return f end
    memberError("CFrame", k)
end
CFmt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end

local function mulCF(a, b)
    local A, B = a._r, b._r
    local r00 = A[1] * B[1] + A[2] * B[4] + A[3] * B[7]
    local r01 = A[1] * B[2] + A[2] * B[5] + A[3] * B[8]
    local r02 = A[1] * B[3] + A[2] * B[6] + A[3] * B[9]
    local r10 = A[4] * B[1] + A[5] * B[4] + A[6] * B[7]
    local r11 = A[4] * B[2] + A[5] * B[5] + A[6] * B[8]
    local r12 = A[4] * B[3] + A[5] * B[6] + A[6] * B[9]
    local r20 = A[7] * B[1] + A[8] * B[4] + A[9] * B[7]
    local r21 = A[7] * B[2] + A[8] * B[5] + A[9] * B[8]
    local r22 = A[7] * B[3] + A[8] * B[6] + A[9] * B[9]
    local x = A[1] * b.X + A[2] * b.Y + A[3] * b.Z + a.X
    local y = A[4] * b.X + A[5] * b.Y + A[6] * b.Z + a.Y
    local z = A[7] * b.X + A[8] * b.Y + A[9] * b.Z + a.Z
    return cf(x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22)
end
local function mulV(a, v)
    local A = a._r
    return v3(A[1] * v.X + A[2] * v.Y + A[3] * v.Z + a.X, A[4] * v.X + A[5] * v.Y + A[6] * v.Z + a.Y, A[7] * v.X + A[8] * v.Y + A[9] * v.Z + a.Z)
end
local function rotV(a, v)
    local A = a._r
    return v3(A[1] * v.X + A[2] * v.Y + A[3] * v.Z, A[4] * v.X + A[5] * v.Y + A[6] * v.Z, A[7] * v.X + A[8] * v.Y + A[9] * v.Z)
end
local function invRotV(a, v)
    local A = a._r
    return v3(A[1] * v.X + A[4] * v.Y + A[7] * v.Z, A[2] * v.X + A[5] * v.Y + A[8] * v.Z, A[3] * v.X + A[6] * v.Y + A[9] * v.Z)
end
local function inverse(a)
    local A = a._r
    local px, py, pz = a.X, a.Y, a.Z
    return cf(-(A[1] * px + A[4] * py + A[7] * pz), -(A[2] * px + A[5] * py + A[8] * pz), -(A[3] * px + A[6] * py + A[9] * pz),
        A[1], A[4], A[7], A[2], A[5], A[8], A[3], A[6], A[9])
end

CFmt.__mul = function(a, b)
    if not isType(a, "CFrame") then error("attempt to perform arithmetic (mul) on " .. Sim.typeof(a) .. " and CFrame", 2) end
    if isType(b, "CFrame") then return mulCF(a, b) end
    if isType(b, "Vector3") then return mulV(a, b) end
    error("attempt to perform arithmetic (mul) on CFrame and " .. Sim.typeof(b), 2)
end
CFmt.__add = function(a, b)
    if isType(a, "CFrame") and isType(b, "Vector3") then local r = a._r return cf(a.X + b.X, a.Y + b.Y, a.Z + b.Z, table.unpack(r)) end
    error("attempt to perform arithmetic (add) on " .. Sim.typeof(a) .. " and " .. Sim.typeof(b), 2)
end
CFmt.__sub = function(a, b)
    if isType(a, "CFrame") and isType(b, "Vector3") then local r = a._r return cf(a.X - b.X, a.Y - b.Y, a.Z - b.Z, table.unpack(r)) end
    error("attempt to perform arithmetic (sub) on " .. Sim.typeof(a) .. " and " .. Sim.typeof(b), 2)
end
CFmt.__eq = function(a, b)
    if a.X ~= b.X or a.Y ~= b.Y or a.Z ~= b.Z then return false end
    for i = 1, 9 do if a._r[i] ~= b._r[i] then return false end end
    return true
end
CFmt.__tostring = function(a)
    local r = a._r
    return table.concat({ g(a.X), g(a.Y), g(a.Z), g(r[1]), g(r[2]), g(r[3]), g(r[4]), g(r[5]), g(r[6]), g(r[7]), g(r[8]), g(r[9]) }, ", ")
end

function CF.Inverse(a) selfCheck(a, "CFrame", "Inverse") return inverse(a) end
function CF.inverse(a) return inverse(a) end
function CF.ToWorldSpace(a, ...) selfCheck(a, "CFrame", "ToWorldSpace") local out = {} for i, b in ipairs({ ... }) do out[i] = mulCF(a, b) end return table.unpack(out) end
function CF.ToObjectSpace(a, ...) selfCheck(a, "CFrame", "ToObjectSpace") local inv = inverse(a) local out = {} for i, b in ipairs({ ... }) do out[i] = mulCF(inv, b) end return table.unpack(out) end
function CF.PointToWorldSpace(a, ...) local out = {} for i, v in ipairs({ ... }) do out[i] = mulV(a, v) end return table.unpack(out) end
function CF.PointToObjectSpace(a, ...) local inv = inverse(a) local out = {} for i, v in ipairs({ ... }) do out[i] = mulV(inv, v) end return table.unpack(out) end
function CF.VectorToWorldSpace(a, ...) local out = {} for i, v in ipairs({ ... }) do out[i] = rotV(a, v) end return table.unpack(out) end
function CF.VectorToObjectSpace(a, ...) local out = {} for i, v in ipairs({ ... }) do out[i] = invRotV(a, v) end return table.unpack(out) end
function CF.GetComponents(a) selfCheck(a, "CFrame", "GetComponents") local r = a._r return a.X, a.Y, a.Z, r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9] end
CF.components = CF.GetComponents

local function toEulerXYZ(a)
    -- R = Rx(x) * Ry(y) * Rz(z)
    local r = a._r
    local y = asin(clamp(r[3], -1, 1))
    local x, z
    if abs(r[3]) < 0.9999999 then
        x = atan2(-r[6], r[9])
        z = atan2(-r[2], r[1])
    else
        x = atan2(r[8], r[5])
        z = 0
    end
    return x, y, z
end
local function toEulerYXZ(a)
    -- R = Ry(y) * Rx(x) * Rz(z)
    local r = a._r
    local x = asin(clamp(-r[6], -1, 1))
    local y, z
    if abs(r[6]) < 0.9999999 then
        y = atan2(r[3], r[9])
        z = atan2(r[4], r[5])
    else
        y = atan2(-r[7], r[1])
        z = 0
    end
    return x, y, z
end
function CF.ToEulerAnglesXYZ(a) return toEulerXYZ(a) end
function CF.ToEulerAnglesYXZ(a) return toEulerYXZ(a) end
function CF.ToOrientation(a) return toEulerYXZ(a) end

local function toQuat(r)
    local trace = r[1] + r[5] + r[9]
    local w, x, y, z
    if trace > 0 then
        local s = sqrt(1 + trace) * 2
        w = 0.25 * s
        x = (r[8] - r[6]) / s
        y = (r[3] - r[7]) / s
        z = (r[4] - r[2]) / s
    elseif r[1] > r[5] and r[1] > r[9] then
        local s = sqrt(1 + r[1] - r[5] - r[9]) * 2
        w = (r[8] - r[6]) / s
        x = 0.25 * s
        y = (r[2] + r[4]) / s
        z = (r[3] + r[7]) / s
    elseif r[5] > r[9] then
        local s = sqrt(1 + r[5] - r[1] - r[9]) * 2
        w = (r[3] - r[7]) / s
        x = (r[2] + r[4]) / s
        y = 0.25 * s
        z = (r[6] + r[8]) / s
    else
        local s = sqrt(1 + r[9] - r[1] - r[5]) * 2
        w = (r[4] - r[2]) / s
        x = (r[3] + r[7]) / s
        y = (r[6] + r[8]) / s
        z = 0.25 * s
    end
    return x, y, z, w
end
local function fromQuat(px, py, pz, x, y, z, w)
    local m = sqrt(x * x + y * y + z * z + w * w)
    if m == 0 then return cf(px, py, pz, 1, 0, 0, 0, 1, 0, 0, 0, 1) end
    x, y, z, w = x / m, y / m, z / m, w / m
    return cf(px, py, pz,
        1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w),
        2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w),
        2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y))
end
function CF.ToAxisAngle(a)
    local x, y, z, w = toQuat(a._r)
    local ang = 2 * acos(clamp(w, -1, 1))
    local s = sqrt(math.max(1 - w * w, 0))
    if s < 1e-8 then return v3(1, 0, 0), 0 end
    return v3(x / s, y / s, z / s), ang
end
function CF.Lerp(a, b, t)
    selfCheck(a, "CFrame", "Lerp")
    t = num(t, "alpha")
    local ax, ay, az, aw = toQuat(a._r)
    local bx, by, bz, bw = toQuat(b._r)
    local d = ax * bx + ay * by + az * bz + aw * bw
    if d < 0 then bx, by, bz, bw, d = -bx, -by, -bz, -bw, -d end
    local k0, k1
    if d > 0.9995 then
        k0, k1 = 1 - t, t
    else
        local th = acos(d)
        local s = sin(th)
        k0, k1 = sin((1 - t) * th) / s, sin(t * th) / s
    end
    return fromQuat(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t, a.Z + (b.Z - a.Z) * t,
        ax * k0 + bx * k1, ay * k0 + by * k1, az * k0 + bz * k1, aw * k0 + bw * k1)
end
function CF.Orthonormalize(a)
    local r = a._r
    local x = v3(r[1], r[4], r[7]).Unit
    local yv = v3(r[2], r[5], r[8])
    local y = (yv - x * x:Dot(yv)).Unit
    local z = x:Cross(y)
    return cf(a.X, a.Y, a.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z)
end
function CF.FuzzyEq(a, b, eps)
    eps = eps or 1e-5
    if abs(a.X - b.X) > eps or abs(a.Y - b.Y) > eps or abs(a.Z - b.Z) > eps then return false end
    for i = 1, 9 do if abs(a._r[i] - b._r[i]) > eps then return false end end
    return true
end
function CF.AngleBetween(a, b)
    local _, ang = CF.ToAxisAngle(mulCF(inverse(a), b))
    return ang
end

local CFrame = {}
local function rx(a) local c, s = cos(a), sin(a) return { 1, 0, 0, 0, c, -s, 0, s, c } end
local function ry(a) local c, s = cos(a), sin(a) return { c, 0, s, 0, 1, 0, -s, 0, c } end
local function rz(a) local c, s = cos(a), sin(a) return { c, -s, 0, s, c, 0, 0, 0, 1 } end
local function m3(A, B)
    return {
        A[1] * B[1] + A[2] * B[4] + A[3] * B[7], A[1] * B[2] + A[2] * B[5] + A[3] * B[8], A[1] * B[3] + A[2] * B[6] + A[3] * B[9],
        A[4] * B[1] + A[5] * B[4] + A[6] * B[7], A[4] * B[2] + A[5] * B[5] + A[6] * B[8], A[4] * B[3] + A[5] * B[6] + A[6] * B[9],
        A[7] * B[1] + A[8] * B[4] + A[9] * B[7], A[7] * B[2] + A[8] * B[5] + A[9] * B[8], A[7] * B[3] + A[8] * B[6] + A[9] * B[9],
    }
end
local function lookAt(px, py, pz, tx, ty, tz, up)
    local fx, fy, fz = tx - px, ty - py, tz - pz
    local m = sqrt(fx * fx + fy * fy + fz * fz)
    if m < 1e-9 then return cf(px, py, pz, 1, 0, 0, 0, 1, 0, 0, 0, 1) end
    fx, fy, fz = fx / m, fy / m, fz / m
    local ux, uy, uz = 0, 1, 0
    if up then ux, uy, uz = up.X, up.Y, up.Z end
    -- right = forward x up
    local rxv, ryv, rzv = fy * uz - fz * uy, fz * ux - fx * uz, fx * uy - fy * ux
    local rm = sqrt(rxv * rxv + ryv * ryv + rzv * rzv)
    if rm < 1e-6 then
        -- looking straight up/down: pick another up
        ux, uy, uz = 0, 0, (fy > 0) and 1 or -1
        rxv, ryv, rzv = fy * uz - fz * uy, fz * ux - fx * uz, fx * uy - fy * ux
        rm = sqrt(rxv * rxv + ryv * ryv + rzv * rzv)
    end
    rxv, ryv, rzv = rxv / rm, ryv / rm, rzv / rm
    -- up = right x forward
    local uxv, uyv, uzv = ryv * fz - rzv * fy, rzv * fx - rxv * fz, rxv * fy - ryv * fx
    -- columns: right, up, -forward
    return cf(px, py, pz, rxv, uxv, -fx, ryv, uyv, -fy, rzv, uzv, -fz)
end
function CFrame.new(...)
    local n = select("#", ...)
    local a = { ... }
    if n == 0 then return cf(0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1) end
    if n == 1 then
        local p = a[1]
        if not isType(p, "Vector3") then error("invalid argument #1 to 'new' (Vector3 expected, got " .. Sim.typeof(p) .. ")", 2) end
        return cf(p.X, p.Y, p.Z, 1, 0, 0, 0, 1, 0, 0, 0, 1)
    end
    if n == 2 then
        local p, t = a[1], a[2]
        if not isType(p, "Vector3") or not isType(t, "Vector3") then error("invalid argument to 'new' (Vector3, Vector3 expected)", 2) end
        return lookAt(p.X, p.Y, p.Z, t.X, t.Y, t.Z)
    end
    if n == 3 then return cf(num(a[1], "x"), num(a[2], "y"), num(a[3], "z"), 1, 0, 0, 0, 1, 0, 0, 0, 1) end
    if n == 7 then return fromQuat(num(a[1]), num(a[2]), num(a[3]), num(a[4]), num(a[5]), num(a[6]), num(a[7])) end
    if n == 12 then
        for i = 1, 12 do a[i] = num(a[i], "component " .. i) end
        return cf(table.unpack(a, 1, 12))
    end
    error("Invalid number of arguments: " .. n, 2)
end
function CFrame.lookAt(at, target, up)
    if not isType(at, "Vector3") or not isType(target, "Vector3") then error("invalid argument to 'lookAt' (Vector3 expected)", 2) end
    return lookAt(at.X, at.Y, at.Z, target.X, target.Y, target.Z, up)
end
function CFrame.lookAlong(at, dir, up)
    return lookAt(at.X, at.Y, at.Z, at.X + dir.X, at.Y + dir.Y, at.Z + dir.Z, up)
end
function CFrame.Angles(x, y, z)
    local m = m3(m3(rx(num(x)), ry(num(y))), rz(num(z)))
    return cf(0, 0, 0, table.unpack(m))
end
CFrame.fromEulerAnglesXYZ = CFrame.Angles
function CFrame.fromEulerAnglesYXZ(x, y, z)
    local m = m3(m3(ry(num(y)), rx(num(x))), rz(num(z)))
    return cf(0, 0, 0, table.unpack(m))
end
CFrame.fromOrientation = CFrame.fromEulerAnglesYXZ
function CFrame.fromEulerAngles(x, y, z, order)
    return CFrame.Angles(x, y, z)
end
function CFrame.fromAxisAngle(axis, ang)
    local u = axis.Unit
    local s = sin(ang / 2)
    return fromQuat(0, 0, 0, u.X * s, u.Y * s, u.Z * s, cos(ang / 2))
end
function CFrame.fromMatrix(pos, vx, vy, vz)
    vz = vz or vx:Cross(vy).Unit
    return cf(pos.X, pos.Y, pos.Z, vx.X, vy.X, vz.X, vx.Y, vy.Y, vz.Y, vx.Z, vy.Z, vz.Z)
end
CFrame.identity = cf(0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)
T.CFrame = table.freeze(CFrame)

-- =========================================================================
-- Color3
-- =========================================================================
local C3 = {}
local C3mt = lockMeta({}, "Color3")
local function c3(r, gg, b)
    local c = table.freeze(setmetatable({ R = r, G = gg, B = b, r = r, g = gg, b = b }, C3mt))
    register(c, "Color3")
    return c
end
T.c3 = c3
C3mt.__index = function(_, k)
    local f = C3[k]
    if f then return f end
    memberError("Color3", k)
end
C3mt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
C3mt.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end
C3mt.__tostring = function(a) return g(a.R) .. ", " .. g(a.G) .. ", " .. g(a.B) end
function C3.Lerp(a, b, t) selfCheck(a, "Color3", "Lerp") t = num(t, "alpha") return c3(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end
function C3.ToHSV(a)
    local r, gg, b = a.R, a.G, a.B
    local mx, mn = math.max(r, gg, b), math.min(r, gg, b)
    local h, s, v = 0, 0, mx
    local d = mx - mn
    if mx ~= 0 then s = d / mx end
    if d ~= 0 then
        if mx == r then h = (gg - b) / d + (gg < b and 6 or 0)
        elseif mx == gg then h = (b - r) / d + 2
        else h = (r - gg) / d + 4 end
        h = h / 6
    end
    return h, s, v
end
function C3.ToHex(a)
    return fmt("%02X%02X%02X", clamp(floor(a.R * 255 + 0.5), 0, 255), clamp(floor(a.G * 255 + 0.5), 0, 255), clamp(floor(a.B * 255 + 0.5), 0, 255))
end
local Color3 = {}
function Color3.new(r, gg, b) return c3(num(r), num(gg), num(b)) end
function Color3.fromRGB(r, gg, b) return c3(num(r) / 255, num(gg) / 255, num(b) / 255) end
function Color3.fromHSV(h, s, v)
    h, s, v = num(h), num(s), num(v)
    local i = floor(h * 6)
    local f = h * 6 - i
    local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    i = i % 6
    if i == 0 then return c3(v, t, p) elseif i == 1 then return c3(q, v, p) elseif i == 2 then return c3(p, v, t)
    elseif i == 3 then return c3(p, q, v) elseif i == 4 then return c3(t, p, v) else return c3(v, p, q) end
end
function Color3.toHSV(c) return C3.ToHSV(c) end
function Color3.fromHex(hex)
    hex = string.gsub(tostring(hex), "^#", "")
    if #hex == 3 then hex = string.gsub(hex, ".", "%0%0") end
    if #hex ~= 6 or not string.match(hex, "^%x+$") then error("Unable to convert characters to hex value", 2) end
    return c3(tonumber(string.sub(hex, 1, 2), 16) / 255, tonumber(string.sub(hex, 3, 4), 16) / 255, tonumber(string.sub(hex, 5, 6), 16) / 255)
end
T.Color3 = table.freeze(Color3)

-- =========================================================================
-- UDim / UDim2
-- =========================================================================
local UDmt = lockMeta({}, "UDim")
local function toInt(n) n = num(n) if n >= 0 then return floor(n) end return -floor(-n) end
local function udim(s, o)
    local u = table.freeze(setmetatable({ Scale = s, Offset = o }, UDmt))
    register(u, "UDim")
    return u
end
T.udim = udim
UDmt.__index = function(_, k) memberError("UDim", k) end
UDmt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
UDmt.__eq = function(a, b) return a.Scale == b.Scale and a.Offset == b.Offset end
UDmt.__add = function(a, b) return udim(a.Scale + b.Scale, a.Offset + b.Offset) end
UDmt.__sub = function(a, b) return udim(a.Scale - b.Scale, a.Offset - b.Offset) end
UDmt.__unm = function(a) return udim(-a.Scale, -a.Offset) end
UDmt.__tostring = function(a) return g(a.Scale) .. ", " .. g(a.Offset) end
local UDim = {}
function UDim.new(s, o) return udim(num(s), toInt(o)) end
T.UDim = table.freeze(UDim)

local UD2 = {}
local UD2mt = lockMeta({}, "UDim2")
local function udim2(xs, xo, ys, yo)
    local x, y = udim(xs, xo), udim(ys, yo)
    local u = table.freeze(setmetatable({ X = x, Y = y, Width = x, Height = y }, UD2mt))
    register(u, "UDim2")
    return u
end
T.udim2 = udim2
UD2mt.__index = function(_, k)
    local f = UD2[k]
    if f then return f end
    memberError("UDim2", k)
end
UD2mt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
UD2mt.__eq = function(a, b) return a.X == b.X and a.Y == b.Y end
UD2mt.__add = function(a, b)
    if not isType(b, "UDim2") or not isType(a, "UDim2") then error("attempt to perform arithmetic (add) on " .. Sim.typeof(a) .. " and " .. Sim.typeof(b), 2) end
    return udim2(a.X.Scale + b.X.Scale, a.X.Offset + b.X.Offset, a.Y.Scale + b.Y.Scale, a.Y.Offset + b.Y.Offset)
end
UD2mt.__sub = function(a, b)
    if not isType(b, "UDim2") or not isType(a, "UDim2") then error("attempt to perform arithmetic (sub) on " .. Sim.typeof(a) .. " and " .. Sim.typeof(b), 2) end
    return udim2(a.X.Scale - b.X.Scale, a.X.Offset - b.X.Offset, a.Y.Scale - b.Y.Scale, a.Y.Offset - b.Y.Offset)
end
UD2mt.__unm = function(a) return udim2(-a.X.Scale, -a.X.Offset, -a.Y.Scale, -a.Y.Offset) end
UD2mt.__tostring = function(a) return "{" .. tostring(a.X) .. "}, {" .. tostring(a.Y) .. "}" end
function UD2.Lerp(a, b, t)
    selfCheck(a, "UDim2", "Lerp")
    t = num(t, "alpha")
    return udim2(a.X.Scale + (b.X.Scale - a.X.Scale) * t, toInt(a.X.Offset + (b.X.Offset - a.X.Offset) * t),
        a.Y.Scale + (b.Y.Scale - a.Y.Scale) * t, toInt(a.Y.Offset + (b.Y.Offset - a.Y.Offset) * t))
end
local UDim2 = {}
function UDim2.new(a, b, c, d)
    if isType(a, "UDim") then
        if not isType(b, "UDim") then error("invalid argument #2 to 'new' (UDim expected, got " .. Sim.typeof(b) .. ")", 2) end
        return udim2(a.Scale, a.Offset, b.Scale, b.Offset)
    end
    return udim2(num(a, "xScale"), toInt(b), num(c, "yScale"), toInt(d))
end
function UDim2.fromScale(x, y) return udim2(num(x), 0, num(y), 0) end
function UDim2.fromOffset(x, y) return udim2(0, toInt(x), 0, toInt(y)) end
T.UDim2 = table.freeze(UDim2)

-- =========================================================================
-- Rect, NumberRange
-- =========================================================================
local Rectmt = lockMeta({}, "Rect")
Rectmt.__index = function(self, k)
    if k == "Width" then return self.Max.X - self.Min.X end
    if k == "Height" then return self.Max.Y - self.Min.Y end
    memberError("Rect", k)
end
Rectmt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
Rectmt.__eq = function(a, b) return a.Min == b.Min and a.Max == b.Max end
Rectmt.__tostring = function(a) return tostring(a.Min) .. ", " .. tostring(a.Max) end
local Rect = {}
function Rect.new(a, b, c, d)
    local mn, mx
    if isType(a, "Vector2") then mn, mx = a, b else mn, mx = v2(num(a), num(b)), v2(num(c), num(d)) end
    local r = table.freeze(setmetatable({ Min = mn, Max = mx }, Rectmt))
    return register(r, "Rect")
end
T.Rect = table.freeze(Rect)

local NRmt = lockMeta({}, "NumberRange")
NRmt.__index = function(_, k) memberError("NumberRange", k) end
NRmt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
NRmt.__eq = function(a, b) return a.Min == b.Min and a.Max == b.Max end
NRmt.__tostring = function(a) return g(a.Min) .. " " .. g(a.Max) .. " " end
local NumberRange = {}
function NumberRange.new(mn, mx)
    mn = num(mn)
    mx = mx == nil and mn or num(mx)
    if mx < mn then error("NumberRange: invalid range", 2) end
    local r = table.freeze(setmetatable({ Min = mn, Max = mx }, NRmt))
    return register(r, "NumberRange")
end
T.NumberRange = table.freeze(NumberRange)

-- =========================================================================
-- NumberSequence / ColorSequence and keypoints
-- =========================================================================
local NSKmt = lockMeta({}, "NumberSequenceKeypoint")
NSKmt.__index = function(_, k) memberError("NumberSequenceKeypoint", k) end
NSKmt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
NSKmt.__eq = function(a, b) return a.Time == b.Time and a.Value == b.Value and a.Envelope == b.Envelope end
NSKmt.__tostring = function(a) return g(a.Time) .. " " .. g(a.Value) .. " " .. g(a.Envelope) .. " " end
local NumberSequenceKeypoint = {}
function NumberSequenceKeypoint.new(t, v, e)
    local k = table.freeze(setmetatable({ Time = num(t), Value = num(v), Envelope = num(e or 0) }, NSKmt))
    return register(k, "NumberSequenceKeypoint")
end
T.NumberSequenceKeypoint = table.freeze(NumberSequenceKeypoint)

local function checkKeypoints(kps, name)
    if #kps < 2 then error(name .. ": requires at least 2 keypoints", 3) end
    if kps[1].Time ~= 0 then error(name .. " time must start at 0, and end at 1", 3) end
    if kps[#kps].Time ~= 1 then error(name .. " time must start at 0, and end at 1", 3) end
    for i = 2, #kps do
        if kps[i].Time < kps[i - 1].Time then error(name .. ": all keypoints must be ordered by time", 3) end
    end
end

local NSmt = lockMeta({}, "NumberSequence")
NSmt.__index = function(_, k) memberError("NumberSequence", k) end
NSmt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
NSmt.__eq = function(a, b)
    if #a.Keypoints ~= #b.Keypoints then return false end
    for i, k in ipairs(a.Keypoints) do if k ~= b.Keypoints[i] then return false end end
    return true
end
NSmt.__tostring = function(a) local p = {} for _, k in ipairs(a.Keypoints) do p[#p + 1] = tostring(k) end return table.concat(p) end
local NumberSequence = {}
function NumberSequence.new(a, b)
    local kps
    if type(a) == "table" and not Sim.typeRegistry[a] then
        kps = {}
        for i, k in ipairs(a) do
            if not isType(k, "NumberSequenceKeypoint") then error("NumberSequence.new: expected array of NumberSequenceKeypoint", 2) end
            kps[i] = k
        end
        checkKeypoints(kps, "NumberSequence")
    else
        a = num(a)
        b = b == nil and a or num(b)
        kps = { NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) }
    end
    local s = table.freeze(setmetatable({ Keypoints = table.freeze(kps) }, NSmt))
    return register(s, "NumberSequence")
end
T.NumberSequence = table.freeze(NumberSequence)

local CSKmt = lockMeta({}, "ColorSequenceKeypoint")
CSKmt.__index = function(_, k) memberError("ColorSequenceKeypoint", k) end
CSKmt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
CSKmt.__eq = function(a, b) return a.Time == b.Time and a.Value == b.Value end
CSKmt.__tostring = function(a) return g(a.Time) .. " " .. tostring(a.Value) .. " " end
local ColorSequenceKeypoint = {}
function ColorSequenceKeypoint.new(t, c)
    if not isType(c, "Color3") then error("invalid argument #2 to 'new' (Color3 expected, got " .. Sim.typeof(c) .. ")", 2) end
    local k = table.freeze(setmetatable({ Time = num(t), Value = c }, CSKmt))
    return register(k, "ColorSequenceKeypoint")
end
T.ColorSequenceKeypoint = table.freeze(ColorSequenceKeypoint)

local CSmt = lockMeta({}, "ColorSequence")
CSmt.__index = function(_, k) memberError("ColorSequence", k) end
CSmt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
CSmt.__eq = function(a, b)
    if #a.Keypoints ~= #b.Keypoints then return false end
    for i, k in ipairs(a.Keypoints) do if k ~= b.Keypoints[i] then return false end end
    return true
end
CSmt.__tostring = function(a) local p = {} for _, k in ipairs(a.Keypoints) do p[#p + 1] = tostring(k) end return table.concat(p) end
local ColorSequence = {}
function ColorSequence.new(a, b)
    local kps
    if isType(a, "Color3") then
        b = b or a
        if not isType(b, "Color3") then error("invalid argument #2 to 'new' (Color3 expected, got " .. Sim.typeof(b) .. ")", 2) end
        kps = { ColorSequenceKeypoint.new(0, a), ColorSequenceKeypoint.new(1, b) }
    elseif type(a) == "table" and not Sim.typeRegistry[a] then
        kps = {}
        for i, k in ipairs(a) do
            if not isType(k, "ColorSequenceKeypoint") then error("ColorSequence.new: expected array of ColorSequenceKeypoint", 2) end
            kps[i] = k
        end
        checkKeypoints(kps, "ColorSequence")
    else
        error("invalid argument #1 to 'new' (Color3 or table expected, got " .. Sim.typeof(a) .. ")", 2)
    end
    local s = table.freeze(setmetatable({ Keypoints = table.freeze(kps) }, CSmt))
    return register(s, "ColorSequence")
end
T.ColorSequence = table.freeze(ColorSequence)

-- sample helpers for the renderer and tweening
function T.sampleColorSeq(seq, t)
    local k = seq.Keypoints
    for i = 2, #k do
        if t <= k[i].Time then
            local a, b = k[i - 1], k[i]
            local span = b.Time - a.Time
            local f = span > 0 and (t - a.Time) / span or 0
            return a.Value:Lerp(b.Value, f)
        end
    end
    return k[#k].Value
end
function T.sampleNumberSeq(seq, t)
    local k = seq.Keypoints
    for i = 2, #k do
        if t <= k[i].Time then
            local a, b = k[i - 1], k[i]
            local span = b.Time - a.Time
            local f = span > 0 and (t - a.Time) / span or 0
            return a.Value + (b.Value - a.Value) * f
        end
    end
    return k[#k].Value
end

-- =========================================================================
-- Ray, RaycastParams, OverlapParams
-- =========================================================================
local Raymt = lockMeta({}, "Ray")
Raymt.__index = function(self, k)
    if k == "Unit" then return T.Ray.new(self.Origin, self.Direction.Unit) end
    if k == "ClosestPoint" then
        return function(r, p)
            local d = r.Direction.Unit
            local t = math.max((p - r.Origin):Dot(d), 0)
            return r.Origin + d * t
        end
    end
    if k == "Distance" then
        return function(r, p) return (p - r:ClosestPoint(p)).Magnitude end
    end
    memberError("Ray", k)
end
Raymt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
Raymt.__tostring = function(a) return "{" .. tostring(a.Origin) .. "}, {" .. tostring(a.Direction) .. "}" end
local Ray = {}
function Ray.new(o, d)
    if not isType(o, "Vector3") or not isType(d, "Vector3") then error("invalid argument to 'Ray.new' (Vector3 expected)", 2) end
    local r = table.freeze(setmetatable({ Origin = o, Direction = d }, Raymt))
    return register(r, "Ray")
end
T.Ray = table.freeze(Ray)

-- mutable parameter objects: plain tables behind a metatable that validates fields
local function paramsType(typeName, fields)
    local mt = lockMeta({}, typeName)
    mt.__index = function(self, k)
        local store = rawget(self, "_v")
        if fields[k] ~= nil then return store[k] end
        if k == "AddToFilter" then
            return function(s, inst)
                local list = rawget(s, "_v").FilterDescendantsInstances
                local copy = table.clone(list)
                if Sim.typeof(inst) == "Instance" then copy[#copy + 1] = inst
                elseif type(inst) == "table" then for _, i in ipairs(inst) do copy[#copy + 1] = i end end
                rawget(s, "_v").FilterDescendantsInstances = copy
            end
        end
        memberError(typeName, k)
    end
    mt.__newindex = function(self, k, v)
        local spec = fields[k]
        if spec == nil then memberError(typeName, k) end
        local store = rawget(self, "_v")
        if spec == "list" then
            if type(v) ~= "table" then error("Unable to assign property " .. k .. ". Table expected", 2) end
            for _, i in ipairs(v) do
                if Sim.typeof(i) ~= "Instance" then error("Unable to assign property " .. k .. ". Array of Instances expected", 2) end
            end
            store[k] = table.clone(v)
        elseif type(spec) == "string" and string.sub(spec, 1, 5) == "Enum:" then
            store[k] = Sim.coerceEnum(string.sub(spec, 6), v, k, 3)
        elseif spec == "number" then
            store[k] = num(v)
        elseif spec == "bool" then
            if type(v) ~= "boolean" then error("Unable to assign property " .. k .. ". bool expected, got " .. Sim.typeof(v), 2) end
            store[k] = v
        else
            store[k] = tostring(v)
        end
    end
    mt.__tostring = function() return typeName end
    return function(defaults)
        local o = setmetatable({ _v = defaults() }, mt)
        return register(o, typeName)
    end
end
T.paramsType = paramsType

-- =========================================================================
-- BrickColor (small palette)
-- =========================================================================
local palette = {
    { 1, "White", 242, 243, 243 }, { 194, "Medium stone grey", 163, 162, 165 }, { 199, "Dark stone grey", 99, 95, 98 },
    { 26, "Black", 27, 42, 53 }, { 21, "Bright red", 196, 40, 28 }, { 23, "Bright blue", 13, 105, 172 },
    { 24, "Bright yellow", 245, 205, 48 }, { 37, "Bright green", 75, 151, 75 }, { 1001, "Institutional white", 248, 248, 248 },
    { 1003, "Really black", 17, 17, 17 }, { 1004, "Really red", 255, 0, 0 }, { 1010, "Really blue", 0, 0, 255 },
    { 1020, "Lime green", 0, 255, 0 }, { 1009, "New Yeller", 255, 255, 0 }, { 1019, "Toothpaste", 0, 255, 255 },
    { 1015, "Magenta", 170, 0, 170 }, { 1005, "Deep orange", 255, 176, 0 }, { 106, "Bright orange", 218, 133, 65 },
}
local BCmt = lockMeta({}, "BrickColor")
BCmt.__index = function(self, k)
    if k == "Color" then return c3(self._c[3] / 255, self._c[4] / 255, self._c[5] / 255) end
    if k == "Name" then return self._c[2] end
    if k == "Number" then return self._c[1] end
    if k == "r" then return self._c[3] / 255 end
    if k == "g" then return self._c[4] / 255 end
    if k == "b" then return self._c[5] / 255 end
    memberError("BrickColor", k)
end
BCmt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
BCmt.__eq = function(a, b) return a._c == b._c end
BCmt.__tostring = function(a) return a._c[2] end
local function bc(entry)
    local b = table.freeze(setmetatable({ _c = entry }, BCmt))
    return register(b, "BrickColor")
end
local BrickColor = {}
function BrickColor.new(a, b2, c)
    if type(a) == "string" then
        for _, e in ipairs(palette) do if e[2] == a then return bc(e) end end
        return bc(palette[2])
    elseif type(a) == "number" and b2 == nil then
        for _, e in ipairs(palette) do if e[1] == a then return bc(e) end end
        return bc(palette[2])
    end
    local col = isType(a, "Color3") and a or c3(num(a), num(b2), num(c))
    local best, bd = palette[1], math.huge
    for _, e in ipairs(palette) do
        local d = (e[3] / 255 - col.R) ^ 2 + (e[4] / 255 - col.G) ^ 2 + (e[5] / 255 - col.B) ^ 2
        if d < bd then best, bd = e, d end
    end
    return bc(best)
end
function BrickColor.random() return bc(palette[math.random(1, #palette)]) end
function BrickColor.palette(i) return bc(palette[((i or 0) % #palette) + 1]) end
for _, n in ipairs({ "White", "Gray", "DarkGray", "Black", "Red", "Yellow", "Green", "Blue" }) do
    BrickColor[n] = function() return BrickColor.new(({ White = "White", Gray = "Medium stone grey", DarkGray = "Dark stone grey", Black = "Black", Red = "Bright red", Yellow = "Bright yellow", Green = "Bright green", Blue = "Bright blue" })[n]) end
end
T.BrickColor = table.freeze(BrickColor)

-- =========================================================================
-- TweenInfo
-- =========================================================================
local TImt = lockMeta({}, "TweenInfo")
TImt.__index = function(_, k) memberError("TweenInfo", k) end
TImt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
TImt.__tostring = function(a) return "Time:" .. g(a.Time) .. " DelayTime:" .. g(a.DelayTime) .. " RepeatCount:" .. a.RepeatCount .. " Reverses:" .. tostring(a.Reverses) .. " EasingDirection:" .. a.EasingDirection.Name .. " EasingStyle:" .. a.EasingStyle.Name end
local TweenInfo = {}
function TweenInfo.new(time, style, dir, rep, rev, delay)
    local info = table.freeze(setmetatable({
        Time = time == nil and 1 or num(time, "time"),
        EasingStyle = style == nil and Sim.Enum.EasingStyle.Quad or Sim.coerceEnum("EasingStyle", style, "easingStyle", 3),
        EasingDirection = dir == nil and Sim.Enum.EasingDirection.Out or Sim.coerceEnum("EasingDirection", dir, "easingDirection", 3),
        RepeatCount = rep == nil and 0 or num(rep),
        Reverses = rev and true or false,
        DelayTime = delay == nil and 0 or num(delay),
    }, TImt))
    return register(info, "TweenInfo")
end
T.TweenInfo = table.freeze(TweenInfo)

-- =========================================================================
-- Random, DateTime, Font, PhysicalProperties, Region3
-- =========================================================================
local Randmt = lockMeta({}, "Random")
local RandM = {}
Randmt.__index = function(_, k) local f = RandM[k] if f then return f end memberError("Random", k) end
Randmt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
Randmt.__tostring = function() return "Random" end
local function lcg(self)
    local s = rawget(self, "_s")
    s = (s * 1103515245 + 12345) % 2147483648
    rawset(self, "_s", s)
    return s / 2147483648
end
function RandM.NextNumber(self, a, b)
    a, b = a or 0, b or 1
    return a + (b - a) * lcg(self)
end
function RandM.NextInteger(self, a, b)
    if b == nil then error("missing argument #2 to 'NextInteger'", 2) end
    return floor(a + (b - a + 1) * lcg(self))
end
function RandM.NextUnitVector(self)
    local z = 2 * lcg(self) - 1
    local t = 2 * math.pi * lcg(self)
    local r = sqrt(1 - z * z)
    return v3(r * cos(t), r * sin(t), z)
end
function RandM.Shuffle(self, t)
    for i = #t, 2, -1 do
        local j = floor(lcg(self) * i) + 1
        t[i], t[j] = t[j], t[i]
    end
end
function RandM.Clone(self) local o = setmetatable({ _s = rawget(self, "_s") }, Randmt) return register(o, "Random") end
local RandomT = {}
function RandomT.new(seed)
    local o = setmetatable({ _s = (floor(tonumber(seed) or (Sim.now * 1000 + 7)) % 2147483647) + 1 }, Randmt)
    return register(o, "Random")
end
T.Random = table.freeze(RandomT)

local DTmt = lockMeta({}, "DateTime")
DTmt.__index = function(self, k)
    if k == "UnixTimestamp" then return floor(self._ms / 1000) end
    if k == "UnixTimestampMillis" then return self._ms end
    if k == "ToIsoDate" then return function(s) return os.date("!%Y-%m-%dT%H:%M:%SZ", floor(s._ms / 1000)) end end
    if k == "ToUniversalTime" or k == "ToLocalTime" then
        return function(s)
            local t = os.date("!*t", floor(s._ms / 1000))
            return { Year = t.year, Month = t.month, Day = t.day, Hour = t.hour, Minute = t.min, Second = t.sec, Millisecond = s._ms % 1000 }
        end
    end
    if k == "FormatUniversalTime" or k == "FormatLocalTime" then
        return function(s, f) return os.date("!%Y-%m-%d %H:%M:%S", floor(s._ms / 1000)) end
    end
    memberError("DateTime", k)
end
DTmt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
DTmt.__eq = function(a, b) return a._ms == b._ms end
DTmt.__lt = function(a, b) return a._ms < b._ms end
DTmt.__le = function(a, b) return a._ms <= b._ms end
DTmt.__tostring = function(a) return tostring(a._ms) end
local DateTimeT = {}
local function dt(ms) local o = table.freeze(setmetatable({ _ms = ms }, DTmt)) return register(o, "DateTime") end
function DateTimeT.now() return dt(floor((Sim.epoch + Sim.now) * 1000)) end
function DateTimeT.fromUnixTimestamp(s) return dt(floor(num(s) * 1000)) end
function DateTimeT.fromUnixTimestampMillis(ms) return dt(floor(num(ms))) end
T.DateTime = table.freeze(DateTimeT)

local Fontmt = lockMeta({}, "Font")
Fontmt.__index = function(_, k) memberError("Font", k) end
Fontmt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
Fontmt.__eq = function(a, b) return a.Family == b.Family and a.Weight == b.Weight and a.Style == b.Style end
Fontmt.__tostring = function(a) return "Font { Family = " .. a.Family .. ", Weight = " .. a.Weight.Name .. ", Style = " .. a.Style.Name .. " }" end
local FontT = {}
local function font(family, weight, style, bold)
    local o = table.freeze(setmetatable({ Family = family, Weight = weight or Sim.Enum.FontWeight.Regular, Style = style or Sim.Enum.FontStyle.Normal, Bold = bold or false }, Fontmt))
    return register(o, "Font")
end
function FontT.new(family, weight, style) return font(tostring(family), weight, style) end
function FontT.fromEnum(e) return font("rbxasset://fonts/families/" .. e.Name .. ".json") end
function FontT.fromName(n, w, s) return font("rbxasset://fonts/families/" .. tostring(n) .. ".json", w, s) end
function FontT.fromId(id, w, s) return font("rbxassetid://" .. tostring(id), w, s) end
T.Font = table.freeze(FontT)

local PPmt = lockMeta({}, "PhysicalProperties")
PPmt.__index = function(_, k) memberError("PhysicalProperties", k) end
PPmt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
PPmt.__tostring = function(a) return g(a.Density) .. ", " .. g(a.Friction) .. ", " .. g(a.Elasticity) end
local PhysicalPropertiesT = {}
function PhysicalPropertiesT.new(d, f, e, fw, ew)
    if Sim.typeof(d) == "EnumItem" then d, f, e, fw, ew = 0.7, 0.3, 0.5, 1, 1 end
    local o = table.freeze(setmetatable({ Density = num(d), Friction = num(f or 0.3), Elasticity = num(e or 0.5), FrictionWeight = num(fw or 1), ElasticityWeight = num(ew or 1), AcousticAbsorption = 1 }, PPmt))
    return register(o, "PhysicalProperties")
end
T.PhysicalProperties = table.freeze(PhysicalPropertiesT)

local R3mt = lockMeta({}, "Region3")
R3mt.__index = function(_, k) memberError("Region3", k) end
R3mt.__newindex = function(_, k) error(tostring(k) .. " cannot be assigned to", 2) end
R3mt.__tostring = function(a) return tostring(a.CFrame) .. "; " .. tostring(a.Size) end
local Region3T = {}
function Region3T.new(mn, mx)
    local center = (mn + mx) / 2
    local o = table.freeze(setmetatable({ CFrame = cf(center.X, center.Y, center.Z, 1, 0, 0, 0, 1, 0, 0, 0, 1), Size = mx - mn }, R3mt))
    return register(o, "Region3")
end
T.Region3 = table.freeze(Region3T)

-- default values for API types (used by the instance system)
function T.defaultFor(typeName)
    if typeName == "bool" then return false end
    if typeName == "int" or typeName == "int64" or typeName == "float" or typeName == "double" then return 0 end
    if typeName == "string" or typeName == "Content" or typeName == "ContentId" or typeName == "ProtectedString" or typeName == "BinaryString" then return "" end
    if typeName == "Vector3" then return Vector3.zero end
    if typeName == "Vector2" then return Vector2.zero end
    if typeName == "CFrame" then return CFrame.identity end
    if typeName == "Color3" then return c3(0, 0, 0) end
    if typeName == "UDim" then return udim(0, 0) end
    if typeName == "UDim2" then return udim2(0, 0, 0, 0) end
    if typeName == "Rect" then return Rect.new(0, 0, 0, 0) end
    if typeName == "NumberRange" then return NumberRange.new(0, 0) end
    if typeName == "NumberSequence" then return NumberSequence.new(0) end
    if typeName == "ColorSequence" then return ColorSequence.new(c3(1, 1, 1)) end
    if typeName == "BrickColor" then return BrickColor.new("Medium stone grey") end
    if typeName == "Font" then return FontT.new("rbxasset://fonts/families/LegacyArial.json") end
    if typeName == "PhysicalProperties" then return nil end
    return nil
end

-- parse an API dump "Default" string into a value when it is simple enough
function T.parseDefault(typeName, s)
    if s == nil or s == "" then return nil end
    if typeName == "bool" then return s == "true" end
    if typeName == "int" or typeName == "int64" or typeName == "float" or typeName == "double" then return tonumber(s) end
    if typeName == "string" then return s end
    local nums = {}
    for n in string.gmatch(s, "[-%d%.e]+") do nums[#nums + 1] = tonumber(n) end
    if typeName == "Vector3" and #nums == 3 then return v3(nums[1], nums[2], nums[3]) end
    if typeName == "Vector2" and #nums == 2 then return v2(nums[1], nums[2]) end
    if typeName == "Color3" and #nums == 3 then return c3(nums[1], nums[2], nums[3]) end
    if typeName == "UDim2" and #nums == 4 then return udim2(nums[1], nums[2], nums[3], nums[4]) end
    if typeName == "UDim" and #nums == 2 then return udim(nums[1], nums[2]) end
    return nil
end

return T
