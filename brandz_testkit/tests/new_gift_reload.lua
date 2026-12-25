-- Messy gifts: an emptied box that comes back as a new object (island loaded again) is not hit again,
-- but an unopened box 2.6 studs from an emptied one is (6.0 skipped it).
local cfg = WORLD.cfg
cfg.giftKind = "messy"
WORLD.build("plain")
WORLD.giftSetup()
local V = Vector3.new
WORLD.island("North Pole", V(2000, 0, 2000))
local a = WORLD.addGift(V(2000, 3, 2000), { enemies = 1 })
MOCK.loadHub()
MOCK.step(4)
MOCK.set("Christmas/Auto open gifts", true)
MOCK.step(25)
check("first box opened", a.opened)
-- the island streams out and back: the emptied box is a new object at the same place
local pos = a.pos
a.model:Destroy()
MOCK.step(1)
local again = WORLD.addGift(pos, { enemies = 0 })
again.opened = true -- the server says it is empty: any hit on it is wasted time
again.model.Lid.Transparency = 0.2
local b = WORLD.addGift(pos + V(2.6, 0, 0.4), { enemies = 1 })
MOCK.step(40)
check("unopened neighbour of an emptied box is opened", b.opened)
check("the re-created empty box is not hit again (at most a few side hits)", (again.wasted or 0) <= 10, again.wasted or 0)
MOCK.report("new_gift_reload")
