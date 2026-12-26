-- rbxsim checks for the teleport area: water safety, anti snap-back, portals, teleport and reset (9.2h)
SIM.extraTests = SIM.extraTests or {}

local V3 = Vector3.new
local say = SIM.realPrint
local function root() return SIM.char and SIM.char:FindFirstChild("HumanoidRootPart") end
local function pos() local r = root() return r and r.Position end
local function hum() return SIM.char and SIM.char:FindFirstChildOfClass("Humanoid") end
-- the sim's own truth: water under a point (no island within 400 studs)
local function seaUnder(p)
    local r = SIM.raycast(p + V3(0, 1, 0), V3(0, -5000, 0))
    return not r or r.Material == Enum.Material.Water
end
local function flat(a, b) return V3(a.X - b.X, 0, a.Z - b.Z).Magnitude end
-- steps frame by frame until cond() or maxT s; each(p) sees every frame
local function runUntil(cond, maxT, each)
    local t0 = SIM.now
    while SIM.now - t0 < maxT do
        SIM.step()
        local p = pos()
        if each and p then each(p) end
        if cond() then return true, SIM.now - t0 end
    end
    return false, SIM.now - t0
end
local function reset(H)
    H.clearGoal()
    H.X.mv.hold, H.X.mv.hadGoal = nil, false
    H.X.rbEndTrip("test")
    H.X.rb.snaps, H.X.rb.pauseUntil = {}, 0
    H.State.speed, H.State.tpReset, H.State.waterSafe = 350, false, true
    SIM.rules.moveCheck, SIM.rules.maxSpeed = false, 420
    SIM.placePlayer(V3(0, 13, 0))
    SIM.run(0.3)
end

