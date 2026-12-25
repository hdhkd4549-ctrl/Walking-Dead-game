-- Turns on every toggle, moves every slider, presses every button, then STOP EVERYTHING.
WORLD.cfg.remoteQuest = false
WORLD.build("real")
WORLD.giftSetup()
WORLD.addGift(Vector3.new(620, 5, 30))
WORLD.island("North Pole", Vector3.new(2000, 0, 2000))
MOCK.loadHub()
MOCK.step(5)
local base = #MOCK.errors
local function hubErrors()
    local n, first = 0, nil
    for _, l in ipairs(HLog.lines) do
        if string.find(l, "hub:%d+:") then n = n + 1 first = first or l end
    end
    return n, first
end
local skip = { ["Misc/Unload hub"] = true }
local initial = {}
for _, e in ipairs(HWin.Registry) do if e.kind == "toggle" then initial[e.key] = e.obj.Get() end end
for _, e in ipairs(HWin.Registry) do
    if e.kind == "toggle" and not skip[e.key] then
        pcall(e.obj.Set, true)
        MOCK.step(0.6)
        pcall(e.obj.Set, false)
        MOCK.step(0.2)
    elseif e.kind == "slider" then
        local v = e.obj.Get()
        pcall(e.obj.Set, 1e9)
        MOCK.step(0.1)
        pcall(e.obj.Set, -1e9)
        MOCK.step(0.1)
        pcall(e.obj.Set, v)
    end
end
local names = {}
for k in pairs(HBtn) do if not skip[k] and k ~= "One Click/STOP EVERYTHING" then names[#names + 1] = k end end
table.sort(names)
for _, k in ipairs(names) do
    MOCK.press(k)
    MOCK.step(0.5)
end
MOCK.step(10)
local n, first = hubErrors()
check("every control: no thread errors", #MOCK.errors == base, #MOCK.errors - base)
check("every control: no runtime errors in the log", n == 0, first)
check("every control: no fake screen taps", MOCK.taps == 0, MOCK.taps)
-- STOP EVERYTHING after turning the big things on
MOCK.press("One Click/AUTO FARM TO MAX")
MOCK.set("Christmas/Auto open gifts", true)
MOCK.set("Christmas/Auto chimney delivery", true)
MOCK.set("Farm/Kill aura", true)
MOCK.step(8)
MOCK.press("One Click/STOP EVERYTHING")
MOCK.step(3)
local on = {}
for _, e in ipairs(HWin.Registry) do
    if e.kind == "toggle" and e.obj.Get() and e.key ~= "Misc/Anti-AFK" then on[#on + 1] = e.key end
end
local pos0 = WORLD.alive() and WORLD.root.Position
MOCK.step(5)
local moved = pos0 and WORLD.alive() and (WORLD.root.Position - pos0).Magnitude or 0
local kills0 = WORLD.kills
MOCK.step(10)
check("STOP EVERYTHING: every toggle is off", #on == 0, table.concat(on, ", "))
check("STOP EVERYTHING: nothing moves the character", HState.goal == nil and moved < 1, string.format("goal %s, moved %.1f", tostring(HState.goal and HState.goal.key), moved))
check("STOP EVERYTHING: no more attacks", WORLD.kills == kills0 and HX.focus == nil)
check("STOP EVERYTHING: farm loop stopped", HLoops.farm == nil)
MOCK.report("check_every_control")
