--!nocheck
-- Entry point: rbxsim main.luau <scenario.luau> [key=value ...]
-- Builds the simulated client, then runs the scenario with the Sim table and a helper API.
local args = __host.args or {}
local BASE = string.match(debug.info(1, "s"), "^@?(.*/)") or "./"

local function loadModule(name, ...)
    local src = __host.readfile(BASE .. name)
    if not src then error("simulator module not found: " .. BASE .. name) end
    local f, err = __host.compile(src, "@sim/" .. name)
    if not f then error(err) end
    return f(...)
end

local Sim = { base = BASE }
Sim.options = {}
for i = 2, #args do
    local k, v = string.match(args[i], "^([%w_]+)=(.*)$")
    if k then Sim.options[k] = v end
end

local t0 = __host.clock()
Sim.api = loadModule("apidata.luau")
loadModule("core.luau", Sim)
loadModule("datatypes.luau", Sim)
loadModule("enum.luau", Sim)
loadModule("instance.luau", Sim)
loadModule("json.luau", Sim)
loadModule("services.luau", Sim)
loadModule("parts.luau", Sim)
loadModule("layout.luau", Sim)
loadModule("input.luau", Sim)
loadModule("executor.luau", Sim)

-- caps=name=value,name=value switches executor features for any scenario (false/true/string)
if Sim.options.caps then
    for name, v in string.gmatch(Sim.options.caps, "([%w_]+)=([^,]+)") do
        if v == "false" then Sim.caps[name] = false elseif v == "true" then Sim.caps[name] = true else Sim.caps[name] = v end
    end
end
if Sim.options.viewport then
    local w, h = string.match(Sim.options.viewport, "^(%d+)x(%d+)$")
    if w then Sim.setViewport(tonumber(w), tonumber(h)) end
end
-- the scenario may adjust Sim.world.cfg / Sim.caps before the world is built
local scenarioPath = args[1]
if not scenarioPath then error("usage: rbxsim main.luau <scenario.luau> [key=value ...]") end
local scenarioSrc = __host.readfile(scenarioPath)
if not scenarioSrc then error("scenario not found: " .. scenarioPath) end
local scenarioFn, serr = __host.compile(scenarioSrc, "@" .. scenarioPath)
if not scenarioFn then error(serr) end

Sim.world = { cfg = {} }
Sim.setup = function(fn) Sim.setupFn = fn end
Sim.loadModule = loadModule

-- frame loop ----------------------------------------------------------------
function Sim.stepFrame()
    Sim.frame += 1
    local dt = Sim.dt
    Sim.now += dt
    local RS = Sim.services.RunService
    if Sim.layoutDirty then Sim.recomputeLayout() end
    Sim.snapshotLayout()
    for _, b in ipairs(table.clone(Sim.renderBinds)) do
        local co = coroutine.create(b.fn)
        Sim.threadOrigin[co] = "BindToRenderStep " .. b.name
        Sim.resume(co, dt)
    end
    Sim.fireEvent(RS, "RenderStepped", dt)
    Sim.fireEvent(RS, "PreRender", dt)
    Sim.stepTweens(dt)
    Sim.fireEvent(RS, "Stepped", Sim.now, dt)
    Sim.fireEvent(RS, "PreSimulation", dt)
    Sim.world.physicsStep(dt)
    Sim.fireEvent(RS, "Heartbeat", dt)
    Sim.fireEvent(RS, "PostSimulation", dt)
    Sim.runTimers()
    Sim.runDeferred()
    if Sim.afterFrame then Sim.afterFrame() end
end
function Sim.run(seconds)
    local frames = math.max(1, math.floor(seconds / Sim.dt + 0.5))
    for _ = 1, frames do Sim.stepFrame() end
end
function Sim.runUntil(pred, maxSeconds, label)
    local deadline = Sim.now + (maxSeconds or 30)
    while Sim.now < deadline do
        if pred() then return true end
        Sim.stepFrame()
    end
    return pred()
end

-- execute a script the way Delta does: its own env inheriting getgenv(), in a fresh thread
-- cov=<file>: how often each line of the executed scripts ran, one "line count" pair per row
Sim.counted = {}
function Sim.saveLines()
    if not Sim.options.cov then return end
    local sum, rows = {}, {}
    for _, f in ipairs(Sim.counted) do
        for line, n in pairs(__host.lines(f)) do sum[line] = (sum[line] or 0) + n end
    end
    for line, n in pairs(sum) do rows[#rows + 1] = line .. " " .. n end
    __host.writefile(Sim.options.cov, table.concat(rows, "\n") .. "\n")
end
function Sim.execute(src, chunkName)
    local env = Sim.newScriptEnv()
    local f, err = __host.compile(src, chunkName or "=Script", env, Sim.options.cov ~= nil)
    if not f then
        Sim.reportError("syntax error: " .. tostring(err), "", "compile")
        return false, err
    end
    Sim.counted[#Sim.counted + 1] = f
    local co = coroutine.create(f)
    Sim.threadOrigin[co] = "main chunk " .. tostring(chunkName)
    Sim.resume(co)
    return true, co, env
end

Sim.watchdogSeconds = 10
local ok, err = xpcall(function()
    scenarioFn(Sim, "setup")
    loadModule("world.luau", Sim)
    loadModule("env.luau", Sim)
    Sim.buildRenv()
    Sim.buildGenv()
    if Sim.setupFn then Sim.setupFn() end
    Sim.bootSeconds = __host.clock() - t0
    scenarioFn(Sim, "run")
    Sim.saveLines()
end, debug.traceback)
if not ok then
    __host.stderr("SIMULATOR FAILURE: " .. tostring(err) .. "\n")
    __host.exit(3)
end
