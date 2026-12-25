-- Phone load: objects the hub walks per second while farming with a big map, and while opening gifts.
WORLD.build("real")
WORLD.giftSetup()
-- a big map like the real one: 40 islands with 150 parts each, a PlayerGui with 3000 objects
for i = 1, 40 do
    local isl = WORLD.island("Isle " .. i, Vector3.new(i * 300, 0, 2000))
    local m = MOCK.inst("Model", "Props", isl)
    for k = 1, 150 do MOCK.part("P" .. k, m, Vector3.new(i * 300 + k, 2, 2000), Vector3.new(1, 1, 1)) end
end
local pg = WORLD.player:FindFirstChild("PlayerGui")
local junk = MOCK.inst("ScreenGui", "GameHud", pg)
for k = 1, 3000 do MOCK.inst("TextLabel", "L" .. k, junk).Text = "x" end
MOCK.loadHub()
MOCK.step(5)
MOCK.press("One Click/AUTO FARM TO MAX")
MOCK.step(10)
MOCK.prof = {}
local t0 = MOCK.t
MOCK.step(60)
print("farming:")
MOCK.profReport(MOCK.t - t0, 12)
local total = 0
for _, e in pairs(MOCK.prof) do total = total + e.nodes end
metric("objects_per_s_farming", math.floor(total / (MOCK.t - t0)))
MOCK.press("One Click/STOP EVERYTHING")
MOCK.step(2)
for k = 1, 10 do WORLD.addGift(Vector3.new(k * 300, 4, 2010)) end
MOCK.set("Christmas/Auto open gifts", true)
MOCK.step(5)
MOCK.prof = {}
t0 = MOCK.t
MOCK.step(60)
print("gifts:")
MOCK.profReport(MOCK.t - t0, 12)
total = 0
for _, e in pairs(MOCK.prof) do total = total + e.nodes end
metric("objects_per_s_gifts", math.floor(total / (MOCK.t - t0)))
MOCK.report("perf")
