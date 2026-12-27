--!nocheck
-- rbxsim checks for 9.2k hitting: the paced storm, God mode's lighter beat, the hover over a group that cannot be
-- pulled, fast attack's multi-hit and One Click's skills toggle. Every server rule here is invented (rbxsim), not
-- measured in Roblox; each test puts the rules and the hub state it touched back.
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}
local say = SIM.realPrint

-- hit calls the server handled, and enemies that lost HP in each
local function countHurt()
    local D = SIM.D(SIM.netRemotes.hit)
    local inner = D.server
    local c = { calls = 0, hurt = 0 }
    D.server = function(...)
        local before = {}
        for _, st in ipairs(SIM.mobs) do before[st] = SIM.D(st.hum)._props.Health end
        local r = inner(...)
        c.calls = c.calls + 1
        for _, st in ipairs(SIM.mobs) do
            if (SIM.D(st.hum)._props.Health or 0) < (before[st] or 0) then c.hurt = c.hurt + 1 end
        end
        return r
    end
    return c, function() D.server = inner end
end
local function pack(n, hp, center, radius)
    for k = 1, n do
        local a = (k - 1) * 2 * math.pi / n
        SIM.spawnMob("Bandit", center + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius), hp, { moves = false, respawn = false })
    end
end
local function freshHits(H)
    local X = H.X
    if X.hitFresh then X.hitFresh() end -- 9.2n: each test here is another invented server: nothing learned from the one before
    SIM.flood.banUntil, SIM.flood.calls = -1e9, {}
    X.fast.stand = 1
    X.storm.level, X.storm.rates, X.storm.held, X.storm.holdUntil, X.storm.pace = 1, {}, false, 0, nil
    X.god.rate, X.god.cuts, X.god.holdUntil, X.god.bad, X.god.liteUntil, X.god.liteT, X.god.liteHold = nil, 0, 0, nil, nil, nil, nil
end
local function farmPack(H, set, arena)
    arena(0)
    SIM.rules.mobsAttack = false
    freshHits(H)
    -- one weapon: "Best measured" (left on by t_hitting) holds the call steps while it measures weapons
    set("Farm/Weapon", "Melee")
    set("Farm/Storm calls per frame", 6) -- the ceiling of the auto calls (an earlier test may have left it at 1)
    set("Farm/Hit speed", "Auto (fastest that counts)")
    set("Farm/Storm: auto calls", true)
    set("Farm/Bring mobs", true)
    set("Farm/Bring every kind of mob", true)
    set("Farm/Freeze mobs", true)
end
local function done(H, set, rules0)
    set("Farm/Auto farm nearest (any mob)", false)
    set("Farm/Hit storm", false)
    set("Farm/Freeze mobs", false)
    set("Farm/Hit speed", "Auto (fastest that counts)")
    SIM.rules.floodLimit, SIM.rules.floodBan, SIM.rules.clientOwnable = rules0.floodLimit, rules0.floodBan, rules0.clientOwnable
    SIM.rules.mobsAttack = rules0.mobsAttack
    set("Farm/Weapon", rules0.weapon)
    set("Farm/Storm calls per frame", rules0.calls)
    freshHits(H)
    SIM.clearMobs()
    SIM.placePlayer(Vector3.new(0, 10, 0))
    SIM.run(0.5)
end
local function rules0(H)
    local r = SIM.rules
    return { floodLimit = r.floodLimit, floodBan = r.floodBan, clientOwnable = r.clientOwnable, mobsAttack = r.mobsAttack, weapon = H.State.weaponType, calls = H.State.stormCalls }
end
local center = Vector3.new(320, 10, 0)

