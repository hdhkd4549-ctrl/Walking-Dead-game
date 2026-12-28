--!nocheck
-- 9.2n hitting: how much of the time hits land, and how many enemies each call hurts (area: hitting).
-- Every server rule is an invention, see t_hit9n_lib.luau (B.server).
-- The [numbers] lines are the comparison: the same file with --hub <an older BrandzHub10.lua> gives the "before" column.
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}
local D, B = SIM.D, SIM.hit9n
local HIS, with, hisWay = B.HIS, B.with, B.hisWay

local function addTest(name, fn) table.insert(SIM.extraTests, { name = name, fn = fn }) end

addTest("hitting 9.2n: the numbers per rule", function(H, reg, set, check, arena, threadErrors)
    local function run(tag, rule, o) return B.run(H, set, arena, tag, rule, o) end
    -- a storm that starts on a kept step 2 climbs on where more calls do more (9.2m went 2-1-2-1)
    local S = B.start(H, set, arena, {}, { engine = "storm", hp = 1e6, level = 2, at = Vector3.new(0, 40, 0) })
    SIM.run(9)
    check("storm on a kept step of 2: climbs to 5 or 6 calls a frame", H.X.storm.level >= 5, "level " .. H.X.storm.level)
    B.stop(H, set, S)
    run("no limits", {}, { secs = 20 })
    run("only the first named counts", { first = true }, { secs = 20 })
    run("counts within 15 studs", { range = 15 }, { secs = 20 })
    local late = run("HP drops 0.3 s late", { ping = 0.3 }, { secs = 40 })
    local his = run("his game", HIS, {})
    check("his game, nothing known: the first hit lands within 4 s of arriving", his.first ~= nil and his.first <= 4, string.format("%.1f s", his.first or -1))
    check("HP drops 0.3 s late: the faster calls are found within 40 s", late.dps > 4000, string.format("%.0f damage/s", late.dps))
    local s = run("storm, 20 calls/s, then 1 s nothing", { perSec = 20, ban = 1 }, { engine = "storm", warm = 20, secs = 30 })
    check("storm on a server that punishes a flood: few calls are wasted", s.ignored < s.calls * 0.25, string.format("%.1f of %.1f calls a second ignored", s.ignored, s.calls))
    check("storm on a server that punishes a flood: the hits keep landing", s.dps > 1800 and s.quietPct < 15, string.format("%.0f damage/s, no hit %.1f %% of the time", s.dps, s.quietPct))
    run("storm, his game", HIS, { engine = "storm", saved = hisWay(), warm = 10, secs = 25 })
end)

addTest("hitting 9.2n: things that go wrong", function(H, reg, set, check, arena, threadErrors)
    local X = H.X
    local function run(tag, rule, o) return B.run(H, set, arena, tag, rule, o) end
    -- the way that lands is known (saved), then one thing goes wrong
    local r = run("nothing counts for 4 s", with(HIS, { dead = { 20, 24 } }), { saved = hisWay(), warm = 25, secs = 30 })
    check("a pause of 4 s: the group is hit again at once afterwards", r.hurt >= 4 and r.dps > 800, string.format("%.1f enemies a call, %.0f damage/s", r.hurt, r.dps))
    r = run("one enemy cannot be hurt", HIS, { saved = hisWay(), immune = 1, warm = 10, secs = 35, keep = true })
    check("one enemy that cannot be hurt: the others are still pulled and hit", r.dps > 750 and not H.Farm.pullBad, string.format("%.0f damage/s, pulling %s", r.dps, H.Farm.pullBad and "off" or "on"))
    check("the way that lands stays in use", X.fast.method == "key" and X.fast.stand == 3 and r.calls > 13, string.format("%s stand %d, %.1f calls a second", X.fast.method, X.fast.stand, r.calls))
    -- the once-a-minute line, asked for now
    local n0 = #SIM.hubLog -- every line of the run; the hub's own list is cut at its length
    X.fast.mhLog = -1e9
    SIM.run(0.5)
    local line
    for i = n0 + 1, #SIM.hubLog do if string.find(SIM.hubLog[i], "hitting, last", 1, true) then line = SIM.hubLog[i] end end
    check("the Console line of the minute: way, names, HP drops, damage, kills, time without a hit",
        line ~= nil and line:find("key d3 %d+/s | [%d%.]+ enemies named per call, [%d%.]+ of them lost HP | %d+ damage/s, [%d%.]+ kills a minute | no hit landed %d+ %% of the time") ~= nil, tostring(line):sub(1, 260))
    B.stop(H, set, r.S)
    r = run("pulls move nothing on the server", with(HIS, { ghost = true }), { saved = hisWay(), hp = 1000, warm = 20, secs = 20, keep = true })
    check("pulls that move nothing on the server: noticed, small steps instead of jumps, the enemies are hit", (H.Farm.pullGlide or H.Farm.pullBad) == true and r.dps > 100, string.format("%.0f damage/s, pulling %s", r.dps, H.Farm.pullBad and "off" or H.Farm.pullGlide and "in small steps" or "in jumps"))
    B.stop(H, set, r.S)
    local s = run("storm, HP drops 0.6 s late", with(HIS, { ping = 0.6 }), { engine = "storm", saved = hisWay(), warm = 25, secs = 30 })
    check("storm with 0.6 s ping: the pace is not taken down by the delay", s.dps > 800, string.format("%.0f damage/s", s.dps))
end)

