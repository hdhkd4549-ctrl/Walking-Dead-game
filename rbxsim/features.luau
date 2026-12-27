--!nocheck
-- Tests for 9.2b: paced God mode against a server that punishes floods, One Click level boost, teleport and reset, boat fly.
local SIM = SIM
SIM.featureTests = function(H, reg, set, check, arena, threadErrors)
    local say = SIM.realPrint
    local m0 = #SIM.errors + 1

    say("\n== god mode vs a server that stops counting floods")
    -- the server ignores every hit for 3 s once it gets more than 40 hit calls in a second
    SIM.rules.floodLimit, SIM.rules.floodBan = 40, 3
    SIM.rules.mobsAttack = false
    arena(3, 1e7)
    set("Farm/God mode hits per second", 20)
    set("Farm/Hit speed", "God mode")
    SIM.run(25) -- time to find its pace
    SIM.resetStats()
    local d0 = SIM.stats.dmg
    SIM.run(10)
    local paced = (SIM.stats.dmg - d0) / 10
    say(string.format("  info  paced God mode: %.0f dmg/s, %d hits ignored by the flood rule | %s", paced, SIM.stats.ignoredFlood or 0, H.X.stormStatus()))
    check("paced God mode keeps landing hits on a flood-punishing server", paced > 0, string.format("%.0f dmg/s", paced))
    check("paced God mode slows below the flood line", (H.X.god.rate or 99) <= 20, string.format("%.1f beats/s", H.X.god.rate or -1))
    set("Farm/Hit speed", "Normal")
    -- the unpaced storm at 6 calls on the same server, for comparison
    set("Farm/Storm: auto calls", false)
    set("Farm/Storm calls per frame", 6)
    arena(3, 1e7)
    set("Farm/Hit storm", true)
    SIM.run(5)
    SIM.resetStats()
    d0 = SIM.stats.dmg
    SIM.run(10)
    local flood = (SIM.stats.dmg - d0) / 10
    set("Farm/Hit storm", false)
    set("Farm/Storm: auto calls", true)
    say(string.format("  info  unpaced storm x6 on the same server: %.0f dmg/s", flood))
    check("paced God mode beats the unpaced flood there", paced > flood, string.format("%.0f vs %.0f dmg/s", paced, flood))
    SIM.rules.floodLimit = nil
    SIM.flood.banUntil = -1e9

    say("\n== hitting from above (server hit range 12 studs)")
    local function fromAbove(god)
        SIM.rules.range = 12
        arena(0)
        for i = 1, 3 do SIM.spawnMob("Bandit", Vector3.new(i * 4, 10, 0), 1e7, { moves = false }) end
        H.X.fast.stand = 1
        set("Farm/Height above mob", 25)
        if god then set("Farm/Hit speed", "God mode") else set("Farm/Hit storm", true) end
        SIM.placePlayer(Vector3.new(0, 10, 80))
        set("Farm/Auto farm nearest (any mob)", true)
        SIM.run(12)
        SIM.resetStats()
        SIM.run(3)
        local dmg = SIM.stats.dmg / 3
        local stand = H.X.standoff()
        local me = SIM.char.HumanoidRootPart.Position
        say(string.format("  info  player at %s, goal %s", tostring(me), tostring(H.State.goal and H.State.goal.key)))
        set("Farm/Auto farm nearest (any mob)", false)
        if god then set("Farm/Hit speed", "Normal") else set("Farm/Hit storm", false) end
        SIM.rules.range = 65
        return dmg, stand
    end
    local dS, hS = fromAbove(false)
    say(string.format("  info  storm from height 25: %.0f dmg/s, now standing %.0f studs off", dS, hS))
    check("storm moves closer until hits count", dS > 0 and hS <= 10, string.format("%.0f dmg/s at %.0f studs", dS, hS))
    local dG, hG = fromAbove(true)
    say(string.format("  info  God mode from height 25: %.0f dmg/s, now standing %.0f studs off", dG, hG))
    check("God mode moves closer until hits count", dG > 0 and hG <= 10, string.format("%.0f dmg/s at %.0f studs", dG, hG))

    say("\n== one click level boost")
    local oc = H.X.oc
    local wasOn = oc.on
    oc.on = true
    -- 9.2j, the user's rule: "at level 10 ... the level 150 enemies, kill them till it's level 40", then normal quests
    check("level 10 farms level 150 mobs", H.X.ocBoostLevel(10) == 150)
    check("level 9 is not boosted", H.X.ocBoostLevel(9) == nil)
    check("level 39 still boosted", H.X.ocBoostLevel(39) == 150)
    check("level 40 back to normal quests (the user's rule)", H.X.ocBoostLevel(40) == nil and H.State.ocBoostUntil == 40, tostring(H.State.ocBoostUntil))
    set("One Click/Farm the level 150 mobs until level", 60)
    check("the until-level slider moves the end", H.X.ocBoostLevel(59) == 150 and H.X.ocBoostLevel(60) == nil, tostring(H.State.ocBoostUntil))
    set("One Click/Farm the level 150 mobs until level", 40)
    set("One Click/From level 10: farm the level 150 mobs", false)
    check("switch off: no boost", H.X.ocBoostLevel(20) == nil)
    set("One Click/From level 10: farm the level 150 mobs", true)
    oc.on = false
    check("no boost while One Click is off", H.X.ocBoostLevel(20) == nil)
    oc.on = wasOn

    say("\n== teleport and reset (island trips only)")
    arena(0)
    SIM.rules.moveCheck = false
    local T = H.X.tpr
    local target = SIM.islands[2].pos + Vector3.new(30, 5, 0) -- Sky Island, 5600 studs away
    local function trip(useReset, how, goal)
        SIM.placePlayer(Vector3.new(0, 30, 0))
        set("Farm/Teleport and reset (islands)", useReset)
        T.cool = 0
        local done = false
        local cf = CFrame.new(goal or target)
        if how == "travel" then
            H.travelTo(cf, function() done = true end)
        elseif how == "gift" then
            H.setGoal("gifttour", function() return cf end, H.State.speed, true, function() done = true end)
        else
            H.X.travelIsland(cf, function() done = true end)
        end
        local t0 = SIM.now
        while not done and SIM.now - t0 < 60 do SIM.step() end
        H.clearGoal()
        set("Farm/Teleport and reset (islands)", false)
        return done, SIM.now - t0
    end
    -- the user was reset next to Santa and on chimney tops: trips that are not island trips must fly
    local dN = SIM.deaths
    local okA = trip(true, "travel")
    local okB = trip(true, "gift")
    check("not an island trip (Santa, chimneys, gifts, NPCs, sea): flies, never resets", okA and okB and SIM.deaths == dN, (SIM.deaths - dN) .. " deaths")
    local deaths0 = SIM.deaths
    local okFly, tFly = trip(false)
    local okTp, tTp = trip(true)
    say(string.format("  info  5600 studs to Sky Island: flying %.1f s, teleport and reset %.1f s (%d deaths) | %s", tFly, tTp, SIM.deaths - deaths0, tostring(T.last)))
    check("island trip: teleport and reset arrives", okTp, string.format("%.1f s", tTp))
    check("island trip: faster than flying 5600 studs", tTp < tFly, string.format("%.1f s vs %.1f s", tTp, tFly))
    check("exactly one death for one trip", SIM.deaths - deaths0 == 1, (SIM.deaths - deaths0) .. " deaths")
    check("the way that worked is remembered", T.good == "Die there", tostring(T.good))
    -- a server where you come back where you set your spawn: "Die there" and (9.2h) "Touch spawn" fail once each,
    -- "Set spawn" works and is kept (one way per trip)
    SIM.rules.respawnAtSpawnPoint, SIM.spawnPointSet = true, nil
    T.good, T.failed = nil, {}
    local d2 = SIM.deaths
    local s1 = trip(true)
    local last1 = tostring(T.last)
    local s2 = trip(true)
    local last2 = tostring(T.last)
    local s3, ts3 = trip(true)
    say(string.format("  info  set-spawn server: trip 1 %s | trip 2 %s | trip 3 %s (%.1f s)", last1, last2, tostring(T.last), ts3))
    check("set-spawn server: Die there and Touch spawn fail, Set spawn works and is kept", s1 and s2 and s3 and T.good == "Set spawn" and SIM.deaths - d2 == 3,
        string.format("good %s, %d deaths", tostring(T.good), SIM.deaths - d2))
    SIM.rules.respawnAtSpawnPoint, SIM.spawnPointSet = false, nil
    -- a server that always sends you home: each way tried once, then only flying
    SIM.rules.respawnNear = false
    T.good, T.failed = nil, {}
    local d3 = SIM.deaths
    local h1, h2, h3, h4 = trip(true), trip(true), trip(true), trip(true)
    SIM.rules.respawnNear = true
    check("home-respawn server: each of the 3 ways tried once, then it only flies (and still arrives)", h1 and h2 and h3 and h4 and SIM.deaths - d3 == 3,
        string.format("%d deaths | %s", SIM.deaths - d3, tostring(T.last)))
    T.good, T.failed = nil, {}
    -- a goal far out at sea is no island trip
    do
        local d1 = SIM.deaths
        trip(true, nil, Vector3.new(6000, 30, 6000))
        check("goal far out at sea: flies, never dies over water", SIM.deaths == d1 and tostring(T.last):find("not on an island") ~= nil, tostring(T.last))
    end
    -- goal over water next to an island: dies on the island's ground, flies the rest
    do
        local d1 = SIM.deaths
        local fin = trip(true, nil, SIM.islands[3].pos + Vector3.new(700, 0, 0))
        check("goal by the water: one death on the island, then arrives", fin and SIM.deaths == d1 + 1, string.format("%s, %d deaths, %s", fin and "arrived" or "not arrived", SIM.deaths - d1, tostring(T.last)))
    end
    do
        local d1 = SIM.deaths
        local fin = trip(true, nil, Vector3.new(800, 30, 0))
        check("short island trips never reset", fin and SIM.deaths == d1)
    end

    say("\n== boat fly")
    arena(0)
    local boat, seat = SIM.spawnBoat(Vector3.new(200, 2, 200))
    local float = Instance.new("BodyPosition")
    float.MaxForce = Vector3.new(4e5, 4e5, 4e5)
    float.Parent = boat:FindFirstChild("Hull")
    SIM.sit(seat)
    local cam = workspace.CurrentCamera
    cam.CFrame = CFrame.lookAt(Vector3.new(200, 20, 230), Vector3.new(200, 20, 100))
    set("Sea/Boat fly speed (uncalibrated)", 150)
    set("Sea/Boat fly", true)
    local p0 = boat:GetPivot().Position
    SIM.keys[Enum.KeyCode.W] = true
    SIM.run(2)
    SIM.keys[Enum.KeyCode.W] = nil
    local p1 = boat:GetPivot().Position
    local moved = (p1 - p0).Magnitude
    check("W: boat flies forward where the camera looks", moved > 250 and moved < 330 and p1.Z < p0.Z, string.format("%.0f studs in 2 s at 150", moved))
    check("the boat's float mover is off while it flies", float.MaxForce.Magnitude == 0, tostring(float.MaxForce))
    check("you stay on the seat with the boat", (SIM.char.HumanoidRootPart.Position - seat.Position).Magnitude < 5,
        string.format("%.1f studs from the seat", (SIM.char.HumanoidRootPart.Position - seat.Position).Magnitude))
    SIM.keys[Enum.KeyCode.E] = true
    SIM.run(1)
    SIM.keys[Enum.KeyCode.E] = nil
    local p2 = boat:GetPivot().Position
    check("E lifts the boat (Space would throw you out of the seat)", p2.Y > p1.Y + 100, string.format("%.0f -> %.0f", p1.Y, p2.Y))
    -- phones: on a seat Part (Blox Fruits boats, 9.2i) the joystick reaches Humanoid.MoveDirection; a real VehicleSeat's
    -- throttle is checked in t_seaflow.luau
    SIM.char.Humanoid.MoveDirection = Vector3.new(0, 0, -1)
    SIM.run(1)
    SIM.char.Humanoid.MoveDirection = Vector3.new(0, 0, 0)
    local p2b = boat:GetPivot().Position
    check("phone joystick (Humanoid.MoveDirection on a seat Part): the boat flies", (p2b - p2).Magnitude > 120 and p2b.Z < p2.Z, string.format("%.0f studs | %s", (p2b - p2).Magnitude, H.X.boatFlyStatus()))
    SIM.run(2)
    local p3 = boat:GetPivot().Position
    check("no input: the boat hovers in place", (p3 - p2b).Magnitude < 0.5, string.format("%.2f studs", (p3 - p2b).Magnitude))
    check("boat fly label", H.X.boatFlyStatus():find("hovering") ~= nil, H.X.boatFlyStatus())
    set("Sea/Keep flying forward (phones)", true)
    local p4 = boat:GetPivot().Position
    SIM.run(1)
    local p5 = boat:GetPivot().Position
    set("Sea/Keep flying forward (phones)", false)
    check("phones: \"Keep flying forward\" flies on where the camera looks with no input", (p5 - p4).Magnitude > 120 and p5.Z < p4.Z,
        string.format("%.0f studs | %s", (p5 - p4).Magnitude, H.X.boatFlyStatus()))
    set("Sea/Boat fly", false)
    check("boat fly off: the float mover is back", float.MaxForce.Magnitude > 1, tostring(float.MaxForce))
    SIM.stand()
    SIM.run(0.1)
    set("Sea/Boat fly", true)
    SIM.run(0.3)
    check("off the boat, none of yours: label says what is missing", H.X.boatFlyStatus():find("no boat") ~= nil, H.X.boatFlyStatus())
    set("Sea/Boat fly", false)

    say("\n== sea: buying, sitting, sailing")
    local place0 = game.PlaceId
    arena(0)
    SIM.rules.moveCheck = false
    for _, b in ipairs(workspace.Boats:GetChildren()) do b:Destroy() end
    SIM.stand()
    game.PlaceId = 85211729168715 -- Sea 1, one of the newer ids
    local before = #SIM.hubLog
    set("Sea/Auto sea event", true)
    SIM.run(1)
    set("Sea/Auto sea event", false)
    local warned = false
    for i = before + 1, #SIM.hubLog do if SIM.hubLog[i]:find("First Sea") then warned = true end end
    check("Sea 1 (new place id): auto sea event says there are no sea events here", warned)
    check("Sea 1: and buys nothing", #SIM.boatsBought == 0)
    -- 9.2n: from here on the boat way ("Sail the boat", the second choice now); flying there is in t_seafly9n.luau
    set("Sea/How to get there", "Sail the boat")
    -- Sea 3, a marine without a boat: fly to the dealer, buy the marine version, sit
    game.PlaceId = 7449423635
    local team = Instance.new("Team")
    team.Name = "Marines"
    game:GetService("Players").LocalPlayer.Team = team
    SIM.rules.teamBoats = true
    SIM.addBoatDealer(Vector3.new(-600, 10, 300))
    SIM.placePlayer(Vector3.new(0, 20, 0))
    set("Sea/Boat to buy", "PirateSloop")
    set("Sea/Auto sea event", true)
    local t0, sat, stolen = SIM.now, nil, false
    while SIM.now - t0 < 30 do
        SIM.run(0.5)
        -- another task takes the movement once on the way (9.2f lost the purchase then)
        if not stolen and SIM.now - t0 > 1 then stolen = true H.travelTo(CFrame.new(500, 60, 500)) end
        if SIM.seatOf() then sat = SIM.now - t0 break end -- 9.2i: seated on the seat Part (Sit and a weld)
    end
    check("no boat: flies to the dealer and buys (even after another task took the movement)", SIM.boatsBought[1] ~= nil, tostring(SIM.boatsBought[1]) .. " | " .. H.X.boatBuy.last)
    check("marine: buys the marine version of the chosen boat", SIM.boatsBought[1] == "MarineSloop", table.concat(SIM.boatAnswers, ", "))
    check("then sits on its own boat", sat ~= nil and H.X.ownBoat() ~= nil, sat and string.format("seated after %.1f s", sat) or ("not seated | " .. H.X.seaStatus()))
    local own = H.X.ownBoat()
    local oseat = own and H.X.boatSeatOf(own)
    local zone = H.Config.SeaEvent.Zones[H.State.seaZone] -- 9.2k: Lv 6 by default
    local sp0 = oseat and oseat.Position
    SIM.run(3)
    local sp1 = oseat and oseat.Position
    local gain = sp0 and ((Vector3.new(zone.X, 0, zone.Z) - Vector3.new(sp0.X, 0, sp0.Z)).Magnitude - (Vector3.new(zone.X, 0, zone.Z) - Vector3.new(sp1.X, 0, sp1.Z)).Magnitude) or 0
    say("  info  " .. H.X.seaStatus())
    check("seated, nothing in sight: sails the boat to the chosen danger zone (" .. H.State.seaZone .. ") at sail speed", gain > 700 and gain < 1000, string.format("%.0f studs closer in 3 s at 300", gain))
    check("boat parts lose collision while sailing", own ~= nil and (function()
        for _, d in ipairs(own:GetDescendants()) do if d:IsA("BasePart") and d.CanCollide then return false end end
        return true
    end)())

    say("\n== sea: fights")
    if not oseat then
        check("sea fights need the bought boat from above", false)
        set("Sea/Auto sea event", false)
        set("Sea/How to get there", "Fly me there (no boat)")
        game.PlaceId = place0
        return
    end
    local hrp = SIM.char.HumanoidRootPart
    -- a shark next to the boat
    local shark = SIM.spawnMob("Shark", oseat.Position + Vector3.new(0, -2, 40), 1e5, { moves = false, respawn = false })
    set("Farm/Hit storm", true)
    local hp0 = shark.Humanoid.Health
    local stood, hit, fought = false, false, false
    for _ = 1, 50 do
        SIM.run(0.1)
        if not SIM.seatOf() then stood = true end
        local hm = shark:FindFirstChildOfClass("Humanoid")
        if not shark.Parent or not hm or hm.Health < hp0 then hit = true end
        if H.X.seaStatus():find("fighting Shark") then fought = true end
        if stood and hit and fought then break end
    end
    check("a sea mob shows up: you stand up from the seat to fight it", stood and fought, H.X.seaStatus())
    check("and it gets hit", hit, string.format("%.0f -> %s", hp0, tostring(shark:FindFirstChildOfClass("Humanoid") and shark:FindFirstChildOfClass("Humanoid").Health)))
    shark:Destroy()
    set("Farm/Hit storm", false)
    -- a sea beast: hover over the water above it, skills aimed at it
    local beasts = workspace:FindFirstChild("SeaBeasts") or Instance.new("Folder")
    beasts.Name = "SeaBeasts"
    beasts.Parent = workspace
    local beast = Instance.new("Model")
    beast.Name = "SeaBeast1"
    local broot = Instance.new("Part")
    broot.Name = "HumanoidRootPart"
    broot.CFrame = CFrame.new(oseat.Position + Vector3.new(150, -20, 0))
    broot.Parent = beast
    local bhp = Instance.new("NumberValue")
    bhp.Name = "Health"
    bhp.Value = 1000
    bhp.Parent = beast
    beast.Parent = beasts
    local k0 = #SIM.keyEvents
    SIM.run(6)
    local me = hrp.Parent and SIM.char.HumanoidRootPart.Position
    local presses, keys = 0, {}
    for i = k0 + 1, #SIM.keyEvents do
        local e = SIM.keyEvents[i]
        if e.down then presses = presses + 1 keys[#keys + 1] = tostring(e.key):gsub("Enum.KeyCode.", "") end
    end
    check("sea beast: hovers over the water above it", me and math.abs(me.Y - 200) < 10 and (Vector3.new(me.X, 0, me.Z) - Vector3.new(broot.Position.X, 0, broot.Position.Z)).Magnitude < 10,
        me and tostring(me) or "?")
    check("sea beast: skills are pressed", presses >= 3, presses .. " presses: " .. table.concat(keys, " "))
    check("sea beast: the skill aim points at it", H.X.aim.pos and (H.X.aim.pos - broot.Position).Magnitude < 1, tostring(H.X.aim.pos))
    bhp.Value = 0
    SIM.run(0.6)
    beast:Destroy()
    -- an enemy boat: stand at its Engine, vihieufarm's spot. 9.2n: that spot is under the water; with "Stay above the sea"
    -- on (the default) the hub stands as far over the boat, with it off at the old spot
    local eb = Instance.new("Model")
    eb.Name = "FishBoat"
    local engine = Instance.new("Part")
    engine.Name = "Engine"
    engine.CFrame = CFrame.new(oseat.Position + Vector3.new(-120, 0, 60))
    engine.Parent = eb
    local ebSeat = Instance.new("VehicleSeat")
    ebSeat.CFrame = engine.CFrame
    ebSeat.Parent = eb
    local ebhp = Instance.new("NumberValue")
    ebhp.Name = "Health"
    ebhp.Value = 3000
    ebhp.Parent = eb
    eb.Parent = workspace.Enemies
    SIM.run(4)
    local off, safe0 = H.Config.SeaEvent.BoatOffset.FishBoat, H.State.waterSafe
    for _, safe in ipairs({ true, false }) do
        H.State.waterSafe = safe
        SIM.run(2)
        local want = (engine.CFrame * CFrame.new(off.X, safe and -off.Y or off.Y, off.Z)).Position
        me = SIM.char.HumanoidRootPart.Position
        check("enemy boat (FishBoat): stands " .. (safe and "over its Engine, out of the water (Stay above the sea on)" or "at vihieufarm's Engine spot (Stay above the sea off)"),
            (me - want).Magnitude < 10 and (not safe or me.Y > 5), string.format("%.1f studs off, Y %.0f | %s", (me - want).Magnitude, me.Y, H.X.seaStatus()))
    end
    H.State.waterSafe = safe0
    eb:Destroy()
    SIM.run(4)
    check("nothing left: back on your boat", SIM.seatOf() == oseat, H.X.seaStatus())
    set("Sea/Auto sea event", false)
    set("Sea/How to get there", "Fly me there (no boat)")
    -- the aim rewrite itself (the sim has no namecall hook, so the hook's function is called directly)
    do
        local tool = SIM.tools.combat
        SIM.char.Humanoid:EquipTool(tool)
        local re = Instance.new("RemoteEvent")
        re.Name = "RemoteEvent"
        re.Parent = tool
        H.X.aim.pos = Vector3.new(1, 2, 3)
        local a1 = table.pack(Vector3.new(9, 9, 9), "x")
        local a2 = table.pack("TAP", Vector3.new(9, 9, 9))
        local a3 = table.pack(true)
        local ok1, ok2, ok3 = H.X.aimArgs(re, a1), H.X.aimArgs(re, a2), H.X.aimArgs(re, a3)
        check("skill aim: the position in the held tool's skill call becomes the target's", ok1 and a1[1] == Vector3.new(1, 2, 3) and a1[2] == "x")
        check("skill aim: \"TAP\" calls get it in the second place", ok2 and a2[2] == Vector3.new(1, 2, 3))
        check("skill aim: calls without a position are left alone", not ok3 and a3[1] == true)
        re:Destroy()
        H.X.aim.pos = nil
    end
    SIM.stand()
    local before2 = #SIM.hubLog
    H.X.seaDiagnose()
    local diag = 0
    for i = before2 + 1, #SIM.hubLog do if SIM.hubLog[i]:find("%[sea%]") then diag = diag + 1 end end
    check("Sea diagnose writes its report", diag >= 8, diag .. " lines")
    game:GetService("Players").LocalPlayer.Team = nil
    SIM.rules.teamBoats = false
    game.PlaceId = place0

    say("\n== bring every kind of mob")
    arena(0)
    SIM.rules.clientOwnable = true
    local mA = SIM.spawnMob("Bandit", Vector3.new(0, 10, 0), 1e7, { moves = false, respawn = false })
    local mB = SIM.spawnMob("Monkey", Vector3.new(90, 10, 0), 1e7, { moves = false, respawn = false })
    SIM.placePlayer(Vector3.new(0, 30, 10))
    set("Farm/Bring mobs", true)
    set("Farm/Bring every kind of mob", false)
    set("Farm/Auto farm nearest (any mob)", true)
    SIM.run(2)
    local apart = (mB.HumanoidRootPart.Position - mA.HumanoidRootPart.Position).Magnitude
    set("Farm/Bring every kind of mob", true)
    SIM.run(2)
    local together = (mB.HumanoidRootPart.Position - mA.HumanoidRootPart.Position).Magnitude
    set("Farm/Auto farm nearest (any mob)", false)
    set("Farm/Bring every kind of mob", false)
    set("Farm/Bring mobs", false)
    check("bring mobs alone leaves the other kind where it is", apart > 60, string.format("%.0f studs apart", apart))
    check("bring every kind of mob pulls the other kind onto the target too", together < 5, string.format("%.1f studs apart", together))
    SIM.clearMobs()

    say("\n== mirage island hunt")
    game.PlaceId = 7449423635
    arena(0)
    local isl = Instance.new("Model")
    isl.Name = "MysticIsland"
    local top = Instance.new("Part")
    top.Name = "Top"
    top.CFrame = CFrame.new(3000, 400, -2000)
    top.Parent = isl
    local hops0 = SIM.teleports or 0
    set("Islands/Island hunter (hop servers until found)", true)
    SIM.run(3)
    check("no Mirage here: the hunter keeps looking (or hops)", H.State.isleHunt == true)
    isl.Parent = workspace.Map
    SIM.run(3)
    check("Mirage Island (workspace.Map.MysticIsland) found: hunter stops", H.State.isleHunt == false and H.X.isle.mirage ~= nil)
    check("and flies to it", H.State.goal ~= nil and H.State.goal.key == "travel", tostring(H.State.goal and H.State.goal.key))
    H.clearGoal()
    isl:Destroy()
    say(string.format("  info  server hops asked during the hunt: %d", (SIM.teleports or 0) - hops0))
    game.PlaceId = place0

    check("new features raised no thread errors", #threadErrors(m0) == 0, threadErrors(m0)[1])
end
