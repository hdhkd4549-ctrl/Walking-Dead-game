-- Sea change: level 800 in Sea 1 must move to Sea 2 and continue there by itself
WORLD.cfg.level = 800
WORLD.cfg.place = 2753915549
WORLD.build("real")
MOCK.loadHub()
MOCK.step(5)
MOCK.press("One Click/AUTO FARM TO MAX")
MOCK.step(5)
check("resume: travel to Sea 2 asked", WORLD.travel == "TravelDressrosa", WORLD.travel)
check("resume: loader queued for the teleport", #MOCK.queued > 0, #MOCK.queued)
-- the game moves us: a new server in Sea 2, the hub is started again by queue_on_teleport
MOCK.step(3)
MOCK.genv.BFHub.Unload()
WORLD.reset(4442272183)
WORLD.cfg.level = 800
local V = Vector3.new
WORLD.buildMap()
WORLD.makePlayer()
WORLD.island("Kingdom", V(600, 0, 0))
WORLD.addCamp({ mob = "Raider", pos = V(600, 5, 0), count = 6, hp = 200, level = 700 })
WORLD.addQuest({ quest = "Area1Quest", index = 1, mob = "Raider", req = 700, count = 8, giver = V(560, 5, 40), gain = 1 })
WORLD.publishQuests(true)
MOCK.loadHub()
MOCK.step(60)
check("resume: farming again in the new sea without a tap", HState.levelFarm == true)
check("resume: quests progress after the move", WORLD.questsDone >= 1 or (WORLD.active ~= nil and WORLD.active.progress > 0), WORLD.questsDone)
check("resume: no thread errors", #MOCK.errors == 0, #MOCK.errors)
MOCK.report("check_resume")
