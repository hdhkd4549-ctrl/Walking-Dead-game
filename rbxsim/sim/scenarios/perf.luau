local Sim, phase = ...
if phase == "setup" then Sim.world.cfg.level = 120 return end
Sim.loadModule("report.luau", Sim)
local src = __host.readfile(Sim.options.hub or "../BrandzHub9.lua")
Sim.hubSource = src
Sim.execute(src, "@hub.lua")
local n = 0
for _ in pairs(Sim.D) do n += 1 end
print("instances:", n)
local recompute = Sim.recomputeLayout
local rc, rt = 0, 0
Sim.recomputeLayout = function() rc += 1 local t = __host.clock() recompute() rt += __host.clock() - t end
local timeIn = {}
local function wrap(name, obj, key)
    local f = obj[key]
    obj[key] = function(...) local t = __host.clock() local a, b, c = f(...) timeIn[name] = (timeIn[name] or 0) + __host.clock() - t return a, b, c end
end
wrap("physics", Sim.world, "physicsStep")
wrap("tweens", Sim, "stepTweens")
wrap("timers", Sim, "runTimers")
for _, phaseLen in ipairs({ 4, 4, 8 }) do
    rc, rt = 0, 0
    timeIn = {}
    local t = __host.clock()
    Sim.run(phaseLen)
    local total = __host.clock() - t
    local parts = {}
    for k, v in pairs(timeIn) do parts[#parts + 1] = string.format("%s=%.2f", k, v) end
    print(string.format("%.0fs virtual: %.2fs real, %d layout recomputes %.2fs, %s, active tweens %d", phaseLen, total, rc, rt, table.concat(parts, " "), (function() local k = 0 for _ in pairs(Sim.activeTweens) do k += 1 end return k end)()))
end
n = 0
for _ in pairs(Sim.D) do n += 1 end
print("instances:", n)
Sim.report.errors()
