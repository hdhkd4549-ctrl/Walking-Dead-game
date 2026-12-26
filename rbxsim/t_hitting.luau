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
