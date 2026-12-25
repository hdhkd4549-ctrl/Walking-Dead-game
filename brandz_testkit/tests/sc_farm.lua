-- Farm scenario: SC = easy | token | close | slow | hiccup | hang | stream | death | shield | only_m1 | key | key_const | key_extra | click
local sc = SC or "easy"
local cfg = WORLD.cfg
if sc == "token" then cfg.mode = "token" end
if sc == "close" then cfg.sreach = 6 end
if sc == "slow" then cfg.slowLimit = 9 end
if sc == "hiccup" then cfg.hiccup = true end
if sc == "hang" then cfg.hangEvery = 3 end
if sc == "stream" then cfg.stream = 300 end
if sc == "death" then cfg.deathEvery = 40 end
if sc == "shield" then cfg.shield = 14 end
if sc == "only_m1" then cfg.mode = "only_m1" cfg.hitDmg = 6 end
if sc == "key" then cfg.mode = "key" cfg.hitDmg = 6 end
if sc == "key_const" then cfg.mode = "key" cfg.hitDmg = 6 cfg.seedMode = "constant" end
if sc == "key_extra" then cfg.keyRemotes = true end -- the keyed remotes exist, but plain calls count too: the extra way must not cost much
if sc == "click" then cfg.mode = "only_m1" cfg.hitDmg = 6 cfg.clickTool = true end
WORLD.build("plain")
if sc == "stream" then
    WORLD.island("Far Camp", Vector3.new(-700, 0, 900))
    WORLD.addCamp({ mob = "Bandit", pos = Vector3.new(-700, 5, 900), count = 4, hp = 100 })
end
MOCK.loadHub()
MOCK.step(4)
local toasts = {}
do
    local orig = HWin.Notify
    HWin.Notify = function(title, text, kind) toasts[#toasts + 1] = title .. ": " .. text return orig(title, text, kind) end
end
if MULTI then MOCK.reg("Farm/Multi-target hits").Set(MULTI) end
if HITSPEED then MOCK.reg("Farm/Hit speed").Set(HITSPEED) end
MOCK.reg("Farm/Mob").Set("Bandit")
MOCK.set("Farm/Auto farm selected mob", true)
local T = DURATION or 300
local samples, settled = 0, 0
for s = 1, T do
    MOCK.step(1)
    samples = samples + 1
    if HX.fast.phase == "use" then settled = settled + 1 end
end
metric("kills", WORLD.kills)
metric("deaths", WORLD.deaths)
metric("settled_pct", math.floor(settled / samples * 100))
metric("dmg_per_s", string.format("%.1f", WORLD.dmg / T))
print("way: " .. HX.fastStatus())
print(string.format("server: key calls %s good %s bad %s seeds %s click %s", tostring(WORLD.keyCalls), tostring(WORLD.keyGood), tostring(WORLD.keyBad), tostring(WORLD.seedCalls), tostring(WORLD.clickCalls)))
local rates = {}
for k, v in pairs(HX.fast.table or {}) do rates[#rates + 1] = string.format("%s=%.0f", k, v) end
table.sort(rates)
print("table: " .. table.concat(rates, " | "))
print("taps " .. MOCK.taps .. " | hit calls " .. tostring(WORLD.hitCalls) .. " | game calls " .. tostring(WORLD.gameHitCalls) .. " | swings " .. tostring(WORLD.swings))
if VERBOSE then MOCK.dumpLog(40) end
metric("popups", #toasts)
if VERBOSE then for _, t in ipairs(toasts) do print("  toast: " .. t) end end
MOCK.report("sc_farm " .. sc)