table.insert(SIM.extraTests, { name = "hitting2: the storm paces its calls on a flood-punishing server (9.2k)", fn = function(H, reg, set, check, arena, threadErrors)
    local r0, m0 = rules0(H), #SIM.errors + 1
    -- invented rule: more than 10 hit calls (RegisterHit and keyed) within 1 s = every hit ignored for 1 s
    farmPack(H, set, arena)
    SIM.rules.floodLimit, SIM.rules.floodBan = 10, 1
    pack(6, 3000, center, 6)
    set("Farm/Hit storm", true)
    set("Farm/Auto farm nearest (any mob)", true)
    local t0 = SIM.now
    while SIM.now - t0 < 30 and SIM.stats.kills < 6 do SIM.run(0.5) end
    local took, P = SIM.now - t0, H.X.storm.pace
    say(string.format("  info  flood 10/s: 6 x 3000 HP %s in %.1f s | %s", SIM.stats.kills >= 6 and "cleared" or "NOT cleared", took, H.X.stormStatus()))
    check("hitting2: a flood rule: the storm slows below one call a frame and clears a pack of 6 in 30 s (9.2j: none in 60 s)",
        SIM.stats.kills >= 6 and P ~= nil, string.format("%d kills in %.1f s, paced %s", SIM.stats.kills, took, tostring(P ~= nil)))
    check("hitting2: the status line names the paced calls", H.X.stormStatus():find("paced", 1, true) ~= nil, H.X.stormStatus())
    -- steady state on tough mobs: hits keep landing and the server rarely blocks
    SIM.clearMobs()
    pack(6, 1e7, center, 6)
    SIM.run(20)
    SIM.resetStats()
    local s0 = H.X.storm.sent
    SIM.run(10)
    local sent, ign, dps = H.X.storm.sent - s0, SIM.stats.ignoredFlood or 0, SIM.stats.dmg / 10
    say(string.format("  info  paced steady state: %.0f damage/s, %d storm calls in 10 s, %d calls ignored by the flood rule", dps, sent, ign))
    check("hitting2: paced storm keeps landing hits (steady state)", dps > 500, string.format("%.0f damage/s", dps))
    check("hitting2: paced storm stays at or under 6 calls a second (12 with the keyed twin)", sent <= 60, sent .. " calls in 10 s")
    check("hitting2: paced storm is rarely blocked by the flood rule", ign <= 25, ign .. " ignored in 10 s")
    done(H, set, r0)
    check("hitting2: paced storm raised no thread errors", #threadErrors(m0) == 0, threadErrors(m0)[1])
end })

table.insert(SIM.extraTests, { name = "hitting2: an open server keeps the storm at one call a frame or more (9.2k)", fn = function(H, reg, set, check, arena, threadErrors)
    local r0 = rules0(H)
    farmPack(H, set, arena)
    pack(4, 1e7, center, 4)
    set("Farm/Hit storm", true)
    set("Farm/Auto farm nearest (any mob)", true)
    SIM.run(12)
    local S = H.X.storm
    check("hitting2: no flood rule: the storm is not paced and climbs above one call a frame", S.pace == nil and S.level >= 2,
        string.format("paced %s, level %d", tostring(S.pace ~= nil), S.level))
    done(H, set, r0)
end })

table.insert(SIM.extraTests, { name = "hitting2: landing swings do not hide calls that land nothing (9.2k)", fn = function(H, reg, set, check, arena, threadErrors)
    local r0 = rules0(H)
    farmPack(H, set, arena)
    -- invented rule: every hit call is blocked; only the game's own swing (10 studs) hurts
    SIM.rules.floodLimit, SIM.rules.floodBan = 0, 1
    pack(5, 1e7, center, 5)
    set("Farm/Hit storm", true)
    set("Farm/Auto farm nearest (any mob)", true)
    SIM.run(20)
    local S = H.X.storm
    say(string.format("  info  calls blocked, swings land: %d damage, stand %d, %s", SIM.stats.dmg, H.X.fast.stand, H.X.stormStatus()))
    check("hitting2: only swings land: the storm still sees that its calls do not and paces them (9.2j: 1 call a frame on)",
        S.pace ~= nil and S.level == 1, string.format("paced %s, level %d", tostring(S.pace ~= nil), S.level))
    done(H, set, r0)
end })

table.insert(SIM.extraTests, { name = "hitting2: God mode on a flood-punishing server (9.2k)", fn = function(H, reg, set, check, arena, threadErrors)
    local r0, m0 = rules0(H), #SIM.errors + 1
    farmPack(H, set, arena)
    SIM.rules.floodLimit, SIM.rules.floodBan = 10, 1
    set("Farm/Hit speed", "God mode")
    pack(6, 3000, center, 6)
    set("Farm/Hit storm", true)
    set("Farm/Auto farm nearest (any mob)", true)
    local t0 = SIM.now
    while SIM.now - t0 < 35 and SIM.stats.kills < 6 do SIM.run(0.5) end
    local took, G = SIM.now - t0, H.X.god
    say(string.format("  info  God mode, flood 10/s: 6 x 3000 HP %s in %.1f s | %s", SIM.stats.kills >= 6 and "cleared" or "NOT cleared", took, H.X.stormStatus()))
    check("hitting2: God mode: at its slowest beat parts 1 and 3 pause and the pack of 6 dies in 35 s (9.2j: none in 60 s)",
        SIM.stats.kills >= 6 and G.liteUntil ~= nil, string.format("%d kills in %.1f s, parts paused %s", SIM.stats.kills, took, tostring(G.liteUntil ~= nil)))
    done(H, set, r0)
    check("hitting2: God mode on the flood rule raised no thread errors", #threadErrors(m0) == 0, threadErrors(m0)[1])
end })

table.insert(SIM.extraTests, { name = "hitting2: hover over a group Bring cannot pull (9.2k)", fn = function(H, reg, set, check, arena, threadErrors)
    local r0 = rules0(H)
    farmPack(H, set, arena)
    -- invented rule: the server simulates these mobs, so Bring cannot move them; a ring of 6, 40 studs around
    SIM.rules.clientOwnable = false
    pack(6, 1e7, center, 40)
    set("Farm/Hit storm", true)
    set("Farm/Auto farm nearest (any mob)", true)
    SIM.run(6)
    local c, undo = countHurt()
    SIM.run(3)
    undo()
    local per = c.hurt / math.max(c.calls, 1)
    local me = SIM.char.HumanoidRootPart.Position
    local off = Vector3.new(me.X - center.X, 0, me.Z - center.Z).Magnitude
    say(string.format("  info  ring of 6 the hub cannot pull: %.2f hurt per call over %d calls, hover %.0f studs from the ring's centre, pack point %s (%d mobs)",
        per, c.calls, off, tostring(H.X.pack.at), H.X.pack.n or 0))
    check("hitting2: a ring of 6 server-held mobs: the hover point puts every one in range (9.2j: 1.95 hurt per call)", per >= 5, string.format("%.2f per call", per))
    done(H, set, r0)
end })

table.insert(SIM.extraTests, { name = "hitting2: fast attack names every enemy in range (9.2k check)", fn = function(H, reg, set, check, arena, threadErrors)
    local r0 = rules0(H)
    farmPack(H, set, arena)
    H.X.enableFast(true)
    set("Farm/Fast attack", true)
    set("Farm/Multi-target hits", 20)
    pack(5, 1e7, center, 5)
    set("Farm/Auto farm nearest (any mob)", true)
    SIM.run(6)
    local c, undo = countHurt()
    SIM.run(4)
    undo()
    local per = c.hurt / math.max(c.calls, 1)
    say(string.format("  info  fast attack, storm off, 5 mobs: %.2f hurt per call over %d calls", per, c.calls))
    check("hitting2: fast attack (storm off) hurts every mob of a pack of 5 with each call", per >= 4.5 and c.calls > 0, string.format("%.2f per call", per))
    done(H, set, r0)
end })

table.insert(SIM.extraTests, { name = "hitting2: One Click switches skills on bosses and crowds on and back (9.2k)", fn = function(H, reg, set, check, arena, threadErrors)
    local OC = H.X.oc
    check("hitting2: One Click reachable", OC ~= nil and type(OC.tapMax) == "function")
    if not OC then return end
    local m0 = #SIM.errors + 1
    arena(3, 3000)
    for _, before in ipairs({ false, true }) do
        set("Farm/Skills on bosses and crowds", before)
        SIM.spawnThread(OC.tapMax)
        SIM.run(3)
        local during = H.State.farmSkills
        SIM.spawnThread(OC.tapMax)
        SIM.run(1)
        local after = H.State.farmSkills
        check(string.format("hitting2: One Click: skills on while it runs, back to %s after the stop", tostring(before)),
            (during == true or H.X.vim == nil) and after == before and OC.on == false,
            string.format("during %s, after %s, VirtualInputManager %s", tostring(during), tostring(after), tostring(H.X.vim ~= nil)))
    end
    set("Farm/Skills on bosses and crowds", false)
    arena(0)
    SIM.run(0.5)
    check("hitting2: One Click skills toggle raised no thread errors", #threadErrors(m0) == 0, threadErrors(m0)[1])
end })
