--!nocheck
-- 9.2n hitting: how much of the time hits land, and how many enemies each call hurts (area: hitting).
-- EVERY SERVER RULE IN THIS FILE IS AN INVENTION, made to compare two builds of the hub under the same conditions. Nothing
-- here was measured in Roblox. Two numbers of the rule "his game" are borrowed from the user's reports: 8 hits a second
-- counted and 12 did not, after which nothing counted for a second (9.2i), and hits counted from 8 studs over the target,
-- not from 16 or 25 (9.2k). Its budget (20 hit calls a second, plain and keyed together), its range (12 studs), "only the
-- keyed call counts" and the leash (150 studs) are guesses that fit those two reports.
-- The rules (fields of B.server): first = only the first named enemy counts; range; perSec = a budget of calls a second, the
-- calls above it are ignored, or with ban every call for that many seconds; keyedOnly; ping = HP drops arrive late; equip =
-- hits refused until the weapon is that long in the hand; leash = mobs put back when pulled too far; dead = { from, to }, a
-- pause in which nothing counts; ghost = the server does not take over where the client puts a mob, so a pulled mob stands
-- next to you only on your screen. An enemy can be immune.
-- The [numbers] lines are the comparison: the same file with --hub <an older BrandzHub10.lua> gives the "before" column.
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}
local D = SIM.D
local B = {}
local HIS = { range = 12, perSec = 20, ban = 1, keyedOnly = true, ping = 0.1, leash = 150 }
local function with(t, change) local o = table.clone(t) for k, v in pairs(change) do o[k] = v end return o end
-- the way his 9.2k report showed landing ("key d3 8/s")
local function hisWay() return { method = "key", stand = 3, speed = 5, rate = 190 } end

-- the hub's hitting state as after a new start: nothing learned, no saved way (or the one given)
local FAST0 = { ctrlT = 0, lastReal = 0, last = 0, method = "none", stand = 1, speed = 5, phase = "find", goodT = 0, trialT = 0, trialTime = 0, trialDmg = 0,
    stepT = 0, idle = 0, hurtT = -1e9, hits = 0, nHit = 0, sendT = -1e9 }
function B.fresh(H, saved)
    local X, Farm = H.X, H.Farm
    local f, S, M, Hd, g = X.fast, X.storm, X.mh, X.hold, X.guard
    if X.hitFresh then X.hitFresh() end -- 9.2n's own state; the rest works on older builds as well
    for k in pairs(f) do if FAST0[k] == nil then f[k] = nil end end
    for k, v in pairs(FAST0) do f[k] = v end
    f.plan, f.round, f.byDist, f.sent, f.hurtN = {}, {}, {}, {}, {}
    for _, k in ipairs({ "seenHP", "sentT", "hurtBy" }) do f[k] = setmetatable({}, { __mode = "k" }) end
    f.saved = saved
    S.level, S.rates, S.held, S.holdUntil, S.pace, S.winDmg, S.winT, S.standT, S.hurtT, S.state = 1, {}, false, 0, nil, 0, 0, -1e9, 0, "off"
    for _, k in ipairs({ "callHurtT", "callLandT", "savedLevel", "goodStand", "main", "mainT", "swingFor", "swingT" }) do S[k] = nil end
    M.s0, M.h0, M.winT, M.probeUntil, M.probeAt, M.gap = {}, {}, -1e9, -1e9, 0, 20
    for _, k in ipairs({ "cut", "cutB", "pS", "pH", "l0" }) do M[k] = nil end
    Hd.back, Hd.leashN, Hd.leash, Hd.told = 0, 0, setmetatable({}, { __mode = "k" }), {}
    for _, t in ipairs({ Farm.pulled, Farm.blacklist }) do for m in pairs(t) do t[m] = nil end end
    for _, k in ipairs({ "pullBad", "pullProof", "pullFor", "noBring", "target", "stuckTarget", "pullFails" }) do Farm[k] = nil end
    g.lift, g.dodge, g.flee, g.fleeT, g.noFlee, g.pullMax, g.pullT, g.dodgeT = 0, false, false, 0, 0, 30, 0, nil
    SIM.fs["BFHub_hit.json"], SIM.fs["BFHub_storm.json"] = nil, nil
    if X.tally then X.tally.calls0, X.tally.text = nil, nil end -- the minute's numbers start again
end

