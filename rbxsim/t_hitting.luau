--!nocheck
-- 9.2h hitting and farm checks (area: hitting and farm). Invented sim situations, nothing measured in Roblox.
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}
-- every [err] line of the hub log raised during one of these tests, printed with its test (the summary shows 80 lines)
local function errsSince(n)
    local out = {}
    for i = n + 1, #(SIM.hubLog or {}) do
        local l = tostring(SIM.hubLog[i])
        if string.find(l, "^%[?err") then out[#out + 1] = l end
    end
    return out
end
local addTest = function(t)
    local fn = t.fn
    t.fn = function(H, reg, set, check, arena, threadErrors)
        local n0 = #(SIM.hubLog or {})
        fn(H, reg, set, check, arena, threadErrors)
        for _, l in ipairs(errsSince(n0)) do SIM.realPrint("  err during " .. t.name .. ": " .. l) end
    end
    table.insert(SIM.extraTests, t)
end
addTest({ name = "hitting and farm (9.2h)", fn = function(H, reg, set, check, arena, threadErrors)
    local say = SIM.realPrint
    local Q, State = H.X.questDB, H.State

    -- 1. "Auto farm level keeps going even when you turn it off": the quest worker flies to a far giver, the farm is
    -- switched off during the flight; no flight may come back (9.2g: the camp flight set a new goal after the stop).
    arena(0)
    SIM.rules.moveCheck = false
    SIM.spawnMob("Bandit", Vector3.new(2500, 10, 0), 1e6, { moves = false, respawn = false })
    SIM.run(1) -- the mob-spot loop remembers the Bandit camp
    SIM.placePlayer(Vector3.new(0, 30, 0))
    local q = { quest = "SimQuest", index = 1, mob = "Bandit", minLevel = 1, count = 5, giver = Vector3.new(-3000, 20, 0) }
    -- levelFarm is on only within this frame: the farm watchdog (1 s loop) would start the real farm otherwise
    State.levelFarm = true
    H.Farm.qRun, H.Farm.qRetry = nil, 0
    Q.gotKey = nil
    Q.remoteTries, Q.remoteOk = 2, false -- skip "ask from anywhere" (it waits 1.2 s for the window first)
    Q.keep(q)
    SIM.runThreads() -- the worker starts its flight before its first wait (no time passes, no loop runs)
    local flying = State.goal and State.goal.key or "none"
    -- what the toggle's off path does (refreshFarmLoop): farm flags off, quest goals cleared, the worker let go
    State.levelFarm = false
    H.Farm.qRun = nil
    H.clearGoal("quest")
    local again, p0 = nil, SIM.char.HumanoidRootPart.Position
    for _ = 1, 120 do
        SIM.run(0.1)
        if State.goal and string.sub(State.goal.key, 1, 5) == "quest" then again = State.goal.key end
    end
    local moved = (SIM.char.HumanoidRootPart.Position - p0).Magnitude
    check("farm by level: on the way to the quest giver", string.sub(flying, 1, 5) == "quest", flying)
    check("farm switched off mid-flight: no quest flight comes back", again == nil, tostring(again))
    check("farm switched off mid-flight: you stop where you are", moved < 5, string.format("%.0f studs moved after the stop", moved))
    SIM.clearMobs()
end })

addTest({ name = "keyed hit, storm crowd, self-test (9.2h)", fn = function(H, reg, set, check, arena, threadErrors)
    local X = H.X
    -- 1. the seed answer: numbers and digit strings (the live game answered "1301798" and "-2621682")
    local cases = { { "-2621682", -2621682 }, { " 1301798 ", 1301798 }, { "+42", 42 }, { 77, 77 }, { "12a", nil }, { 3.5, nil }, { "", nil }, { true, nil } }
    local bad = {}
    for _, c in ipairs(cases) do
        local got = X.seedValue(c[1])
        if got ~= c[2] then bad[#bad + 1] = string.format("%q -> %s", tostring(c[1]), tostring(got)) end
    end
    check("seed answer: digit strings with a minus sign or spaces are read as numbers", #bad == 0, table.concat(bad, ", "))

    -- 2. a digit-string seed during the storm: hits accepted, no warning about the answer
    SIM.rules.mobsAttack = false
    arena(3, 1e6)
    local lines0 = #H.Log.lines
    SIM.rules.seedAsString = true
    set("Farm/Storm: auto calls", false)
    set("Farm/Storm calls per frame", 1)
    set("Farm/Hit storm", true)
    SIM.run(2)
    local warned
    for i = lines0 + 1, #H.Log.lines do
        if string.find(H.Log.lines[i], "seed call answers", 1, true) and string.find(H.Log.lines[i], "warn", 1, true) then warned = H.Log.lines[i] end
    end
    check("digit-string seed: keyed hits accepted", SIM.stats.keyedCalls > 10 and SIM.stats.keyedBad == 0, SIM.stats.keyedCalls .. " keyed, " .. SIM.stats.keyedBad .. " rejected")
    check("digit-string seed: no warning about a normal answer", warned == nil, tostring(warned))
    SIM.rules.seedAsString = false

    -- 3. the game replaces the keyed remote: the new one is used within a few seconds (9.2g kept the old one 10 s)
    local old = SIM.keyedRemote
    local util = old.Parent
    local fresh = SIM.newInstance("RemoteEvent", "Hitter2", util)
    fresh:SetAttribute("Id", 5151)
    old.Parent = nil
    SIM.run(3.5)
    check("keyed remote replaced: the new one is picked up within 3.5 s", X.key.remote == fresh and X.key.id == 5151,
        tostring(X.key.remote and X.key.remote.Name) .. " Id " .. tostring(X.key.id))
    fresh.Parent = nil
    old.Parent = util
    X.key.t = nil
    SIM.run(0.5)
    check("keyed remote back: the old one is used again", X.key.remote == old, tostring(X.key.remote and X.key.remote.Name))

    -- 4. a crowd: every mob in each call, the call itself stays small
    arena(10, 1e6)
    set("Farm/Hit storm", true)
    SIM.run(1)
    local last = SIM.lastCall(SIM.netRemotes.hit)
    local list = last and last.args[2] or {}
    local mobs = {}
    for _, pr in ipairs(list) do mobs[pr[1]] = true end
    local n = 0
    for _ in pairs(mobs) do n = n + 1 end
    check("crowd of 10: every mob is in the hit call", n == 10, n .. " mobs")
    check("crowd of 10: one call holds at most Config.HitKey.StormPairsPerCall pairs", #list <= H.Config.HitKey.StormPairsPerCall and #list >= 10,
        #list .. " pairs (10 mobs x 12 parts would be 120)")
    check("crowd of 10: damage", SIM.stats.dmg > 0, SIM.stats.dmg .. " damage")
    set("Farm/Hit storm", false)
    SIM.run(0.3)

    -- 5. self-test without permission: reports, sends no hit call. It may wait, so it runs in its own thread, as in the hub.
    arena(1, 1e6)
    local function selfTest(opts)
        local out, res = {}, {}
        task.spawn(function()
            res.ok, res.err = pcall(X.selfTest.hitting, function(kind, text) out[#out + 1] = kind .. " " .. text end, opts)
            res.done = true
        end)
        local t0 = SIM.now
        while not res.done and SIM.now - t0 < 30 do SIM.run(0.1) end
        return res, table.concat(out, "\n"), SIM.now - t0
    end
    local res, all, took = selfTest({})
    check("self-test (no live): ran to its end", res.done and res.ok, tostring(res.err))
    check("self-test (no live): no hit call sent", SIM.stats.hitCalls == 0 and SIM.stats.keyedCalls == 0, SIM.stats.hitCalls .. " hit calls")
    check("self-test (no live): finds Net, RegisterHit, the keyed remote and reads the seed",
        all:find("pass RE/RegisterHit", 1, true) and all:find("pass keyed hit call", 1, true) and all:find("pass seed", 1, true) and all:find("pass level", 1, true), all)
    check("self-test (no live): under 25 s", took < 25, string.format("%.1f s", took))
    -- 6. with permission: a 3 s storm on the mob next to you
    res, all, took = selfTest({ live = true })
    check("self-test (live): the storm hurts the mob next to you", res.ok and all:find("pass live:", 1, true) ~= nil, res.ok and all or tostring(res.err))
    check("self-test (live): the storm is off again afterwards", H.State.storm == false, tostring(H.State.storm))
    SIM.clearMobs()
end })

addTest({ name = "One Click at max level and Panic (9.2h)", fn = function(H, reg, set, check, arena, threadErrors)
    local OC = H.X.oc
    local gifts = reg("Christmas/Auto open gifts")
    local function giftsOn() return gifts and gifts.obj.Get() == true end
    local keep = { atMax = OC.atMax, autoSea = OC.autoSea, useCodes = OC.useCodes, level = SIM.level.Value }
    OC.atMax, OC.autoSea, OC.useCodes = "Open gifts instead", false, false
    SIM.level.Value = 2890
    -- the fake world has no quest data at this point: one quest, so One Click farms by level and says nothing about it
    local Q = H.X.questDB
    local fakeQ = { quest = "SimMaxQuest", index = 1, mob = "Bandit", minLevel = 1, count = 5, giver = Vector3.new(20, 12, 20) }
    table.insert(Q.entries, fakeQ)
    arena(2, 3000)
    -- at max level One Click switches over to the gifts; the next tap stops them
    SIM.spawnThread(OC.tapMax)
    SIM.run(16)
    check("max level: One Click switched to opening gifts", giftsOn() and OC.on == false and OC.maxGifts == true,
        string.format("gifts %s, on %s, maxGifts %s", tostring(giftsOn()), tostring(OC.on), tostring(OC.maxGifts)))
    SIM.spawnThread(OC.tapMax)
    SIM.run(1)
    check("max level: the next tap stops the gift opening (9.2g started the farm again)", not giftsOn() and OC.on == false and not OC.maxGifts,
        string.format("gifts %s, on %s", tostring(giftsOn()), tostring(OC.on)))
    -- Panic right after the start: One Click's 15 s max-level check must not switch anything back on
    SIM.spawnThread(OC.tapMax)
    SIM.run(1)
    H.X.panic()
    SIM.run(17)
    check("Panic ends One Click: nothing comes back on by itself", not giftsOn() and OC.on == false and H.State.storm == false and H.State.levelFarm == false,
        string.format("gifts %s, One Click %s, storm %s, farm %s", tostring(giftsOn()), tostring(OC.on), tostring(H.State.storm), tostring(H.State.levelFarm)))
    OC.atMax, OC.autoSea, OC.useCodes = keep.atMax, keep.autoSea, keep.useCodes
    SIM.level.Value = keep.level
    for i = #Q.entries, 1, -1 do if Q.entries[i] == fakeQ then table.remove(Q.entries, i) end end
    if gifts then pcall(gifts.obj.Set, false) end
    SIM.clearMobs()
end })

addTest({ name = "farm points never in the sea (9.2h)", fn = function(H, reg, set, check, arena, threadErrors)
    local Farm, State = H.Farm, H.State
    local above = H.Config.FarmWater.Above
    -- sim world: land within 400 studs of each island, sea (water at Y 0) everywhere else
    local function y(p) return Farm.dry(CFrame.new(p)).Position.Y end
    check("sea point at water level is lifted over the water", math.abs(y(Vector3.new(2000, 2, 2000)) - above) < 0.01, tostring(y(Vector3.new(2000, 2, 2000))))
    check("sea point under the water is lifted over the water", math.abs(y(Vector3.new(2000, -20, -2000)) - above) < 0.01, tostring(y(Vector3.new(2000, -20, -2000))))
    check("point high over the sea is kept", y(Vector3.new(2100, 50, 2100)) == 50, tostring(y(Vector3.new(2100, 50, 2100))))
    check("point over land is kept", y(Vector3.new(30, 12, 30)) == 12, tostring(y(Vector3.new(30, 12, 30))))
    check("point under land (\"Below\" under a mob on an island) is kept", y(Vector3.new(30, -15, 30)) == -15, tostring(y(Vector3.new(30, -15, 30))))

    -- a mob standing in the sea, farmed with "Below" and the lowest stand: you stay over the water the whole time
    SIM.rules.mobsAttack = false
    arena(0)
    SIM.rules.moveCheck = false
    local keepMode, keepHeight = State.hoverMode, State.height
    State.hoverMode = "Below"
    set("Farm/Height above mob", 2)
    SIM.spawnMob("Bandit", Vector3.new(1600, 1, -1600), 1e6, { moves = false, respawn = false })
    SIM.placePlayer(Vector3.new(1500, 40, -1500))
    set("Farm/Auto farm nearest (any mob)", true)
    local low, near = math.huge, false
    for _ = 1, 80 do
        SIM.run(0.1)
        local r = SIM.char.HumanoidRootPart.Position
        low = math.min(low, r.Y)
        if (r - Vector3.new(1600, 1, -1600)).Magnitude < 30 then near = true end
    end
    set("Farm/Auto farm nearest (any mob)", false)
    SIM.run(0.3)
    check("farm a mob in the sea (\"Below\", height 2): you reach it", near, "never within 30 studs")
    check("farm a mob in the sea (\"Below\", height 2): never under " .. above - 1 .. " studs over the water", low >= above - 1, string.format("lowest root Y %.1f", low))
    State.hoverMode = keepMode
    set("Farm/Height above mob", keepHeight)

    -- a quest giver whose spot is in the sea: the flight goes over the water
    local Q = H.X.questDB
    State.levelFarm = true
    Farm.qRun, Farm.qRetry = nil, 0
    Q.gotKey, Q.remoteTries, Q.remoteOk = nil, 2, false
    Q.keep({ quest = "SeaGiverQuest", index = 1, mob = "Bandit", minLevel = 1, count = 5, giver = Vector3.new(2500, -3, 2500) })
    SIM.runThreads()
    local g = State.goal
    local gy = g and g.get and g.get()
    State.levelFarm = false
    Farm.qRun = nil
    H.clearGoal("quest")
    SIM.run(0.5)
    check("quest giver spot in the sea: the flight point is over the water", g ~= nil and string.sub(g.key, 1, 5) == "quest" and gy and gy.Position.Y >= above - 0.01,
        tostring(g and g.key) .. " " .. tostring(gy and gy.Position))
    SIM.clearMobs()
end })

-- ============================================================================ 9.2i
-- every RegisterHit call: how many sim mobs it named and how many of those lost HP in that very call
local function watchHits()
    local D, remote = SIM.D, SIM.netRemotes.hit
    local srv = D(remote).server
    local rec = { calls = {} }
    D(remote).server = function(head, pairsIn, ...)
        local before = {}
        if type(pairsIn) == "table" then
            for _, pr in ipairs(pairsIn) do
                local m = type(pr) == "table" and pr[1]
                local st = SIM.isInstance(m) and SIM.mobState(m)
                if st and before[st] == nil then before[st] = st.hum.Health end
            end
        end
        srv(head, pairsIn, ...)
        local n, hurt = 0, 0
        for st, hp in pairs(before) do
            n = n + 1
            if st.hum.Health < hp then hurt = hurt + 1 end
        end
        rec.calls[#rec.calls + 1] = { n = n, hurt = hurt }
    end
    function rec.stop() D(remote).server = srv end
    -- calls naming at least two mobs: count, all named hurt, naming exactly `want`
    function rec.multi(want)
        local multi, allHurt, full = 0, 0, 0
        for _, c in ipairs(rec.calls) do
            if c.n >= 2 then
                multi = multi + 1
                if c.hurt == c.n then allHurt = allHurt + 1 end
                if c.n == want then full = full + 1 end
            end
        end
        return multi, allHurt, full
    end
    return rec
end
local function hpNow()
    local t = {}
    for _, st in ipairs(SIM.mobs) do if st.model.Parent then t[st] = st.hum.Health end end
    return t
end
local function lostSince(t)
    local n = 0
    for st, hp in pairs(t) do if st.hum.Health < hp then n = n + 1 end end
    return n
end
local function mobsIn(call)
    local seen, n = {}, 0
    for _, pr in ipairs(call and call.args[2] or {}) do
        if type(pr) == "table" and pr[1] and not seen[pr[1]] then seen[pr[1]] = true n = n + 1 end
    end
    return n, #(call and call.args[2] or {})
end

addTest({ name = "multi-hit: every enemy in range on each call (9.2i)", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State = H.X, H.State
    SIM.rules.mobsAttack = false
    -- 1. fast attack's own sender, net and keyed ways: 8 mobs around you, every call names and hurts all 8
    arena(8, 1e7)
    local f, target = X.fast, SIM.mobs[1].model
    local keepMethod, keepReach = f.method, f.reach
    for _, way in ipairs({ "net", "key" }) do
        f.method, f.reach = way, nil
        local rec = watchHits()
        for _ = 1, 12 do
            X.sendHit(target, 60)
            SIM.run(0.05)
        end
        rec.stop()
        local multi, allHurt, full = rec.multi(8)
        check("fast attack (" .. way .. "): each call names all 8 mobs in range", multi >= 12 and full == multi, string.format("%d of %d calls named 8", full, multi))
        check("fast attack (" .. way .. "): every named mob loses HP on each call", multi > 0 and allHurt == multi, string.format("%d of %d calls hurt every mob they named", allHurt, multi))
    end
    -- off: back to "Multi-target hits" (6 here; One Click sets 20)
    local keepMulti = State.fastMulti
    set("Farm/Multi-target hits", 6)
    set("Farm/Hit every enemy in range", false)
    f.method = "net"
    X.sendHit(target, 60)
    local nOff = mobsIn(SIM.lastCall(SIM.netRemotes.hit))
    set("Farm/Hit every enemy in range", true)
    X.sendHit(target, 60)
    local nOn = mobsIn(SIM.lastCall(SIM.netRemotes.hit))
    check("\"Hit every enemy in range\" off: Multi-target hits (6) again; on: all 8", nOff == 6 and nOn == 8, nOff .. " / " .. nOn .. " mobs")
    set("Farm/Multi-target hits", keepMulti)
    f.method, f.reach = keepMethod, keepReach

    -- 2. a farm with fast attack: every mob around loses HP, the state line counts them
    arena(8, 1e7)
    set("Farm/Auto farm nearest (any mob)", true)
    SIM.run(8)
    local hp = hpNow()
    local rec = watchHits()
    SIM.run(3)
    rec.stop()
    local text = X.stateText()
    local multi, allHurt = rec.multi(8)
    check("farm (fast attack): all 8 mobs around lose HP", lostSince(hp) == 8, lostSince(hp) .. " of 8")
    check("farm (fast attack): calls that name several mobs hurt every one of them", multi > 0 and allHurt == multi, string.format("%d of %d (%s)", allHurt, multi, X.fast.method))
    check("state line: \"hitting 8 enemies, X damage/s\"", text:find("hitting 8 enemies, %d+ damage/s") ~= nil, text)
    set("Farm/Auto farm nearest (any mob)", false)

    -- 3. the storm: every call names and hurts every mob in range
    arena(8, 1e7)
    set("Farm/Storm: auto calls", false)
    set("Farm/Storm calls per frame", 1)
    set("Farm/Hit storm", true)
    SIM.run(0.5)
    rec = watchHits()
    SIM.run(1)
    rec.stop()
    local m3, a3, f3 = rec.multi(8)
    check("storm: each call names all 8 mobs and hurts all 8", m3 > 30 and f3 == m3 and a3 == m3, string.format("%d calls, %d named 8, %d hurt all", m3, f3, a3))
    -- body parts per call (slider): a smaller budget, every mob still in
    set("Farm/Body parts per hit call", 20)
    SIM.run(0.3)
    local n20, p20 = mobsIn(SIM.lastCall(SIM.netRemotes.hit))
    check("\"Body parts per hit call\" 20: 8 mobs, at most 20 pairs", n20 == 8 and p20 <= 20 and p20 >= 8, n20 .. " mobs, " .. p20 .. " pairs")
    set("Farm/Body parts per hit call", H.Config.HitKey.StormPairsPerCall)
    set("Farm/Hit storm", false)
    -- most enemies per hit (slider): 50 mobs, default 40, then 12
    arena(0)
    for i = 1, 50 do SIM.spawnMob("Bandit", Vector3.new((i % 10) * 3 - 15, 10, math.floor(i / 10) * 3 - 7), 1e7, { moves = false }) end
    SIM.run(0.2)
    set("Farm/Hit storm", true)
    SIM.run(0.5)
    local n40 = mobsIn(SIM.lastCall(SIM.netRemotes.hit))
    set("Farm/Most enemies per hit", 12)
    SIM.run(0.5)
    local n12 = mobsIn(SIM.lastCall(SIM.netRemotes.hit))
    check("\"Most enemies per hit\": 40 of 50 by default, 12 when set to 12", n40 == H.Config.HitKey.StormMaxMobs and n12 == 12, n40 .. " / " .. n12 .. " mobs")
    set("Farm/Most enemies per hit", H.Config.HitKey.StormMaxMobs)
    set("Farm/Hit storm", false)
    SIM.clearMobs()
end })

addTest({ name = "bring and hit all (9.2i)", fn = function(H, reg, set, check, arena, threadErrors)
    local X = H.X
    SIM.rules.mobsAttack = false
    -- six mobs in a line up to 175 studs away: pulled onto the target, then every one in each call
    arena(0)
    for i = 0, 5 do SIM.spawnMob("Bandit", Vector3.new(i * 35, 10, 0), 1e7, { moves = false, respawn = false }) end
    SIM.placePlayer(Vector3.new(-10, 30, 0))
    SIM.run(0.2)
    set("Farm/Bring mobs", true)
    set("Farm/Bring every kind of mob", true)
    set("Farm/Auto farm nearest (any mob)", true)
    SIM.run(8)
    local hp = hpNow()
    local rec = watchHits()
    SIM.run(3)
    rec.stop()
    local spread = 0
    local p0 = SIM.mobs[1].serverCF.Position
    for _, st in ipairs(SIM.mobs) do spread = math.max(spread, (st.serverCF.Position - p0).Magnitude) end
    local multi, allHurt, full = rec.multi(6)
    check("bring: the 6 mobs are pulled together", spread < 8, string.format("farthest %.0f studs from the first", spread))
    check("bring + hit all: calls name all 6 pulled mobs", full > 0 and full >= multi * 0.8, string.format("%d of %d calls named 6", full, multi))
    check("bring + hit all: every named mob loses HP on each call", multi > 0 and allHurt == multi, string.format("%d of %d", allHurt, multi))
    check("bring + hit all: all 6 lose HP", lostSince(hp) == 6, lostSince(hp) .. " of 6")
    set("Farm/Auto farm nearest (any mob)", false)
    set("Farm/Bring every kind of mob", false)
    set("Farm/Bring mobs", false)
    SIM.clearMobs()
end })

addTest({ name = "best measured weapon (9.2i)", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State = H.X, H.State
    SIM.rules.mobsAttack = false
    local lp = game:GetService("Players").LocalPlayer
    -- a fruit as the user's Kitsune-Kitsune: WeaponType "Demon Fruit", ToolTip "Blox Fruit" (user's 9.2h self-test)
    local fruit = Instance.new("Tool")
    fruit.Name = "Kitsune-Kitsune"
    fruit.ToolTip = "Blox Fruit"
    fruit:SetAttribute("WeaponType", "Demon Fruit")
    local hd = Instance.new("Part")
    hd.Name = "Handle"
    hd.Parent = fruit
    fruit.Parent = lp.Backpack
    -- the storm hits with it (9.2h's weapon list lacked "Demon Fruit")
    arena(3, 1e7)
    SIM.equip(fruit)
    set("Farm/Hit storm", true)
    SIM.run(1)
    check("storm hits with a \"Demon Fruit\" weapon", SIM.stats.hitCalls > 20 and SIM.stats.dmg > 0, SIM.stats.hitCalls .. " calls, " .. X.storm.state)
    set("Farm/Hit storm", false)

    -- weapons of different damage per hit (invented): Sword 40, fruit 25, Melee 10
    SIM.rules.weaponDmg = { Melee = 10, Sword = 40, ["Demon Fruit"] = 25 }
    arena(3, 1e7)
    local m0 = #SIM.hubLog
    set("Farm/Hit storm", true)
    set("Farm/Weapon", "Best measured")
    set("Farm/Auto farm nearest (any mob)", true)
    local t0 = SIM.now
    while SIM.now - t0 < 45 and X.bw.rounds < 1 do SIM.run(0.5) end
    SIM.run(1)
    local r = X.bw.rates
    local held = SIM.char:FindFirstChildOfClass("Tool")
    local logged
    for i = m0 + 1, #SIM.hubLog do if string.find(SIM.hubLog[i], "best weapon: Sword", 1, true) then logged = SIM.hubLog[i] end end
    check("best weapon: every owned type measured", r.Melee and r.Sword and r["Devil Fruit"] and true or false, X.bwStatus())
    check("best weapon: the measured order is Sword > fruit > Melee", r.Sword and r["Devil Fruit"] and r.Melee and r.Sword > r["Devil Fruit"] and r["Devil Fruit"] > r.Melee,
        X.bwStatus())
    check("best weapon: Sword is farmed with", X.bw.cur == "Sword" and held == SIM.tools.katana, tostring(X.bw.cur) .. ", holding " .. tostring(held and held.Name))
    check("best weapon: the numbers are logged", logged ~= nil, tostring(logged))
    check("best weapon: measured in under 30 s", SIM.now - t0 < 30, string.format("%.0f s", SIM.now - t0))
    -- the game changes (here: Melee now hits hardest): the next measuring picks it
    SIM.rules.weaponDmg = { Melee = 90, Sword = 40, ["Demon Fruit"] = 25 }
    X.bw.nextT = 0
    t0 = SIM.now
    while SIM.now - t0 < 45 and X.bw.rounds < 2 do SIM.run(0.5) end
    SIM.run(1)
    held = SIM.char:FindFirstChildOfClass("Tool")
    check("best weapon: measured again, Melee now", X.bw.cur == "Melee" and held == SIM.tools.combat, tostring(X.bw.cur) .. ", holding " .. tostring(held and held.Name) .. " | " .. X.bwStatus())
    check("best weapon: the state line names it", X.stateText():find("best Melee", 1, true) ~= nil, X.stateText())
    set("Farm/Auto farm nearest (any mob)", false)
    set("Farm/Hit storm", false)
    -- fast attack at a picked speed (X.speedRamp checks each step): a weaker weapon under test must not read as
    -- "hits at this speed stopped counting", which slows down for 20 s or more (X.capSpeed)
    SIM.rules.weaponDmg = { Melee = 10, Sword = 40, ["Demon Fruit"] = 25 }
    local hs0 = State.hitSpeed
    arena(3, 1e7)
    set("Farm/Hit speed", "Fast")
    set("Farm/Weapon", "Best measured")
    set("Farm/Auto farm nearest (any mob)", true)
    -- only the round itself is judged: a cap before it comes from the tuner's rate at Normal, which an earlier test
    -- may have measured under other damage rules (the hub keeps it between tests)
    local r0 = X.bw.rounds
    X.bw.nextT = 0
    t0 = SIM.now
    while SIM.now - t0 < 90 and X.bw.phase ~= "measure" do SIM.run(0.1) end
    local forcedAt, speedAt, capsAt, m1, tR = X.forcedSpeed(), X.fast.speed, X.fast.caps or 0, #SIM.hubLog, SIM.now
    while SIM.now - t0 < 150 and X.bw.rounds < r0 + 1 do SIM.run(0.1) end
    SIM.run(3)
    local capped
    for i = m1 + 1, #SIM.hubLog do if string.find(SIM.hubLog[i], "stopped counting", 1, true) then capped = SIM.hubLog[i] end end
    local info = string.format("round started after %.0f s at %s (climbing to %s), took %.0f s, best %s, now %s, caps %d -> %d, %s | %s", tR - t0,
        tostring(X.speedNames[speedAt]), tostring(forcedAt and X.speedNames[forcedAt] or "Auto"), SIM.now - tR, tostring(X.bw.cur),
        tostring(X.speedNames[X.fast.speed]), capsAt, X.fast.caps or 0, tostring(capped), X.bwStatus())
    check("best weapon with fast attack at Fast: the round starts once fast attack is at its speed", X.bw.rounds > r0 and (not forcedAt or speedAt >= forcedAt), info)
    check("best weapon with fast attack at Fast: no speed cap from the weaker weapons under test, Sword best", X.bw.cur == "Sword"
        and (X.fast.caps or 0) == capsAt and not capped and X.fast.speed >= speedAt, info)
    set("Farm/Auto farm nearest (any mob)", false)
    set("Farm/Hit speed", hs0)
    set("Farm/Weapon", "Melee")
    SIM.rules.weaponDmg = nil
    fruit:Destroy()
    SIM.clearMobs()
end })

addTest({ name = "skills on bosses and crowds (9.2i)", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State = H.X, H.State
    SIM.rules.mobsAttack = false
    local KC = Enum.KeyCode
    local function downs(from)
        local n, ks = 0, {}
        for i = from + 1, #SIM.keyEvents do
            local e = SIM.keyEvents[i]
            if e.down and (e.key == KC.Z or e.key == KC.X or e.key == KC.C or e.key == KC.V or e.key == KC.F) then
                n = n + 1
                ks[#ks + 1] = tostring(e.key):gsub("Enum.KeyCode.", "")
            end
        end
        return n, table.concat(ks, " ")
    end
    set("Farm/Skills on bosses and crowds", true)
    -- a boss (max HP at least Bosses > Boss minimum max HP)
    arena(0)
    SIM.spawnMob("Sim Boss", Vector3.new(10, 10, 0), 1e6, { moves = false, respawn = false })
    SIM.run(0.2)
    set("Farm/Auto farm nearest (any mob)", true)
    local k0, mv0 = #SIM.keyEvents, #SIM.mouseMoves
    SIM.run(4)
    local nB, keysB = downs(k0)
    check("skills: the melee's keys go off on a boss", nB >= 3 and keysB:find("Z") and keysB:find("X") and keysB:find("C"), nB .. " presses: " .. keysB .. " | " .. X.fskStatus())
    check("skills: aimed at the boss (no hook here: camera and cursor)", #SIM.mouseMoves > mv0 and X.aim.pos ~= nil and (X.aim.pos - SIM.mobs[1].hrp.Position).Magnitude < 1,
        (#SIM.mouseMoves - mv0) .. " cursor moves, aim " .. tostring(X.aim.pos))
    -- each key waits for its cooldown: 4 s more give no second round of the same keys within Config.FarmSkills.Cooldown
    k0 = #SIM.keyEvents
    SIM.run(2)
    check("skills: a key is not pressed again before its cooldown", downs(k0) == 0, select(2, downs(k0)))
    -- the gates, checked while the boss fight runs
    check("skills: free to go on the boss", X.fskWhy() == nil, tostring(X.fskWhy()))
    local P = X.xmasPriority
    P.owner = "chimney delivery"
    local whyX = X.fskWhy()
    P.owner = nil
    X.seaSk.busy = true
    local whyS = X.fskWhy()
    X.seaSk.busy = false
    check("skills: never while a Christmas priority job holds the wheel", whyX ~= nil and whyX:find("Christmas") ~= nil, tostring(whyX))
    check("skills: never while the sea code holds the wheel", whyS ~= nil and whyS:find("sea") ~= nil, tostring(whyS))
    set("Farm/Auto farm nearest (any mob)", false)
    -- a single weak mob: no keys
    arena(0)
    SIM.spawnMob("Bandit", Vector3.new(10, 10, 0), 3000, { moves = false })
    SIM.run(0.2)
    set("Farm/Auto farm nearest (any mob)", true)
    k0 = #SIM.keyEvents
    SIM.run(5)
    local nW, keysW = downs(k0)
    check("skills: none on a single weak mob", nW == 0 and SIM.stats.dmg > 0, nW .. " presses " .. keysW .. ", " .. SIM.stats.dmg .. " damage dealt | " .. X.fskStatus())
    set("Farm/Auto farm nearest (any mob)", false)
    -- a crowd of weak mobs: keys again
    arena(0)
    for i = 1, 5 do SIM.spawnMob("Bandit", Vector3.new(10 + i, 10, i), 30000, { moves = false }) end
    SIM.run(0.2)
    set("Farm/Auto farm nearest (any mob)", true)
    k0 = #SIM.keyEvents
    SIM.run(4)
    local nC = downs(k0)
    check("skills: on a group of " .. State.skillCrowd .. "+ weak mobs", nC >= 3, nC .. " presses | " .. X.fskStatus())
    set("Farm/Auto farm nearest (any mob)", false)
    set("Farm/Skills on bosses and crowds", false)
    SIM.run(0.5)
    SIM.clearMobs()
end })

addTest({ name = "enemies outside workspace.Enemies (9.2i)", fn = function(H, reg, set, check, arena, threadErrors)
    local X = H.X
    SIM.rules.mobsAttack = false
    local folder = Instance.new("Folder")
    -- 9.2j: an invented folder name. Workspace.ChimneyElves is no enemy folder any more (the user's 9.2i report: the
    -- Elf there took no damage from 110 hit calls; Config.ChristmasEvent.NotEnemyFolders)
    folder.Name = "GiftEnemies"
    folder.Parent = workspace
    local function logSince(n, text)
        for i = n + 1, #SIM.hubLog do if string.find(SIM.hubLog[i], text, 1, true) then return SIM.hubLog[i] end end
        return nil
    end
    -- invented rule: hit calls count only on workspace.Enemies, the game's own swing on anything. With the storm on,
    -- 9.2h never swung, so such an enemy took no damage at all; now the storm adds the swing when nothing lands.
    SIM.rules.enemiesOnly = true
    arena(0)
    SIM.gifts = {}
    local base = Vector3.new(-1200, 8, 1200)
    SIM.spawnGift(base + Vector3.new(20, 0, 0), { hits = 1, elves = 1, elfHp = 600, elfFolder = folder })
    SIM.placePlayer(base + Vector3.new(0, 2, 0))
    local n0, k0 = #SIM.hubLog, SIM.stats.kills
    set("Farm/Hit storm", true)
    set("Christmas/Auto open gifts", true)
    local t0 = SIM.now
    while SIM.now - t0 < 40 and SIM.stats.kills <= k0 do SIM.run(0.5) end
    check("an enemy that hit calls cannot hurt (invented rule): the storm's swing kills it", SIM.stats.kills > k0 and (X.storm.swings or 0) > 0,
        string.format("%d kills in %.0f s, %d swings, %s", SIM.stats.kills - k0, SIM.now - t0, X.storm.swings or 0, tostring(logSince(n0, "left"))))
    set("Christmas/Auto open gifts", false)
    set("Farm/Hit storm", false)

    -- nothing hurts it (invented: swings do no damage either): the reason is logged, the next one of its kind gets 3 s
    SIM.rules.swingDmg = 0
    arena(0)
    SIM.gifts = {}
    for i = 1, 2 do SIM.spawnGift(base + Vector3.new(30 * i, 0, 300), { hits = 1, elves = 1, elfHp = 600, elfFolder = folder }) end
    SIM.placePlayer(base + Vector3.new(0, 2, 300))
    n0 = #SIM.hubLog
    set("Farm/Hit storm", true)
    set("Christmas/Auto open gifts", true)
    t0 = SIM.now
    while SIM.now - t0 < 60 and not logSince(n0, "no damage for 3 s") do SIM.run(0.5) end
    local why = logSince(n0, "no damage: Workspace.GiftEnemies")
    check("no damage at all: the reason is logged (not in workspace.Enemies, hit calls named it)", why ~= nil and why:find("not in workspace.Enemies", 1, true) ~= nil
        and tonumber(why:match("(%d+) hit calls named it")) ~= nil and tonumber(why:match("(%d+) hit calls named it")) > 0, tostring(why))
    check("no damage at all: the first is left after 10 s, the next of its kind after 3 s", logSince(n0, "no damage for 10 s") ~= nil and logSince(n0, "no damage for 3 s") ~= nil,
        tostring(logSince(n0, "left")))
    set("Christmas/Auto open gifts", false)
    set("Farm/Hit storm", false)
    SIM.rules.swingDmg = 40
    SIM.rules.enemiesOnly = false
    X.deadKinds = {}
    SIM.gifts = {}
    SIM.clearMobs()
    folder:Destroy()
end })
