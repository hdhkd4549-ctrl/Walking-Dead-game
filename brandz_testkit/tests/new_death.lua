-- F: dying in the middle of each job: no errors, the job goes on with the new character
WORLD.build("real")
WORLD.giftSetup()
WORLD.island("North Pole", Vector3.new(1500, 0, 1500))
for k = 1, 12 do WORLD.addGift(Vector3.new(1500 + k * 25, 3, 1500), { enemies = 1 }) end
MOCK.loadHub()
MOCK.step(5)
MOCK.set("Player/Noclip", true)
MOCK.set("Player/Anti-ragdoll", true)
local function die()
    if WORLD.alive() then
        WORLD.hum.Health = 0
        WORLD.dieSoon()
    end
    MOCK.step(8)
end
MOCK.set("Farm/Auto farm by level", true)
MOCK.step(25)
die()
local k0 = WORLD.kills
MOCK.step(30)
check("death while farming: farm goes on", HState.levelFarm == true and WORLD.kills > k0, WORLD.kills - k0)
check("death while farming: walk speed set again on the new body", WORLD.hum.WalkSpeed > 16, WORLD.hum.WalkSpeed)
MOCK.set("Christmas/Auto open gifts", true)
MOCK.step(20)
die()
local g0 = WORLD.giftsOpened or 0
MOCK.step(60)
check("death while opening gifts: gifts go on", MOCK.reg("Christmas/Auto open gifts").Get() == true or (WORLD.giftsOpened or 0) >= 12, tostring(MOCK.reg("Christmas/Auto open gifts").Get()))
check("death while opening gifts: more gifts opened after it", (WORLD.giftsOpened or 0) > g0, (WORLD.giftsOpened or 0) - g0)
print("gifts opened in total: " .. tostring(WORLD.giftsOpened))
MOCK.press("One Click/STOP EVERYTHING")
MOCK.step(2)
MOCK.press("One Click/AUTO FARM TO MAX")
MOCK.step(20)
die()
die()
local k1 = WORLD.kills
MOCK.step(30)
check("two deaths in a row during AUTO FARM TO MAX: still farming", HState.levelFarm == true and WORLD.kills > k1, WORLD.kills - k1)
check("death: no thread errors", #MOCK.errors == 0, #MOCK.errors)
local errs = 0
for _, l in ipairs(HLog.lines) do if string.sub(l, 1, 5) == "[err]" and not string.find(l, "Anti snap", 1, true) and not string.find(l, "Panic:", 1, true) then errs = errs + 1 print("  " .. l) end end
check("death: no error lines in the hub log", errs == 0, errs)
MOCK.report("new_death")
