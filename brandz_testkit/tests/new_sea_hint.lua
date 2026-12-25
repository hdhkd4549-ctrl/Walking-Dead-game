-- 7.0: a quest mob of another sea while farming by level: say once which sea the level fits, farm on here
local cfg = WORLD.cfg
cfg.level = 2810
cfg.remoteQuest = true
cfg.place = 4442272183
WORLD.build("plain")
WORLD.maxLevel = 2800
local V = Vector3.new
WORLD.camps = {}
WORLD.camp1.respawn = false
for _, mob in ipairs(WORLD.liveMobs()) do mob.model:Destroy() mob.dead = true end
WORLD.island("Ice Castle", V(-800, 0, 600))
WORLD.addCamp({ mob = "Snow Lurker", pos = V(-800, 5, 600), count = 6, hp = 100, level = 1450 })
WORLD.addQuest({ quest = "FrostQuest", index = 1, mob = "Snow Lurker", req = 1450, count = 7, giver = V(-760, 5, 640), gain = 0 })
WORLD.addQuest({ quest = "ChocQuest1", index = 2, mob = "Sweet Thief", req = 2350, count = 8, giver = nil, anywhere = true, gain = 0 })
MOCK.part("Sweet Thief", WORLD.spawns, V(1500, 5, -1500), V(1, 1, 1))
WORLD.publishQuests(true)
MOCK.loadHub()
MOCK.step(4)
local toasts = {}
local orig = HWin.Notify
HWin.Notify = function(title, text, kind) toasts[#toasts + 1] = title .. ": " .. text return orig(title, text, kind) end
MOCK.set("Farm/Auto farm by level", true)
MOCK.step(120)
local hint = 0
for _, t in ipairs(toasts) do if string.find(t, "Sea 3", 1, true) and string.find(t, "Sweet Thief", 1, true) then hint = hint + 1 end end
check("sea hint: told once that Sweet Thief is in another sea and level fits Sea 3", hint == 1, hint)
check("sea hint: the open quest for the missing mob was dropped", not (WORLD.active and WORLD.active.def.mob == "Sweet Thief"))
check("sea hint: farming the quest that exists here", WORLD.killsBy["Snow Lurker"] and WORLD.killsBy["Snow Lurker"] >= 20, tostring(WORLD.killsBy["Snow Lurker"]))
check("sea hint: the report names the missing mob", (function()
    MOCK.press("One Click/COPY REPORT (send this to me)")
    MOCK.step(1)
    return string.find(MOCK.clip or "", "quest mobs not in this server: Sweet Thief", 1, true) ~= nil
end)())
check("sea hint: report names the hub version", string.find(MOCK.clip or "", "hub " .. tostring(getgenv().BFHub and getgenv().BFHub.Version), 1, true) ~= nil)
MOCK.report("new_sea_hint")
