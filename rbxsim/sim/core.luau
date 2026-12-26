--!nocheck
-- Simulator core: virtual clock, Roblox-style task scheduler, signals, error capture, typeof registry.
-- Everything here runs inside one Luau VM together with the script under test.
local Sim = ...

Sim.now = 0              -- virtual seconds since the simulated client started
Sim.frame = 0
Sim.dt = 1 / 60
Sim.epoch = 1798174800 + 3600 * 5 -- os.time() at start: 2026-12-25 10:00 UTC (inside the Christmas event window)
Sim.errors = {}          -- uncaught errors from script threads
Sim.warnings = {}        -- warn() output and simulator notes
Sim.output = {}          -- print() output
Sim.unimplemented = {}   -- API members the mock knows from the dump but does not model
Sim.quiet = false

local typeRegistry = setmetatable({}, { __mode = "k" }) -- value -> Roblox type name
Sim.typeRegistry = typeRegistry

local realTypeof = typeof
function Sim.typeof(v)
    local t = typeRegistry[v]
    if t then return t end
    return realTypeof(v)
end

function Sim.register(v, typeName)
    typeRegistry[v] = typeName
    return v
end

-- ---------------------------------------------------------------------------
-- output
-- ---------------------------------------------------------------------------
local function fmtArgs(...)
    local n = select("#", ...)
    local parts = table.create(n)
    for i = 1, n do
        parts[i] = Sim.tostring((select(i, ...)))
    end
    return table.concat(parts, " ")
end

function Sim.tostring(v)
    return tostring(v)
end

function Sim.print(...)
    local line = fmtArgs(...)
    table.insert(Sim.output, line)
    if #Sim.output > 5000 then table.remove(Sim.output, 1) end
    if Sim.echo then print("[game print] " .. line) end
end

function Sim.warn(...)
    local line = fmtArgs(...)
    table.insert(Sim.warnings, { t = Sim.now, msg = line, trace = debug.traceback("", 2) })
    if Sim.echo then print("[game warn] " .. line) end
end

function Sim.note(kind, msg)
    -- simulator-side observations (unimplemented members, suspicious calls)
    local key = kind .. ":" .. msg
    local entry = Sim.unimplemented[key]
    if entry then
        entry.count += 1
        return
    end
    Sim.unimplemented[key] = { kind = kind, msg = msg, count = 1, trace = debug.traceback("", 3) }
end

function Sim.reportError(err, trace, where)
    local e = { t = Sim.now, msg = tostring(err), trace = trace or "", where = where or "thread" }
    table.insert(Sim.errors, e)
    if Sim.echo then print("[game error] " .. e.msg .. "\n" .. e.trace) end
    if Sim.onError then Sim.onError(e) end
end

-- ---------------------------------------------------------------------------
-- scheduler
-- ---------------------------------------------------------------------------
-- A thread is parked in exactly one place at a time: sleeping (timers), waiting on a signal, or deferred.
local timers = {}        -- array of { at, seq, thread, args }
local deferred = {}      -- array of { thread, args }
local seq = 0
local parked = setmetatable({}, { __mode = "k" }) -- thread -> token currently allowed to resume it
local cancelled = setmetatable({}, { __mode = "k" })
Sim.mainThreads = setmetatable({}, { __mode = "k" })
Sim.threadOrigin = setmetatable({}, { __mode = "k" })

local function addTimer(at, thread, args)
    seq += 1
    local token = { at = at, seq = seq, thread = thread, args = args, frame = Sim.frame }
    parked[thread] = token
    table.insert(timers, token)
    return token
end

local resumeDepth = 0

-- resume with error capture; returns true if the thread is still alive afterwards
function Sim.resume(thread, ...)
    if cancelled[thread] then return false end
    local st = coroutine.status(thread)
    if st ~= "suspended" then
        return false
    end
    parked[thread] = nil
    resumeDepth += 1
    if resumeDepth > 180 then
        resumeDepth -= 1
        Sim.reportError("simulator: thread resume depth over 180 (runaway spawn recursion?)", debug.traceback(), "scheduler")
        return false
    end
    Sim.currentThread = thread
    local watch = resumeDepth == 1 and Sim.watchdogSeconds
    if watch then __host.watchdog(watch) end
    local ok, err = coroutine.resume(thread, ...)
    if watch then __host.watchdog(0) end
    resumeDepth -= 1
    if not ok then
        Sim.reportError(err, debug.traceback(thread, tostring(err)), Sim.threadOrigin[thread] or "thread")
        return false
    end
    return coroutine.status(thread) == "suspended"
end

