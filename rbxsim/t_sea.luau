-- 9.2h sea checks: whose boat it is, purchases, seats, skill aim without a hook, one driver at a time, unload, self test
SIM.extraTests = SIM.extraTests or {}
table.insert(SIM.extraTests, { name = "sea 9.2h", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State = H.X, H.State
    local D = SIM.D
    local lp = game:GetService("Players").LocalPlayer
    local cam = workspace.CurrentCamera
    local place0, team0, boatName0 = game.PlaceId, lp.Team, State.seaBoatName
    local commF0, move0 = SIM.commF, SIM.methods.SendMouseMoveEvent
    local function boats()
        local f = workspace:FindFirstChild("Boats")
        if not f then
            f = Instance.new("Folder")
            f.Name = "Boats"
            f.Parent = workspace
        end
        return f
    end
    local function clearBoats()
        for _, b in ipairs(workspace:FindFirstChild("Boats") and workspace.Boats:GetChildren() or {}) do b:Destroy() end
    end
    local function stand()
        local h = SIM.char.Humanoid
        local s = D(h).seatPart
        if s then D(s).occupant = nil end
        D(h).seatPart = nil
    end
    local function angle(a, b) return math.deg(math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1))) end
    local function owned(pos, value, class)
        local b, seat = SIM.spawnBoat(pos)
        local o = Instance.new(class or "StringValue")
        o.Name = "Owner"
        o.Value = value
        o.Parent = b
        return b, seat
    end

    arena(0)
    SIM.rules.moveCheck = false
    game.PlaceId = 7449423635 -- Sea 3, as in features.luau
    lp.Team = nil -- one boat name per purchase (no Marine/Pirate swap), so a failed purchase costs one 6 s wait
    clearBoats()
    stand()

    -- 1. Owner formats
    local b1, s1 = owned(Vector3.new(300, 2, 300), lp.UserId, "IntValue")
    local mb, how = X.myBoat()
    check("sea: a boat whose Owner IntValue is your UserId is yours", mb == b1 and how == "owner", tostring(mb) .. " by " .. tostring(how))
    -- the driver's seat, not a passenger seat found first by a deep search
    local b2 = Instance.new("Model")
    b2.Name = "TwoSeats"
    local deck = Instance.new("Folder")
    deck.Name = "Deck"
    deck.Parent = b2
    local passenger = Instance.new("VehicleSeat")
    passenger.Name = "PassengerSeat"
    passenger.Parent = deck
    local driver = Instance.new("VehicleSeat")
    driver.Name = "VehicleSeat"
    driver.Parent = b2
    b2.Parent = workspace
    check("sea: the boat's own VehicleSeat child is the driver seat", X.boatSeatOf(b2) == driver, tostring(X.boatSeatOf(b2) and X.boatSeatOf(b2):GetFullName()))
    b2:Destroy()

    -- 2. seats
    local pseat = Instance.new("Seat")
    pseat.Name = "Seat"
    pseat.CFrame = CFrame.new(300, 4, 310)
    pseat.Parent = b1
    X.sit.t = 0
    SIM.sit(pseat)
    local p1 = b1:GetPivot().Position
    local r1 = X.sitOnBoat(b1)
    SIM.run(2)
    check("sea: on a passenger seat of your boat you count as seated (9.2g teleported you every 1.5 s)",
        r1 == true and SIM.char.Humanoid.SeatPart == pseat and (b1:GetPivot().Position - p1).Magnitude < 1, tostring(r1))
    stand()
    local b3, s3 = owned(Vector3.new(500, 2, 500), "SomeoneElse")
    b3.Name = "OtherBoat"
    SIM.sit(s3)
    local p3 = b3:GetPivot().Position
    X.sit.t = 0
    local r3 = X.sitOnBoat(b1)
    SIM.run(0.4)
    check("sea: in someone else's boat it stands up first instead of carrying that boat off",
        r3 == false and SIM.char.Humanoid.SeatPart ~= s3 and (b3:GetPivot().Position - p3).Magnitude < 1,
        tostring(r3) .. " | seat " .. tostring(SIM.char.Humanoid.SeatPart))
    local t0, sat = SIM.now, false
    while SIM.now - t0 < 8 do
        if X.sitOnBoat(b1) then sat = true break end
        SIM.run(0.25)
    end
    check("sea: then it boards your own boat", sat and SIM.char.Humanoid.SeatPart ~= nil and SIM.char.Humanoid.SeatPart:IsDescendantOf(b1),
        tostring(SIM.char.Humanoid.SeatPart and SIM.char.Humanoid.SeatPart:GetFullName()))
    b3:Destroy()

    -- 3. purchases: a new boat whose Owner value is in a format the hub does not know is taken, not bought again
    stand()
    clearBoats()
    State.seaBoatName = "PirateSloop"
    SIM.addBoatDealer(Vector3.new(-600, 10, 300))
    SIM.placePlayer(Vector3.new(-590, 14, 300))
    SIM.commF = function(cmd, ...)
        local r = commF0(cmd, ...)
        if cmd == "BuyBoat" and r then
            for _, b in ipairs(boats():GetChildren()) do
                local o = b:FindFirstChild("Owner")
                if o and o.Value == lp.Name then o.Value = "plr:" .. lp.Name .. ":1" end
            end
        end
        return r
    end
    local n0 = #SIM.boatsBought
    local B = X.boatBuy
    B.t, B.pauseUntil, B.fails, B.adopted = 0, 0, 0, nil
    X.getBoat(true)
    t0 = SIM.now
    SIM.run(0.3)
    while B.busy and SIM.now - t0 < 20 do SIM.run(0.25) end
    local mb2, how2 = X.myBoat()
    check("sea: a new boat by the dealer whose Owner does not name you is used as yours", mb2 ~= nil and how2 == "bought" and #SIM.boatsBought == n0 + 1,
        tostring(mb2) .. " by " .. tostring(how2) .. " | " .. tostring(B.last))
    B.t = 0
    X.getBoat(false)
    SIM.run(0.5)
    check("sea: and no second boat is bought", #SIM.boatsBought == n0 + 1 and not B.busy, #SIM.boatsBought - n0 .. " bought")
    -- failed purchases: the third failure in a row pauses automatic buying; a forced purchase still tries
    clearBoats()
    B.adopted = nil
    SIM.commF = function(cmd, ...)
        if cmd == "BuyBoat" then return false end
        return commF0(cmd, ...)
    end
    B.t, B.fails, B.pauseUntil = 0, 2, 0
    local logMark = #SIM.hubLog
    X.getBoat(true)
    t0 = SIM.now
    SIM.run(0.3)
    while B.busy and SIM.now - t0 < 15 do SIM.run(0.25) end
    local pausedFor = (B.pauseUntil or 0) - os.clock()
    B.t = 0
    X.getBoat(false)
    local autoTried = B.busy
    X.getBoat(true)
    local forced = B.busy
    t0 = SIM.now
    while B.busy and SIM.now - t0 < 15 do SIM.run(0.25) end
    check("sea: after 3 failed purchases in a row automatic buying waits, Buy boat now still tries",
        pausedFor > 200 and not autoTried and forced, string.format("paused %.0f s | auto %s | forced %s | %s", pausedFor, tostring(autoTried), tostring(forced), tostring(B.last)))
    B.pauseUntil, B.fails = 0, 0
    SIM.commF = commF0
    -- these two purchases fail on purpose: their [err] "No boat" notes are expected, every other [err] line still counts
    local expected, other = 0, nil
    for i = logMark + 1, #SIM.hubLog do
        local l = SIM.hubLog[i]
        if type(l) == "string" and l:find("^%[err%]") then
            if l:find("No boat:", 1, true) then
                expected = expected + 1
                SIM.hubLog[i] = "[expected by t_sea] " .. l
            else
                other = other or l
            end
        end
    end
    check("sea: each failed purchase says so once, nothing else errs", expected == 2 and other == nil, expected .. " note(s); other: " .. tostring(other))
    -- switching Auto sea event off on the way to the dealer stops the flight
    SIM.placePlayer(Vector3.new(0, 20, 0))
    B.t = 0
    State.seaAuto = true
    X.getBoat(false)
    SIM.run(0.5)
    State.seaAuto = false
    SIM.run(1)
    local hrp = SIM.char.HumanoidRootPart
    local function flat(v) return Vector3.new(v.X, 0, v.Z) end
    local p0 = flat(hrp.Position)
    SIM.run(1)
    local moved = (flat(hrp.Position) - p0).Magnitude
    check("sea: Auto sea event off stops the flight to the dealer", not B.busy and moved < 5 and not (State.goal and State.goal.key == "boatdealer"),
        tostring(B.last) .. string.format(" | moved %.0f", moved))

    -- 4. skill aim without a hook: camera and cursor on the sea beast, camera back once it is gone
    clearBoats()
    stand()
    local b4, s4 = owned(Vector3.new(2000, 2, 2000), lp.Name)
    SIM.sit(s4)
    cam.CFrame = CFrame.lookAt(Vector3.new(2000, 30, 2040), Vector3.new(2000, 10, 1900))
    local look0 = cam.CFrame.LookVector
    local moves, worst, worstCam = 0, 0, 0
    local f = 360 / math.tan(math.rad(35))
    SIM.methods.SendMouseMoveEvent = function(_, x, y)
        moves = moves + 1
        local cf = cam.CFrame
        local target = X.aim.pos
        if target then
            local v = cam:WorldToViewportPoint(target)
            worst = math.max(worst, (Vector2.new(v.X, v.Y) - Vector2.new(x, y)).Magnitude)
            worstCam = math.max(worstCam, angle(cf.LookVector, target - cf.Position))
        end
        -- the mouse ray through that pixel, inverse of the sim's WorldToViewportPoint
        local dir = cf:VectorToWorldSpace(Vector3.new((x - 640) / f, -(y - 360) / f, -1))
        rawset(SIM.mouse, "UnitRay", Ray.new(cf.Position, dir.Unit))
    end
    local folder = workspace:FindFirstChild("SeaBeasts") or Instance.new("Folder")
    folder.Name = "SeaBeasts"
    folder.Parent = workspace
    local beast = Instance.new("Model")
    beast.Name = "SeaBeast1"
    local broot = Instance.new("Part")
    broot.Name = "HumanoidRootPart"
    broot.CFrame = CFrame.new(2150, -20, 2000)
    broot.Parent = beast
    local bhp = Instance.new("NumberValue")
    bhp.Name = "Health"
    bhp.Value = 1000
    bhp.Parent = beast
    beast.Parent = folder
    local good0 = X.seaAim.good
    set("Sea/Auto sea beast", true)
    t0 = SIM.now
    while SIM.now - t0 < 8 and moves < 3 do SIM.run(0.25) end
    check("sea: without hookmetamethod the skills aim with camera + cursor", X.seaSk.way == "cursor" and moves >= 3, tostring(X.seaSk.way) .. ", " .. moves .. " cursor move(s)")
    check("sea: the cursor lands on the sea beast on screen", moves > 0 and worst < 2, string.format("%.1f px off at worst", worst))
    check("sea: the camera looks at it when the skill key goes down", moves > 0 and worstCam < 3, string.format("%.1f deg off at worst", worstCam))
    check("sea: the mouse ray check counts the hits", X.seaAim.good > good0, X.seaAim.last)
    bhp.Value = 0
    SIM.run(1.5)
    beast:Destroy()
    SIM.run(1)
    check("sea: the camera turns back once the target is gone", angle(cam.CFrame.LookVector, look0) < 1 and X.seaAim.saved == nil,
        string.format("%.1f deg from where it looked", angle(cam.CFrame.LookVector, look0)))
    set("Sea/Auto sea beast", false)

    -- 5. one driver at a time
    set("Sea/Auto sea event", true)
    set("Sea/Boat fly", true)
    check("sea: Boat fly switches Auto sea event off", State.boatFly == true and State.seaAuto == false and reg("Sea/Auto sea event").obj.Get() == false)
    set("Sea/Auto sea event", true)
    check("sea: Auto sea event switches Boat fly off", State.seaAuto == true and State.boatFly == false and reg("Sea/Boat fly").obj.Get() == false)
    if X.takeWheel then X.takeWheel("gifts") end
    SIM.run(0.1)
    check("sea: another driver (Christmas gifts) switches the sea off", State.seaAuto == false and reg("Sea/Auto sea event").obj.Get() == false)
    set("Sea/Auto sea event", false)
    set("Sea/Boat fly", false)

    -- 6. self test: read-only lines, then the live sail
    local lines, kinds, done = {}, {}, false
    local function report(kind, text)
        lines[#lines + 1] = kind .. "  " .. text
        kinds[kind] = (kinds[kind] or 0) + 1
    end
    local look1 = cam.CFrame.LookVector
    task.spawn(function() X.selfTest.sea(report, {}) done = true end)
    t0 = SIM.now
    while not done and SIM.now - t0 < 10 do SIM.run(0.1) end
    local text = table.concat(lines, "\n")
    check("sea self test: runs to its end with no fail lines", done and (kinds.fail or 0) == 0 and #lines >= 10, done and (#lines .. " lines, first fail: " .. tostring(text:match("fail  [^\n]*"))) or "did not finish")
    check("sea self test: names the aim way and the boat's Owner format", text:find("aim way: cursor", 1, true) ~= nil and text:find("Owner " .. lp.Name .. " (StringValue)", 1, true) ~= nil)
    check("sea self test: the aim test puts the camera back", angle(cam.CFrame.LookVector, look1) < 1)
    stand()
    lines, kinds, done = {}, {}, false
    task.spawn(function() X.selfTest.sea(report, { live = true }) done = true end)
    t0 = SIM.now
    while not done and SIM.now - t0 < 20 do SIM.run(0.25) end
    text = table.concat(lines, "\n")
    check("sea self test (live): sits on your boat and sails", done and text:find("pass  seated on", 1, true) ~= nil and text:find("pass  sailed", 1, true) ~= nil,
        tostring(text:match("[^\n]*sailed[^\n]*") or text:match("[^\n]*sit on[^\n]*")))
    SIM.realPrint("  info  " .. tostring(text:match("[^\n]*aim test[^\n]*")))

    -- 7. unload pieces: boat collisions and the camera come back (X.seaUnload runs once; armed again for the real unload)
    local hh = SIM.char.Humanoid
    if not (hh.SeatPart and hh.SeatPart:IsDescendantOf(b4)) then stand() SIM.sit(s4) end
    local last = os.clock()
    for _ = 1, 10 do
        SIM.run(1 / 30)
        X.sailMove(s4.Position + Vector3.new(0, 0, -300), 150, os.clock() - last)
        last = os.clock()
    end
    local function anySolid()
        for _, d in ipairs(b4:GetDescendants()) do if d:IsA("BasePart") and d.CanCollide then return true end end
        return false
    end
    local offWhileSailing = not anySolid()
    X.seaAim.saved = cam.CFrame
    cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + Vector3.new(1, -1, 0))
    X.seaUnload()
    check("sea unload: boat parts collide again and the camera turns back", offWhileSailing and anySolid() and X.seaAim.saved == nil and angle(cam.CFrame.LookVector, look1) < 1,
        "noclip while sailing " .. tostring(offWhileSailing) .. ", solid after " .. tostring(anySolid()))
    X.seaUnloaded = nil

    -- put the world back for the tests after this file
    SIM.methods.SendMouseMoveEvent = move0
    rawset(SIM.mouse, "UnitRay", nil)
    SIM.commF = commF0
    stand()
    clearBoats()
    game.PlaceId, lp.Team, State.seaBoatName = place0, team0, boatName0
end })
