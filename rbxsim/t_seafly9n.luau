--!nocheck
-- 9.2n sea checks: Start FLIES YOU to the sea events, no boat needed. The user (Dec 27 2026, 9.2m, phone, Sea 3): "it doesn't
-- even fly and go to the place ... I'm trying to make it fly to the destination"; his friend: "sea event/auto drive still
-- inactive". Every server rule in here is an invention, the real server's rules are not known:
--   - a boat the server owns (SIM.rules.boatServerOwned) is put back every frame with whoever is welded to it. Shaped after
--     the user's 9.2k log: isnetworkowner(seat) false, the boat went 43 studs while the hub moved it 1504;
--   - a seat weld that only the game's own RE/ServerSeat "Stand" call opens, half a second later, or never;
--   - SIM.rules.playerGravity: whoever is held by nothing falls into the sea (Y 0); SIM.inSea counts the frames in it;
--   - UE/BoatInput buffers of two bytes (0: 1 forward; 1: 1 left, 2 right) from "the game's own script".
-- A pass says how the hub behaves under these rules, not that the real game lets it.
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}
local SEA1, SEA2, SEA3 = 2753915549, 4442272183, 7449423635
local FLY, SAIL, WAY = "Fly me there (no boat)", "Sail the boat", "Sea/How to get there"
local V3 = Vector3.new
local say = SIM.realPrint

local function flat(v) return V3(v.X, 0, v.Z) end
local function root() return SIM.char and SIM.char:FindFirstChild("HumanoidRootPart") end
local function pos() local r = root() return r and r.Position end
local function hum() return SIM.char and SIM.char:FindFirstChildOfClass("Humanoid") end
-- the sim's own truth: open sea under a point (no island within 400 studs)
local function overSea(p)
    local r = SIM.raycast(p + V3(0, 1, 0), V3(0, -5000, 0))
    return not r or r.Material == Enum.Material.Water
end
local function logFind(mark, text)
    for i = mark + 1, #SIM.hubLog do if SIM.hubLog[i]:find(text, 1, true) then return SIM.hubLog[i], i end end
    return nil
end
local function logCount(mark, pat)
    local n = 0
    for i = mark + 1, #SIM.hubLog do if SIM.hubLog[i]:find(pat) then n = n + 1 end end
    return n
end
local function clearBoats()
    for _, b in ipairs(workspace:FindFirstChild("Boats") and workspace.Boats:GetChildren() or {}) do b:Destroy() end
end
local function owned(at)
    local b, seat = SIM.spawnBoat(at)
    local o = Instance.new("ObjectValue") -- the user's boats: Owner is an ObjectValue
    o.Name = "Owner"
    o.Value = game:GetService("Players").LocalPlayer
    o.Parent = b
    return b, seat
end
-- the Start toggle whatever its label is, so the same checks can run on 9.2m
local function startKey(H)
    for _, e in ipairs(H.win.Registry) do if e.kind == "toggle" and e.key:find("^Sea/Start: ") then return e.key end end
    return "Sea/Start: (missing)"
end
-- steps frame by frame until cond() or maxT s
local function runUntil(cond, maxT)
    local t0 = SIM.now
    while SIM.now - t0 < maxT do
        SIM.step()
        if cond() then return true, SIM.now - t0 end
    end
    return false, SIM.now - t0
end
local function untilOff(list, fn)
    for i = #list, 1, -1 do if list[i] == fn then table.remove(list, i) end end
end
-- every frame: how low you get over open sea, and the frames spent in it
local function watch()
    local W = { low = math.huge, wet0 = SIM.inSea }
    W.fn = function()
        local p = pos()
        if p and overSea(p) and p.Y < W.low then W.low, W.at = p.Y, p end
    end
    table.insert(SIM.postFrame, W.fn)
    function W.wet() return SIM.inSea - W.wet0 end
    function W.stop() untilOff(SIM.postFrame, W.fn) end
    return W
end
-- the invented server that owns a boat: the boat, and you while its weld holds you, are back at the same place every frame
local function pinBoat(b, seat)
    local cf = b:GetPivot()
    local P = { cf = cf }
    P.fn = function()
        if not b.Parent then return end
        b:PivotTo(P.cf)
        seat.AssemblyLinearVelocity = Vector3.zero
        local r = root()
        if r and SIM.seatOf() == seat then r.CFrame = seat.CFrame * CFrame.new(0, 2, 0) end
    end
    table.insert(SIM.postFrame, P.fn)
    function P.stop() untilOff(SIM.postFrame, P.fn) end
    return P
