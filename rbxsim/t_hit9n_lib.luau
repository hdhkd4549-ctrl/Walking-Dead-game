--!nocheck
-- The fake server and the measuring of the 9.2n hitting tests (t_hitting9n.luau, t_oneclick9n.luau): SIM.hit9n.
-- EVERY SERVER RULE IN THIS FILE IS AN INVENTION, made to compare two builds of the hub under the same conditions. Nothing
-- here was measured in Roblox. Two numbers of the rule "his game" (B.HIS) are borrowed from the user's reports: 8 hits a
-- second counted and 12 did not, after which nothing counted for a second (9.2i), and hits counted from 8 studs over the
-- target, not from 16 or 25 (9.2k). Its budget (20 hit calls a second, plain and keyed together), its range (12 studs),
-- "only the keyed call counts" and the leash (150 studs) are guesses that fit those two reports.
-- The rules (fields of B.server): first = only the first named enemy counts; range; perSec = a budget of calls a second, the
-- calls above it are ignored, or with ban every call for that many seconds; keyedOnly; ping = HP drops arrive late; equip =
-- hits refused until the weapon is that long in the hand; leash = mobs put back when pulled too far; dead = { from, to }, a
-- pause in which nothing counts; ghost = the server does not take over a jump of more than 3 studs ("all": nothing the client
-- does), so a pulled mob stands next to you only on your screen. An enemy can be immune.
-- quick.py loads this file by itself for the tests that use it.
local SIM = SIM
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
    f.plan, f.round, f.byDist, f.sent, f.hurtN, f.sent2, f.hurt2 = {}, {}, {}, {}, {}, {}, {}
    for _, k in ipairs({ "seenHP", "sentT", "hurtBy" }) do f[k] = setmetatable({}, { __mode = "k" }) end
    f.saved = saved
    S.level, S.rates, S.held, S.holdUntil, S.pace, S.winDmg, S.winT, S.standT, S.hurtT, S.state = 1, {}, false, 0, nil, 0, 0, -1e9, 0, "off"
    for _, k in ipairs({ "callHurtT", "callLandT", "savedLevel", "goodStand", "main", "mainT", "swingFor", "swingT" }) do S[k] = nil end
    M.s0, M.h0, M.s2, M.winT, M.probeUntil, M.probeAt, M.gap = {}, {}, {}, -1e9, -1e9, 0, 20
    for _, k in ipairs({ "cut", "cutB", "pS", "pH", "l0", "old", "new", "lookT" }) do M[k] = nil end
    Hd.back, Hd.leashN, Hd.leash, Hd.told = 0, 0, setmetatable({}, { __mode = "k" }), {}
    for _, t in ipairs({ Farm.pulled, Farm.blacklist }) do for m in pairs(t) do t[m] = nil end end
    for _, k in ipairs({ "pullBad", "pullProof", "pullFor", "noBring", "target", "stuckTarget", "pullFails" }) do Farm[k] = nil end
    g.lift, g.dodge, g.flee, g.fleeT, g.noFlee, g.pullMax, g.pullT, g.dodgeT = 0, false, false, 0, 0, 30, 0, nil
    SIM.fs["BFHub_hit.json"], SIM.fs["BFHub_storm.json"] = nil, nil
    if X.tally then X.tally.calls0, X.tally.text = nil, nil end -- the minute's numbers start again
    -- what was learned about pulling belongs to the server before
    local K = X.pk
    if K then
        K.homes, K.t, K.fetch, K.carry, K.nextT, K.n, K.got, K.okT, K.noFor, K.miss, K.off = {}, -1e9, nil, nil, 0, 0, 0, 0, 0, 0, 30
        K.bad, K.badN, K.ok, K.badT, K.spotFor, K.midAt, K.on, K.probe, K.probeT, K.at, K.atFor = nil, 0, nil, nil, nil, nil, nil, nil, nil, nil, nil
        table.clear(K.offT)
    end
    for _, k in ipairs({ "pullOK", "pullGlide", "pullBadT", "pullWait", "targetPulled", "ghost", "ghosts" }) do Farm[k] = nil end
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
                if before[st] and rule.ghost == "all" then
                    -- nothing the client does moves it: the server's enemy walks by itself, 16 studs a second to a player
                    -- within 35 studs. Not written this frame, it shows on the screen where it is
                    local p, g = before[st].Position, SIM.char and SIM.char:FindFirstChild("HumanoidRootPart")
                    g = g and D(g)._props.CFrame.Position
                    local v = g and Vector3.new(g.X - p.X, 0, g.Z - p.Z)
                    if v and (g - p).Magnitude < 35 and v.Magnitude > 4 then p = p + v.Unit * math.min(16 * dt, v.Magnitude) end
                    local seen = D(st.hrp)._props.CFrame
                    if seen == st.ghostSeen then
                        seen = CFrame.new(p)
                        D(st.hrp)._props.CFrame = seen
                    end
                    st.serverCF, st.ghostSeen = CFrame.new(p), seen
                elseif before[st] and (st.serverCF.Position - before[st].Position).Magnitude > 3 then
                    st.serverCF = before[st]
                end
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
function B.camp(S, n, hp, back, immune, spread)
    local function spawn(pos, i)
        local _, st = SIM.spawnMob("Bandit", pos, hp, { respawn = false })
        st.immune = i <= (immune or 0)
        st.onKill = function()
            S.kills = S.kills + 1
            task.delay(back, function() if not S.over then spawn(pos, i) end end)
        end
    end
    for i = 1, n do
        local a, r = (i - 1) * 2.39996, 45 * (spread or 1) * math.sqrt((i - 0.5) / n)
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
B.HIS, B.with, B.hisWay = HIS, with, hisWay
SIM.hit9n = B
