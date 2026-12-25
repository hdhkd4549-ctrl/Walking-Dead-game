-- The way that worked is saved (BFHub_hit.json) and used at the next start (6.0 never loaded it: v == 5 and v == 6)
local cfg = WORLD.cfg
cfg.mode = "only_m1"
cfg.hitDmg = 6
WORLD.build("plain")
MOCK.loadHub()
MOCK.step(4)
MOCK.reg("Farm/Mob").Set("Bandit")
MOCK.set("Farm/Auto farm selected mob", true)
MOCK.step(60)
check("hit way saved to BFHub_hit.json", MOCK.files["BFHub_hit.json"] ~= nil)
local firstWay = HX.fast.best and (HX.fast.best.method .. " d" .. HX.fast.best.stand)
MOCK.genv.BFHub.Unload()
MOCK.step(2)
MOCK.loadHub()
MOCK.step(4)
MOCK.reg("Farm/Mob").Set("Bandit")
MOCK.set("Farm/Auto farm selected mob", true)
local t0, ready = MOCK.t, nil
for _ = 1, 400 do
    MOCK.step(0.1)
    if HX.fast.phase == "use" then ready = MOCK.t - t0 break end
end
print("first way " .. tostring(firstWay) .. ", second start ready after " .. tostring(ready))
check("second start uses the saved way quickly (< 8 s)", ready ~= nil and ready < 8, ready and string.format("%.1f s", ready) or "never")
MOCK.report("new_saved_way")
