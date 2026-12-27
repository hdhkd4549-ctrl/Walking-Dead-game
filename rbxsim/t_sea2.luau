--!nocheck
-- 9.2k sea checks, under invented rules (each test puts the world back): danger zone Lv 6 by default and named on the
-- Start card; the phone joystick read through Roblox's PlayerModule flies the boat; Learn boat seat learns the game's
-- seat call when you sit in your boat by hand and boarding sends it again; Start logs every step; a seated boat that
-- does not move gets its own log line. The real game's seat call, joystick and boat ownership are not known here.
SIM.extraTests = SIM.extraTests or {}
local START = "Sea/Start: fly to the sea events and fight (one tap)"
local LEARN = "Sea/Learn boat seat (sit in your boat by hand once)"
local SEA3 = 7449423635

local function clearBoats()
    for _, b in ipairs(workspace:FindFirstChild("Boats") and workspace.Boats:GetChildren() or {}) do b:Destroy() end
end
local function owned(pos)
    local b, seat = SIM.spawnBoat(pos)
    local o = Instance.new("ObjectValue") -- the user's boats: Owner is an ObjectValue
    o.Name = "Owner"
    o.Value = game:GetService("Players").LocalPlayer
    o.Parent = b
    return b, seat
end
-- the first hub log line after mark that holds text (plain), or nil
local function logFind(mark, text)
    for i = mark + 1, #SIM.hubLog do
        local l = SIM.hubLog[i]
        if type(l) == "string" and string.find(l, text, 1, true) then return l end
    end
    return nil
end
-- the first hub log line after mark that matches a Lua pattern, or nil
local function logMatch(mark, pat)
    for i = mark + 1, #SIM.hubLog do
        local l = SIM.hubLog[i]
        if type(l) == "string" and string.find(l, pat) then return l, i end
    end
    return nil