local function asThread(fnOrThread)
    if type(fnOrThread) == "thread" then return fnOrThread end
    if type(fnOrThread) ~= "function" then
        error("invalid argument #1 to 'spawn' (function or thread expected, got " .. Sim.typeof(fnOrThread) .. ")", 3)
    end
    local co = coroutine.create(fnOrThread)
    Sim.threadOrigin[co] = debug.info(fnOrThread, "s") .. ":" .. tostring(debug.info(fnOrThread, "l"))
    return co
end
Sim.asThread = asThread

local task = {}
Sim.task = task

function task.spawn(f, ...)
    local co = asThread(f)
    Sim.resume(co, ...)
    return co
end

function task.defer(f, ...)
    local co = asThread(f)
    local token = { thread = co, args = table.pack(...) }
    parked[co] = token
    table.insert(deferred, token)
    return co
end

function task.delay(t, f, ...)
    local co = asThread(f)
    t = tonumber(t) or 0
    addTimer(Sim.now + math.max(t, 0), co, table.pack(...))
    return co
end

local function yieldCheck(name)
    local co, isMain = coroutine.running()
    if isMain or not coroutine.isyieldable() then
        error("attempt to yield across metamethod/C-call boundary (" .. name .. ")", 3)
    end
    return co
end

function task.wait(t)
    local co = yieldCheck("task.wait")
    t = tonumber(t) or 0
    local start = Sim.now
    -- Roblox resumes at the next Heartbeat at the earliest
    addTimer(Sim.now + math.max(t, 0), co, nil)
    coroutine.yield()
    return Sim.now - start
end

function task.cancel(co)
    if type(co) ~= "thread" then error("invalid argument #1 to 'cancel' (thread expected)", 2) end
    parked[co] = nil
    cancelled[co] = true
    if coroutine.status(co) == "suspended" then
        coroutine.close(co)
    end
end

function task.synchronize() end
function task.desynchronize() end

-- legacy globals
function Sim.wait(t)
    local co = yieldCheck("wait")
    t = math.max(tonumber(t) or 0.03, 0.03)
    local start = Sim.now
    addTimer(Sim.now + t, co, nil)
    coroutine.yield()
    return Sim.now - start, Sim.now
end

function Sim.spawn(f)
    return task.delay(0.03, f)
end

function Sim.delay(t, f)
    return task.delay(math.max(tonumber(t) or 0.03, 0.03), f)
end

-- park the running thread until `token` is resumed by someone (signals use this)
function Sim.park(name)
    local co = yieldCheck(name)
    local token = { thread = co }
    parked[co] = token
    return co, token
end

function Sim.isParkedOn(co, token)
    return parked[co] == token
end

-- true while no script thread is running (the call comes from the test, not from inside the hub)
function Sim.idle() return resumeDepth == 0 end

function Sim.resumeParked(token, ...)
    local co = token.thread
    if parked[co] ~= token then return false end
    return Sim.resume(co, ...)
end

function Sim.runDeferred()
    local guard = 0
    while #deferred > 0 do
        guard += 1
        if guard > 100 then
            Sim.reportError("simulator: deferred queue re-entered more than 100 times in one cycle (deferred loop?)", "", "scheduler")
            deferred = {}
            return
        end
        local batch = deferred
        deferred = {}
        for _, token in ipairs(batch) do
            if parked[token.thread] == token then
                Sim.resume(token.thread, table.unpack(token.args, 1, token.args.n))
            end
        end
    end
end

function Sim.runTimers()
    if #timers == 0 then return end
    local due, keep = {}, {}
    for _, token in ipairs(timers) do
        if parked[token.thread] ~= token then
            -- stale (cancelled or resumed elsewhere)
        elseif token.at <= Sim.now + 1e-9 and token.frame < Sim.frame then
            -- resumes at the earliest on the Heartbeat of a later frame, like task.wait() in Roblox
            table.insert(due, token)
        else
            table.insert(keep, token)
        end
    end
    timers = keep
    table.sort(due, function(a, b)
        if a.at ~= b.at then return a.at < b.at end
        return a.seq < b.seq
    end)
    for _, token in ipairs(due) do
        if parked[token.thread] == token then
            if token.args then
                Sim.resume(token.thread, table.unpack(token.args, 1, token.args.n))
            else
                Sim.resume(token.thread)
            end
        end
        Sim.runDeferred()
    end
end

function Sim.pendingCount()
    local n = 0
    for _, token in ipairs(timers) do
        if parked[token.thread] == token then n += 1 end
    end
    return n
end

