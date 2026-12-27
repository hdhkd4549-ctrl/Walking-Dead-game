--!nocheck
-- 9.2j travel and boarding checks for the user's 9.2i report:
-- 1. the Teleport and reset test trip picked "Observatory", an island point about 6000 studs under the Christmas village:
--    points deep under the sea (and in a chimney room) are no islands.
-- 2. "trips start at 252 ... 9 pull-backs, 0 clean trips" in a Christmas session where the game itself moved the player
--    into chimney rooms: a jump that does not put you back where you were is the game moving you, not a pull-back.
-- 3. the boat's seat (a Part named VehicleSeat): standing on it and its touch did not seat the user. The hub now also
--    sends the game's own seat call, Modules.Net["RE/ServerSeat"]:FireServer("Sit", seat), recorded at the chimney room's
--    cannon. The sim's server seats you on that call (invented: what the real server does with it on a boat is unknown).
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}

table.insert(SIM.extraTests, { name = "travel 9.2j island points and pull-backs", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State = H.X, H.State
    local T = X.tpr
    SIM.rules.mobsAttack = false
    arena(0)

    -- 1. a Locations marker 6000 studs under the map is skipped, one on the surface is kept
    local wo = workspace:FindFirstChild("_WorldOrigin")
    local madeWo = wo == nil
    if madeWo then wo = Instance.new("Folder") wo.Name = "_WorldOrigin" wo.Parent = workspace end
    local loc = wo:FindFirstChild("Locations")
    local madeLoc = loc == nil
    if madeLoc then loc = Instance.new("Folder") loc.Name = "Locations" loc.Parent = wo end
    local deep = Instance.new("Part")
    deep.Name = "Observatory"
    deep.CFrame = CFrame.new(-1042, -6000, -14517)
    deep.Parent = loc
    local top = Instance.new("Part")
    top.Name = "Sim Harbor"
    top.CFrame = CFrame.new(900, 12, -900)
    top.Parent = loc
    T.cache.t = -1e9
    local names = {}
    for _, p in ipairs(T.islandPoints()) do names[p.name] = true end
    check("island points: a marker 6000 studs under the map is no island, a surface one is kept", not names.Observatory and names["Sim Harbor"] == true
        and T.cache.probe:find("1 under the map skipped: Observatory", 1, true) ~= nil, T.cache.probe)
    deep:Destroy()
    top:Destroy()
    if madeLoc then loc:Destroy() end
    if madeWo then wo:Destroy() end
    T.cache.t = -1e9

    -- 2. while flying: a big jump the game makes (to a place you never were) is no pull-back; a jump back to where you
    --    were a second ago is one
    set("Farm/Travel speed (uncalibrated)", 375)
    SIM.rules.moveCheck = false
    local rb = X.rb
    local function flight(to)
        SIM.placePlayer(Vector3.new(0, 50, 0))
        SIM.step()
        local arrived = false
        H.travelTo(CFrame.new(to), function() arrived = true end)
        return function() return arrived end
    end
    local total0, games0 = rb.total, rb.gameMoves or 0
    local mark = #SIM.hubLog
    rb.gameMoveLog = nil
    local done = flight(Vector3.new(3000, 50, 0))
    SIM.run(1)
    SIM.placePlayer(Vector3.new(-2500, 50, 900)) -- "behind" you, somewhere new: a chimney room, a cannon, a portal
    SIM.run(0.5)
    check("pull-backs: a jump by the game to a new place is not counted and logged as the game moving you",
        rb.total == total0 and (rb.gameMoves or 0) == games0 + 1 and (function()
            for i = mark + 1, #SIM.hubLog do if SIM.hubLog[i]:find("anti snap-back: the game moved you", 1, true) then return true end end
            return false
        end)(),
        string.format("pull-backs %d -> %d, game moves %d -> %d", total0, rb.total, games0, rb.gameMoves or 0))
    H.clearGoal()
    SIM.run(0.2)

    local total1 = rb.total
    done = flight(Vector3.new(3000, 50, 0))
    SIM.run(0.4)
    local was = SIM.char.HumanoidRootPart.Position
    SIM.run(1)
    SIM.placePlayer(was) -- the server puts you back where it last accepted you
    SIM.run(0.3)
    check("pull-backs: a jump back to where you were a second ago still counts", rb.total == total1 + 1,
        string.format("pull-backs %d -> %d, at %s", total1, rb.total, tostring(was)))
    local st = X.rbStatus()
    H.clearGoal()
    SIM.run(0.2)
    rb.learned, rb.cap = nil, nil -- later checks fly at the slider again
    check("pull-backs: the status counts the game's moves apart", st:find("1 moves by the game (not counted)", 1, true) ~= nil or st:find("moves by the game (not counted)", 1, true) ~= nil, tostring(st))
end })

