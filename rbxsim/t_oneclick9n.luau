--!nocheck
-- 9.2n One Click while it grinds: does it hit every enemy of the camp? The user about 9.2m: "it doesn't hit all NPCs when
-- it's like one click it's on ... like when it's grinding".
-- EVERY SERVER RULE HERE IS AN INVENTION (see t_hit9n_lib.luau): how far an enemy can be from you and still be simulated by
-- your client, where the server puts a pulled one back, and so on. The [one click] lines are the comparison: the same file
-- with --hub <an older BrandzHub10.lua> gives the "before" column.
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}
local D, B = SIM.D, SIM.hit9n
local V3 = Vector3.new
local HIS, with = B.HIS, B.with
local function addTest(name, fn) table.insert(SIM.extraTests, { name = name, fn = fn }) end
local function root() return SIM.char and SIM.char:FindFirstChild("HumanoidRootPart") end
local function posOf(part) return D(part)._props.CFrame.Position end

-- One Click on a camp of 8 enemies, 45 studs round (times o.spread). o.own: an enemy is yours only within that many studs,
-- o.wait: and only after that long. Returns the shares of the living enemies (3 s old and older) that lost HP in the last
-- 3 s, for the first 20 s and the next 20 s
local function grind(H, set, arena, tag, rule, o)
    local X, OC = H.X, H.X.oc
    OC.autoSea, OC.useCodes = false, false
    set("One Click/From level 10: farm the level 150 mobs", false)
    math.randomseed(7)
    arena(0)
    SIM.rules.mobsAttack = false
    set("Farm/Weapon", "Melee")
    for _, k in ipairs({ "Bring mobs", "Bring every kind of mob", "Storm: auto calls" }) do set("Farm/" .. k, true) end
    H.State.height = 25
    B.fresh(H)
    local owner0, tell0 = SIM.ownerOf, isnetworkowner
    if o.noTell then isnetworkowner = nil end
    if o.own then
        SIM.ownerOf = function(part)
            local m = part and D(part).Parent
            local st = m and D(m).mob
            if not st then return owner0(part) end
            local me = root()
            local near = me ~= nil and (posOf(st.hrp) - posOf(me)).Magnitude <= o.own
            if o.wait then
                st.nearT = near and (st.nearT or SIM.now) or nil
                near = near and SIM.now - st.nearT >= o.wait
            end
            return near and "client" or "server"
        end
    end
    SIM.placePlayer(V3(-300, 40, 0))
    SIM.char.Humanoid:UnequipTools()
    SIM.clearMobs()
    local S = B.server(rule)
    B.camp(S, 8, o.hp or 3000, 4, o.immune, o.spread)
    SIM.run(0.2)
    S.t0 = SIM.now
    SIM.spawnThread(OC.tapMax)
    local function measure(secs)
        local a, n, k0, d0 = 0, 0, S.kills, S.dmg
        for f = 1, secs * 60 do
            SIM.step()
            if f % 6 == 0 then
                for _, st in ipairs(SIM.mobs) do
                    if st.model.Parent and not st.immune and (st.shp or 1) > 0 and D(st.hum)._props.Health > 0 and SIM.now - st.born >= 3 then
                        n = n + 1
                        if st.landT and SIM.now - st.landT <= 3 then a = a + 1 end
                    end
                end
            end
            if #SIM.calls > 20000 then SIM.calls = {} end
        end
        return a / math.max(n, 1) * 100, (S.dmg - d0) / secs, (S.kills - k0) * 60 / secs
    end
    local r = { S = S }
    r.h1, r.d1, r.k1 = measure(20)
    r.h2, r.d2, r.k2 = measure(20)
    r.trips, r.tripsGot, r.pullBad = X.pk and X.pk.n or 0, X.pk and X.pk.got or 0, H.Farm.pullBad == true
    SIM.realPrint(string.format("  [one click] %-34s 0-20 s: %3.0f %% of the enemies hit, %5.0f damage/s | 20-40 s: %3.0f %% hit, %5.0f damage/s, %3.0f kills/min | %d trips%s",
        tag, r.h1, r.d1, r.h2, r.d2, r.k2, r.trips, r.pullBad and " | pulling off" or ""))
    if o.look then o.look(r) end
    S.over = true
    for _ = 1, 3 do if OC.on then SIM.spawnThread(OC.tapMax) SIM.run(0.5) end end
    for _, k in ipairs({ "Hit storm", "Freeze mobs", "Kill aura" }) do set("Farm/" .. k, false) end
    SIM.run(0.5)
    S.off()
    SIM.clearMobs()
    SIM.ownerOf, isnetworkowner = owner0, tell0
    B.fresh(H)
    X.fast.stand = 1
    return r
end