end
local function setup(H, set, reg, place, at, way)
    if reg(startKey(H)) then set(startKey(H), false) end
    set("Sea/Auto sea event", false)
    SIM.clearMobs()
    SIM.rules.mobsAttack, SIM.rules.moveCheck, SIM.rules.boatServerOwned = false, false, nil
    SIM.stand()
    clearBoats()
    local h = hum()
    h.Health = h.MaxHealth
    SIM.D(h)._props.MoveDirection, SIM.D(h)._props.Jump = V3(0, 0, 0), false
    game.PlaceId = place
    H.State.speed = 350
    H.clearGoal()
    H.X.mv.hold, H.X.mv.hadGoal = nil, false
    H.X.rbEndTrip("test")
    H.X.rb.snaps, H.X.rb.pauseUntil, H.X.rb.learned = {}, 0, nil
    if reg(WAY) then set(WAY, way or FLY) end
    if H.X.flyOut then H.X.flyOut.told = nil end -- "once per session": another test file may have flown before
    set("Sea/Danger zone (Sea 3)", "Lv 6")
    SIM.placePlayer(at)
    SIM.rules.playerGravity = true
    SIM.run(0.2)
end
local place0
local function finish(H, set, reg)
    if reg(startKey(H)) then set(startKey(H), false) end
    set("Sea/Auto sea event", false)
    SIM.rules.playerGravity, SIM.rules.boatServerOwned = false, nil
    SIM.stand()
    SIM.clearMobs()
    clearBoats()
    if reg(WAY) then set(WAY, FLY) end
    set("Sea/Danger zone (Sea 3)", "Lv 6")
    H.clearGoal()
    H.X.mv.hold, H.X.mv.hadGoal = nil, false
    SIM.placePlayer(V3(0, 13, 0))
    game.PlaceId = place0
end
local function add(name, fn)
    table.insert(SIM.extraTests, { name = "sea 9.2n " .. name, fn = function(H, reg, set, check, arena, threadErrors)
        place0 = game.PlaceId
        arena(0)
        fn(H, reg, set, check)
        finish(H, set, reg)
    end })
end