table.insert(SIM.extraTests, { name = "sea 9.2j boarding by the game's seat call", fn = function(H, reg, set, check, arena, threadErrors)
    local X = H.X
    local lp = game:GetService("Players").LocalPlayer
    local place0 = game.PlaceId
    arena(0)
    SIM.rules.moveCheck = false
    game.PlaceId = 7449423635 -- Sea 3
    for _, b in ipairs(workspace:FindFirstChild("Boats") and workspace.Boats:GetChildren() or {}) do b:Destroy() end
    SIM.stand()
    local b, seat = SIM.spawnBoat(Vector3.new(800, 2, 800))
    local owner = Instance.new("ObjectValue")
    owner.Name = "Owner"
    owner.Value = lp
    owner.Parent = b
    -- the touch does nothing here (the user's game: standing on it and its touch left you standing)
    SIM.rules.touchSeats = false
    SIM.placePlayer(Vector3.new(800, 30, 760))
    SIM.run(0.2)
    X.sit.t = 0
    local calls0 = SIM.stats.serverSeat or 0
    local t0, sat = SIM.now, false
    while SIM.now - t0 < 6 do
        if X.sitOnBoat(b) then sat = true break end
        SIM.run(0.1)
    end
    local sp, _, how = X.seatedOn()
    local last = SIM.lastCall(SIM.netRemotes.serverSeat)
    check("boarding: the game's seat call (RE/ServerSeat Sit, the seat Part) seats you when the touch does not",
        sat and sp == seat and (SIM.stats.serverSeat or 0) > calls0 and last ~= nil and last.args[1] == "Sit" and last.args[2] == seat,
        string.format("seated %s on %s by %s after %.1f s | %s", tostring(sat), tostring(sp), tostring(how), SIM.now - t0, tostring(X.sit.state)))
    -- standing up from another boat's seat sends Stand first
    local b2 = SIM.spawnBoat(Vector3.new(1200, 2, 800))
    local owner2 = Instance.new("ObjectValue")
    owner2.Name = "Owner"
    owner2.Value = lp
    owner2.Parent = b2
    owner:Destroy() -- the first boat is not yours any more: you sit in someone's boat
    X.sit.t = 0
    X.sitOnBoat(b2)
    local stand = SIM.lastCall(SIM.netRemotes.serverSeat)
    check("boarding: in another boat's seat, the game's Stand call comes first", stand ~= nil and stand.args[1] == "Stand" and X.seatedOn() == nil,
        stand and tostring(stand.args[1]) or "no call")
    local lines = {}
    local okD, errD = pcall(X.seaProbe, function(kind, t) lines[#lines + 1] = t end)
    local found
    for _, l in ipairs(lines) do if l:find("seat call (game's own", 1, true) then found = l end end
    check("Sea diagnose names the seat call and how often it was sent", okD and found ~= nil and found:find("Modules.Net.RE/ServerSeat", 1, true) ~= nil
        and found:find(" time(s) this session", 1, true) ~= nil, okD and tostring(found) or tostring(errD))
    SIM.rules.touchSeats = true
    SIM.stand()
    for _, bb in ipairs(workspace.Boats:GetChildren()) do bb:Destroy() end
    game.PlaceId = place0
end })
