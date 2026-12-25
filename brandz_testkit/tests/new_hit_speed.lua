-- 8.0: hit speed options on the Farm tab, no tap controls, God mode really sends 6 calls a frame
-- mobs that do not die during a measurement, so every second of it is spent hitting (no waiting for respawns)
WORLD.cfg.mobHp = 1e7
-- a server without a hit limit: this test measures what the hub sends, not what a server lets through
WORLD.cfg.rate = 1e6
WORLD.cfg.spamPenalty = 0
WORLD.build("plain")
MOCK.loadHub()
MOCK.step(4)
local dd = MOCK.reg("Farm/Hit speed")
local opts = dd and dd.obj and dd.obj.Options or (dd and dd.options)
check("Farm tab has the Hit speed dropdown", dd ~= nil)
local names = {}
for _, e in ipairs(HWin.Registry) do names[e.key] = true end
check("no 'Attack method' control any more", not names["Farm/Attack method"])
check("no 'Allow screen taps' control any more", not names["Farm/Allow screen taps for attacks"])
check("hit speed options", table.concat(HX.hitSpeedNames, ",") == "Auto (fastest that counts),Normal,Fast,Super fast,God mode", table.concat(HX.hitSpeedNames, ","))
check("default is Auto", HState.hitSpeed == "Auto (fastest that counts)", HState.hitSpeed)
-- the dropdown is the first control of the Target section rows after Weapon
local order = {}
for _, e in ipairs(HWin.Registry) do if string.sub(e.key, 1, 5) == "Farm/" then order[#order + 1] = string.sub(e.key, 6) end end
check("Hit speed sits near the top of the Farm tab", order[3] == "Hit speed", table.concat(order, ", ", 1, math.min(5, #order)))
local rates = {}
for _, mode in ipairs({ "Normal", "Fast", "Super fast", "God mode" }) do
    MOCK.press("One Click/STOP EVERYTHING")
    MOCK.step(1)
    MOCK.set("Farm/Fast attack", true) -- STOP EVERYTHING switches it off
    dd.Set(mode)
    MOCK.reg("Farm/Mob").Set("Bandit")
    MOCK.set("Farm/Auto farm selected mob", true)
    MOCK.step(5)
    MOCK.runUntil(function() return HX.fast.phase == "use" end, 90)
    local c0, t0 = WORLD.hitCalls or 0, MOCK.t
    MOCK.step(10)
    rates[mode] = ((WORLD.hitCalls or 0) - c0) / (MOCK.t - t0)
    print(string.format("%-10s hit calls/s %.0f | %s", mode, rates[mode], HX.fastStatus():match("speed: [^|]*")))
end
check("Normal about 8 calls/s", rates["Normal"] > 5 and rates["Normal"] < 12, string.format("%.1f", rates["Normal"]))
check("Fast faster than Normal", rates["Fast"] > rates["Normal"] * 1.5, string.format("%.1f", rates["Fast"]))
-- the fake game runs 1 / MOCK.dt frames a second; the real one about 60: "every frame" is that many calls
local fps = 1 / MOCK.dt
check("Super fast = a call every frame", rates["Super fast"] > fps * 0.8, string.format("%.1f calls/s at %.0f frames/s", rates["Super fast"], fps))
check("God mode = 6 calls every frame", rates["God mode"] > fps * 6 * 0.8, string.format("%.1f calls/s at %.0f frames/s", rates["God mode"], fps))
check("no fake taps", MOCK.taps == 0, MOCK.taps)
MOCK.report("new_hit_speed")
