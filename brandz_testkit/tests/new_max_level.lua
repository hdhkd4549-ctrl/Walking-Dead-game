-- 7.0: level 2800+ in Sea 3: AUTO FARM TO MAX tells once where the last levels are, and keeps farming (or what was chosen)
local cfg = WORLD.cfg
cfg.level = LEVEL or 2810
cfg.place = 7449423635
WORLD.build("plain")
WORLD.maxLevel = 2800
local V = Vector3.new
WORLD.camps = {}
WORLD.camp1.respawn = false
for _, mob in ipairs(WORLD.liveMobs()) do mob.model:Destroy() mob.dead = true end
WORLD.island("Tiki Outpost", V(-800, 0, 600))
WORLD.addCamp({ mob = "Isle Champion", pos = V(-800, 5, 600), count = 6, hp = 100, level = 2600 })
WORLD.addQuest({ quest = "TikiQuest3", index = 1, mob = "Isle Champion", req = 2600, count = 7, giver = V(-760, 5, 640), gain = 0 })
WORLD.publishQuests(true)
MOCK.loadHub()
MOCK.step(4)
local toasts = {}
local orig = HWin.Notify
HWin.Notify = function(title, text, kind) toasts[#toasts + 1] = title .. ": " .. text return orig(title, text, kind) end
if CHOICE then MOCK.reg("One Click/When I reach level 2800").Set(CHOICE) end
MOCK.press("One Click/AUTO FARM TO MAX")
MOCK.step(150)
local told = 0
for _, t in ipairs(toasts) do if string.find(t, "First Sea Secrets", 1, true) then told = told + 1 end end
print("toasts: " .. #toasts)
for _, t in ipairs(toasts) do print("  " .. t) end
check("max level: told once where the last levels come from", told == 1, told)
check("max level: no travel to another sea", WORLD.travel == nil, tostring(WORLD.travel))
if CHOICE == "Open gifts instead" then
    check("max level: gifts on, farm off", MOCK.reg("Christmas/Auto open gifts").Get() == true and HState.levelFarm ~= true)
elseif CHOICE == "Stop farming" then
    local k0 = WORLD.kills
    MOCK.step(20)
    check("max level: farming stopped", HState.levelFarm ~= true and WORLD.kills - k0 <= 1, WORLD.kills - k0)
else
    check("max level: keeps farming (mastery and money)", WORLD.kills >= 40 and HState.levelFarm == true, WORLD.kills)
end
check("max level: few messages", #toasts <= 6, #toasts)
MOCK.report("new_max_level")