addTest("one click 9.2n: every enemy of the camp is hit", function(H, reg, set, check, arena, threadErrors)
    local function run(tag, rule, o) return grind(H, set, arena, tag, rule, o) end
    local function says(r) return string.format("%.0f %% then %.0f %%", r.h1, r.h2) end
    local r = run("every enemy is yours", HIS, {})
    check("every enemy is yours: all of them are hit from the start", r.h1 >= 90 and r.h2 >= 90, says(r))
    r = run("yours only within 40 studs", HIS, { own = 40 })
    check("yours only within 40 studs: the far side of the camp is fetched", r.h1 >= 75 and r.h2 >= 85, says(r))
    r = run("the same, a camp 160 studs wide", HIS, { own = 40, spread = 1.8 })
    check("a wide camp: trips bring the far enemies along", r.h1 >= 60 and r.h2 >= 80 and r.tripsGot >= 2, says(r) .. string.format(", %d of %d trips", r.tripsGot, r.trips))
    r = run("yours within 25 studs, 0.7 s late", HIS, { own = 25, wait = 0.7 })
    check("yours within 25 studs and 0.7 s late: still nearly all", r.h1 >= 55 and r.h2 >= 80, says(r))
    r = run("yours within 40 studs, no isnetworkowner", HIS, { own = 40, noTell = true })
    check("yours within 40 studs and the executor cannot tell: told apart by who jumps back, fetched as well", r.h1 >= 70 and r.h2 >= 85, says(r))
    r = run("the server moves every enemy", HIS, { own = 0 })
    -- which ones come near enough by themselves is chance here (they wander): 41 to 86 % over 6 seeds, old and new alike
    check("enemies the server moves: they come by themselves, few trips are wasted", r.h1 >= 35 and r.trips <= 6, says(r) .. string.format(", %d trips", r.trips))
    r = run("put back beyond 60 studs", with(HIS, { leash = 60 }), {})
    check("put back beyond 60 studs: gathered in the middle of the camp", r.h1 >= 75 and r.h2 >= 90, says(r))
    r = run("put back beyond 25 studs", with(HIS, { leash = 25 }), {})
    check("put back beyond 25 studs: as many as that server lets stand together", r.h1 >= 20 and r.h2 >= 40, says(r))
end)

addTest("one click 9.2n: pulls that exist only on your screen", function(H, reg, set, check, arena, threadErrors)
    local X, Farm = H.X, H.Farm
    local r = grind(H, set, arena, "jumps do not reach the server", with(HIS, { ghost = true }), {})
    check("jumps that do nothing: the enemies are pulled in small steps, then all of them are hit", r.h2 >= 80 and not r.pullBad, string.format("%.0f %% then %.0f %%", r.h1, r.h2))
    r = grind(H, set, arena, "pulls do nothing at all", with(HIS, { ghost = "all" }), { look = function()
        -- nobody is left standing without walking speed, and nothing beside you is a copy whose real place is far away
        local still, fake = 0, 0
        for _, st in ipairs(SIM.mobs) do
            if st.model.Parent and D(st.hum)._props.Health > 0 then
                local real, seen = (st.serverCF.Position - posOf(root())).Magnitude, (posOf(st.hrp) - posOf(root())).Magnitude
                if real > 20 and D(st.hum)._props.WalkSpeed == 0 then still = still + 1 end
                if seen <= 12 and real > 20 then fake = fake + 1 end
            end
        end
        check("pulls that do nothing: no enemy is left without walking speed", still == 0, still .. " cannot walk")
        check("pulls that do nothing: no copies beside you whose real place is far away", fake == 0, fake .. " copies")
    end })
    check("pulls that do nothing: the enemies that come to you are hit", r.d1 >= 400 and r.d2 >= 250, string.format("%.0f, then %.0f damage/s", r.d1, r.d2))
    r = grind(H, set, arena, "one enemy cannot be hurt", HIS, { immune = 1 })
    check("one enemy that cannot be hurt: the others are all hit, pulling stays on", r.h1 >= 85 and r.h2 >= 90 and not r.pullBad, string.format("%.0f %% then %.0f %%", r.h1, r.h2))
end)

