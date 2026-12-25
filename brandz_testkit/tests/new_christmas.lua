-- Christmas tab: candy cap stops event farming, the report names the version, "forget" clears learned gifts
WORLD.build("plain")
WORLD.giftSetup()
WORLD.island("North Pole", Vector3.new(2000, 0, 2000))
for k = 1, 8 do WORLD.addGift(Vector3.new(2000 + k * 30, 3, 2000), { enemies = 0 }) end
WORLD.candy = 4975
WORLD.candyValue.Value = 4975
MOCK.loadHub()
MOCK.step(5)
MOCK.set("Christmas/Stop farming at the Candy cap (5000)", true)
MOCK.set("Christmas/Auto open gifts", true)
MOCK.step(60)
check("candy cap: gifts stop at 5000 candy", MOCK.reg("Christmas/Auto open gifts").Get() == false, WORLD.candy)
check("candy cap: stopped soon after the cap (at most 2 gifts more)", WORLD.candy <= 5025, WORLD.candy)
MOCK.press("Christmas/COPY CHRISTMAS REPORT (send this to me)")
MOCK.step(1)
check("christmas report names the hub version", string.find(MOCK.clip or "", "hub " .. tostring(getgenv().BFHub and getgenv().BFHub.Version), 1, true) ~= nil)
MOCK.press("Christmas/Forget what I learned about gifts")
MOCK.step(1)
check("forget clears the learned gift call", HX.gifts.call == nil)
MOCK.report("new_christmas")