-- (a) + (e) + (d): from land with no boat to Lv 6, a long stay there, then Start off over the sea
add("Start flies you to the danger zone", function(H, reg, set, check)
    local X, State, Config = H.X, H.State, H.Config
    local zone = Config.SeaEvent.Zones["Lv 6"]
    setup(H, set, reg, SEA3, V3(0, 13, 0))
    local START = startKey(H)
    local answers, bought = #SIM.boatAnswers, #SIM.boatsBought
    local mark, W = #SIM.hubLog, watch()
    local dist = (flat(zone) - flat(pos())).Magnitude
    local expect = dist / State.speed
    set(START, true)
    SIM.run(0.5)
    check("Start, no boat: off the ground at once, over the water height before the coast", pos().Y > 60, string.format("Y %.0f after 0.6 s", pos().Y))
    SIM.run(4)
    local card = X.seaFlowStatus()
    check("Start card on the way: flying to danger zone Lv 6 with the studs left and the speed", card:find("Flying to danger zone Lv 6: %d+ studs left, %d+ studs/s") ~= nil, card)
    local there, t = runUntil(function() return (flat(pos()) - flat(zone)).Magnitude < 60 end, expect + 20)
    say(string.format("  info  %.0f studs at %d studs/s: %.0f s expected, %.1f s flown, lowest over the sea Y %.0f", dist, State.speed, expect, t + 4.6, W.low))
    check("Start, no boat: over danger zone Lv 6 in the time the distance takes", there and t + 4.6 <= expect + 6, string.format("%s after %.1f s (%.1f expected)", tostring(there), t + 4.6, expect))
    check("Start, no boat: nothing asked of the boat dealer", #SIM.boatAnswers == answers and #SIM.boatsBought == bought, table.concat(SIM.boatAnswers, ", "))
    check("Start, no boat: never near the water on the way", W.low >= 45 and W.wet() == 0, string.format("lowest Y %.0f, %d frames in the sea", W.low, W.wet()))
    SIM.run(2)
    check("Console: the start, the way there with numbers, the arrival", logFind(mark, "flight: ") ~= nil and logCount(mark, "flying to danger zone Lv 6: %d+ studs left") >= 5
        and logFind(mark, "arrived at danger zone Lv 6") ~= nil, tostring(logFind(mark, "arrived at")))
    check("Console: says once that sea events start near a player's boat", logCount(mark, "near a player's boat") == 1, logCount(mark, "near a player's boat") .. " line(s)")

    -- (e) longer than the 120 s water hold, looking round the zone meanwhile
    local far, near, lines0, low0 = 0, math.huge, #SIM.hubLog, W.low
    W.low = math.huge
    local quarter = {}
    for _ = 1, 320 do
        SIM.run(0.5)
        local rel = flat(pos()) - flat(zone)
        far, near = math.max(far, rel.Magnitude), math.min(near, rel.Magnitude)
        if rel.Magnitude > 400 then quarter[(rel.X > 0 and "E" or "W") .. (rel.Z > 0 and "S" or "N")] = true end
    end
    local q = 0
    for _ in pairs(quarter) do q = q + 1 end
    check("at the zone: 160 s later you still float over it", W.low >= 45 and W.wet() == 0 and far < 1500, string.format("lowest Y %.0f, at most %.0f studs from the zone", W.low, far))
    check("at the zone: it looks round it, on every side", q == 4 and far >= 500, string.format("%d of 4 sides, up to %.0f studs out", q, far))
    check("at the zone: the card says so, with the point of the round", X.seaFlowStatus():find("danger zone Lv 6") ~= nil and X.seaFlowStatus():find("looking around %(point %d of %d") ~= nil, X.seaFlowStatus())
    check("at the zone: the Console is not flooded", #SIM.hubLog - lines0 <= 10, (#SIM.hubLog - lines0) .. " lines in 160 s")

    -- (d) off over the open sea: the water hold takes over
    set(START, false)
    SIM.run(0.2)
    local p0 = pos()
    SIM.run(8)
    check("Start off over the sea: you float where you are, you do not drop in", (pos() - p0).Magnitude < 2 and W.wet() == 0 and X.mv.hold ~= nil,
        string.format("moved %.1f studs, %d frames in the sea", (pos() - p0).Magnitude, W.wet()))
    check("Start off: the engine and its goal are gone", State.seaStart == false and State.seaAuto == false and State.goal == nil, tostring(State.goal and State.goal.key))
    W.stop()
end)

-- (b) seated in a boat the server owns: only its "Stand" call opens the weld, half a second later
add("Start from a seat in a boat the server owns", function(H, reg, set, check)
    local X, State, Config = H.X, H.State, H.Config
    local zone = Config.SeaEvent.Zones["Lv 6"]
    local from = V3(zone.X + 6000, 2, zone.Z)
    setup(H, set, reg, SEA3, from + V3(0, 20, 0))
    local START = startKey(H)
    local b, seat = owned(from)
    SIM.sit(seat)
    SIM.rules.boatServerOwned = true
    local pin = pinBoat(b, seat)
    local remote = SIM.netRemotes.serverSeat
    local server0, stand0 = SIM.D(remote).server, SIM.standUp
    local open, stands = false, 0
    SIM.standUp = function(h) if open then return stand0(h) end end -- Sit = false and a jump do nothing here
    SIM.D(remote).server = function(action, part)
        if action ~= "Stand" then return server0(action, part) end
        stands = stands + 1
        task.delay(0.5, function() open = true stand0(hum()) open = false end)
    end
    SIM.run(0.2)
    local mark, W = #SIM.hubLog, watch()
    check("seated: the test's boat holds you before Start", SIM.seatOf() == seat)
    set(START, true)
    local free, tFree = runUntil(function() return SIM.seatOf() == nil end, 6)
    SIM.run(4)
    local gone = (flat(pos()) - flat(from)).Magnitude
    check("seated in a server-owned boat: stands up the game's way (RE/ServerSeat Stand), then flies", free and stands >= 1 and gone > 800,
        string.format("free %s after %.1f s, %d Stand call(s), %.0f studs from the boat 4 s later", tostring(free), tFree, stands, gone))
    check("seated: the boat stays where it was, you never touch the water", (b:GetPivot().Position - from).Magnitude < 2 and W.wet() == 0, string.format("%d frames in the sea", W.wet()))
    check("seated: the Console says so before and after", logFind(mark, "standing up first") ~= nil and logFind(mark, "you are free") ~= nil,
        tostring(logFind(mark, "standing up first")) .. " | " .. tostring(logFind(mark, "you are free")))
    set(START, false)

    -- a weld that never opens: said plainly, and he is not dragged anywhere
    SIM.standUp = stand0
    SIM.sit(seat)
    SIM.standUp = function() end
    SIM.D(remote).server = function(action, part) if action ~= "Stand" then return server0(action, part) end stands = stands + 1 end
    mark, stands = #SIM.hubLog, 0
    set(START, true)
    SIM.run(14)
    local card = X.seaFlowStatus()
    check("a seat that does not let go: tried again and again, the card says what holds you", stands >= 8 and card:find("seat") ~= nil and SIM.seatOf() == seat,
        stands .. " Stand calls | " .. card)
    check("a seat that does not let go: the Console warns with what holds you", logFind(mark, "[warn]") ~= nil and (logFind(mark, "still") or ""):find("VehicleSeat", 1, true) ~= nil,
        tostring(logFind(mark, "still")))
    SIM.standUp, SIM.D(remote).server = stand0, server0
    set(START, false)
    pin.stop()
    W.stop()
end)

-- (c) enemies at the zone are fought, then back to it
add("fights at the zone and comes back", function(H, reg, set, check)
    local X, State, Config = H.X, H.State, H.Config
    local zone = Config.SeaEvent.Zones["Lv 6"]
    setup(H, set, reg, SEA3, V3(zone.X + 1500, 80, zone.Z))
    local START = startKey(H)
    local W = watch()
    set(START, true)
    runUntil(function() return (flat(pos()) - flat(zone)).Magnitude < 60 end, 30)
    SIM.run(4)
    set("Farm/Hit storm", true)
    local at = V3(zone.X + 900, -2, zone.Z + 500)
    local shark = SIM.spawnMob("Shark", at, 4000, { moves = false, respawn = false })
    local hp0, fought, hit = shark.Humanoid.Health, false, false
    runUntil(function()
        if X.seaFlowStatus():find("Fighting Shark") then fought = true end
        local h = shark:FindFirstChildOfClass("Humanoid")
        if not shark.Parent or not h or h.Health < hp0 then hit = true end
        return fought and hit
    end, 20)
    check("a shark at the zone: flown to and fought", fought and hit and (flat(pos()) - flat(at)).Magnitude < 100, X.seaFlowStatus())
    runUntil(function() local h = shark:FindFirstChildOfClass("Humanoid") return not shark.Parent or not h or h.Health <= 0 end, 20)
    shark:Destroy()
    set("Farm/Hit storm", false)
    SIM.run(12)
    local d = (flat(pos()) - flat(zone)).Magnitude
    check("after the fight: back over the zone, high over the water", d < 1100 and pos().Y >= 90 and X.seaFlowStatus():find("danger zone Lv 6") ~= nil,
        string.format("%.0f studs from the zone, Y %.0f | %s", d, pos().Y, X.seaFlowStatus()))
    -- an enemy boat: vihieufarm's spots are 30 to 50 studs under it; never into the water with "Stay above the sea" on
    local eb = Instance.new("Model")
    eb.Name = "FishBoat"
    local engine = Instance.new("Part")
    engine.Name = "Engine"
    engine.CFrame = CFrame.new(zone.X - 300, 4, zone.Z + 200)
    engine.Parent = eb
    local ebhp = Instance.new("NumberValue")
    ebhp.Name = "Health"
    ebhp.Value = 3000
    ebhp.Parent = eb
    eb.Parent = workspace.Enemies
    SIM.run(8)
    local dE = (pos() - engine.Position).Magnitude
    check("an enemy boat: fought from beside its engine, over the water", X.seaFlowStatus():find("Fighting FishBoat") ~= nil and dE < Config.SeaEvent.BoatSkillRange and pos().Y > 5,
        string.format("%.0f studs from the engine at Y %.0f | %s", dE, pos().Y, X.seaFlowStatus()))
    eb:Destroy()
    SIM.run(8)
    check("fights: you never touched the water", W.wet() == 0 and W.low > 5, string.format("lowest Y %.0f, %d frames in the sea", W.low, W.wet()))
    W.stop()
end)

-- (g) the third way to drive needs your own boat input; a boat placed by snapshots reads no velocity
add("hand-driven boat input without a velocity reading", function(H, reg, set, check)
    local X = H.X
    setup(H, set, reg, SEA3, V3(3000, 20, 3000), SAIL)
    local lp = game:GetService("Players").LocalPlayer
    local ps = lp:FindFirstChildOfClass("PlayerScripts") or lp:FindFirstChild("PlayerScripts")
    local old = ps:FindFirstChild("PlayerModule")
    if old then old:Destroy() end
    local mod = Instance.new("ModuleScript")
    mod.Name = "PlayerModule"
    mod.Parent = ps
    local vec = Vector3.zero
    local controls = { GetMoveVector = function() return vec end }
    SIM.D(mod).moduleValue = { GetControls = function() return controls end }
    X.pm.controls, X.pm.t = nil, -1e9
    local b, seat = owned(V3(3000, 2, 3000))
    SIM.sit(seat)
    SIM.rules.boatServerOwned = true
    local B = X.bdrive
    local function forget()
        B.way, B.trial, B.tried, B.works, B.sign, B.failT, B.helperWorks = nil, nil, {}, nil, 1, nil, nil
        B.fwd, B.left, B.right, B.idle, B.capN, B.remote, B.lastCap = {}, {}, {}, nil, 0, nil, nil
    end
    forget()
    local input = Instance.new("RemoteEvent")
    input.Name = "UE/BoatInput"
    local pin = pinBoat(b, seat) -- puts the velocity at 0 every frame
    local go = 0
    local drive = function() if go > 0 then pin.cf = pin.cf + V3(0, 0, -go / 60) end end
    table.insert(SIM.postFrame, drive)
    -- the hook's sink hands the hub the game's own calls; the test does that part
    local function send(f, t)
        local buf = buffer.create(2)
        buffer.writeu8(buf, 0, f)
        buffer.writeu8(buf, 1, t)
        X.boatInputCapture(input, "FireServer", table.pack(buf))
    end
    local function hold(v, f, t, secs)
        vec = v
        for _ = 1, math.floor(secs * 10) do send(f, t) SIM.run(0.1) end
    end
    hold(Vector3.zero, 0, 0, 1)
    go = 40
    hold(V3(0, 0, -1), 1, 0, 2)
    hold(V3(-0.6, 0, -0.8), 1, 1, 1)
    hold(V3(0.6, 0, -0.8), 1, 2, 1)
    local read = seat.AssemblyLinearVelocity.Magnitude
    go = 0
    hold(Vector3.zero, 0, 0, 1.5)
    check("boat input: the test's boat really drives with a velocity reading of 0", read == 0 and b:GetPivot().Position.Z < 2900, string.format("%.1f studs/s read, at Z %.0f", read, b:GetPivot().Position.Z))
    check("boat input: your hand-driven input is kept although the velocity reads 0", #B.fwd > 0 and #B.left > 0 and #B.right > 0,
        string.format("forward %d, left %d, right %d", #B.fwd, #B.left, #B.right))
    -- the joystick pushed but the boat stands: not kept, and the status says why, with the bytes
    forget()
    hold(V3(0, 0, -1), 1, 0, 1.5)
    local st = X.bdriveStatus()
    check("boat input: with the boat standing it is not kept, and Sea diagnose says why with the bytes, joystick and speed", #B.fwd == 0
        and st:find("buffer[2] 01 00", 1, true) ~= nil and st:find("joystick 0.00, -1.00", 1, true) ~= nil and st:find("not kept", 1, true) ~= nil, st)
    -- a game that sends input only when it changes: one forward call, then nothing until you let go
    forget()
    vec = V3(0, 0, -1)
    send(1, 0)
    go = 40
    SIM.run(3)
    go = 0
    vec = Vector3.zero
    send(0, 0)
    SIM.run(0.5)
    check("boat input sent only on change: the one forward call is kept once the boat has moved", #B.fwd == 1, string.format("forward %d", #B.fwd))
    untilOff(SIM.postFrame, drive)
    pin.stop()
    forget()
    mod:Destroy()
    X.pm.controls, X.pm.t = nil, -1e9
end)

-- (f) the boat way is the second choice and runs as before; switching live both ways
add("Sail the boat, and switching while Start is on", function(H, reg, set, check)
    local X, State, Sea = H.X, H.State, H.Sea
    local boat0, dealerPos0 = State.seaBoatName, SIM.boatDealerPos
    setup(H, set, reg, SEA3, V3(2600, 30, 2900), SAIL)
    local START = startKey(H)
    local dealer = SIM.addBoatDealer(V3(2600, 10, 2600))
    State.seaBoatName = "PirateSloop"
    local B = X.boatBuy
    B.t, B.pauseUntil, B.fails, B.adopted = -1e9, 0, 0, nil
    local n0, W = #SIM.boatsBought, watch()
    set(START, true)
    local sailing, t = runUntil(function() return X.seaFlow.step == 4 and SIM.seatOf() ~= nil and Sea.sailTo ~= nil end, 40)
    check("Sail the boat: buys, boards and sails, as before", sailing and #SIM.boatsBought == n0 + 1 and X.seaFlowStatus():find("^Step 4 of 4: sailing to danger zone Lv 6") ~= nil,
        string.format("%.0f s | %s", t, X.seaFlowStatus()))
    local mark = #SIM.hubLog
    set(WAY, FLY)
    local up = runUntil(function() return SIM.seatOf() == nil and pos().Y > 90 end, 10)
    check("switched to flying at sea: off the boat, up and on the way, the sail mover is gone", up and Sea.sailTo == nil and workspace:FindFirstChild("BrandzSailHelper") == nil
        and X.seaFlowStatus():find("^Flying to danger zone Lv 6") ~= nil and W.wet() == 0, string.format("%s, %d wet frames", X.seaFlowStatus(), W.wet()))
    set(WAY, SAIL)
    SIM.run(0.3)
    local ended = X.flyOut.phase == "off" and not (State.goal and State.goal.key == "zonefly")
    local back = runUntil(function() return SIM.seatOf() ~= nil and Sea.sailTo ~= nil end, 30)
    check("switched back to the boat: the flight ends, you are on your boat again and it sails", ended and back and #SIM.boatsBought == n0 + 1,
        X.flyOut.phase .. " | " .. X.seaFlowStatus())
    check("Fly me there with a purchase under way: it stops, nothing is bought", (function()
        set(START, false)
        SIM.stand()
        clearBoats()
        B.adopted = nil
        SIM.placePlayer(V3(0, 13, 0))
        set(START, true)
        runUntil(function() return B.busy end, 5)
        local was = B.busy
        set(WAY, FLY)
        SIM.run(2)
        return was and not B.busy and #SIM.boatsBought == n0 + 1 and X.flyOut.phase == "fly"
    end)(), tostring(B.last) .. " | " .. X.seaFlowStatus())
    set(START, false)
    W.stop()
    dealer:Destroy()
    SIM.boatDealerPos, State.seaBoatName = dealerPos0, boat0
    B.t, B.pauseUntil, B.fails, B.adopted = -1e9, 0, 0, nil
end)

-- a boat the server holds: Boat fly and Auto drive say it, a boat that goes gets no such text
add("Boat fly and Auto drive on a boat the server holds", function(H, reg, set, check)
    local X, State = H.X, H.State
    setup(H, set, reg, SEA3, V3(3000, 20, 3000))
    local b, seat = owned(V3(3000, 2, 3000))
    SIM.sit(seat)
    SIM.rules.boatServerOwned = true
    X.held.win, X.held.text, X.held.popT, X.held.logT = nil, nil, -1e9, -1e9
    local pin = pinBoat(b, seat)
    local mark = #SIM.hubLog
    set("Sea/Keep flying forward (phones)", true)
    set("Sea/Boat fly", true)
    SIM.run(7)
    local fly, n = X.boatFlyStatus(), logCount(mark, "^%[warn%] Boat fly: the game's server moves the boats")
    set("Sea/Boat fly", false)
    set("Sea/Auto drive", true)
    SIM.run(7)
    local drive = X.driveStatus()
    check("Boat fly, held boat: says the server moves the boats and names Start, once", fly:find("does not go", 1, true) ~= nil and fly:find("Sea > Start flies YOU", 1, true) ~= nil and n == 1, n .. " | " .. fly)
    check("Auto drive, held boat: its own line says so too", drive:find("does not go", 1, true) ~= nil and drive:find("Sea > Start flies YOU", 1, true) ~= nil, drive)
    pin.stop()
    SIM.rules.boatServerOwned = nil
    SIM.run(7)
    check("a boat that does go: the text is gone", X.driveStatus():find("^Auto drive: driving") ~= nil, X.driveStatus())
    set(startKey(H), true)
    SIM.run(3)
    check("Start switches Auto drive off and flies", State.autoDrive == false and X.flyOut.phase == "fly", X.seaFlowStatus())
    set("Sea/Auto drive", true)
    SIM.run(0.5)
    check("Auto drive switches Start off", State.autoDrive and not State.seaStart and not State.seaAuto and X.flyOut.phase == "off")
    set("Sea/Auto drive", false)
    set("Sea/Keep flying forward (phones)", false)
end)

-- what can go wrong on the way: held in place, another zone, death, another job, no sea events here
add("on the way: held, another zone, death, another job", function(H, reg, set, check)
    local X, State, Config = H.X, H.State, H.Config
    local START, F = startKey(H), X.flyOut
    setup(H, set, reg, SEA3, V3(2000, 20, 9000))
    local mark = #SIM.hubLog
    set(START, true)
    SIM.run(3)
    local at = pos()
    local hold = function() root().CFrame = CFrame.new(at) end
    table.insert(SIM.postFrame, hold)
    SIM.run(12)
    local l = logFind(mark, "no progress for 10 s") or ""
    check("held in place on the way: after 10 s the Console says it, with position, goal, speed and what holds you",
        l:find("^%[warn%]") ~= nil and l:find("you are at %(") ~= nil and l:find("studs/s, measured %d") ~= nil and l:find("What holds you: ") ~= nil and X.seaFlowStatus():find("do not get on") ~= nil, l .. " | " .. X.seaFlowStatus())
    untilOff(SIM.postFrame, hold)
    local d0 = (flat(pos()) - flat(F.to)).Magnitude
    local on = runUntil(function() return (flat(pos()) - flat(F.to)).Magnitude < d0 - 1500 end, 40)
    check("let go: it gets on by itself and the card says so", on and X.seaFlowStatus():find("^Flying to danger zone Lv 6") ~= nil, X.seaFlowStatus())
    -- another zone on the way
    set("Sea/Danger zone (Sea 3)", "Lv 1")
    SIM.run(1)
    check("another zone picked on the way: it turns there at once", F.to == Config.SeaEvent.Zones["Lv 1"] and State.goal ~= nil and State.goal.key == "zonefly" and logFind(mark, "you chose another place: flying to danger zone Lv 1") ~= nil,
        X.seaFlowStatus())
    -- death: back to life, on the way again
    H.X.rb.snaps, H.X.rb.pauseUntil, H.X.rb.learned = {}, 0, nil
    hum().Health = 0
    SIM.run(0.5)
    local dead = X.seaFlowStatus()
    local again = runUntil(function() return F.phase == "fly" and pos().Y > 90 end, 15)
    check("you die on the way: said, and it flies there again once you are back", dead:find("^You died") ~= nil and again and logFind(mark, "back alive, flying to danger zone Lv 1") ~= nil, dead .. " | " .. X.seaFlowStatus())
    -- another job has the wheel, then lets go
    local P = X.xmasPriority
    if P then
        -- held every frame: the hub's own loop takes the wheel back from a job that is not running
        local take = function() P.owner = "chimney delivery" end
        table.insert(SIM.postFrame, take)
        SIM.run(1)
        local waits, key = X.seaFlowStatus(), State.goal and State.goal.key
        untilOff(SIM.postFrame, take)
        P.owner = nil
        SIM.run(1)
        check("a Christmas job has the wheel: the flight waits, names it and goes on after it", waits:find("chimney delivery", 1, true) ~= nil and key ~= "zonefly" and F.phase == "fly", waits .. " | " .. X.seaFlowStatus())
    end
    -- Sea diagnose: way, last flight, stand-up
    local lines = {}
    X.seaProbe(function(kind, text) lines[#lines + 1] = kind .. "  " .. text end)
    local all = table.concat(lines, "\n")
    check("Sea diagnose: the way chosen, the last flight with its numbers, the stand-ups", all:find("how to get there: Fly me there", 1, true) ~= nil
        and all:find("last flight: from %(.- to danger zone Lv %d at %(.-, %d+ studs | .- after %d+ s, .- studs/s on average, .- pull%-back%(s%) | stand%-up: ") ~= nil and all:find("standing up before a flight: needed %d+ time%(s%), worked %d+") ~= nil,
        all:match("[^\n]*last flight[^\n]*"))
    -- unloading takes the goal away
    X.seaUnloaded = nil
    X.seaUnload()
    check("unload: the flight's goal is cleared", State.goal == nil, tostring(State.goal and State.goal.key))
    X.seaUnloaded = nil
    set(START, false)
    -- the First Sea has no sea events
    setup(H, set, reg, SEA1, V3(0, 13, 0))
    set(START, true)
    SIM.run(1)
    check("First Sea: stays on the ground and says why", pos().Y < 20 and State.goal == nil and X.seaFlowStatus():find("^This is the First Sea") ~= nil, X.seaFlowStatus())
    set(START, false)
    -- the Second Sea has no danger zones: straight out
    setup(H, set, reg, SEA2, V3(0, 13, 0))
    set(START, true)
    SIM.run(5)
    check("Second Sea: flies straight out to sea", F.phase == "fly" and (flat(pos())).Magnitude > 1000 and X.seaFlowStatus():find("studs out to sea", 1, true) ~= nil, X.seaFlowStatus())
    set(START, false)
end)

-- Auto sea event with saved spots (one round at each, then the next), and a settings file with the old label
add("saved spots in turn, settings saved before", function(H, reg, set, check)
    local X, State, Config = H.X, H.State, H.Config
    local pg = { game:GetService("CoreGui"), game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui") }
    local function press(label)
        for _, g in ipairs(pg) do
            for _, d in ipairs(g:GetDescendants()) do
                if d:IsA("TextLabel") and d.Text == label then
                    for _, c in ipairs(d.Parent:GetDescendants()) do if c:IsA("TextButton") then SIM.fire(c, "MouseButton1Click") return true end end
                end
            end
        end
        return false
    end
    setup(H, set, reg, SEA2, V3(3000, 80, 9000))
    X.addSpot("fly9n A", V3(3000, 10, 9500), true)
    X.addSpot("fly9n B", V3(5500, 10, 9500), true)
    set("Sea/Auto sea event", true)
    local a = runUntil(function() return X.flyOut.at and X.flyOut.what == "patrol spot 1/2" end, 10)
    local b, t = runUntil(function() return X.flyOut.at and X.flyOut.what == "patrol spot 2/2" end, 120)
    check("Auto sea event with saved spots: flies to the first, looks round it, then the next", a and b, string.format("%s, next after %.0f s | %s", tostring(a), t, X.seaStatus()))
    set("Sea/Auto sea event", false)
    for _, n in ipairs({ "fly9n A", "fly9n B" }) do
        set("Teleport/Spot", n)
        press("Delete selected spot")
    end
    check("test's own spots are gone again", not X.spotsJson():find("fly9n", 1, true), X.spotsJson())
    -- a file saved by 9.2m holds Start under its old label
    setup(H, set, reg, SEA3, V3(2000, 20, 9000))
    local file0 = SIM.fs[Config.SettingsFile]
    SIM.fs[Config.SettingsFile] = [[{"autoload":false,"values":{"Sea/Start: get a boat, board it and sail (one tap)":true}}]]
    X.loadSettings()
    SIM.run(0.5)
    check("settings saved before 9.2n: Start's old label still switches Start on", State.seaStart == true and X.flyOut.phase == "fly", X.seaFlowStatus())
    SIM.fs[Config.SettingsFile] = file0
end)
