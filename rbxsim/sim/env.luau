--!nocheck
-- The global environments: renv (Roblox globals), genv (executor globals, getgenv()), and one table per executed script.
local Sim = ...
local T = Sim.types
local D = Sim.D
local fmt = string.format
local typeof = Sim.typeof
local reg = Sim.typeRegistry

local realType, realPairs, realIpairs, realNext = type, pairs, ipairs, next
local realRawget, realRawset, realRawlen, realRawequal = rawget, rawset, rawlen, rawequal
local realTostring = tostring

local function isUserdata(v) return reg[v] ~= nil end
local function rtype(v)
    if reg[v] then return "userdata" end
    return realType(v)
end
local function checkTable(fname, v, i)
    if reg[v] then error(fmt("invalid argument #%d to '%s' (table expected, got %s)", i or 1, fname, typeof(v) == "Instance" and "Instance" or "userdata"), 3) end
end
local function wpairs(t)
    if reg[t] then
        local mt = getmetatable(t)
        error(fmt("invalid argument #1 to 'pairs' (table expected, got %s)", typeof(t)), 2)
    end
    return realPairs(t)
end
local function wipairs(t)
    if reg[t] then error(fmt("invalid argument #1 to 'ipairs' (table expected, got %s)", typeof(t)), 2) end
    return realIpairs(t)
end
local function wnext(t, k)
    if reg[t] then error(fmt("invalid argument #1 to 'next' (table expected, got %s)", typeof(t)), 2) end
    return realNext(t, k)
end
local function wrawget(t, k) checkTable("rawget", t) return realRawget(t, k) end
local function wrawset(t, k, v) checkTable("rawset", t) return realRawset(t, k, v) end
local function wrawlen(t) checkTable("rawlen", t) return realRawlen(t) end
local function wtostring(v)
    if realType(v) == "thread" or realType(v) == "function" or (realType(v) == "table" and not reg[v]) then return realTostring(v) end
    return realTostring(v)
end

-- table library: userdata arguments are errors in Roblox
local wtable = {}
for k, f in realPairs(table) do
    wtable[k] = function(t, ...)
        if reg[t] then error(fmt("invalid argument #1 to '%s' (table expected, got %s)", k, typeof(t)), 2) end
        return f(t, ...)
    end
end
wtable.pack = table.pack
wtable.create = table.create

-- os: only what Roblox exposes, on virtual time
local clockCalls = 0
local wos = {}
function wos.clock()
    clockCalls += 1
    return Sim.now + clockCalls * 1e-7
end
function wos.time(t)
    if t ~= nil then
        if realType(t) ~= "table" then error("invalid argument #1 to 'time' (table expected)", 2) end
        return os.time(t)
    end
    return math.floor(Sim.epoch + Sim.now)
end
function wos.date(f, t)
    return os.date(f, t or math.floor(Sim.epoch + Sim.now))
end
function wos.difftime(a, b) return a - (b or 0) end

-- debug: Roblox's subset plus nothing else (executors add getupvalues separately)
local wdebug = {
    traceback = debug.traceback, info = debug.info,
    profilebegin = function() end, profileend = function() end,
    setmemorycategory = function() end, resetmemorycategory = function() end,
    dumpcodesize = function() end,
}