end
local function errLines(mark)
    local out = {}
    for i = mark + 1, #SIM.hubLog do
        local l = SIM.hubLog[i]
        if type(l) == "string" and l:find("^%[err%]") then out[#out + 1] = l end
    end
    return out
end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end

table.insert(SIM.extraTests, { name = "sea 9.2k danger zone Lv 6 on the Start card", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State, Config = H.X, H.State, H.Config
    local place0, zone0 = game.PlaceId, State.seaZone
    game.PlaceId = SEA3
    check("danger zone: Lv 6 by default (vihieufarm's last zone)", zone0 == "Lv 6", tostring(zone0))
    set("Sea/How to get there", "Sail the boat") -- 9.2n: the boat way's card; the flying one is in t_seafly9n.luau
    local off = X.seaFlowStatus()
    check("Start card (off): names the zone it sails to", off:find("Sails to: danger zone Lv 6 (Sea 3)", 1, true) ~= nil, off)
    set("Sea/Danger zone (Sea 3)", "Lv 3")
    local off3 = X.seaFlowStatus()
    check("Start card: another zone from the dropdown is named at once", State.seaZone == "Lv 3" and off3:find("danger zone Lv 3", 1, true) ~= nil, off3)
    set("Sea/Danger zone (Sea 3)", "Lv 6")
    State.seaStart = true
    local to, what = X.seaSailGoal(SIM.char.HumanoidRootPart)
    State.seaStart = false
    check("Start's sail goal in the Third Sea: danger zone Lv 6", to == Config.SeaEvent.Zones["Lv 6"] and what == "danger zone Lv 6", tostring(what))
    set("Sea/How to get there", "Fly me there (no boat)")
    game.PlaceId = place0
end })

table.insert(SIM.extraTests, { name = "sea 9.2k boat fly by the PlayerModule joystick", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State = H.X, H.State
    local lp = game:GetService("Players").LocalPlayer
    local cam = workspace.CurrentCamera
    local place0, auto0 = game.PlaceId, State.boatFlyAuto
    arena(0)
    SIM.rules.moveCheck = false
    game.PlaceId = SEA3
    clearBoats()
    SIM.stand()
    for k in pairs(SIM.keys) do SIM.keys[k] = nil end
    local b, seat = owned(Vector3.new(1600, 2, 1600))
    SIM.sit(seat)
    SIM.run(0.2)
    -- a stub of Roblox's PlayerModule: require(PlayerScripts.PlayerModule):GetControls():GetMoveVector()
    local ps = lp:FindFirstChildOfClass("PlayerScripts") or lp:FindFirstChild("PlayerScripts")
    local mod = Instance.new("ModuleScript")
    mod.Name = "PlayerModule"
    mod.Parent = ps
    local vec = Vector3.zero
    local controls = { GetMoveVector = function(self) return vec end }
    SIM.D(mod).moduleValue = { GetControls = function(self) return controls end }
    X.pm.controls, X.pm.t = nil, -1e9
    cam.CFrame = CFrame.lookAt(Vector3.new(1600, 20, 1630), Vector3.new(1600, 20, 1500)) -- looking along -Z
    State.boatFlyAuto = false
    set("Sea/Boat fly", true)
    SIM.run(0.3)
    local p0 = b:GetPivot().Position
    SIM.run(0.5)
    local hover = (b:GetPivot().Position - p0).Magnitude
    vec = Vector3.new(0, 0, -1) -- the stick pushed forward
    local q0 = b:GetPivot().Position
    SIM.run(1)
    local q1 = b:GetPivot().Position
    local fwd = q1 - q0
    local status, live = X.boatFlyStatus(), X.bflyInputNow()
    vec = Vector3.new(1, 0, 0) -- the stick pushed right
    SIM.run(1)
    local side = b:GetPivot().Position - q1
    vec = Vector3.zero
    set("Sea/Boat fly", false)
    check("PlayerModule joystick: untouched, the boat hovers", hover < 1, string.format("%.1f studs", hover))
    check("PlayerModule joystick: pushed forward, the boat flies where the camera looks (-Z)", fwd.Z < -80 and math.abs(fwd.X) < 10
        and status:find("flying (PlayerModule joystick)", 1, true) ~= nil, string.format("(%.0f, %.0f, %.0f) | %s", fwd.X, fwd.Y, fwd.Z, status))
    check("PlayerModule joystick: pushed right, the boat flies to the camera's right (+X)", side.X > 80 and math.abs(side.Z) < 10,
        string.format("(%.0f, %.0f, %.0f)", side.X, side.Y, side.Z))
    check("Sea diagnose: names the live input source (PlayerModule joystick)", live:find("live now: PlayerModule joystick", 1, true) ~= nil
        and live:find("PlayerModule controls: read", 1, true) ~= nil, live)
    local lines = {}
    local okP, errP = pcall(X.seaProbe, function(kind, t) lines[#lines + 1] = kind .. "  " .. t end)
    local inLine
    for _, l in ipairs(lines) do if l:find("boat fly input:", 1, true) then inLine = l end end
    check("Sea diagnose: has the boat fly input line", okP and inLine ~= nil and inLine:find("last used while flying: PlayerModule joystick", 1, true) ~= nil,
        okP and tostring(inLine) or tostring(errP))
    -- put the world back
    mod:Destroy()
    X.pm.controls, X.pm.t = nil, -1e9
    State.boatFlyAuto = auto0
    SIM.stand()
    clearBoats()
    game.PlaceId = place0
end })

table.insert(SIM.extraTests, { name = "sea 9.2k Learn boat seat", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State, Config = H.X, H.State, H.Config
    local place0 = game.PlaceId
    local SL = X.seatLearn
    local file = Config.SeaEvent.SeatLearnFile
    arena(0)
    SIM.rules.moveCheck = false
    game.PlaceId = SEA3
    clearBoats()
    SIM.stand()
    SIM.fs[file] = nil
    SL.places, SL.loaded, SL.recent, SL.replays = {}, true, {}, 0
    -- invented rules: neither the touch nor RE/ServerSeat seats you here; the game's seat call is an invented
    -- ReplicatedStorage.SimBoatNet["RE/BoardBoat"]:FireServer("Board", <boat>) that seats you within 15 studs of its seat
    SIM.rules.touchSeats, SIM.rules.serverSeat = false, false
    local net = Instance.new("Folder")
    net.Name = "SimBoatNet"
    net.Parent = game:GetService("ReplicatedStorage")
    local re = Instance.new("RemoteEvent")
    re.Name = "RE/BoardBoat"
    re.Parent = net
    local noise = Instance.new("RemoteEvent")
    noise.Name = "RE/Ping"
    noise.Parent = net
    local boards = 0
    SIM.D(re).server = function(action, boat)
        boards = boards + 1
        if action ~= "Board" or not SIM.isInstance(boat) then return end
        local seat = boat:FindFirstChild("VehicleSeat")
        local h = SIM.char and SIM.char:FindFirstChildOfClass("Humanoid")
        local hrp = SIM.char and SIM.char:FindFirstChild("HumanoidRootPart")
        if not (seat and h and hrp) or SIM.seatOf(h) then return end
        if (hrp.Position - seat.Position).Magnitude > 15 then return end
        SIM.touchSit(h, seat)
    end
    local b, seat = owned(Vector3.new(2000, 2, 2000))
    set(LEARN, true)
    check("Learn boat seat: switches on (no hookmetamethod in the sim: the test hands over the game's calls as the hook would)", State.learnSeat == true)
    -- you walk up to your boat's seat
    SIM.placePlayer(seat.Position + Vector3.new(6, 2, 0))
    X.sit.placedT, X.seatCallT = -1e9, -1e9
    SIM.run(0.5)
    local mark = #SIM.hubLog
    -- the game's own scripts: a ping it sends all the time, then its seat call (X.seatCapture is what the hook's sink calls)
    for _ = 1, 5 do
        X.seatCapture(noise, "FireServer", table.pack("Ping"))
        SIM.run(0.1)
    end
    X.seatCapture(re, "FireServer", table.pack("Board", b))
    SIM.placePlayer(seat.Position + Vector3.new(0, 2, 0))
    re:FireServer("Board", b) -- the invented server seats you: you sat by hand
    SIM.run(1.5)
    local rec = X.seatLearned()
    check("Learn boat seat: you sit by hand, the game's call that names your boat is learned",
        rec ~= nil and rec.path == re:GetFullName() and rec.method == "FireServer" and rec.n == 2 and SIM.seatOf() == seat, rec and rec.short or tostring(SL.last))
    local a2 = rec and rec.args[2]
    check("Learn boat seat: the boat in it is kept as a slot (the boat of the moment goes in when it is sent)",
        type(a2) == "table" and a2.t == "slot" and a2.s == "boat" and a2.c == nil, rec and tostring(rec.why))
    check("Learn boat seat: a call the game sends over and over is not taken", logFind(mark, "RE/Ping:FireServer(") ~= nil
        and logFind(mark, "score 0 (the game sends it over and over)") ~= nil, logFind(mark, "RE/Ping"))
    local saved = SIM.fs[file]
    check("Learn boat seat: kept in the file for this place", type(saved) == "string" and saved:find(tostring(SEA3), 1, true) ~= nil
        and saved:find("RE/BoardBoat", 1, true) ~= nil, type(saved) == "string" and saved:sub(1, 160) or "no file")

    local rem = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
    local commF = rem and rem:FindFirstChild("CommF_") or re
    local sc, why = X.seatScore({ remote = commF, method = "InvokeServer", args = table.pack("BuyBoat", "PirateSloop"), shape = "t_sea2 buy" }, { seat = seat, boat = b })
    check("Learn boat seat: a purchase (BuyBoat names a boat) is never learned", sc == 0 and why:find("never sent again", 1, true) ~= nil, sc .. " | " .. why)

    -- boarding a new boat sends it again, read back from the file as after a rejoin
    SIM.stand()
    b:Destroy()
    local b2, seat2 = owned(Vector3.new(2200, 2, 2000))
    SIM.placePlayer(seat2.Position + Vector3.new(0, 30, 50))
    SIM.run(0.2)
    SL.places, SL.loaded = {}, false
    X.sit.t, X.sit.calls = 0, 0
    mark = #SIM.hubLog
    local boards0, replays0 = boards, SL.replays
    local t0, sat = SIM.now, false
    while SIM.now - t0 < 6 do
        if X.sitOnBoat(b2) then
            sat = true
            break
        end
        SIM.run(0.1)
    end
    local last = SIM.lastCall(re)
    check("boarding: sends the learned call (read back from the file) for the new boat, and it seats you",
        sat and SIM.seatOf() == seat2 and boards > boards0 and SL.replays > replays0 and last ~= nil and last.args[1] == "Board" and last.args[2] == b2,
        string.format("seated %s | %s | calls %d", tostring(sat), tostring(X.sit.state), boards - boards0))
    SIM.run(0.7)
    local l1 = logFind(mark, "boarding try 1: sent the learned call ReplicatedStorage.SimBoatNet.RE/BoardBoat:FireServer; RE/ServerSeat Sit")
    local l2 = logFind(mark, "boarding try 1, 0.5 s later: Humanoid.Sit true, SeatPart none, Weld SeatWeld to you, seated (by weld)")
    local l3 = logFind(mark, "boarding: seated after 1 try(s)")
    check("boarding log: the try says what was sent, 0.5 s later Sit / SeatPart / weld, then seated", l1 ~= nil and l2 ~= nil and l3 ~= nil,
        tostring(l1 or logFind(mark, "boarding try")) .. " | " .. tostring(l2) .. " | " .. tostring(l3))
    check("Learn boat seat: a seat by the hub's own boarding is not learned", tostring(SL.last):find("seated by the hub's boarding", 1, true) ~= nil, tostring(SL.last))
    local lines = {}
    local okP, errP = pcall(X.seaProbe, function(kind, t) lines[#lines + 1] = kind .. "  " .. t end)
    local found
    for _, l in ipairs(lines) do if l:find("learned boat seat call", 1, true) then found = l end end
    check("Sea diagnose: without hookmetamethod it says so, and shows the call kept from before",
        okP and found ~= nil and found:find("needs hookmetamethod", 1, true) ~= nil and found:find("RE/BoardBoat", 1, true) ~= nil, okP and tostring(found) or tostring(errP))
    check("Learn boat seat: no [err] lines", #errLines(mark) == 0, errLines(mark)[1])

    -- put the world back
    set(LEARN, false)
    SIM.stand()
    clearBoats()
    net:Destroy()
    SIM.fs[file] = nil
    SL.places, SL.loaded, SL.recent = {}, true, {}
    SIM.rules.touchSeats, SIM.rules.serverSeat = true, true
    game.PlaceId = place0
end })

table.insert(SIM.extraTests, { name = "sea 9.2k Start step log", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State, Sea = H.X, H.State, H.Sea
    local place0, boatName0, dealerPos0 = game.PlaceId, State.seaBoatName, SIM.boatDealerPos
    arena(0)
    SIM.rules.moveCheck = false
    game.PlaceId = SEA3
    clearBoats()
    SIM.stand()
    local dealer = SIM.addBoatDealer(Vector3.new(2600, 10, 2600))
    State.seaBoatName = "PirateSloop"
    local B = X.boatBuy
    B.t, B.pauseUntil, B.fails, B.adopted = -1e9, 0, 0, nil
    -- the first boarding tries do not seat you (invented), so step 3 and its tries show in the log
    SIM.rules.touchSeats, SIM.rules.serverSeat = false, false
    SIM.placePlayer(Vector3.new(2600, 30, 2900))
    set("Sea/How to get there", "Sail the boat") -- 9.2n: the four steps are the boat way's
    local mark = #SIM.hubLog
    set(START, true)
    local t0, seen3 = SIM.now, nil
    while SIM.now - t0 < 40 do
        SIM.run(0.25)
        if X.seaFlow.step == 3 and not seen3 then seen3 = SIM.now end
        if seen3 and SIM.now - seen3 > 2.5 then SIM.rules.serverSeat = true end
        if X.seaFlow.step == 4 and SIM.seatOf() and Sea.sailTo then break end
    end
    SIM.run(6) -- one sailing window of 5 s
    local helper = workspace:FindFirstChild("BrandzSailHelper")
    local helperOk = helper ~= nil and helper.Anchored == true and helper.CanCollide == false and helper.Transparency == 1
    set(START, false)
    set("Sea/How to get there", "Fly me there (no boat)")
    SIM.run(0.6)
    -- each line, and the lines it must come after (lines from different loops may come in either order otherwise)
    local want = {
        { "%[sea%] Start: on, sails to danger zone Lv 6 %(Sea 3%)", "Start on names the zone", {} },
        { "%[sea%] boats: flying to Boat Dealer at .-, %d+ studs", "the flight to the dealer, with its distance", { 1 } },
        { "%[sea%] Start: Step 2 of 4: buying PirateSloop at Boat Dealer, %d+ studs", "step 2 with the dealer distance", { 1 } },
        { "%[sea%] boats: BuyBoat%(PirateSloop%) answered true", "the buy answer", { 2, 3 } },
        { "%[sea%] Start: Step 3 of 4: boarding your PirateSloop %(yours by [^)]+%), %d+ studs", "step 3 with the seat distance", { 4 } },
        { "%[sea%] boarding try 1: sent RE/ServerSeat Sit", "the first seat call", { 4 } },
        { "%[sea%] boarding try 1, 0%.5 s later: Humanoid%.Sit false, SeatPart none, no weld to you, not seated", "the state after it", { 6 } },
        { "%[sea%] boarding: seated after %d+ try%(s%)", "seated, after how many tries", { 6 } },
        { "%[sea%] Start: Step 4 of 4: sailing to danger zone Lv 6, %d+ studs", "step 4 with the distance to the zone", { 8 } },
        { "%[sea%] sailing to danger zone Lv 6: the boat moved %d+ studs in 5 s %(the hub moved it %d+%), %d+ studs to go", "studs per 5 s and the distance left", { 8 } },
    }
    local missing, at = {}, {}
    for k, w in ipairs(want) do
        local l, i = logMatch(mark, w[1])
        at[k] = i
        if not l then
            missing[#missing + 1] = w[2]
        else
            for _, before in ipairs(w[3]) do
                if at[before] and i < at[before] then missing[#missing + 1] = w[2] .. " (before: " .. want[before][2] .. ")" end
            end
        end
    end
    check("Start log: one line per step and reason, in order: zone, dealer distance, buy answer, seat distance, seat calls and their state, sailing",
        #missing == 0, #missing > 0 and ("missing: " .. table.concat(missing, "; ")) or nil)
    -- one line per change: the same boarding text is not written again and again
    local n3 = 0
    for i = mark + 1, #SIM.hubLog do
        local l = SIM.hubLog[i]
        if type(l) == "string" and l:find("[sea] Start: Step 3 of 4:", 1, true) then n3 = n3 + 1 end
    end
    check("Start log: step 3 is not repeated every tick", n3 >= 1 and n3 <= 6, n3 .. " step 3 line(s)")
    local l5 = logMatch(mark, "sailing to danger zone Lv 6: the boat moved (%d+) studs")
    local moved = l5 and tonumber(l5:match("the boat moved (%d+) studs")) or 0
    check("Start: sailing moves the boat on the helper part at sail speed (about 1500 studs per 5 s at 300)", moved > 1000 and helperOk,
        string.format("%s | helper %s", tostring(l5), tostring(helperOk)))
    check("Start off: the helper part is put away", workspace:FindFirstChild("BrandzSailHelper") == nil)
    check("Start log: no [err] lines", #errLines(mark) == 0, errLines(mark)[1])
    -- put the world back
    SIM.stand()
    clearBoats()
    dealer:Destroy()
    SIM.boatDealerPos = dealerPos0
    B.t, B.pauseUntil, B.fails, B.adopted = -1e9, 0, 0, nil
    SIM.rules.touchSeats, SIM.rules.serverSeat = true, true
    game.PlaceId, State.seaBoatName = place0, boatName0
end })

table.insert(SIM.extraTests, { name = "sea 9.2k seated boat that does not move", fn = function(H, reg, set, check, arena, threadErrors)
    local X = H.X
    local place0 = game.PlaceId
    arena(0)
    SIM.rules.moveCheck = false
    game.PlaceId = SEA3
    clearBoats()
    SIM.stand()
    local b, seat = owned(Vector3.new(3000, 2, 3000))
    SIM.sit(seat)
    SIM.run(0.2)
    local pin = b:GetPivot()
    -- invented rule: the server owns the boat (the sim's isnetworkowner says false for it) and puts it back every frame;
    -- this check is about the helper part, so Sail with is set to it (t_sea3 has the game's controls)
    SIM.rules.boatServerOwned = true
    set("Sea/Sail with", "Move the boat (helper part)")
    local function holdBack()
        if not b.Parent then return end
        b:PivotTo(pin)
        local hrp = SIM.char and SIM.char:FindFirstChild("HumanoidRootPart")
        if hrp and SIM.seatOf() == seat then hrp.CFrame = seat.CFrame * CFrame.new(0, 2, 0) end
    end
    table.insert(SIM.postFrame, holdBack)
    set("Sea/How to get there", "Sail the boat") -- 9.2n
    local mark = #SIM.hubLog
    set("Sea/Auto sea event", true)
    local ahead = 0
    for _ = 1, 28 do
        SIM.run(0.25)
        local h = workspace:FindFirstChild("BrandzSailHelper")
        if h then ahead = math.max(ahead, (flat(h.Position) - flat(pin.Position)).Magnitude) end
    end
    set("Sea/Auto sea event", false)
    set("Sea/How to get there", "Fly me there (no boat)")
    for i = #SIM.postFrame, 1, -1 do
        if SIM.postFrame[i] == holdBack then table.remove(SIM.postFrame, i) end
    end
    SIM.run(0.3)
    check("held-back boat: it stays where the invented server puts it", (flat(b:GetPivot().Position) - flat(pin.Position)).Magnitude < 5)
    local l = logFind(mark, "sailing: seated, but the boat does not move")
    check("held-back boat: the sea log says seated but not moving, with isnetworkowner of the seat",
        l ~= nil and l:find("the hub moved it on the helper part every frame, but it stayed", 1, true) ~= nil and l:find("isnetworkowner(seat) false", 1, true) ~= nil, tostring(l))
    check("held-back boat: the helper part goes on from its own place each frame (vihieufarm's mover), not from the held boat",
        ahead > 100, string.format("%.0f studs ahead at most", ahead))
    check("held-back boat: switching off puts the helper part away", workspace:FindFirstChild("BrandzSailHelper") == nil)
    local W = X.sail.lastWin
    check("held-back boat: the sail window is kept for Sea diagnose", W ~= nil and W.real < 20 and W.asked > 500,
        W and string.format("real %.0f, asked %.0f", W.real, W.asked) or "none")
    -- put the world back
    SIM.rules.boatServerOwned = nil
    set("Sea/Sail with", "Auto")
    X.bdrive.helperWorks = nil
    SIM.stand()
    clearBoats()
    game.PlaceId = place0
end })