addTest("bring 9.2n: middle of the camp, limits, walking speed", function(H, reg, set, check, arena, threadErrors)
    local X, Farm, State = H.X, H.Farm, H.State
    arena(0)
    B.fresh(H)
    SIM.clearMobs()
    SIM.placePlayer(V3(-300, 40, 0))
    -- X.nearSpot: as near as the server allows
    local at = X.nearSpot(V3(0, 0, 0), V3(10, 0, 0), V3(0, 0, 0), 25)
    check("nearSpot: inside the limit it is the spot itself", at == V3(0, 0, 0), tostring(at))
    at = X.nearSpot(V3(0, 0, 0), V3(30, 0, 0), V3(0, 0, 0), 25)
    check("nearSpot: a little outside, the nearest place that is allowed", at ~= nil and math.abs(at.X - 5) < 0.01, tostring(at))
    check("nearSpot: too far away for the hits, none", X.nearSpot(V3(0, 0, 0), V3(40, 0, 0), V3(0, 0, 0), 25) == nil)
    -- the farm begins in the middle, the "nearest" of other features stays the nearest
    State.hitAll, State.storm = true, true
    local far = { V3(-40, 10, 0), V3(-20, 10, 10), V3(0, 10, 0), V3(20, 10, -10), V3(40, 10, 0) }
    local st = {}
    for i, p in ipairs(far) do local _, s = SIM.spawnMob("Bandit", p, 500, { respawn = false, moves = false }) st[i] = s end
    local _, boss = SIM.spawnMob("Big Boss", V3(5, 10, 30), 90000, { respawn = false, moves = false })
    SIM.run(1)
    set("Farm/Auto farm nearest (any mob)", true)
    SIM.run(0.3)
    local first = Farm.target
    check("the farm starts with the enemy in the middle of the camp, not at its edge", first == st[3].model or first == st[2].model or first == st[4].model,
        first and tostring(posOf(first.HumanoidRootPart)) or "no target")
    set("Farm/Auto farm nearest (any mob)", false)
    State.storm = false
    SIM.run(0.3)
    check("a boss alone of its kind has no camp: X.campMid gives nothing", X.campMid(posOf(boss.hrp), "Big Boss", os.clock()) == nil)
    -- Freeze mobs without a farm holds every enemy near you, as before; with a farm only what is pulled or beside you
    SIM.placePlayer(V3(0, 18, 0))
    set("Farm/Freeze mobs", true)
    SIM.run(0.5)
    check("Freeze mobs alone: holds every enemy near you", X.frz.held >= 5, X.frz.held .. " held")
    set("Farm/Freeze mobs", false)
    SIM.run(0.3)
    local slow = 0
    for _, s in ipairs(st) do if D(s.hum)._props.WalkSpeed ~= 16 then slow = slow + 1 end end
    check("Freeze mobs off: every enemy has its walking speed back", slow == 0, slow .. " without")
    -- a pulled enemy that is let go can walk again (9.2m left it at 0 for good)
    set("Farm/Bring mobs", true)
    set("Farm/Bring every kind of mob", true)
    set("Farm/Auto farm nearest (any mob)", true)
    SIM.run(2)
    local pulled = 0
    for _ in pairs(Farm.pulled) do pulled = pulled + 1 end
    set("Farm/Auto farm nearest (any mob)", false)
    SIM.run(1.5)
    slow = 0
    for _, s in ipairs(st) do if s.model.Parent and D(s.hum)._props.Health > 0 and D(s.hum)._props.WalkSpeed ~= 16 then slow = slow + 1 end end
    check("Bring off: the pulled enemies have their walking speed back", pulled > 0 and slow == 0, string.format("%d were pulled, %d without", pulled, slow))
    -- two enemies put back within 6 s teach how far is too far, and free the ones that were left alone until then
    B.fresh(H)
    local a, b, zero = st[1].model, st[5].model, V3(0, 0, 0)
    X.hold.leash[a] = os.clock() + 60
    X.pullFailed(a, zero, V3(50, 0, 0), zero, os.clock())
    check("one enemy put back proves nothing: no limit, the one left alone stays so", X.pullLimit(os.clock()) == nil and X.leashed(a, os.clock()))
    X.pullFailed(b, zero, V3(48, 0, 0), zero, os.clock())
    local lim = X.pullLimit(os.clock())
    check("the second one sets the limit, and nobody is left alone any more", lim ~= nil and lim > 40 and lim < 48 and not X.leashed(a, os.clock()), tostring(lim))
    local text = X.pullText()
    check("report: the pulling line names the distance and the limit", string.find(text, "the nearest that did not: 48 studs", 1, true) ~= nil and string.find(text, "limit now: 43 studs", 1, true) ~= nil, text)
    -- how far hits count: names of the last half second are not judged, their HP loss may still be on its way
    B.fresh(H)
    local f, M = X.fast, X.mh
    X.mhTick(1000) -- a clock of its own, nothing else runs in between
    f.sent[0], f.hurtN[0], f.sent[1], f.sent2[7] = 100, 100, 30, 30 -- 100 names nearer than 10 studs, all hurt; 30 at 14 to 16, none
    X.mhTick(1003)
    X.mhTick(1003.6)
    f.sent[1], f.sent2[5] = f.sent[1] + 10, 10 -- just walked up to 10 to 12 studs
    X.mhTick(1005.1)
    check("hit distance: the nearest place where names brought nothing, not the enemies that came just now", M.cut == 14, tostring(M.cut))
    check("hit distance: your own height still goes by the safe edge", X.mhEdge ~= nil and X.mhEdge() == 10, tostring(X.mhEdge and X.mhEdge()))
    SIM.clearMobs()
    B.fresh(H)
end)
