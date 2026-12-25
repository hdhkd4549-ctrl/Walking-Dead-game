-- Open bugs C and D, from the 6.0 screenshots: Present Thief at the North Pole, standing inside a gift pile.
local cfg = WORLD.cfg
WORLD.build("plain")
WORLD.giftSetup()
local V = Vector3.new
WORLD.island("North Pole", V(2000, 0, 2000))
-- a pile of three boxes next to a house
local pile = {}
local c = V(2000, 3, 2000)
pile[1] = WORLD.addGift(c, { enemies = 1, hp = 30 })
pile[2] = WORLD.addGift(c + V(2.6, 0, 0.4), { enemies = 1, hp = 30 })
pile[3] = WORLD.addGift(c + V(1.2, 0, 2.5), { enemies = 1, hp = 30 })
-- 1: a Present Thief outside the Enemies folder (with a body)
local thiefOut = MOCK.rig("Present Thief", WORLD.map, V(2100, 5, 2100), 500)
-- 2: a Present Thief label whose body did not load (no Humanoid)
local ghost = MOCK.inst("Model", "Present Thief [Lv. 1790]", WORLD.map)
MOCK.part("Head", ghost, V(2120, 5, 2080), V(1, 1, 1))
MOCK.loadHub()
MOCK.step(4)
local function listed(inst)
    for _, p in ipairs(HX.findPresents()) do if p.inst == inst or inst:IsDescendantOf(p.inst) then return true end end
    return false
end
HX.gifts.scan(true)
bug("a Present Thief with a body outside Enemies is not a gift", not listed(thiefOut))
bug("a Present Thief whose body did not load is not a gift", not listed(ghost))
-- 3 and 4: Present Thieves in the Enemies folder during a gift run: one 120 studs from the pile, one 60 studs beside
-- the flight to the next gift place (an island 900 studs away with one gift)
local thiefCamp = function(pos) return { mob = "Present Thief", pos = pos, radius = 0, hp = 120, alive = 0, level = 1790, respawn = false } end
local far = WORLD.spawnMob(thiefCamp(c + V(-85, 0, -85)), 1)
local nextIsle = V(2900, 0, 2000)
WORLD.island("Snow Isle", nextIsle)
local lastGift = WORLD.addGift(nextIsle + V(0, 3, 0), { enemies = 0, hp = 10 })
local route = WORLD.spawnMob(thiefCamp(V(2450, 40, 2060)), 1)
local near = WORLD.spawnMob(thiefCamp(c + V(0, 0, -9)), 1)
local minD = 1e9
MOCK.set("Christmas/Auto open gifts", true)
for s = 1, 1200 do
    MOCK.step(0.1)
    if WORLD.alive() then
        local me = WORLD.root.Position
        for _, g in ipairs(pile) do
            if not g.opened and g.model.Parent and (g.pos - me).Magnitude < minD then minD = (g.pos - me).Magnitude end
        end
    end
end
bug("a Present Thief in Enemies counts as an event enemy (killed from 120 studs)", far.dead == true, far.dead and "killed" or ("hp " .. far.hum.Health))
bug("a Present Thief 60 studs beside the route is killed during a gift run", route.dead == true, route.dead and "killed" or ("hp " .. route.hum.Health))
check("a Present Thief next to the gifts is killed", near.dead == true)
check("the gift on the next island is opened too", lastGift.opened == true)
local opened = 0
for _, g in ipairs(pile) do if g.opened then opened = opened + 1 end end
bug("stands about 5 studs from every box of a pile while opening (>= 4.5)", minD >= 4.5 and opened == 3, string.format("closest %.1f, opened %d/3", minD, opened))
MOCK.report("bug_screenshots")
