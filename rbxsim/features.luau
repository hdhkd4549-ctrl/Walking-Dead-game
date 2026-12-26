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
    check("level 10 farms level 150 mobs", H.X.ocBoostLevel(10) == 150)
    check("level 9 is not boosted", H.X.ocBoostLevel(9) == nil)
    check("level 149 still boosted", H.X.ocBoostLevel(149) == 150)
    check("level 150 back to normal quests", H.X.ocBoostLevel(150) == nil)
    set("One Click/From level 10: farm the level 150 mobs", false)
    check("switch off: no boost", H.X.ocBoostLevel(50) == nil)
    set("One Click/From level 10: farm the level 150 mobs", true)
    oc.on = false
    check("no boost while One Click is off", H.X.ocBoostLevel(50) == nil)
    oc.on = wasOn

    say("\n== teleport and reset")
    arena(0)
    SIM.rules.moveCheck = false
    local target = SIM.islands[2].pos + Vector3.new(30, 5, 0) -- Sky Island, 5600 studs away
    local function trip(useReset)
        SIM.placePlayer(Vector3.new(0, 30, 0))
        set("Farm/Teleport and reset (islands)", useReset)
        H.X.tpr.cool = 0
        local done = false
        H.travelTo(CFrame.new(target), function() done = true end)
        local t0 = SIM.now
        while not done and SIM.now - t0 < 60 do SIM.step() end
        H.clearGoal()
        set("Farm/Teleport and reset (islands)", false)
        return done, SIM.now - t0
    end
    local deaths0 = SIM.deaths
    local okFly, tFly = trip(false)
    local okTp, tTp = trip(true)
    say(string.format("  info  5600 studs to Sky Island: flying %.1f s, teleport and reset %.1f s (%d deaths)", tFly, tTp, SIM.deaths - deaths0))
    check("teleport and reset arrives", okTp, string.format("%.1f s", tTp))
    check("teleport and reset is faster than flying 5600 studs", tTp < tFly, string.format("%.1f s vs %.1f s", tTp, tFly))
    check("exactly one death for one trip", SIM.deaths - deaths0 == 1, (SIM.deaths - deaths0) .. " deaths")
    -- where the game sends you home instead, the hub must notice and fly
    SIM.rules.respawnNear = false
    local okHome, tHome = trip(true)
    SIM.rules.respawnNear = true
    check("respawn at home: falls back to flying and still arrives", okHome, string.format("%.1f s, %d fails", tHome, H.X.tpr.fails))
    check("respawn at home: only one death, then no resets for a while", (H.X.tpr.cool or 0) - os.clock() > 200, tostring(H.X.tpr.last))
    -- a goal out at sea far from every island: never die over water
    do
        local d1 = SIM.deaths
        SIM.placePlayer(Vector3.new(0, 30, 0))
        set("Farm/Teleport and reset (islands)", true)
        H.X.tpr.cool = 0
        local fin = false
        H.travelTo(CFrame.new(6000, 30, 6000), function() fin = true end)
        SIM.run(3)
        H.clearGoal()
        set("Farm/Teleport and reset (islands)", false)
        local last = tostring(H.X.tpr.last)
        check("goal in open water: never dies over the water (only over an island on the way, or flies)", SIM.deaths == d1 or (last:find("Desert") ~= nil and not last:find("goal itself")), last)
    end
    -- goal over water next to an island: dies over the island's ground, not over the water
    do
        local d1 = SIM.deaths
        SIM.placePlayer(Vector3.new(0, 30, 0))
        set("Farm/Teleport and reset (islands)", true)
        H.X.tpr.cool = 0
        local fin = false
        local isl = SIM.islands[3].pos -- Desert
        H.travelTo(CFrame.new(isl + Vector3.new(700, 0, 0)), function() fin = true end)
        local t0 = SIM.now
        while not fin and SIM.now - t0 < 40 do SIM.step() end
        H.clearGoal()
        set("Farm/Teleport and reset (islands)", false)
        local me = SIM.char.HumanoidRootPart.Position
        check("goal by the water: one death over the island, then arrives", fin and SIM.deaths == d1 + 1, string.format("%s, %d deaths, %s", fin and "arrived" or "not arrived", SIM.deaths - d1, tostring(H.X.tpr.last)))
    end
    check("short trips never reset", (function()
        local d1 = SIM.deaths
        SIM.placePlayer(Vector3.new(0, 30, 0))
        set("Farm/Teleport and reset (islands)", true)
        H.X.tpr.cool = 0
        local done = false
        H.travelTo(CFrame.new(800, 30, 0), function() done = true end)
        for _ = 1, 600 do if done then break end SIM.step() end
        H.clearGoal()
        set("Farm/Teleport and reset (islands)", false)
        return done and SIM.deaths == d1
    end)())

    say("\n== boat fly")
    arena(0)
    local boat, seat = SIM.spawnBoat(Vector3.new(200, 2, 200))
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
    check("boat flies forward where the camera looks", moved > 250 and moved < 330 and p1.Z < p0.Z, string.format("%.0f studs in 2 s at 150", moved))
    SIM.keys[Enum.KeyCode.Space] = true
    SIM.run(1)
    SIM.keys[Enum.KeyCode.Space] = nil
    local p2 = boat:GetPivot().Position
    check("Space lifts the boat", p2.Y > p1.Y + 100, string.format("%.0f -> %.0f", p1.Y, p2.Y))
    SIM.run(2)
    local p3 = boat:GetPivot().Position
    check("no keys: the boat hovers in place", (p3 - p2).Magnitude < 0.5, string.format("%.2f studs", (p3 - p2).Magnitude))
    check("boat fly label", H.X.boatFlyStatus():find("hovering") ~= nil, H.X.boatFlyStatus())
    D = SIM.D
    D(SIM.char.Humanoid).seatPart = nil
    SIM.run(0.3)
    check("off the boat: label says what is missing", H.X.boatFlyStatus():find("no boat") ~= nil or H.X.boatFlyStatus():find("sit") ~= nil, H.X.boatFlyStatus())
    set("Sea/Boat fly", false)
    say("\n== sea tab: own boat, buying one, danger zone")
    local place0 = game.PlaceId
    arena(0)
    SIM.rules.moveCheck = false
    -- leave the boat from the boat-fly test behind as somebody else's
    for _, b in ipairs(workspace.Boats:GetChildren()) do b:Destroy() end
    local nb = SIM.D(SIM.char.Humanoid)
    nb.seatPart = nil
    game.PlaceId = 2753915549 -- Sea 1
    local before = #SIM.hubLog
    set("Sea/Auto sea event", true)
    SIM.run(1)
    set("Sea/Auto sea event", false)
    local warned = false
    for i = before + 1, #SIM.hubLog do if SIM.hubLog[i]:find("First Sea") then warned = true end end
    check("Sea 1: auto sea event says there are no sea events here", warned)
    -- Sea 3, no boat of yours: fly to the dealer, buy, sit
    game.PlaceId = 7449423635
    SIM.addBoatDealer(Vector3.new(-600, 10, 300))
    SIM.placePlayer(Vector3.new(0, 20, 0))
    set("Sea/Boat to buy", "PirateSloop")
    set("Sea/Auto drive", true)
    local t0, sat = SIM.now, nil
    while SIM.now - t0 < 25 do
        SIM.run(0.5)
        local h = SIM.char:FindFirstChildOfClass("Humanoid")
        if h and h.SeatPart then sat = SIM.now - t0 break end
    end
    check("no boat: flies to the dealer and buys the chosen boat", SIM.boatsBought[1] == "PirateSloop", tostring(SIM.boatsBought[1]) .. " | " .. H.X.boatBuy.last)
    check("then sits on its own boat", sat ~= nil and H.X.ownBoat() ~= nil, sat and string.format("seated after %.1f s", sat) or "not seated")
    set("Sea/Drive mode", "Danger zone")
    set("Sea/Danger zone (Sea 3)", "Lv 1")
    local own = H.X.ownBoat()
    local seat = own and own:FindFirstChildWhichIsA("VehicleSeat", true)
    local p0 = seat and seat.Position
    SIM.run(3)
    local p1 = seat and seat.Position
    local zone = H.Config and H.Config.SeaEvent and H.Config.SeaEvent.Zones["Lv 1"] or Vector3.new(-21998.375, 30, -682.3)
    -- the sim does not move loose parts by their velocity, so this checks what the hub asks of the boat
    local v = seat and seat.AssemblyLinearVelocity or Vector3.zero
    local want = p1 and Vector3.new(zone.X - p1.X, 0, zone.Z - p1.Z).Unit or Vector3.zero
    local flatV = Vector3.new(v.X, 0, v.Z)
    local dot = flatV.Magnitude > 1 and flatV.Unit:Dot(want) or -1
    check("danger zone mode steers and pushes the boat toward Lv 1", dot > 0.98 and flatV.Magnitude > 50, string.format("heading match %.3f, %.0f st/s", dot, flatV.Magnitude))
    set("Sea/Auto drive", false)
    SIM.D(SIM.char.Humanoid).seatPart = nil
    -- boat fly with your boat nearby but not seated: it seats you, then flies
    SIM.placePlayer(seat.Position + Vector3.new(40, 5, 0))
    set("Sea/Boat fly", true)
    SIM.run(0.5)
    local h = SIM.char:FindFirstChildOfClass("Humanoid")
    check("boat fly sits you on your own boat", h.SeatPart == seat, H.X.boatFlyStatus())
    SIM.keys[Enum.KeyCode.Space] = true
    local y0 = own:GetPivot().Position.Y
    SIM.run(1)
    SIM.keys[Enum.KeyCode.Space] = nil
    check("and then it flies", own:GetPivot().Position.Y > y0 + 100, string.format("%.0f -> %.0f", y0, own:GetPivot().Position.Y))
    set("Sea/Boat fly", false)
    SIM.D(SIM.char.Humanoid).seatPart = nil
    local before2 = #SIM.hubLog
    H.X.seaDiagnose()
    local diag = 0
    for i = before2 + 1, #SIM.hubLog do if SIM.hubLog[i]:find("%[sea%]") then diag = diag + 1 end end
    check("Sea diagnose writes its report", diag >= 6, diag .. " lines")
    game.PlaceId = place0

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
