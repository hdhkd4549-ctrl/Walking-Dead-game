-- F: two things that move the character must never run at once
WORLD.build("real")
WORLD.giftSetup()
WORLD.island("North Pole", Vector3.new(2000, 0, 2000))
for k = 1, 6 do WORLD.addGift(Vector3.new(2000 + k * 40, 3, 2000), { enemies = 1 }) end
MOCK.loadHub()
MOCK.step(5)
local function owner(key)
    if not key then return nil end
    if string.sub(key, 1, 5) == "hover" or key == "spawn" or key == "spawnwait" or string.sub(key, 1, 5) == "quest" then return "farm" end
    if string.sub(key, 1, 4) == "gift" or string.sub(key, 1, 5) == "event" then return "gifts" end
    return key
end
local function fights(seconds)
    local last, switches = nil, 0
    for _ = 1, seconds * 10 do
        MOCK.step(0.1)
        local o = owner(HState.goal and HState.goal.key)
        if o and last and o ~= last then switches = switches + 1 end
        if o then last = o end
    end
    return switches
end
MOCK.set("Farm/Auto farm by level", true)
MOCK.step(20)
MOCK.set("Christmas/Auto open gifts", true)
local a = fights(20)
check("gifts on after farm: farm switched off", HState.levelFarm ~= true)
check("gifts on after farm: no fight over the character", a <= 1, a)
MOCK.set("Farm/Auto farm by level", true)
local b = fights(20)
check("farm on after gifts: gifts switched off", MOCK.reg("Christmas/Auto open gifts").Get() == false)
check("farm on after gifts: no fight over the character", b <= 1, b)
MOCK.set("Christmas/Auto chimney delivery", true)
local c = fights(10)
check("chimneys on after farm: farm switched off", HState.levelFarm ~= true)
MOCK.press("One Click/AUTO FARM TO MAX")
MOCK.step(5)
check("AUTO FARM TO MAX switches the chimneys off", MOCK.reg("Christmas/Auto chimney delivery").Get() == false)
MOCK.set("Christmas/Auto open gifts", true)
MOCK.step(5)
local d = fights(15)
check("gifts during AUTO FARM TO MAX: no fight over the character", d <= 1, d)
MOCK.report("new_movers")