-- ---------------------------------------------------------------------------
-- signals (RBXScriptSignal / RBXScriptConnection)
-- ---------------------------------------------------------------------------
local Signal = {}
Signal.__index = function(self, k)
    local v = Signal[k]
    if v ~= nil and type(k) == "string" and string.sub(k, 1, 1) ~= "_" then return v end
    error(tostring(k) .. " is not a valid member of RBXScriptSignal", 2)
end
Signal.__newindex = function(_, k)
    error(tostring(k) .. " cannot be assigned to", 2)
end
Signal.__tostring = function(self) return "Signal " .. (rawget(self, "_name") or "Event") end
Signal.__metatable = "The metatable is locked"

local Connection = {}
Connection.__index = function(self, k)
    if k == "Connected" then return rawget(self, "_connected") end
    if k == "Disconnect" then return Connection.Disconnect end
    if k == "disconnect" then return Connection.Disconnect end
    error(tostring(k) .. " is not a valid member of RBXScriptConnection", 2)
end
Connection.__newindex = function(_, k)
    error(tostring(k) .. " cannot be assigned to", 2)
end
Connection.__tostring = function() return "Connection" end
Connection.__metatable = "The metatable is locked"

function Connection.Disconnect(self)
    if Sim.typeof(self) ~= "RBXScriptConnection" then error("Expected ':' not '.' calling member function Disconnect", 2) end
    if not rawget(self, "_connected") then return end
    rawset(self, "_connected", false)
    local sig = rawget(self, "_signal")
    local list = rawget(sig, "_conns")
    for i = #list, 1, -1 do
        if list[i] == self then table.remove(list, i) break end
    end
    local onChange = rawget(sig, "_onConnChange")
    if onChange then onChange(sig, #list) end
end

function Sim.newSignal(name, onConnChange)
    local s = setmetatable({ _name = name, _conns = {}, _waiting = {}, _onConnChange = onConnChange }, Signal)
    Sim.register(s, "RBXScriptSignal")
    return s
end

local function newConnection(sig, fn, once)
    local c = setmetatable({ _signal = sig, _fn = fn, _connected = true, _once = once, _enabled = true }, Connection)
    Sim.register(c, "RBXScriptConnection")
    table.insert(rawget(sig, "_conns"), c)
    local onChange = rawget(sig, "_onConnChange")
    if onChange then onChange(sig, #rawget(sig, "_conns")) end
    return c
end

function Signal.Connect(self, fn)
    if Sim.typeof(self) ~= "RBXScriptSignal" then error("Expected ':' not '.' calling member function Connect", 2) end
    if type(fn) ~= "function" then
        error("Attempt to connect failed: Passed value is not a function", 2)
    end
    return newConnection(self, fn, false)
end
Signal.connect = Signal.Connect

function Signal.Once(self, fn)
    if Sim.typeof(self) ~= "RBXScriptSignal" then error("Expected ':' not '.' calling member function Once", 2) end
    if type(fn) ~= "function" then
        error("Attempt to connect failed: Passed value is not a function", 2)
    end
    return newConnection(self, fn, true)
end

function Signal.ConnectParallel(self, fn)
    return Signal.Connect(self, fn)
end

function Signal.Wait(self)
    if Sim.typeof(self) ~= "RBXScriptSignal" then error("Expected ':' not '.' calling member function Wait", 2) end
    local co, token = Sim.park("RBXScriptSignal:Wait")
    table.insert(rawget(self, "_waiting"), token)
    return coroutine.yield()
end
Signal.wait = Signal.Wait

-- fire: every connected handler runs in its own thread immediately (Immediate signal behavior)
function Sim.fire(sig, ...)
    if sig == nil then return end
    local conns = rawget(sig, "_conns")
    if #conns > 0 then
        local snapshot = table.clone(conns)
        for _, c in ipairs(snapshot) do
            if rawget(c, "_connected") and rawget(c, "_enabled") then
                if rawget(c, "_once") then Connection.Disconnect(c) end
                local co = coroutine.create(rawget(c, "_fn"))
                Sim.threadOrigin[co] = "signal " .. rawget(sig, "_name")
                Sim.resume(co, ...)
            end
        end
    end
    local waiting = rawget(sig, "_waiting")
    if #waiting > 0 then
        rawset(sig, "_waiting", {})
        for _, token in ipairs(waiting) do
            Sim.resumeParked(token, ...)
        end
    end
end

function Sim.signalConnections(sig)
    return rawget(sig, "_conns")
end

function Sim.hasListeners(sig)
    return sig ~= nil and (#rawget(sig, "_conns") > 0 or #rawget(sig, "_waiting") > 0)
end

Sim.Signal = Signal
Sim.Connection = Connection

return Sim