function B.server(rule)
    local hit, keyed, attack = SIM.netRemotes.hit, SIM.keyedRemote, SIM.netRemotes.attack
    local keep = { hit = D(hit).server, keyed = D(keyed).server, attack = D(attack).server, phys = SIM.physics, act = SIM.onToolActivate, ping = SIM.ping, range = SIM.rules.range }
    local S = { calls = 0, valid = 0, named = 0, hurt = 0, ignored = 0, noTool = 0, noLife = 0, dmg = 0, kills = 0, lastLand = -1e9, t0 = SIM.now }
    local times, banUntil, lastAttack, lastSwing, toolNow, toolT = {}, -1e9, -1e9, -1e9, nil, 0
    SIM.ping = rule.ping
    local item = game:GetService("Stats").Network.ServerStatsItem["Data Ping"]
    local ping0 = item.Value
    item.Value = (rule.ping or 0.05) * 1000 -- what the game shows as your ping
    SIM.rules.range = -1 -- the world's own damage off: only this server decides
    local function hurt(st)
        st.shp = st.shp or D(st.hum)._props.Health -- the server's HP: the client sees it one ping later
        if st.shp <= 0 or st.immune then return false end
        st.shp = st.shp - 25
        local function show()
            S.lastLand, st.landT = SIM.now, SIM.now
            S.dmg = S.dmg + 25
            SIM.damage(st.model, 25)
        end
        if (rule.ping or 0) > 0 then task.delay(rule.ping, show) else show() end
        return true
    end
    local function allowed()
        local ch = SIM.char
        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
        if not hum or D(hum)._props.Health <= 0 then S.noLife = S.noLife + 1 return false end
        local tool = ch:FindFirstChildOfClass("Tool")
        if tool ~= toolNow then toolNow, toolT = tool, SIM.now end
        if not tool then S.noTool = S.noTool + 1 return false end
        if tool:GetAttribute("WeaponType") == "Gun" or SIM.now - toolT < (rule.equip or 0) then return false end
        local d, t = rule.dead, SIM.now - S.t0
        return not (d and t >= d[1] and t < d[2])
    end
    local function me() return D(SIM.char.HumanoidRootPart)._props.CFrame.Position end
    local function call(kind, pairsIn)
        S.calls = S.calls + 1
        local now = SIM.now
        if rule.perSec then
            local kept = {}
            for _, t in ipairs(times) do if now - t < 1 then kept[#kept + 1] = t end end
            times = kept
            if now < banUntil or #times >= rule.perSec then
                S.ignored = S.ignored + 1
                if rule.ban then
                    if now >= banUntil then banUntil = now + rule.ban else times[#times + 1] = now end
                end
                return
            end
            times[#times + 1] = now
        end
        if not allowed() or (rule.keyedOnly and kind ~= "keyed") or now - lastAttack > 1 then return end
        local at, seen, n = me(), {}, 0
        for _, pr in ipairs(type(pairsIn) == "table" and pairsIn or {}) do
            local m = type(pr) == "table" and pr[1]
            local st = SIM.isInstance(m) and SIM.mobState(m)
            if st and not seen[st] and m.Parent then
                seen[st], n = true, n + 1
                if not (rule.first and n > 1) and (st.serverCF.Position - at).Magnitude <= (rule.range or 65) and hurt(st) then S.hurt = S.hurt + 1 end
            end
        end
        S.valid, S.named = S.valid + 1, S.named + n
    end
    D(attack).server = function(...) lastAttack = SIM.now return keep.attack(...) end
    D(hit).server = function(_, pairsIn) call("plain", pairsIn) end
    D(keyed).server = function(coded, check, head, pairsIn)
        local bad = SIM.stats.keyedBad
        keep.keyed(coded, check, head, pairsIn) -- the world checks the key (its damage is off)
        if SIM.stats.keyedBad == bad then call("keyed", pairsIn) end
    end
    SIM.onToolActivate = function(tool) -- the game's own swing: the nearest enemy within 10 studs, about 3 a second
        if not (SIM.char and tool.Parent == SIM.char) or SIM.now - lastSwing < 0.35 then return end
        lastSwing = SIM.now
        if not allowed() then return end
        local at, best, bd = me(), nil, 10
        for _, st in ipairs(SIM.mobs) do
            local d = st.model.Parent and (st.shp or 1) > 0 and (st.serverCF.Position - at).Magnitude
            if d and d <= bd then best, bd = st, d end
        end
        if best then hurt(best) end
    end
    if rule.leash then
        SIM.physics = function(dt)
            local before = {}
            if rule.ghost then for _, st in ipairs(SIM.mobs) do before[st] = st.serverCF end end
            keep.phys(dt)
            for _, st in ipairs(SIM.mobs) do
                if before[st] and (st.serverCF.Position - before[st].Position).Magnitude > 3 then st.serverCF = before[st] end
                if st.model.Parent and (st.serverCF.Position - st.spawn).Magnitude > rule.leash then
                    st.serverCF = CFrame.new(st.spawn)
                    D(st.hrp)._props.CFrame = st.serverCF
                end
            end
        end
    end
    function S.off()
        D(hit).server, D(keyed).server, D(attack).server = keep.hit, keep.keyed, keep.attack
        SIM.physics, SIM.onToolActivate, SIM.ping, SIM.rules.range = keep.phys, keep.act, keep.ping, keep.range
        item.Value = ping0
    end
    return S
end

-- n mobs within 45 studs of the camp's middle; a killed one comes back at its spawn after `back` s
function B.camp(S, n, hp, back, immune)
    local function spawn(pos, i)
        local _, st = SIM.spawnMob("Bandit", pos, hp, { respawn = false })
        st.immune = i <= (immune or 0)
        st.onKill = function()
            S.kills = S.kills + 1
            task.delay(back, function() if not S.over then spawn(pos, i) end end)
        end
    end
    for i = 1, n do
        local a, r = (i - 1) * 2.39996, 45 * math.sqrt((i - 0.5) / n)
        spawn(Vector3.new(math.cos(a) * r, 10, math.sin(a) * r), i)
    end
end

-- runs `secs` s. "no hit": seconds in which nothing lost HP for more than half a second while a living enemy that can be
-- hurt was there. "first hit": from the first arrival at a target to the first HP drop
function B.measure(H, S, secs)
    local r = { live = 0, quiet = 0 }
    local d0, k0, c0, n0, h0, v0, i0 = S.dmg, S.kills, S.calls, S.named, S.hurt, S.valid, S.ignored
    local aliveT
    for _ = 1, math.floor(secs * 60 + 0.5) do
        SIM.step()
        local now, alive = SIM.now, false
        for _, st in ipairs(SIM.mobs) do if st.model.Parent and not st.immune and D(st.hum)._props.Health > 0 then alive = true break end end
        aliveT = alive and (aliveT or now) or nil
        if alive then
            r.live = r.live + 1
            if now - math.max(S.lastLand, aliveT) > 0.5 then r.quiet = r.quiet + 1 end
        end
        local t, hrp = H.Farm.target, SIM.char and SIM.char:FindFirstChild("HumanoidRootPart")
        local root = t and t:FindFirstChild("HumanoidRootPart")
        if not r.arrived and root and hrp and (root.Position - hrp.Position).Magnitude <= H.State.height + 4 then r.arrived = now end
        if r.arrived and not r.first and S.lastLand >= r.arrived then r.first = S.lastLand - r.arrived end
        if #SIM.calls > 20000 then SIM.calls = {} end
    end
    local v = math.max(S.valid - v0, 1)
    r.dps, r.kpm, r.quietPct = (S.dmg - d0) / secs, (S.kills - k0) * 60 / secs, r.quiet / math.max(r.live, 1) * 100
    r.calls, r.ignored, r.named, r.hurt = (S.calls - c0) / secs, (S.ignored - i0) / secs, (S.named - n0) / v, (S.hurt - h0) / v
    return r
end
function B.line(tag, r)
    SIM.realPrint(string.format("  [numbers] %-34s %5.0f damage/s | %3.0f kills/min | %.1f of %.1f named lost HP a call%s | no hit %4.1f %% of the time | %5.1f calls/s, %4.1f ignored",
        tag, r.dps, r.kpm, r.hurt, r.named, r.first and not r.warm and string.format(" | first hit %.1f s after arriving", r.first) or "", r.quietPct, r.calls, r.ignored))
    return r
end

-- o: engine ("storm" or fast attack), saved way, n, hp, back, immune, attack (mobs hit back), at (where you start), keep
-- (leave it running and return)
function B.start(H, set, arena, rule, o)
    math.randomseed(7)
    arena(0)
    local attack0 = SIM.rules.mobsAttack
    SIM.rules.mobsAttack = o.attack == true
    set("Farm/Weapon", "Melee")
    set("Farm/Storm calls per frame", 6)
    set("Farm/Hit speed", "Auto (fastest that counts)")
    for _, k in ipairs({ "Storm: auto calls", "Bring mobs", "Bring every kind of mob", "Kill aura", "Fast attack" }) do set("Farm/" .. k, true) end
    set("Farm/Multi-target hits", 6)
    H.State.height = 25
    B.fresh(H, o.saved)
    SIM.placePlayer(o.at or Vector3.new(-300, 40, 0))
    SIM.char.Humanoid:UnequipTools()
    SIM.clearMobs()
    rule = table.clone(rule)
    local S = B.server(rule)
    S.attack0, S.rule = attack0, rule
    B.camp(S, o.n or 8, o.hp or 4000, o.back or 3, o.immune)
    SIM.run(0.2)
    S.t0 = SIM.now
    if o.engine == "storm" then
        if o.level then SIM.fs["BFHub_storm.json"] = string.format('{"v":1,"level":%d}', o.level) end
        set("Farm/Hit storm", true)
        set("Farm/Freeze mobs", true)
    end
    set("Farm/Auto farm nearest (any mob)", true)
    return S
end
function B.stop(H, set, S)
    S.over = true
    set("Farm/Auto farm nearest (any mob)", false)
    set("Farm/Hit storm", false)
    set("Farm/Freeze mobs", false)
    SIM.run(0.5)
    S.off()
    SIM.clearMobs()
    SIM.rules.mobsAttack = S.attack0
    B.fresh(H)
    H.X.fast.stand = 1
end
function B.run(H, set, arena, tag, rule, o)
    local S = B.start(H, set, arena, rule, o)
    local warm = o.warm and B.measure(H, S, o.warm)
    local r = B.measure(H, S, o.secs or 30)
    r.S, r.warm = S, warm
    B.line(tag, r)
    if not o.keep then B.stop(H, set, S) end
    return r
end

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
    check("pulls that move nothing on the server: noticed, the enemies are hit where they are", H.Farm.pullBad == true and r.dps > 100, string.format("%.0f damage/s, pulling %s", r.dps, H.Farm.pullBad and "off" or "on"))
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