table.insert(SIM.extraTests, { name = "teleport: water safety", fn = function(H, reg, set, check, arena, threadErrors)
    local cfg = H.Config.WaterSafe
    SIM.rules.playerGravity = true
    reset(H)
    local desert = V3(1000, 13, 4400)

    -- 1. a trip across the sea between two islands at sea level
    SIM.inSea = 0
    local low, lowAt = math.huge, nil
    H.travelTo(CFrame.new(desert))
    local okA, tA = runUntil(function() return H.State.goal == nil end, 40, function(p)
        if seaUnder(p) and flat(p, desert) > cfg.NearDest and p.Y < low then low, lowAt = p.Y, p end
    end)
    local endA = pos()
    say(string.format("  info  Home -> Desert across the sea: %.1f s, lowest over open sea Y %.1f at %s, %d frames in the sea",
        tA, low, H.X.v3s(lowAt), SIM.inSea))
    check("a trip across the sea arrives", okA and endA and (endA - desert).Magnitude < 3, H.X.v3s(endA))
    check("a trip across the sea stays at least " .. cfg.Height .. " studs above it (2 studs slack)", low >= cfg.Height - 2, string.format("lowest Y %.1f", low))
    check("a trip across the sea never touches the water", SIM.inSea == 0, SIM.inSea .. " frames")

    -- 2. a goal at the sea surface with no land under it
    reset(H)
    SIM.inSea = 0
    local seaGoal = V3(2500, 0, 0)
    H.travelTo(CFrame.new(seaGoal))
    local okB = runUntil(function() return H.State.goal == nil end, 30)
    SIM.run(1)
    local endB = pos()
    check("a goal at the sea surface is reached above it, not in it", okB and endB and flat(endB, seaGoal) < 3 and endB.Y >= cfg.MinClear - 0.5 and SIM.inSea == 0,
        string.format("%s, %d frames in the sea", H.X.v3s(endB), SIM.inSea))
    check("the arrival over the sea holds you there (you do not sink)", H.X.mv.hold ~= nil and endB and endB.Y >= cfg.MinClear - 0.5, H.X.mv.status())

    -- 3. a goal cleared over the sea (a farm switched off, One Click stopped, Panic)
    reset(H)
    SIM.inSea = 0
    H.travelTo(CFrame.new(desert))
    runUntil(function() local p = pos() return p and seaUnder(p) and flat(p, V3(0, 0, 0)) > 900 end, 20)
    H.clearGoal()
    SIM.step()
    local y0 = pos().Y
    SIM.run(5)
    local p5 = pos()
    say(string.format("  info  goal cleared over the sea at Y %.1f: 5 s later Y %.1f, %d frames in the sea | %s", y0, p5.Y, SIM.inSea, H.X.mv.status()))
    check("a goal cleared over the sea leaves you floating, not in the sea", p5.Y >= y0 - 1 and SIM.inSea == 0 and H.X.mv.hold ~= nil,
        string.format("Y %.1f -> %.1f, %d frames in the sea", y0, p5.Y, SIM.inSea))
    -- the player takes over: the hold lets go (and here, over the sea, you fall in: your own move)
    local h = hum()
    SIM.D(h)._props.MoveDirection = V3(1, 0, 0)
    SIM.run(0.3)
    check("moving yourself ends the hold", H.X.mv.hold == nil, H.X.mv.status())
    SIM.D(h)._props.MoveDirection = V3(0, 0, 0)
    SIM.run(3)
    check("with the hold off gravity works again here (the check above is no accident)", pos().Y < y0 - 20, string.format("Y %.1f", pos().Y))
    -- a new trip ends a hold too
    reset(H)
    H.travelTo(CFrame.new(V3(2500, 60, 0)))
    runUntil(function() return H.State.goal == nil end, 30)
    SIM.run(0.5)
    local wasHolding = H.X.mv.hold ~= nil
    H.travelTo(CFrame.new(V3(0, 13, 0)))
    SIM.run(0.2)
    check("a new trip ends the hold", wasHolding and H.X.mv.hold == nil, tostring(wasHolding))
    runUntil(function() return H.State.goal == nil end, 30)

    -- 4. the server pulls you back over the sea (the sim's check: one frame back each time)
    reset(H)
    SIM.inSea = 0
    SIM.rules.moveCheck, SIM.rules.maxSpeed = true, 220
    local pulls0 = SIM.move.pulls
    local lowC = math.huge
    H.travelTo(CFrame.new(desert))
    local okC, tC = runUntil(function() return H.State.goal == nil end, 60, function(p)
        if seaUnder(p) and flat(p, desert) > cfg.NearDest and p.Y < lowC then lowC = p.Y end
    end)
    local pulls = SIM.move.pulls - pulls0
    say(string.format("  info  server pull-backs over the sea: %d in %.1f s, lowest Y %.1f, %d frames in the sea", pulls, tC, lowC, SIM.inSea))
    check("pull-back test: the server did pull you back", pulls > 0, pulls .. " pulls")
    check("a pull-back over the sea does not drop you", SIM.inSea == 0 and lowC >= cfg.Height - 6, string.format("lowest Y %.1f, %d frames in the sea", lowC, SIM.inSea))
    check("the trip still arrives after pull-backs", okC, string.format("%.1f s", tC))

    -- 5. big pull-backs (120 studs back, as in the user's log): held in place over the sea, and the lower speed stays
    -- for the whole trip instead of going back up after 20 s
    reset(H)
    SIM.inSea = 0
    local far = V3(0, 60, 14000)
    H.travelTo(CFrame.new(far))
    local t0, done = SIM.now, 0
    local lowD, capAt, capLost, capUp, lastCap, capLate = math.huge, nil, false, false, nil, nil
    local okD, tD = runUntil(function() return H.State.goal == nil end, 90, function(p)
        local t = SIM.now - t0
        if done < 3 and t > 4 + done then
            done = done + 1
            local r = root()
            SIM.D(r)._props.CFrame = CFrame.new(p - (far - p).Unit * 120)
            SIM.follow(SIM.char)
        end
        if seaUnder(p) and flat(p, far) > cfg.NearDest and t > 1 and p.Y < lowD then lowD = p.Y end
        local cap = H.X.rb.cap
        if cap then
            if lastCap and cap > lastCap then capUp = true end
            capAt, lastCap = capAt or SIM.now, cap
            if SIM.now - capAt > 25 then capLate = cap end
        elseif capAt and (p - far).Magnitude > 200 then
            capLost = true
        end
    end)
    say(string.format("  info  3 big pull-backs: %d seen by the hub, trip %.1f s, speed after 25 s %s, lowest Y over the sea %.1f, %d frames in the sea",
        H.X.rb.total, tD, tostring(capLate), lowD, SIM.inSea))
    check("big pull-backs over the sea: held, never dropped toward the water", SIM.inSea == 0 and lowD >= cfg.Height - 2, string.format("lowest Y %.1f", lowD))
    check("anti snap-back: 3 pull-backs lower the speed", capAt ~= nil, tostring(lastCap))
    check("anti snap-back: the lower speed stays until the trip ends (9.2g went back up after 20 s)", capAt and capLate and not capLost and not capUp,
        string.format("after 25 s %s, lost mid-trip %s, went up %s", tostring(capLate), tostring(capLost), tostring(capUp)))
    check("the long trip still arrives", okD, string.format("%.1f s", tD))
    check("anti snap-back: the next trip starts at full speed", H.X.rb.cap == nil, tostring(H.X.rb.cap))

    SIM.rules.playerGravity = false
    reset(H)
    H.X.mv.hold = nil
end })
