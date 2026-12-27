-- 9.2i sea checks: boats whose driver seat is a Part named VehicleSeat (the real game, the user's Sea diagnose), and
-- Sea > Start (one tap) with "Sail the boat" picked (9.2n: flying is the default): no boat > buy > board > sail > fight > stop
SIM.extraTests = SIM.extraTests or {}
table.insert(SIM.extraTests, { name = "sea 9.2i seat Parts and Start", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State, Sea = H.X, H.State, H.Sea
    local lp = game:GetService("Players").LocalPlayer
    local cam = workspace.CurrentCamera
    local place0, team0, boatName0 = game.PlaceId, lp.Team, State.seaBoatName
    local START = "Sea/Start: fly to the sea events and fight (one tap)"
    local function clearBoats()
        for _, b in ipairs(workspace:FindFirstChild("Boats") and workspace.Boats:GetChildren() or {}) do b:Destroy() end
    end
    local function errLines(mark)
        local out = {}
        for i = mark + 1, #SIM.hubLog do
            local l = SIM.hubLog[i]
            if type(l) == "string" and (l:find("^%[err%]") or l:find("not a valid member", 1, true)) then out[#out + 1] = l end
        end
        return out
    end
    local function flat(v) return Vector3.new(v.X, 0, v.Z) end

    arena(0)
    SIM.rules.moveCheck = false
    game.PlaceId = 7449423635 -- Sea 3
    clearBoats()
    SIM.stand()
    local hrp = SIM.char.HumanoidRootPart

    -- 1. a seat Part, as on every boat in the user's server: no Occupant, no SeatPart, and nothing errs on it
    local mark = #SIM.hubLog
    local b, seat = SIM.spawnBoat(Vector3.new(800, 2, 800))
    local owner = Instance.new("ObjectValue") -- the user's boats: Owner is an ObjectValue
    owner.Name = "Owner"
    owner.Value = lp
    owner.Parent = b
    check("seat Part: the sim's driver seat is a Part named VehicleSeat and reading Occupant from it errs as in the game",
        seat.ClassName == "Part" and seat.Name == "VehicleSeat" and not pcall(function() return seat.Occupant end))
    SIM.rules.touchSeats = false
    SIM.placePlayer(seat.Position + Vector3.new(0, 2, 0))
    SIM.char.Humanoid.Sit = true
    local sp1, sb1, how1 = X.seatedOn()
    SIM.char.Humanoid.Sit = false
    local sp2 = X.seatedOn()
    SIM.rules.touchSeats = true
    check("seat Part: Humanoid.Sit next to it counts as seated, standing there does not", sp1 == seat and sb1 == b and how1 == "Sit" and sp2 == nil,
        tostring(how1) .. " / " .. tostring(sp2))
    SIM.placePlayer(Vector3.new(800, 30, 760))
    SIM.run(0.2)
    X.sit.t = 0
    local t0, sat = SIM.now, false
    while SIM.now - t0 < 6 do
        if X.sitOnBoat(b) then sat = true break end
        SIM.run(0.1)
    end
    local sp3, _, how3 = X.seatedOn()
    check("seat Part: boarding stands you on it, the game's touch seats you (Sit + weld), and that counts as seated",
        sat and sp3 == seat and how3 == "weld" and SIM.char.Humanoid.SeatPart == nil and SIM.char.Humanoid.Sit == true,
        string.format("%s by %s after %.1f s | %s", tostring(sp3), tostring(how3), SIM.now - t0, tostring(X.sit.state)))
    check("seat Part: the boat counts as yours (ObjectValue Owner)", X.myBoat() == b)
    cam.CFrame = CFrame.lookAt(Vector3.new(800, 20, 830), Vector3.new(800, 20, 700))
    set("Sea/Boat fly", true)
    local q0 = b:GetPivot().Position
    SIM.keys[Enum.KeyCode.W] = true
    SIM.run(1)
    SIM.keys[Enum.KeyCode.W] = nil
    local q1 = b:GetPivot().Position
    set("Sea/Boat fly", false)
    check("seat Part: Boat fly flies the boat and you stay with it", (q1 - q0).Magnitude > 80 and (hrp.Position - seat.Position).Magnitude < 5,
        string.format("%.0f studs | %s", (q1 - q0).Magnitude, X.boatFlyStatus()))
    set("Sea/Boat speed multiplier", true)
    set("Sea/Auto drive", true)
    SIM.run(1)
    local q2 = b:GetPivot().Position
    set("Sea/Auto drive", false)
    set("Sea/Boat speed multiplier", false)
    check("seat Part: Auto drive (Sail) and the speed multiplier move the boat", (flat(q2) - flat(q1)).Magnitude > 50, string.format("%.0f studs", (flat(q2) - flat(q1)).Magnitude))
    X.seaDiagnose()
    local lines = {}
    X.seaProbe(function(kind, text) lines[#lines + 1] = kind .. "  " .. text end)
    local probe = table.concat(lines, "\n")
    check("seat Part: the diagnose names the seat Part and how you sit", probe:find("seated on: Workspace.Boats.PirateSloop.VehicleSeat (Part, by weld)", 1, true) ~= nil,
        probe:match("[^\n]*seated on[^\n]*"))
    local errs = errLines(mark)
    check("seat Part: no [err] or 'not a valid member' lines from boat fly, Auto drive, the multiplier, the diagnose", #errs == 0, errs[1])
    SIM.stand()
    clearBoats()

    -- 2. a real VehicleSeat still works the old way: its throttle (the phone joystick) flies the boat
    local rb, rseat = SIM.spawnBoat(Vector3.new(1200, 2, 1200), { realSeat = true })
    SIM.sit(rseat)
    cam.CFrame = CFrame.lookAt(Vector3.new(1200, 20, 1230), Vector3.new(1200, 20, 1100))
    set("Sea/Boat fly", true)
    local r0 = rb:GetPivot().Position
    rseat.ThrottleFloat = 1
    SIM.run(1)
    rseat.ThrottleFloat = 0
    local r1 = rb:GetPivot().Position
    set("Sea/Boat fly", false)
    check("a real VehicleSeat: its throttle (phone joystick) still flies the boat", (r1 - r0).Magnitude > 80, string.format("%.0f studs | %s", (r1 - r0).Magnitude, X.boatFlyStatus()))
    SIM.stand()
    clearBoats()

    -- 3. Auto drive with no boat: the purchase flight goes on (9.2h stopped it at once: it checked Auto sea event only)
    local team = Instance.new("Team")
    team.Name = "Marines"
    lp.Team = team
    SIM.rules.teamBoats = true
    SIM.addBoatDealer(Vector3.new(-600, 10, 300))
    State.seaBoatName = "PirateSloop"
    local B = X.boatBuy
    B.t, B.pauseUntil, B.fails, B.adopted = -1e9, 0, 0, nil
    SIM.placePlayer(Vector3.new(0, 20, 0))
    set("Sea/Auto drive", true)
    SIM.run(2)
    local flying, last = B.busy, tostring(B.last)
    set("Sea/Auto drive", false)
    SIM.run(1)
    check("Auto drive, no boat: flies to the dealer to buy one and stops when switched off", flying and last:find("^flying to") ~= nil and not B.busy,
        last .. " -> " .. tostring(B.last))

    set("Sea/How to get there", "Sail the boat")
    -- 4. Start, no boat: step 2 buys at the dealer, step 3 boards, step 4 sails; then a shark; then off
    clearBoats()
    B.t, B.pauseUntil, B.fails, B.adopted = -1e9, 0, 0, nil
    SIM.placePlayer(Vector3.new(0, 20, 0))
    local n0 = #SIM.boatsBought
    mark = #SIM.hubLog
    set(START, true)
    check("Start: on, with Auto sea event's engine under it", State.seaStart == true and State.seaAuto == true and reg("Sea/Auto sea event").obj.Get() == true)
    local steps, buyText = {}, nil
    t0 = SIM.now
    while SIM.now - t0 < 40 do
        SIM.run(0.2)
        local st = X.seaFlow.step
        if st > 0 and steps[#steps] ~= st then steps[#steps + 1] = st end
        local txt = X.seaFlowStatus()
        if not buyText and txt:find("^Step 2 of 4: buying MarineSloop at Boat Dealer, %d+ studs") then buyText = txt end
        if st == 4 and SIM.seatOf() and Sea.sailTo then break end
    end
    local bought = SIM.boatsBought[#SIM.boatsBought]
    check("Start, no boat: step 2 flies to the dealer and buys your team's boat, once", #SIM.boatsBought == n0 + 1 and bought == "MarineSloop",
        tostring(bought) .. " | " .. tostring(B.last))
    check("Start: the status line says the step, the boat, the dealer and the distance", buyText ~= nil, tostring(buyText))
    local own = X.myBoat()
    local oseat = own and X.boatSeatOf(own)
    local order = table.concat(steps, ",")
    check("Start: then boards the boat it bought (seat Part) and sails: steps in order", (order == "2,3,4" or order == "2,4") and oseat ~= nil and SIM.seatOf() == oseat,
        order .. " | " .. X.seaFlowStatus())
    local z = H.Config.SeaEvent.Zones[State.seaZone]
    local function toZone() return oseat and (flat(z) - flat(oseat.Position)).Magnitude or 0 end
    local d0 = toZone()
    SIM.run(2)
    local d1 = toZone()
    check("Start step 4: sails your boat toward the danger zone", d0 - d1 > 300 and X.seaFlowStatus():find("^Step 4 of 4: sailing to danger zone") ~= nil,
        string.format("%.0f studs closer in 2 s | %s", d0 - d1, X.seaFlowStatus()))
    set("Farm/Hit storm", true)
    local shark = SIM.spawnMob("Shark", oseat.Position + Vector3.new(0, -2, 40), 1e5, { moves = false, respawn = false })
    local hp0 = shark.Humanoid.Health
    local fought, stood, hit = false, false, false
    for _ = 1, 50 do
        SIM.run(0.1)
        if not SIM.seatOf() then stood = true end
        if X.seaFlowStatus():find("^Step 4 of 4: fighting Shark") then fought = true end
        local hm = shark:FindFirstChildOfClass("Humanoid")
        if not shark.Parent or not hm or hm.Health < hp0 then hit = true end
        if fought and stood and hit then break end
    end
    check("Start step 4: a shark shows up, you stand up and fight it (fight toggles on)", fought and stood and hit, X.seaFlowStatus())
    shark:Destroy()
    set("Farm/Hit storm", false)
    t0 = SIM.now
    while SIM.now - t0 < 8 and SIM.seatOf() ~= oseat do SIM.run(0.25) end
    check("Start: once it is gone, back on your boat", SIM.seatOf() == oseat, X.seaFlowStatus())
    set(START, false)
    SIM.run(0.5)
    local p0 = flat(hrp.Position)
    SIM.run(1)
    local solid = true
    for _, d in ipairs(own:GetDescendants()) do if d:IsA("BasePart") and not d.CanCollide then solid = false end end
    check("Start off: engine, flow, goals and sailing stop; boat collisions are back; Auto sea event shows off",
        not State.seaStart and not State.seaAuto and State.goal == nil and solid and (flat(hrp.Position) - p0).Magnitude < 1
            and reg("Sea/Auto sea event").obj.Get() == false and X.seaFlowStatus():find("^Off %(stopped at step 4 of 4%)") ~= nil,
        X.seaFlowStatus() .. " | goal " .. tostring(State.goal and State.goal.key))
    local errs2 = errLines(mark)
    check("Start: no [err] lines on the way", #errs2 == 0, errs2[1])

    -- 5. Start with a boat already yours: nothing is bought, it goes to the boat and boards it
    SIM.stand()
    SIM.placePlayer(oseat.Position + Vector3.new(400, 40, 0))
    n0 = #SIM.boatsBought
    set(START, true)
    t0 = SIM.now
    while SIM.now - t0 < 15 and not (X.seaFlow.step == 4 and SIM.seatOf() == oseat) do SIM.run(0.25) end
    check("Start with a boat: no purchase, flies to your boat and boards it", #SIM.boatsBought == n0 and SIM.seatOf() == oseat and X.seaFlow.step == 4, X.seaFlowStatus())
    -- another driver takes the wheel: Start stops too
    if X.takeWheel then X.takeWheel("gifts") end
    SIM.run(0.5)
    check("Start: another driver (Christmas gifts) switches Start off", not State.seaStart and not State.seaAuto and reg(START).obj.Get() == false)

    -- 6. Start off on the way to the dealer: the flight stops and nothing is bought
    SIM.stand()
    clearBoats()
    B.adopted = nil
    SIM.placePlayer(Vector3.new(0, 20, 0))
    n0 = #SIM.boatsBought
    set(START, true)
    t0 = SIM.now
    while SIM.now - t0 < 5 and not B.busy do SIM.run(0.1) end
    SIM.run(0.5)
    set(START, false)
    SIM.run(1)
    local p1 = flat(hrp.Position)
    SIM.run(1)
    check("Start off on the way to the dealer: the flight stops, nothing is bought", not B.busy and #SIM.boatsBought == n0 and (flat(hrp.Position) - p1).Magnitude < 5,
        tostring(B.last))

    -- put the world back
    set("Sea/How to get there", "Fly me there (no boat)")
    SIM.stand()
    clearBoats()
    B.t, B.pauseUntil, B.fails, B.adopted = -1e9, 0, 0, nil
    SIM.rules.teamBoats = false
    game.PlaceId, lp.Team, State.seaBoatName = place0, team0, boatName0
end })