function Sim.buildRenv()
    local r = {}
    -- Luau builtins
    for _, k in realIpairs({ "assert", "error", "pcall", "xpcall", "select", "tonumber", "unpack", "getmetatable", "setmetatable",
        "rawequal", "newproxy", "gcinfo", "string", "math", "coroutine", "bit32", "utf8", "buffer", "getfenv", "setfenv", "_VERSION" }) do
        r[k] = _G[k] ~= nil and _G[k] or getfenv(0)[k]
    end
    r.type = rtype
    r.getmetatable = function(v)
        if reg[v] then return "The metatable is locked" end
        return getmetatable(v)
    end
    r.setmetatable = function(t, mt)
        if reg[t] then error("cannot change a protected metatable", 2) end
        return setmetatable(t, mt)
    end
    r.typeof = typeof
    r.pairs, r.ipairs, r.next = wpairs, wipairs, wnext
    r.rawget, r.rawset, r.rawlen = wrawget, wrawset, wrawlen
    r.tostring = wtostring
    r.table = wtable
    r.os = wos
    r.debug = wdebug
    r.collectgarbage = function(opt)
        if opt == "count" then return gcinfo() end
        error("collectgarbage must be called with 'count'; use gcinfo() instead", 2)
    end
    r.print, r.warn = Sim.print, Sim.warn
    r.require = Sim.require
    r.task = Sim.task
    r.wait, r.spawn, r.delay = Sim.wait, Sim.spawn, Sim.delay
    r.Wait, r.Spawn, r.Delay = Sim.wait, Sim.spawn, Sim.delay
    r.tick = function() return Sim.epoch + Sim.now end
    r.time = function() return Sim.now end
    r.elapsedTime = function() return Sim.now end
    r.ElapsedTime = r.elapsedTime
    r.game, r.Game = Sim.game, Sim.game
    r.workspace, r.Workspace = Sim.services.Workspace, Sim.services.Workspace
    r.script = Sim.create("LocalScript", { Name = "LocalScript" })
    r.plugin = nil
    r.shared = {}
    r._G = {}
    r.Enum = Sim.Enum
    r.Instance = Sim.InstanceGlobal
    r.settings = function() return Sim.globalSettings end
    r.UserSettings = function() return Sim.userSettings end
    r.stats = function() return Sim.services.Stats end
    r.version = function() return "0.703.0.7030812" end
    r.printidentity = function(prefix) Sim.print((prefix or "Current identity is") .. " 8") end
    -- data types
    for _, k in realIpairs({ "Vector3", "Vector2", "CFrame", "Color3", "UDim", "UDim2", "Rect", "NumberRange", "NumberSequence",
        "NumberSequenceKeypoint", "ColorSequence", "ColorSequenceKeypoint", "Ray", "BrickColor", "TweenInfo", "Random",
        "DateTime", "Font", "PhysicalProperties", "Region3", "Vector3int16", "Vector2int16", "Axes", "Faces" }) do
        if T[k] ~= nil then r[k] = T[k] end
    end
    r.RaycastParams = { new = function() return T.RaycastParams() end }
    r.OverlapParams = { new = function() return T.OverlapParams() end }
    Sim.renv = r
    return r
end

-- names a script may read without them existing (feature detection of executor APIs)
Sim.probeNames = {
    syn = true, toclipboard = true, http_request = true, isnetworkowner = true, getupvalues = true, Drawing = true, fluxus = true,
    KRNL_LOADED = true, getconnections = true, firesignal = true, setfpscap = true, hookfunction = true, getrawmetatable = true,
    identifyexecutor = true, getexecutorname = true, setclipboard = true, request = true, queue_on_teleport = true, gethui = true,
    sethiddenproperty = true, firetouchinterest = true, fireproximityprompt = true, fireclickdetector = true, checkcaller = true,
    hookmetamethod = true, getnamecallmethod = true, newcclosure = true, writefile = true, readfile = true, isfile = true,
    delfile = true, getgenv = true, makefolder = true, isfolder = true, listfiles = true, appendfile = true, getcustomasset = true,
}
Sim.globalReads = {}
Sim.globalWrites = {}

function Sim.buildGenv()
    local renv = Sim.renv or Sim.buildRenv()
    local genv = {}
    local execGlobals, getups = Sim.executorGlobals(genv)
    for k, v in realPairs(execGlobals) do genv[k] = v end
    genv.loadstring = function(src, chunk)
        if realType(src) ~= "string" then error("bad argument #1 to 'loadstring' (string expected)", 2) end
        local f, err = __host.compile(src, chunk or "=loadstring", Sim.newScriptEnv())
        if not f then return nil, err end
        return f
    end
    if getups then
        local d = table.clone(renv.debug)
        d.getupvalues = getups
        d.getupvalue = function(f, i) return getups(f)[i] end
        genv.debug = d
    end
    setmetatable(genv, { __index = renv })
    Sim.genv = genv
    return genv
end

function Sim.newScriptEnv()
    local genv = Sim.genv or Sim.buildGenv()
    local env = {}
    setmetatable(env, {
        __index = function(_, k)
            local v = genv[k]
            if v == nil and not Sim.probeNames[k] then
                Sim.globalReads[k] = (Sim.globalReads[k] or 0) + 1
            end
            return v
        end,
        __newindex = function(t, k, v)
            Sim.globalWrites[k] = (Sim.globalWrites[k] or 0) + 1
            realRawset(t, k, v)
        end,
    })
    return env
end

return Sim
