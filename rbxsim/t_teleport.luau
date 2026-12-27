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
    H.X.rb.snaps, H.X.rb.pauseUntil, H.X.rb.learned = {}, 0, nil -- 9.2i: the speed that held is kept across trips
    H.State.speed, H.State.tpReset, H.State.waterSafe = 350, false, true
    SIM.rules.moveCheck, SIM.rules.maxSpeed = false, 420
    local h = hum()
    if h then SIM.D(h)._props.MoveDirection, SIM.D(h)._props.Jump = V3(0, 0, 0), false end -- input left by earlier tests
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
    check("the arrival over the sea holds you there (you do not sink)", H.X.mv.hold ~= nil and endB and endB.Y >= cfg.MinClear - 0.5, H.X.mv.status() .. " | last release: " .. tostring(H.X.mv.lastRelease))

    -- 3. a goal cleared over the sea (a farm switched off, One Click stopped, Panic)
    reset(H)
    SIM.inSea = 0
    H.travelTo(CFrame.new(desert))
    runUntil(function() local p = pos() return p and seaUnder(p) and flat(p, V3(0, 0, 0)) > 900 end, 20)
    local h = hum()
    SIM.D(h)._props.Jump = true -- left set by a script (the Sea tab's "stand up" does that), not your input
    H.clearGoal()
    SIM.step()
    local y0 = pos().Y
    SIM.run(5)
    local p5 = pos()
    say(string.format("  info  goal cleared over the sea at Y %.1f: 5 s later Y %.1f, %d frames in the sea | %s", y0, p5.Y, SIM.inSea, H.X.mv.status()))
    check("a goal cleared over the sea leaves you floating, not in the sea", p5.Y >= y0 - 1 and SIM.inSea == 0 and H.X.mv.hold ~= nil,
        string.format("Y %.1f -> %.1f, %d frames in the sea", y0, p5.Y, SIM.inSea))
    check("a Jump already set when the hold starts does not end it (no input of yours)", H.X.mv.hold ~= nil, tostring(H.X.mv.lastRelease))
    -- the player takes over: the hold lets go (and here, over the sea, you fall in: your own move)
    SIM.D(h)._props.Jump = false
    SIM.run(0.1)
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
    -- 9.2i: the user's Sea 3 log ("16 pull-backs this session", every trip 350 > 297 > 252 and the next at 350 again)
    local held = H.X.rb.learned
    check("anti snap-back: the speed that held is kept after the trip (9.2h began the next one at 350 again)", held ~= nil and held == lastCap and H.X.rb.cap == nil,
        string.format("kept %s, last trip speed %s, trip cap now %s", tostring(held), tostring(lastCap), tostring(H.X.rb.cap)))

    SIM.rules.playerGravity = false
    reset(H)
    H.X.mv.hold = nil
end })

