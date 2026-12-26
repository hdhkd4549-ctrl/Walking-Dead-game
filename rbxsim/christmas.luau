--!nocheck
-- Christmas tests. The world's gifts are invented: a "Present" model that breaks after N swings within 9 studs,
-- gives Candy (Data.Candy) and lets "Runaway Elf" enemies out into workspace.Enemies 0.4 s later.
local SIM = SIM
SIM.christmasTests = function(H, reg, set, check, arena, threadErrors, logHas, logMark)
    local say = SIM.realPrint
    say("\n== christmas")
    SIM.rules.mobsAttack = false
    arena(0)
    SIM.gifts = {}
    local m0 = #SIM.errors + 1
    -- the game's own gift hits, as Delta's hook passes them
    do
        local g = SIM.spawnGift(Vector3.new(-300, 8, -300), { hits = 99 })
        local part = g:FindFirstChild("Box")
        local other = Instance.new("RemoteEvent")
        other.Name = "GiftHit"
        other.Parent = game:GetService("ReplicatedStorage").Remotes
        local before = #SIM.hubLog
        for _ = 1, 5 do
            pcall(H.X.giftCapture, SIM.keyedRemote, "FireServer", table.pack("coded", 123, part, { { g, part } }))
        end
        local keyedMsgs, learned = 0, 0
        for i = before + 1, #SIM.hubLog do
            if SIM.hubLog[i]:find("hit through the keyed call") then keyedMsgs = keyedMsgs + 1 end
        end
        check("keyed gift hits: told once, not copied", keyedMsgs == 1 and H.X.gifts.call == nil, keyedMsgs .. " log lines for 5 hits")
        before = #SIM.hubLog
        for _ = 1, 5 do pcall(H.X.giftCapture, other, "FireServer", table.pack(part, 1)) end
        for i = before + 1, #SIM.hubLog do if SIM.hubLog[i]:find("Learned how a gift is hit") then learned = learned + 1 end end
        check("a plain gift call is learned once", learned == 1 and H.X.gifts.call ~= nil, learned .. " log lines for 5 hits")
        H.X.gifts.call = nil
        other:Destroy()
        g:Destroy()
    end
    -- chimney round: Santa with a held prompt, 4 chimneys; the round must take the gifts itself and be quick
    do
        arena(0)
        local base = Vector3.new(-2000, 20, 2000)
        local santa = Instance.new("Model")
        santa.Name = "Santa Claus"
        local sp = Instance.new("Part")
        sp.Name = "HumanoidRootPart"
        sp.CFrame = CFrame.new(base)
        sp.Parent = santa
        local pp = Instance.new("ProximityPrompt")
        pp.HoldDuration = 2
        pp.Parent = sp
        santa.Parent = workspace.NPCs
        local used = {}
        SIM.onPrompt = function(p) used[#used + 1] = p.HoldDuration end
        for i = 1, 4 do
            local c = Instance.new("Part")
            c.Name = "Chimney"
            c.Size = Vector3.new(6, 12, 6)
            c.CFrame = CFrame.new(base + Vector3.new(60 * i, 0, 40))
            c.Parent = workspace.Map
        end
        SIM.placePlayer(base + Vector3.new(0, 5, 10))
        local t0 = SIM.now
        set("Christmas/Auto chimney delivery", true)
        local fin = false
        while SIM.now - t0 < 60 do
            SIM.run(0.5)
            for i = #SIM.hubLog, math.max(1, #SIM.hubLog - 5), -1 do
                if SIM.hubLog[i]:find("chimney round finished, visited 4") then fin = true end
            end
            if fin then break end
        end
        set("Christmas/Auto chimney delivery", false)
        SIM.onPrompt = nil
        check("chimneys: Santa's prompt is used at once (hold time 0)", used[1] == 0, #used .. " prompt(s), hold " .. tostring(used[1]))
        check("chimneys: round of 4 finished quickly", fin and SIM.now - t0 < 15, string.format("%s in %.1f s", fin and "finished" or "not finished", SIM.now - t0))
        for _, c in ipairs(workspace.Map:GetChildren()) do if c.Name == "Chimney" then c:Destroy() end end
        santa:Destroy()
    end
    local mark = logMark()
    -- a pile near you and a few spread out
    local spots = { Vector3.new(30, 8, 0), Vector3.new(34, 8, 4), Vector3.new(-60, 8, 40), Vector3.new(120, 8, -80), Vector3.new(0, 8, 200) }
    for i, p in ipairs(spots) do SIM.spawnGift(p, { hits = i % 2 == 0 and 2 or 1, elves = i % 3 == 0 and 2 or 1, candy = 15 }) end
    local elves = 0
    for i = 1, #spots do elves = elves + (i % 3 == 0 and 2 or 1) end
    local candy0 = SIM.candy.Value
    set("Christmas/Kill the enemies that spawn", true)
    set("Christmas/Auto open gifts", true)
    local t0 = SIM.now
    local opened, killed
    for i = 1, 120 do
        SIM.run(0.5)
        if SIM.trace and SIM.traceChristmas and i % 4 == 0 then
            local alive = {}
            for _, st in ipairs(SIM.mobs) do if st.model.Parent and st.hum.Health > 0 then alive[#alive + 1] = st.name .. "@" .. tostring(st.serverCF.Position) end end
            say(string.format("  trace1 t=%.0f pos=%s gifts=%d kills=%d | %s | alive: %s", SIM.now - t0, tostring(SIM.char.HumanoidRootPart.Position),
                SIM.stats.giftsOpened, SIM.stats.kills, H.X.stateText(), table.concat(alive, "; ")))
        end
        if SIM.stats.giftsOpened >= #spots and SIM.stats.kills >= elves then break end
    end
    local took = SIM.now - t0
    set("Christmas/Auto open gifts", false)
    opened, killed = SIM.stats.giftsOpened, SIM.stats.kills
    check("auto gifts opens every gift", opened == #spots, string.format("%d of %d in %.0f s", opened, #spots, took))
    check("auto gifts kills the elves that came out", killed >= elves, killed .. " of " .. elves .. " elves")
    check("Candy went up", SIM.candy.Value > candy0, (SIM.candy.Value - candy0) .. " Candy")
    check("christmas raised no thread errors", #threadErrors(m0) == 0, threadErrors(m0)[1])
    local learned = logHas("enemy came out", mark)
    check("the hub learned the elf as a gift enemy", learned ~= nil, learned)
    SIM.christmasTime = took
    -- with the hit storm and freeze on, the elves die faster
    arena(0)
    SIM.gifts = {}
    -- new places: the hub treats a box that turns up where one just opened as the empty one left behind
    for i, p in ipairs(spots) do SIM.spawnGift(p + Vector3.new(400, 0, 0), { hits = i % 2 == 0 and 2 or 1, elves = i % 3 == 0 and 2 or 1, candy = 15 }) end
    SIM.placePlayer(Vector3.new(400, 10, 0))
    set("Farm/Hit storm", true)
    set("Farm/Freeze mobs", true)
    set("Christmas/Auto open gifts", true)
    local t1 = SIM.now
    for i = 1, 120 do
        SIM.run(0.5)
        if SIM.trace and SIM.traceChristmas and i % 6 == 0 then
            local hp = SIM.char.HumanoidRootPart.Position
            say(string.format("  trace t=%.0f pos=%s gifts=%d kills=%d | %s | %s | %s", SIM.now - t1, tostring(hp), SIM.stats.giftsOpened, SIM.stats.kills,
                H.X.stateText(), H.X.stormStatus(), H.X.freezeStatus()))
        end
        if SIM.stats.giftsOpened >= #spots and SIM.stats.kills >= elves then break end
    end
    local took2 = SIM.now - t1
    set("Christmas/Auto open gifts", false)
    set("Farm/Hit storm", false)
    set("Farm/Freeze mobs", false)
    check("auto gifts with storm + freeze: all opened and killed", SIM.stats.giftsOpened == #spots and SIM.stats.kills >= elves,
        string.format("%d gifts, %d kills in %.0f s (without storm: %.0f s)", SIM.stats.giftsOpened, SIM.stats.kills, took2, took))
    check("christmas with storm raised no thread errors", #threadErrors(m0) == 0, threadErrors(m0)[1])

    -- tough elves (25000 HP) that the game drops outside workspace.Enemies: time to clear 3 gifts, without and with storm
    local function toughRun(withStorm, base)
        arena(0)
        SIM.gifts = {}
        local folder = workspace.Map
        for i = 1, 3 do SIM.spawnGift(base + Vector3.new(i * 25, 0, 0), { hits = 1, elves = 2, candy = 10, elfHp = 25000, elfFolder = folder }) end
        SIM.placePlayer(base + Vector3.new(0, 2, 0))
        set("Christmas/Hit storm + freeze on event enemies", withStorm)
        set("Christmas/Auto open gifts", true)
        local t = SIM.now
        for _ = 1, 240 do
            SIM.run(0.5)
            if SIM.stats.giftsOpened >= 3 and SIM.stats.kills >= 6 then break end
        end
        local held = H.X.frz.held
        if withStorm then say("  info  storm after tough run: " .. H.X.stormStatus()) end
        set("Christmas/Auto open gifts", false)
        set("Christmas/Hit storm + freeze on event enemies", false)
        return SIM.now - t, SIM.stats.kills, SIM.stats.giftsOpened
    end
    local tA, kA, gA = toughRun(false, Vector3.new(-800, 8, -800))
    local keptLevel = H.X.storm.level
    local tB, kB, gB = toughRun(true, Vector3.new(800, 8, 800))
    -- a first start (no level kept from an earlier, limited fight)
    H.X.storm.level = 1
    H.X.storm.rates = {}
    local tC, kC, gC = toughRun(true, Vector3.new(800, 8, -800))
    say(string.format("  info  storm kept level %d from the 60 hits/s test: %.0f s; storm from a first start: %.0f s", keptLevel, tB, tC))
    check("storm + freeze from a first start clears tough gift enemies about as fast", tC <= tA + 1.5 and gC == 3 and kC >= 6, string.format("%.2f s vs %.2f s (most of it is flying and opening)", tC, tA))
    -- the part the storm controls: from level 1 on 2 tough elves, how soon it reaches the max and what it deals
    do
        arena(0)
        for i = 1, 2 do SIM.spawnMob("Runaway Elf", Vector3.new(i * 4, 10, 0), 1e7, { moves = false }) end
        SIM.placePlayer(Vector3.new(0, 30, 0))
        H.X.storm.level, H.X.storm.rates = 1, {}
        set("Farm/Hit storm", true)
        local t0, reached = SIM.now, nil
        while SIM.now - t0 < 10 do
            SIM.run(0.25)
            if not reached and H.X.storm.level >= 6 then reached = SIM.now - t0 end
        end
        set("Farm/Hit storm", false)
        check("storm climbs from level 1 to 6 within 4 s", reached ~= nil and reached <= 4, reached and string.format("%.2f s", reached) or "never")
    end
    say(string.format("  info  3 gifts, 6 elves of 25000 HP outside Enemies: %.0f s without storm (%d kills), %.0f s with storm + freeze (%d kills)", tA, kA, tB, kB))
    check("storm + freeze clears tough gift enemies", gB == 3 and kB >= 6, string.format("%d gifts, %d kills in %.0f s", gB, kB, tB))
    -- starting at a low kept level costs the first ~3 s of climbing; it must still keep up with the Auto engine
    check("storm + freeze with a low kept level keeps up on tough gift enemies", tB <= tA + 1.5, string.format("%.2f s vs %.2f s", tB, tA))
    check("tough-elf runs raised no thread errors", #threadErrors(m0) == 0, threadErrors(m0)[1])

    -- freeze holds an enemy that came out of a gift outside workspace.Enemies
    arena(0)
    SIM.gifts = {}
    SIM.spawnGift(Vector3.new(1500, 8, 0), { hits = 1, elves = 1, elfHp = 1e7, elfFolder = workspace.Map })
    SIM.placePlayer(Vector3.new(1490, 10, 0))
    set("Farm/Freeze mobs", true)
    set("Christmas/Auto open gifts", true)
    SIM.run(4)
    set("Christmas/Auto open gifts", false)
    local elf
    for _, st in ipairs(SIM.mobs) do if st.name == "Runaway Elf" and st.model.Parent then elf = st end end
    check("the gift enemy was tracked by the hub", elf ~= nil and H.X.spawned[elf.model] ~= nil)
    if elf then
        local p0 = elf.serverCF.Position
        SIM.placePlayer(elf.serverCF.Position + Vector3.new(0, 30, 0))
        SIM.run(2)
        check("freeze holds a gift enemy outside workspace.Enemies", (elf.serverCF.Position - p0).Magnitude < 0.5 and elf.hum.WalkSpeed == 0,
            string.format("moved %.2f studs, WalkSpeed %s", (elf.serverCF.Position - p0).Magnitude, tostring(elf.hum.WalkSpeed)))
    end
    set("Farm/Freeze mobs", false)
    for _, st in ipairs(SIM.mobs) do st.respawn = false end
    SIM.clearMobs()

    -- One Click Christmas modes switch the storm and freeze on
    local oc = H.X.oc
    check("Christmas switch exists", reg("Christmas/Hit storm + freeze on event enemies") ~= nil)
    say(string.format("  info  status: %s", H.X.gifts and tostring(#H.X.gifts.list) .. " gifts in the last scan" or "?"))
end
