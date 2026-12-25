-- Open bug B: the picked quest's mob does not exist in this sea (seen: Sweet Thief, Lv 2350, Sea 3, taken in Sea 2).
local cfg = WORLD.cfg
cfg.level = 2810
cfg.remoteQuest = true -- the screenshot shows the quest open in Sea 2, so it was accepted
cfg.place = 4442272183
WORLD.build("plain")
WORLD.maxLevel = 2800
local V = Vector3.new
-- this sea: Snow Lurker camp with its giver
WORLD.camps = {}
WORLD.camp1.respawn = false
for _, mob in ipairs(WORLD.liveMobs()) do mob.model:Destroy() mob.dead = true end
WORLD.island("Ice Castle", V(-800, 0, 600))
WORLD.addCamp({ mob = "Snow Lurker", pos = V(-800, 5, 600), count = 6, hp = 100, level = 1450 })
WORLD.addQuest({ quest = "FrostQuest", index = 1, mob = "Snow Lurker", req = 1450, count = 7, giver = V(-760, 5, 640), gain = 0 })
-- another sea's quest: in the game's Quests module, and a spawn point with its name exists, but the mob never comes
WORLD.addQuest({ quest = "ChocQuest1", index = 2, mob = "Sweet Thief", req = 2350, count = 8, giver = nil, anywhere = true, gain = 0 })
MOCK.part("Sweet Thief", WORLD.spawns, V(1500, 5, -1500), V(1, 1, 1))
WORLD.publishQuests(true)
MOCK.loadHub()
MOCK.step(4)
MOCK.set("Farm/Auto farm by level", true)
local T = DURATION or 300
MOCK.step(T)
metric("kills", WORLD.kills)
metric("quests_done", WORLD.questsDone)
print("active quest: " .. tostring(WORLD.active and WORLD.active.def.mob) .. " | farm: " .. tostring(HFarm.status))
bug("missing quest mob: >= 100 kills in 5 minutes", WORLD.kills >= 100, WORLD.kills .. " kills")
MOCK.report("bug_quest_mob_missing")