-- 9.2i anti snap-back: the speed that held is kept for the session (and per place id), rises after clean trips
table.insert(SIM.extraTests, { name = "teleport: anti snap-back speed kept (9.2i)", fn = function(H, reg, set, check, arena, threadErrors)
    local rb, cfg = H.X.rb, H.Config.AntiSnap
    reset(H)
    -- one trip; returns arrived and the speed it started at (after 0.5 s); each(p) sees every frame after that
    local function trip(to, maxT, each)
        H.travelTo(CFrame.new(to))
        SIM.run(0.5)
        local first = rb.speedNow
        local ok = runUntil(function() return H.State.goal == nil end, maxT or 60, each)
        return ok, first
    end
    -- 1. a server that pulls you back 120 studs (as in the user's log) once a second while you fly faster than 300
    -- (the sim's own movement check pulls back one frame only, which the hub does not count): only the first trip is
    -- pulled back
    local pulls, lastPull = 0, -1e9
    local function server(p)
        local g, v = H.State.goal, rb.speedNow
        if not (g and v and v > 300 and SIM.now - lastPull > 1) then return end
        local ok, cf = pcall(g.get)
        if not ok or (cf.Position - p).Magnitude < 200 then return end
        lastPull, pulls = SIM.now, pulls + 1
        SIM.D(root())._props.CFrame = CFrame.new(p - (cf.Position - p).Unit * 120)
        SIM.follow(SIM.char)
    end
    SIM.placePlayer(V3(0, 60, 0))
    SIM.run(0.3)
    local okA, firstA = trip(V3(0, 60, 5000), 60, server)
    local pullsA, afterA = pulls, rb.learned
    local okB, firstB = trip(V3(0, 60, 0), 60, server)
    local pullsB = pulls - pullsA
    say(string.format("  info  server limit 300: trip A from %s, %d pull-backs, kept %s | trip B from %s, %d pull-backs | %s",
        tostring(firstA), pullsA, tostring(afterA), tostring(firstB), pullsB, H.X.rbStatus()))
    check("anti snap-back: the first trip is pulled back and steps down", okA and pullsA >= 1 and afterA ~= nil and afterA <= 300, string.format("%d pull-backs, kept %s", pullsA, tostring(afterA)))
    check("anti snap-back: the next trip starts at the speed that held, not at 350", firstB ~= nil and firstB == afterA, string.format("started at %s, kept %s", tostring(firstB), tostring(afterA)))
    check("anti snap-back: so the next trip is not pulled back", okB and pullsB == 0, pullsB .. " pull-backs")
    -- 2. clean trips raise it by 5 %, short ones do not, never above the slider
    reset(H)
    SIM.placePlayer(V3(0, 60, 0))
    SIM.run(0.3)
    rb.learned = 297
    local okC, firstC = trip(V3(0, 60, 3000))
    local afterC = rb.learned
    check("anti snap-back: a trip starts at the kept speed (297 from the user's log)", firstC == 297, tostring(firstC))
    check("anti snap-back: a clean trip of " .. cfg.CleanTrip .. "+ studs adds " .. math.floor(cfg.Rise * 100) .. " %", okC and afterC == math.floor(297 * (1 + cfg.Rise)), tostring(afterC))
    local okD = trip(V3(0, 60, 2600))
    check("anti snap-back: a short clean trip (under " .. cfg.CleanTrip .. " studs) keeps it", okD and rb.learned == afterC, tostring(rb.learned))
    rb.learned = 340
    local okE = trip(V3(0, 60, 0))
    local okF, firstF = trip(V3(0, 60, 2500))
    check("anti snap-back: it never rises above your travel speed (back to full)", okE and okF and rb.learned == nil and firstF == H.State.speed,
        string.format("kept %s, next trip at %s, slider %s", tostring(rb.learned), tostring(firstF), tostring(H.State.speed)))
    -- 3. the floor of 150, and the file per place id
    rb.learned = 160
    local g = { speed = 350, get = function() return CFrame.new(V3(0, 60, 9000)) end }
    for _ = 1, 3 do H.X.onSnapBack(g) end
    local low1 = rb.learned
    for _ = 1, 3 do H.X.onSnapBack(g) end
    check("anti snap-back: never under " .. cfg.Floor, low1 == cfg.Floor and rb.learned == cfg.Floor, string.format("%s, then %s", tostring(low1), tostring(rb.learned)))
    local file = SIM.fs[cfg.File]
    local okJ, saved = pcall(function() return game:GetService("HttpService"):JSONDecode(file) end)
    local place = okJ and type(saved) == "table" and type(saved.places) == "table" and saved.places[tostring(game.PlaceId)]
    check("anti snap-back: the kept speed is saved per place id (" .. cfg.File .. ")", place == cfg.Floor, tostring(file))
    -- 4. your own choice in Misc > Speed drops it
    set("Misc/Speed", "350")
    check("anti snap-back: choosing a speed in Misc drops the kept one", rb.learned == nil and H.X.rbStatus():find("full speed", 1, true) ~= nil, H.X.rbStatus())
    reset(H)
end })

-- 9.2i water planes: the user's log ("the trip ended over the sea at (-1506, -5729, -13937) (sea at Y -6293, from
-- Map.WaterBase-Plane)") had a second WaterBase-Plane far below taken for the sea, most likely in a chimney room. The
-- planes and the room here are invented for the checks (the sim's rays still see its own islands and sea at Y 0).
table.insert(SIM.extraTests, { name = "teleport: water planes and chimney rooms (9.2i)", fn = function(H, reg, set, check, arena, threadErrors)
    local M, cfg = H.X.mv, H.Config.WaterSafe
    local map = workspace:FindFirstChild("Map")
    reset(H)
    local made, oldW = {}, M.water
    M.water, M.probeCache, M.roomBoxes = { t = -1e9, seenY = oldW.seenY, warned = oldW.warned }, {}, nil
    local function part(name, size, at, parent)
        local p = Instance.new("Part")
        p.Name, p.Size, p.CFrame = name, size, CFrame.new(at)
        p.Parent = parent
        made[#made + 1] = p
        return p
    end
    local function level(at) local y, src = M.waterLevel(at) return y, src end
    -- the sea (top Y 0) and a chimney room under the map with its own plane (top Y -6293)
    local sea = part("WaterBase-Plane", V3(40000, 1, 40000), V3(0, -0.5, 0), map)
    local rooms = Instance.new("Folder")
    rooms.Name = cfg.ChimneyRooms
    rooms.Parent = map
    made[#made + 1] = rooms
    local room = Instance.new("Model")
    room.Name = "Room"
    room.Parent = rooms
    local roomAt = V3(-1506, -5729, -13937)
    part("Floor", V3(400, 2, 400), roomAt - V3(0, 6, 0), room)
    part("WaterBase-Plane", V3(2048, 1, 2048), V3(roomAt.X, -6293.5, roomAt.Z), rooms)
    local y1, s1 = level(roomAt)
    check("water planes: with a second plane far below in a chimney room the sea is still the one at Y 0", y1 == 0, string.format("Y %s (%s)", tostring(y1), tostring(s1)))
    sea.Parent = nil -- streamed out
    local y2, s2 = level(roomAt)
    check("water planes: the sea plane streamed out: the level seen earlier stays, never the room's plane", y2 == 0, string.format("Y %s (%s)", tostring(y2), tostring(s2)))
    local deepPlane = part("WaterBase-Plane", V3(2048, 1, 2048), V3(5000, -6293.5, 5000), map)
    M.water.t = -1e9
    local y3, s3 = level(V3(5000, -6000, 5000))
    check("water planes: a plane far under the sea seen earlier is no sea either (also outside the rooms)", y3 == 0, string.format("Y %s (%s)", tostring(y3), tostring(s3)))
    deepPlane.Parent = nil
    sea.Parent = map
    M.water.t = -1e9
    -- a trip that ends inside the chimney room: not held, not lifted to the sea
    SIM.placePlayer(roomAt + V3(0, 0, 100))
    SIM.run(0.3)
    local i0 = #SIM.hubLog + 1
    H.travelTo(CFrame.new(roomAt))
    local okA = runUntil(function() return H.State.goal == nil end, 10)
    SIM.run(0.5)
    local pA = pos()
    local said
    for i = i0, #SIM.hubLog do if SIM.hubLog[i]:find("inside a chimney room", 1, true) then said = SIM.hubLog[i] end end
    check("water planes: a trip that ends in a chimney room is not held there", okA and M.hold == nil and pA and (pA - roomAt).Magnitude < 3,
        string.format("%s, hold %s, %s", H.X.v3s(pA), tostring(M.hold ~= nil), tostring(said)))
    -- far under the sea outside any room (the game moved you down after a trip): not held, not lifted
    local deepAt = V3(5000, -1000, 5000)
    SIM.placePlayer(deepAt)
    M.hadGoal = true
    SIM.run(0.5)
    check("water planes: far under the sea (" .. cfg.FarBelow .. "+ studs) a trip's end is not held", M.hold == nil and (pos() - deepAt).Magnitude < 3, H.X.v3s(pos()) .. " | " .. M.status())
    -- a chimney room just under the sea (less than FarBelow): the room alone keeps you from being held
    local room2 = Instance.new("Model")
    room2.Name = "Room2"
    room2.Parent = rooms
    local room2At = V3(3000, -80, 3000)
    part("Floor", V3(100, 2, 100), room2At - V3(0, 6, 0), room2)
    M.roomBoxes = nil
    SIM.placePlayer(room2At)
    M.hadGoal = true
    SIM.run(0.5)
    check("water planes: inside a chimney room just under the sea a trip's end is not held", M.hold == nil and (pos() - room2At).Magnitude < 3, H.X.v3s(pos()))
    -- over the open sea at the surface it still holds you
    SIM.placePlayer(V3(2500, 20, 0))
    M.hadGoal = true
    SIM.run(0.3)
    check("water planes: over the open sea a trip's end still holds you", M.hold ~= nil, M.status())
    M.release("test")
    -- the plane under you counts: a small plane at Y 4 is the sea inside its own extent only
    part("WaterBase-Plane", V3(500, 1, 500), V3(8000, 3.5, 8000), map)
    M.water.t = -1e9
    local yIn, yOut = level(V3(8000, 50, 8000)), level(V3(0, 50, 0))
    check("water planes: the plane whose extent holds you is used (else the sea at Y 0)", yIn == 4 and yOut == 0, string.format("inside %s, outside %s", tostring(yIn), tostring(yOut)))
    say("  info  " .. M.status())
    for i = #made, 1, -1 do made[i]:Destroy() end
    M.water, M.probeCache, M.roomBoxes = { t = -1e9, seenY = oldW.seenY, warned = true }, {}, nil
    reset(H)
end })

-- portals: CommF_("requestEntrance", v) puts you 5 studs above v when SIM.rules.entrances is on (invented, after
-- vihieufarm's use of it); off: the server answers nothing and you stay where you are
SIM.rules.entrances = false
SIM.entranceAsks = {}
do
    local prev = SIM.commF
    SIM.commF = function(cmd, ...)
        if cmd == "requestEntrance" then
            local v = ...
            table.insert(SIM.entranceAsks, v)
            if SIM.rules.entrances and typeof(v) == "Vector3" then SIM.placePlayer(v + V3(0, 5, 0)) end
            return nil
        end
        if prev then return prev(cmd, ...) end
        return nil
    end
end

table.insert(SIM.extraTests, { name = "teleport: portals", fn = function(H, reg, set, check, arena, threadErrors)
    local P, list = H.X.portal, H.Config.Portals.List
    SIM.rules.playerGravity = true
    reset(H)
    local test = { sea = "Sea 1", name = "Test harbour", at = V3(6000, 60, 0), radius = 1500 }
    table.insert(list, test)
    local dest = V3(6200, 60, 200)
    check("the portal list has entrances for every sea (from vihieufarm)", #list >= 10, #list .. " entries")

    -- the server moves you: one request, then the last few hundred studs by air
    SIM.rules.entrances = true
    SIM.entranceAsks = {}
    SIM.inSea = 0
    local w0 = P.worked
    H.travelTo(CFrame.new(dest))
    local okA, tA = runUntil(function() return H.State.goal == nil end, 30)
    say(string.format("  info  6200 studs to a portal area: %.1f s, %d requests | %s", tA, #SIM.entranceAsks, H.X.portal.status()))
    check("portal: a trip into a portal area asks the server once", #SIM.entranceAsks == 1 and SIM.entranceAsks[1] == test.at, #SIM.entranceAsks .. " requests")
    check("portal: after the move it flies the rest and arrives fast", okA and tA < 6 and (pos() - dest).Magnitude < 3, string.format("%.1f s", tA))
    check("portal: the move is logged as worked", P.worked == w0 + 1 and tostring(P.last):find("worked") ~= nil, tostring(P.last))
    check("portal: no fall into the sea on the way", SIM.inSea == 0, SIM.inSea .. " frames")

    -- the server ignores it: asks once, holds still while it waits, then flies
    reset(H)
    P.cool, P.fails = {}, {}
    SIM.rules.entrances = false
    SIM.entranceAsks = {}
    SIM.inSea = 0
    H.travelTo(CFrame.new(dest))
    SIM.run(0.2)
    local held = pos()
    SIM.run(2)
    local stillHeld = (pos() - held).Magnitude < 1 and P.busy
    local okB, tB = runUntil(function() return H.State.goal == nil end, 60)
    say(string.format("  info  server ignores it: %d requests, held while waiting %s, arrived %s in %.1f s | %s", #SIM.entranceAsks, tostring(stillHeld), tostring(okB), tB, tostring(P.last)))
    check("portal: when the server ignores it you are held still while it waits", stillHeld, H.X.v3s(pos()))
    check("portal: not moved: flies instead and still arrives", okB and (pos() - dest).Magnitude < 3 and #SIM.entranceAsks == 1, string.format("%d requests", #SIM.entranceAsks))
    check("portal: the failure is logged and that entrance waits", tostring(P.last):find("did not move you") ~= nil and (P.cool[test.name] or 0) > SIM.now, tostring(P.last))
    -- within its wait: no new request
    reset(H)
    SIM.entranceAsks = {}
    H.travelTo(CFrame.new(dest))
    SIM.run(1)
    check("portal: within the wait after a failure it does not ask again", #SIM.entranceAsks == 0 and not P.busy, #SIM.entranceAsks .. " requests")
    H.clearGoal()

    -- trips that must not use it
    reset(H)
    P.cool, P.fails = {}, {}
    SIM.rules.entrances = true
    SIM.entranceAsks = {}
    H.setGoal("gifttour", function() return CFrame.new(dest) end, 350, true)
    SIM.run(1)
    H.clearGoal()
    -- raids: checked without running the sim (a raid flag set behind the toggle's back starts the farm loop)
    H.State.raidMode = true
    local raidOk = H.X.portal.usable({ key = "spawn" }) or H.X.portal.usable({ key = "questX" })
    H.State.raidMode = false
    check("portal: never in raids", not raidOk and H.X.portal.usable({ key = "spawn" }) and H.X.portal.usable({ key = "questX" }))
    reset(H)
    SIM.placePlayer(V3(4400, 60, 0))
    H.travelTo(CFrame.new(V3(6100, 60, 0)))
    SIM.run(1)
    H.clearGoal()
    check("portal: never for gifts or short trips", #SIM.entranceAsks == 0, #SIM.entranceAsks .. " requests")
    reset(H)
    H.State.portals = false
    H.travelTo(CFrame.new(dest))
    SIM.run(1)
    H.clearGoal()
    H.State.portals = true
    check("portal: \"Use portals\" off: never asks", #SIM.entranceAsks == 0, #SIM.entranceAsks .. " requests")

    for i = #list, 1, -1 do if list[i] == test then table.remove(list, i) end end
    SIM.rules.entrances = false
    SIM.rules.playerGravity = false
    reset(H)
    H.X.mv.hold = nil
end })

table.insert(SIM.extraTests, { name = "teleport: teleport and reset", fn = function(H, reg, set, check, arena, threadErrors)
    local T, cfg = H.X.tpr, H.Config.TpReset
    local HS = game:GetService("HttpService")
    reset(H)
    local sky = SIM.islands[2].pos + V3(30, 5, 0)
    local function trip(goal, setup)
        SIM.placePlayer(V3(0, 30, 0))
        SIM.run(0.2)
        H.State.tpReset = true
        T.cool = 0
        local done = false
        H.X.travelIsland(CFrame.new(goal or sky), function() done = true end)
        local ok, t = runUntil(function() return done end, 45)
        if not ok then
            local g = H.State.goal
            say(string.format("  info  trip not arrived: goal %s, at %s, reset running %s, hold %s, pause %.1f, portal busy %s, last %s",
                g and g.key or "none", H.X.v3s(pos()), tostring(T.active), tostring(H.X.mv.hold ~= nil), H.X.rb.pauseUntil - SIM.now, tostring(H.X.portal.busy), tostring(T.last)))
        end
        H.State.tpReset = false
        runUntil(function() return not T.active end, 30)
        return ok, t
    end
    T.good, T.failed = nil, {}

    -- the child of _WorldOrigin.Locations named "Sea" is no island
    local wo = workspace:FindFirstChild("_WorldOrigin")
    local madeWo = wo == nil
    if madeWo then wo = Instance.new("Folder") wo.Name = "_WorldOrigin" wo.Parent = workspace end
    local loc = wo:FindFirstChild("Locations")
    local madeLoc = loc == nil
    if madeLoc then loc = Instance.new("Folder") loc.Name = "Locations" loc.Parent = wo end
    local seaPart = Instance.new("Part") seaPart.Name = "Sea" seaPart.CFrame = CFrame.new(-3000, 0, -3000) seaPart.Parent = loc
    local rock = Instance.new("Part") rock.Name = "Test Rock" rock.CFrame = CFrame.new(1000, 10, 4400) rock.Parent = loc
    T.cache.t = -1e9
    local names = {}
    for _, p in ipairs(T.islandPoints()) do names[p.name] = true end
    check("teleport and reset: the Locations child named Sea is no island", not names.Sea and names["Test Rock"] and T.cache.probe:find("1 named Sea skipped") ~= nil, T.cache.probe)
    seaPart:Destroy() rock:Destroy()
    if madeLoc then loc:Destroy() end
    if madeWo then wo:Destroy() end
    T.cache.t = -1e9

    -- a touch-spawn server: touching the island's spawn sets where you come back
    SIM.rules.respawnAtSpawnPoint, SIM.spawnPointSet = true, nil
    local touched = {}
    SIM.onTouch = function(a, b, n)
        if n == 0 and b and b:IsA("SpawnLocation") then
            touched[#touched + 1] = b.Name
            SIM.spawnPointSet = b.Position
        end
    end
    local d0 = SIM.deaths
    local okA = trip()
    local lastA = tostring(T.last)
    local okB, tB = trip()
    say(string.format("  info  touch-spawn server: trip 1 %s | trip 2 %s (%.1f s), touched %s", lastA, tostring(T.last), tB, table.concat(touched, ", ")))
    check("touch-spawn server: Die there fails, Touch spawn works and is kept (2 deaths)", okA and okB and T.good == "Touch spawn" and SIM.deaths - d0 == 2 and #touched >= 1,
        string.format("good %s, %d deaths, %d touches", tostring(T.good), SIM.deaths - d0, #touched))
    check("the way that works is kept per place id", T.places[tostring(game.PlaceId)] == "Touch spawn", tostring(T.places[tostring(game.PlaceId)]))
    local okF, data = pcall(function() return HS:JSONDecode(SIM.fs[cfg.File]) end)
    check("... and saved in " .. cfg.File .. " per place", okF and type(data) == "table" and type(data.places) == "table" and data.places[tostring(game.PlaceId)] == "Touch spawn",
        tostring(SIM.fs[cfg.File]))
    local rec = T.history[#T.history]
    check("each attempt is logged with method, place, death, respawn and distance", rec and rec.method == "Touch spawn" and rec.deathHow == "Health = 0" and rec.respawnT and rec.dist and rec.place:find("SpawnLocation") ~= nil,
        rec and T.describe(rec) or "no record")
    SIM.onTouch = nil
    SIM.rules.respawnAtSpawnPoint, SIM.spawnPointSet = false, nil

    -- a respawn slower than the wait is no success (9.2g looked at the dead body it still held on the island)
    T.good, T.failed = nil, {}
    local rt0, w0 = SIM.rules.respawnTime, H.State.tpRespawnWait
    SIM.rules.respawnTime, H.State.tpRespawnWait = 8, 5
    trip()
    local recS = T.history[#T.history]
    SIM.rules.respawnTime, H.State.tpRespawnWait = rt0, w0
    runUntil(function() local h = hum() return h and h.Health > 0 and not T.active end, 20)
    check("a respawn slower than \"Respawn wait\" counts as not worked", recS and recS.ok == false and T.good == nil and T.failed["Die there"] == true,
        recS and T.describe(recS) or "no record")
    check("\"Respawn wait\" is a Farm setting (uncalibrated)", reg("Farm/Respawn wait, at most (uncalibrated)") ~= nil and w0 == cfg.RespawnWait, tostring(w0))
    T.good, T.failed = nil, {}

    -- the gate (checked without running the sim: a raid or boss flag set behind the toggle's back starts the farm loop)
    local isl = T.islandTrip
    local base = isl({ key = "spawn" }) and isl({ key = "questBandit" }) and isl({ key = "travel", island = true })
        and not isl({ key = "travel" }) and not isl({ key = "gifttour" }) and not isl({ key = "spawnwait" })
    local blocked = true
    for _, flag in ipairs({ "raidMode", "farmBoss" }) do
        H.State[flag] = true
        if isl({ key = "spawn" }) or isl({ key = "questBandit" }) then blocked = false end
        H.State[flag] = false
    end
    check("teleport and reset: only island trips, never in raids or the boss farm", base and blocked, tostring(base) .. " " .. tostring(blocked))

    -- the self-test probe without moving rights: it reports, and moves, kills and asks nothing
    reset(H)
    local lines, kinds = {}, {}
    local function report(kind, text) lines[#lines + 1] = kind .. " " .. text kinds[kind] = (kinds[kind] or 0) + 1 end
    local p0, dP = pos(), SIM.deaths
    local asks0 = #SIM.entranceAsks
    local okP, errP = pcall(H.X.selfTest.teleport, report, {})
    SIM.run(1)
    say("  info  self-test (not live): " .. #lines .. " lines, first: " .. tostring(lines[1]))
    check("self-test teleport (not live) runs", okP, tostring(errP))
    check("self-test teleport (not live) moves, kills and asks nothing", (pos() - p0).Magnitude < 1 and SIM.deaths == dP and #SIM.entranceAsks == asks0 and not T.active,
        string.format("moved %.1f, %d deaths", (pos() - p0).Magnitude, SIM.deaths - dP))
    check("self-test teleport (not live) lists the test trip, spawn objects and portals", #lines >= 10 and (kinds.fail or 0) == 0
        and table.concat(lines, "\n"):find("test trip: ") ~= nil and table.concat(lines, "\n"):find("SpawnLocations") ~= nil,
        (kinds.fail or 0) .. " fail lines")

    -- with moving rights: one real island trip with a reset, reported
    lines, kinds = {}, {}
    local dL = SIM.deaths
    local okL, errL, finished = true, nil, false
    task.spawn(function()
        okL, errL = pcall(H.X.selfTest.teleport, report, { live = true })
        finished = true
    end)
    runUntil(function() return finished end, 30)
    say("  info  self-test (live): " .. tostring(lines[#lines]))
    check("self-test teleport (live): one real trip with one reset, reported as passed", okL and SIM.deaths == dL + 1 and (kinds.pass or 0) >= 1
        and tostring(lines[#lines]):find("^pass ") ~= nil, tostring(errL or lines[#lines]))
    runUntil(function() return H.State.goal == nil end, 40)

    -- the button
    local found = false
    for _, d in ipairs(H.win.gui:GetDescendants()) do
        local okT, t = pcall(function() return d.Text end)
        if okT and t == "Test teleport and reset now" then found = true break end
    end
    check("Farm has the button \"Test teleport and reset now\"", found)
    reset(H)
    T.good, T.failed = nil, {}
end })