addTest("hitting 9.2n: a pause, a flight in, a forgotten distance (storm)", function(H, reg, set, check, arena, threadErrors)
    local X, m0 = H.X, #SIM.errors + 1
    -- nothing counts for 4 s, after only about 6 s of hits: too short a time to know that the pace is a good one
    local r = B.run(H, set, arena, "storm, a pause of 4 s after 6 s", with(HIS, { dead = { 8, 12 } }), { engine = "storm", saved = hisWay(), warm = 16, secs = 25 })
    check("storm, a pause of 4 s after 6 s of hits: the damage is back afterwards", r.dps > 900, string.format("%.0f damage/s", r.dps))

    local S = B.start(H, set, arena, HIS, { engine = "storm", saved = hisWay(), hp = 1e6 })
    SIM.run(16)
    local function rate() return X.storm.pace and X.storm.pace.rate or 0 end
    local function where() return string.format("stand %d, %.1f calls a second", X.fast.stand, rate()) end
    -- a target 50 studs away for 3 s (the storm names it from there, no hit counts), then arriving. The learned distance has
    -- just been forgotten, as in the run where this was found: with it the target would not be named from there
    X.mh.cut, X.mh.cutB = nil, nil
    local was, stand, pace, calls = where(), X.fast.stand, rate(), S.calls
    local t = H.Farm.target
    for _ = 1, 180 do
        local root = t and t:FindFirstChild("HumanoidRootPart")
        if root then D(SIM.char.HumanoidRootPart)._props.CFrame = CFrame.new(root.Position + Vector3.new(50, 8, 0)) end
        SIM.step()
    end
    check("storm, 3 s at 50 studs from the target: stand and pace stay", S.calls > calls + 10 and stand == 3 and X.fast.stand == stand and rate() == pace,
        string.format("%s -> %s, %d calls", was, where(), S.calls - calls))
    local t1 = SIM.now
    SIM.run(2.5)
    check("storm, then arriving: hits land at once", S.lastLand > t1 + 2, string.format("last hit %.1f s ago", SIM.now - S.lastLand))
    -- hits count up to 10 studs, as far as the hub has learned: a higher stand is no try then (it held you at 7 studs anyway)
    X.mh.cut, X.mh.cutB, X.mh.probeAt, X.mh.probeUntil = 10, 1, SIM.now + 1e9, -1e9
    X.storm.upAt = SIM.now
    SIM.run(6)
    check("storm, hits learned to count within 10 studs: no higher stand is tried", X.fast.stand == 3, where())
    -- on the highest stand all the same, held at 7 studs by what was learned; then that is forgotten: 25 studs, nothing lands
    X.fast.stand = 1
    SIM.run(12)
    X.mh.cut, X.mh.cutB = nil, nil
    SIM.run(9)
    check("storm, the learned distance is forgotten: back to a place where hits land within 9 s", SIM.now - S.lastLand < 1, string.format("%s, last hit %.1f s ago", where(), SIM.now - S.lastLand))
    -- nothing counts at all for 20 s, then hits count again: the search has not ended for good
    X.storm.goodStand = 3
    S.rule.dead = { SIM.now - S.t0, SIM.now - S.t0 + 20 }
    SIM.run(20)
    local t2 = SIM.now
    while SIM.now - t2 < 12 and S.lastLand < t2 do SIM.step() end
    check("storm, no hit counts for 20 s: found again within 8 s", S.lastLand >= t2 and S.lastLand - t2 < 8, string.format("%s, first hit after %.1f s", where(), S.lastLand - t2))
    B.stop(H, set, S)
    check("a pause, a flight in, a forgotten distance: no thread errors", #threadErrors(m0) == 0, threadErrors(m0)[1])
end)
addTest("hitting 9.2n: no weapon, death, a new account", function(H, reg, set, check, arena, threadErrors)
    local X = H.X
    -- you die while hitting: nothing goes out while you are dead or hold nothing, and hits land again soon after
    local S = B.start(H, set, arena, with(HIS, { equip = 0.3 }), { saved = hisWay() })
    B.measure(H, S, 12)
    local tool0 = S.noTool
    SIM.char:FindFirstChildOfClass("Humanoid").Health = 0
    local t0 = SIM.now
    B.measure(H, S, 2) -- the last hits may still be on their way
    if SIM.char:FindFirstChildOfClass("Humanoid").Health <= 0 then SIM.respawn() end
    SIM.placePlayer(Vector3.new(-100, 40, 0))
    local back, r = SIM.now, B.measure(H, S, 8)
    check("after a death: no hit call is sent while you are dead", S.noLife <= 2, S.noLife .. " calls")
    check("no hit call is sent while you hold nothing", S.noTool == 0, S.noTool .. " calls (" .. tool0 .. " before the death)")
    check("after a death: hits land again", r.dps > 600, string.format("%.0f damage/s in the 8 s after it", r.dps))
    B.stop(H, set, S)
    -- a brand new account: only "Combat" in the Backpack, weak enemies
    SIM.char.Humanoid:UnequipTools()
    local kat, gun = SIM.tools.katana, SIM.tools.gun
    kat.Parent, gun.Parent = nil, nil
    local ok, res = pcall(B.run, H, set, arena, "new account, only \"Combat\"", with(HIS, { equip = 0.3 }), { n = 6, hp = 250, back = 5, secs = 20 })
    kat.Parent, gun.Parent = SIM.backpackOf(), SIM.backpackOf()
    check("an account that owns only Combat: hits land within 4 s of arriving, 30+ kills a minute", ok and (res.first or 99) <= 4 and res.kpm >= 30, ok and string.format("%.1f s, %.0f kills a minute", res.first or -1, res.kpm) or tostring(res))
end)

-- calls into the game a frame, made by the hub, while 8 enemies are hit
addTest("hitting 9.2n: work per frame", function(H, reg, set, check, arena, threadErrors)
    local M, lo = SIM.methods, debug.info(SIM.HUB, "l")
    local function count(engine)
        local S = B.start(H, set, arena, HIS, { engine = engine, saved = hisWay(), hp = 1e6, at = Vector3.new(0, 40, 0) })
        SIM.run(8)
        local keep, n, deep = {}, 0, 0
        for _, name in ipairs({ "GetChildren", "GetDescendants", "FindFirstChild", "FindFirstChildOfClass", "FindFirstChildWhichIsA", "GetAttribute", "GetAttributes", "IsA" }) do
            local fn = M[name]
            keep[name] = fn
            M[name] = function(...)
                if debug.info(2, "l") >= lo then
                    n = n + 1
                    if name == "GetDescendants" then deep = deep + 1 end
                end
                return fn(...)
            end
        end
        local fr0 = SIM.frame
        SIM.run(3)
        for name, fn in pairs(keep) do M[name] = fn end
        B.stop(H, set, S)
        return n / (SIM.frame - fr0), deep / 3
    end
    local fast, d1 = count("fast")
    local storm, d2 = count("storm")
    SIM.realPrint(string.format("  [numbers] searches and lists a frame with 8 enemies: fast attack %.0f, hit storm with Freeze mobs %.0f", fast, storm))
    check("fast attack: at most 60 searches a frame with 8 enemies", fast <= 60, string.format("%.0f", fast))
    check("hit storm: at most 70 searches a frame with 8 enemies", storm <= 70, string.format("%.0f", storm))
    check("no walk over whole models more than twice a second", d1 <= 2 and d2 <= 2, string.format("%.1f and %.1f a second", d1, d2))
end)
