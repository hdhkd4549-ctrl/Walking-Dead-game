-- Measures how much engine work the hub asks for per virtual second (scans, raycasts, instance churn) in a given state.
local Sim, phase = ...
local opt = Sim.options
if phase == "setup" then
    Sim.world.cfg.level = tonumber(opt.level or "60")
    if opt.others then Sim.world.cfg.otherPlayers = tonumber(opt.others) end
    return
end
local fmt = string.format
local src = __host.readfile(opt.hub or "../BrandzHub9.lua")
Sim.hubSource = src
local patched = string.gsub(src, "\nGENV%.BFHub = {", "\nGENV.__BZ_TEST = { win = win, State = State, Log = Log, X = X, Farm = Farm, QuestDB = QuestDB, UI = UI }\nGENV.BFHub = {", 1)
Sim.execute(patched, "@hub.lua")
local hub = Sim.genv.__BZ_TEST
Sim.run(5)
local function reg(key)
    for _, e in ipairs(hub.win.Registry) do if e.key == key then return e.obj end end
    error("no control " .. key)
end
-- count calls made from scripts (not from the simulator itself)
local function simOnly(obj, key)
    local f = obj[key]
    obj[key] = function(...)
        local was = Sim.inSim
        Sim.inSim = true
        local a, b = f(...)
        Sim.inSim = was
        return a, b
    end
end
simOnly(Sim.world, "physicsStep")
simOnly(Sim, "recomputeLayout")
simOnly(Sim, "stepTweens")
local counts, visited = {}, {}
local M = Sim.methods.Instance
local byLine = {}
local skipA, skipB = string.match(opt.skip or "0-0", "^(%d+)-(%d+)$")
skipA, skipB = tonumber(skipA), tonumber(skipB)
local function hubLine()
    for level = 3, 12 do
        local src, line = debug.info(level, "sl")
        if not src then return nil end
        if src == "hub.lua" and not (line >= skipA and line <= skipB) then return line end
    end
    return nil
end
local function wrapM(tbl, name, label, sizeOf)
    local f = tbl[name]
    tbl[name] = function(self, ...)
        local r = f(self, ...)
        if not Sim.inSim then
            counts[label] = (counts[label] or 0) + 1
            if opt.lines then
                local l = hubLine()
                if l then
                    local k = label .. "@" .. l
                    byLine[k] = (byLine[k] or 0) + 1 + ((sizeOf and type(r) == "table") and #r or 0)
                end
            end
            if sizeOf and type(r) == "table" then visited[label] = (visited[label] or 0) + #r end
        end
        return r
    end
end
wrapM(M, "GetDescendants", "GetDescendants", true)
wrapM(M, "GetChildren", "GetChildren", true)
wrapM(M, "FindFirstChild", "FindFirstChild")
wrapM(M, "FindFirstChildOfClass", "FindFirstChildOfClass")
wrapM(M, "FindFirstChildWhichIsA", "FindFirstChildWhichIsA")
wrapM(M, "FindFirstAncestorOfClass", "FindFirstAncestorOfClass")
wrapM(M, "IsA", "IsA")
local WR = Sim.methods.WorldRoot
if WR then
    for _, n in ipairs({ "Raycast", "GetPartBoundsInRadius", "GetPartBoundsInBox", "GetPartsInPart" }) do if WR[n] then wrapM(WR, n, n) end end
end
Sim.flushLookupCaches()
local created = 0
local construct = Sim.construct
Sim.construct = function(...)
    if not Sim.inSim then created += 1 end
    return construct(...)
end
local states = {}
for st in string.gmatch(opt.states or "idle;Farm/Auto farm by level=true;ESP/Player ESP=true", "[^;]+") do states[#states + 1] = st end
for _, st in ipairs(states) do
    if st ~= "idle" then
        for kv in string.gmatch(st, "[^,]+") do
            local k, v = string.match(kv, "^(.-)=(.*)$")
            local ok, err = pcall(function()
                local o = reg(k)
                if v == "true" then v = true elseif v == "false" then v = false elseif tonumber(v) then v = tonumber(v) end
                o.Set(v)
            end)
            if not ok then print("could not set " .. k .. ": " .. tostring(err)) end
        end
    end
    Sim.run(3)
    for k in pairs(counts) do counts[k] = 0 end
    for k in pairs(byLine) do byLine[k] = nil end
    for k in pairs(visited) do visited[k] = 0 end
    created = 0
    local secs = tonumber(opt.secs or "20")
    local t0 = __host.clock()
    Sim.run(secs)
    local real = __host.clock() - t0
    local parts = {}
    for k, v in pairs(counts) do if v > 0 then parts[#parts + 1] = { k = k, v = v } end end
    table.sort(parts, function(a, b) return a.v > b.v end)
    print(fmt("== state [%s]: %.1fs real for %ds virtual, instances created/s %.1f", st, real, secs, created / secs))
    for _, p in ipairs(parts) do
        print(fmt("   %-26s %8.1f calls/s %s", p.k, p.v / secs, visited[p.k] and fmt("(%.0f items/s)", visited[p.k] / secs) or ""))
    end
    if opt.lines then
        local bl = {}
        for k, v in pairs(byLine) do bl[#bl + 1] = { k = k, v = v } end
        table.sort(bl, function(a, b) return a.v > b.v end)
        for i = 1, math.min(#bl, tonumber(opt.lines) or 15) do print(fmt("      %-30s %8.1f /s (calls+items)", bl[i].k, bl[i].v / secs)) end
        for k in pairs(byLine) do byLine[k] = nil end
    end
end
print(fmt("== %d uncaught errors", #Sim.errors))
for i = 1, math.min(#Sim.errors, 10) do print("   " .. tostring(type(Sim.errors[i]) == "table" and (Sim.errors[i].msg or Sim.errors[i][1]) or Sim.errors[i])) end
Sim.report = nil
