-- F: STOP EVERYTHING after turning everything on at once
WORLD.build("real")
WORLD.giftSetup()
WORLD.addGift(Vector3.new(620, 5, 30))
MOCK.loadHub()
MOCK.step(5)
local before = {}
for name in pairs(HLoops) do before[name] = true end
local skip = { ["Misc/Unload hub"] = true, ["Misc/Disable 3D rendering (AFK saver)"] = true }
for _, e in ipairs(HWin.Registry) do
    if e.kind == "toggle" and not skip[e.key] then pcall(e.obj.Set, true) end
end
MOCK.press("One Click/AUTO FARM TO MAX")
MOCK.step(15)
MOCK.press("One Click/STOP EVERYTHING")
MOCK.step(3)
local on, loops = {}, {}
for _, e in ipairs(HWin.Registry) do
    if e.kind == "toggle" and e.obj.Get() and e.key ~= "Misc/Anti-AFK" then on[#on + 1] = e.key end
end
for name in pairs(HLoops) do if not before[name] then loops[#loops + 1] = name end end
table.sort(loops)
print("loops still running that were not there at start: " .. table.concat(loops, ", "))
local hum = WORLD.hum
check("STOP after everything on: every toggle off", #on == 0, table.concat(on, ", "))
check("STOP after everything on: no goal, no focus", HState.goal == nil and HX.focus == nil)
local p0 = WORLD.alive() and WORLD.root.Position
local k0, hc0 = WORLD.kills, WORLD.hitCalls or 0
MOCK.step(10)
local moved = p0 and WORLD.alive() and (WORLD.root.Position - p0).Magnitude or 0
check("STOP after everything on: character stays put", moved < 2, string.format("%.1f", moved))
check("STOP after everything on: no more hit calls", (WORLD.hitCalls or 0) == hc0, (WORLD.hitCalls or 0) - hc0)
check("STOP after everything on: walk speed back to normal", hum and hum.WalkSpeed <= 16.01, hum and hum.WalkSpeed)
check("STOP after everything on: One Click is off", HState.levelFarm ~= true)
check("STOP after everything on: no thread errors", #MOCK.errors == 0, #MOCK.errors)
MOCK.report("new_stop_everything")
