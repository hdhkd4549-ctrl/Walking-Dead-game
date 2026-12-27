--!nocheck
-- 9.2l sailing a boat the server owns. The user's 9.2k log (Sea 3): isnetworkowner(seat) false, the boat moved 43 studs
-- in 5 s while the hub moved it 1504 on the helper part, and the game itself sent ReplicatedStorage.Modules.Net
-- "UE/BoatInput":FireServer(buffer) 230 times while you sat. Invented here (the server's real rules are not known): the
-- server keeps the boat where it says every frame and moves it (40 studs/s, turning 45 degrees/s) only from the one kind
-- of input each check accepts: the W/A/D keys, the PlayerModule joystick, or UE/BoatInput buffers (byte 0: 1 forward;
-- byte 1: 1 left, 2 right) that the game's own script sends from your hands.
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}
local SEA3 = 7449423635

local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function clearBoats()
    for _, b in ipairs(workspace:FindFirstChild("Boats") and workspace.Boats:GetChildren() or {}) do b:Destroy() end
end
local function owned(pos)
    local b, seat = SIM.spawnBoat(pos)
    local o = Instance.new("ObjectValue")
    o.Name = "Owner"
    o.Value = game:GetService("Players").LocalPlayer
    o.Parent = b
    return b, seat
end
local function logFind(mark, text)
    for i = mark + 1, #SIM.hubLog do if SIM.hubLog[i]:find(text, 1, true) then return SIM.hubLog[i] end end
    return nil
end
local function angleTo(cf, to)
    local look = flat(cf.LookVector).Unit
    local dir = flat(to - cf.Position).Unit
    return math.deg(math.acos(math.clamp(look:Dot(dir), -1, 1)))
end

-- a fresh server-owned boat at (3000, 2, 3000), facing -Z, you in it; the hub's driver forgets earlier checks
local function setup(H)
    local X = H.X
    SIM.rules.moveCheck = false
    game.PlaceId = SEA3
    clearBoats()
    SIM.stand()
    for k in pairs(SIM.keys) do SIM.keys[k] = nil end
    local b, seat = owned(Vector3.new(3000, 2, 3000))
    SIM.sit(seat)
    SIM.run(0.2)
    SIM.rules.boatServerOwned = true
    local B = X.bdrive
    B.way, B.trial, B.tried, B.works, B.sign, B.failT, B.helperWorks = nil, nil, {}, nil, 1, nil, nil
    B.fwd, B.left, B.right, B.idle, B.capN, B.remote, B.log = {}, {}, {}, nil, 0, nil, "not used yet"
    X.sail.stuck = 0
    return b, seat
end
-- the invented server: read() gives (forward, turn) with turn 1 left, -1 right
local function server(b, seat, read)
    local S = { cf = b:GetPivot() }
    S.fn = function(dt)
        if not b.Parent then return end
        dt = math.min(dt or 1 / 60, 0.1)
        local fwd, turn = read()
        local cf = S.cf
        if turn ~= 0 then cf = cf * CFrame.Angles(0, math.rad(45) * turn * dt, 0) end
        if fwd then cf = cf + flat(cf.LookVector).Unit * 40 * dt end
        S.cf = cf
        b:PivotTo(cf)
        seat.AssemblyLinearVelocity = fwd and flat(cf.LookVector).Unit * 40 or Vector3.zero
        local hrp = SIM.char and SIM.char:FindFirstChild("HumanoidRootPart")
        if hrp and SIM.seatOf() == seat then hrp.CFrame = seat.CFrame * CFrame.new(0, 2, 0) end
    end
    table.insert(SIM.postFrame, S.fn)
    S.stop = function()
        for i = #SIM.postFrame, 1, -1 do if SIM.postFrame[i] == S.fn then table.remove(SIM.postFrame, i) end end
    end
    return S
end
local function playerModule()
    local lp = game:GetService("Players").LocalPlayer
    local ps = lp:FindFirstChildOfClass("PlayerScripts") or lp:FindFirstChild("PlayerScripts")
    local old = ps:FindFirstChild("PlayerModule")
    if old then old:Destroy() end
    local mod = Instance.new("ModuleScript")
    mod.Name = "PlayerModule"
    mod.Parent = ps
    local P = { vec = Vector3.zero }
    local own = function(self) return P.vec end
    P.own = own
    P.controls = { GetMoveVector = own }
    SIM.D(mod).moduleValue = { GetControls = function(self) return P.controls end }
    P.mod = mod
    return P
end
local function sail(H, set, seconds, b, to)
    local d0 = (flat(b:GetPivot().Position) - flat(to)).Magnitude
    set("Sea/How to get there", "Sail the boat") -- 9.2n: the second choice now
    set("Sea/Auto sea event", true)
    SIM.run(seconds)
    local d1 = (flat(b:GetPivot().Position) - flat(to)).Magnitude
    return d0 - d1
end
local function finish(H, set, S)
    set("Sea/Auto sea event", false)
    SIM.run(0.3)
    if S then S.stop() end
    SIM.rules.boatServerOwned = nil
    SIM.stand()
    clearBoats()
end

table.insert(SIM.extraTests, { name = "sea 9.2l boat the server owns: the game's controls", fn = function(H, reg, set, check, arena, threadErrors)
    getfenv()
    local X, State, Config = H.X, H.State, H.Config
    local place0 = game.PlaceId
    arena(0)
    local to = Config.SeaEvent.Zones["Lv 6"]
    set("Sea/Danger zone (Sea 3)", "Lv 6")
    set("Sea/Sail with", "Auto")
    local KC = Enum.KeyCode

    -- 1. the server takes the W/A/D keys: the hub holds W, turns toward Lv 6 with A, and lets go when switched off
    do
        local b, seat = setup(H)
        local S = server(b, seat, function()
            return SIM.keys[KC.W] == true, (SIM.keys[KC.A] and 1 or 0) - (SIM.keys[KC.D] and 1 or 0)
        end)
        local mark = #SIM.hubLog
        local gain = sail(H, set, 14, b, to)
        local ang = angleTo(b:GetPivot(), to)
        check("server-owned boat, keys: Auto drives it with the game's controls, not the helper part", X.bdrive.active == true
            and workspace:FindFirstChild("BrandzSailHelper") == nil and logFind(mark, "game controls: driving with the W/A/D keys") ~= nil,
            tostring(logFind(mark, "game controls:")))
        check("server-owned boat, keys: the boat goes toward the zone and turns to face it", gain > 250 and ang < 20,
            string.format("%.0f studs nearer, %.0f degrees off", gain, ang))
        check("server-owned boat, keys: the try is noted as working", logFind(mark, "the W/A/D keys (VirtualInputManager) moves the boat") ~= nil
            and X.bdriveStatus():find("works the W/A/D keys", 1, true) ~= nil, X.bdriveStatus())
        finish(H, set, S)
        check("server-owned boat, keys: switched off, every key is let go", not SIM.keys[KC.W] and not SIM.keys[KC.A] and not SIM.keys[KC.D]
            and logFind(mark, "game controls: let go") ~= nil and X.bdrive.active == false)
    end

    -- 2. keys do nothing, the joystick does: the hub tries the keys, then the PlayerModule move vector, and gives it back
    do
        local P = playerModule()
        local b, seat = setup(H)
        X.pm.controls, X.pm.t = nil, -1e9
        local S = server(b, seat, function()
            local v = P.controls:GetMoveVector()
            return v.Z < -0.5, (v.X < -0.3 and 1) or (v.X > 0.3 and -1) or 0
        end)
        local mark = #SIM.hubLog
        local gain = sail(H, set, 16, b, to)
        check("server-owned boat, joystick: the keys did not move it, so the next way was tried", logFind(mark, "the W/A/D keys (VirtualInputManager): the boat moved") ~= nil,
            tostring(logFind(mark, "game controls:")))
        check("server-owned boat, joystick: the move vector moves it toward the zone", logFind(mark, "the joystick (PlayerModule move vector) moves the boat") ~= nil
            and gain > 200, string.format("%.0f studs nearer", gain))
        finish(H, set, S)
        check("server-owned boat, joystick: switched off, the joystick is the game's again", P.controls.GetMoveVector == P.own and not SIM.keys[KC.W])
        P.mod:Destroy()
        X.pm.controls, X.pm.t = nil, -1e9
    end

    -- 3. only the game's boat input moves it: the user drives by hand once, the hub keeps that input, later sends it again
    -- and holds the game's own idle input back meanwhile (the stand-in hook as in t_remotelog: checkcaller is false
    -- only while SIM.gameScript is set)
    do
        local HS = getgenv().BFHub_HookState
        local Cap = H.Cap
        local M = SIM.methods
        local fire0, invoke0 = M.FireServer, M.InvokeServer
        local saved = { hook = Cap.hook, cc = Cap.checkcaller, installed = HS.installed }
        local hookFn, cur
        hookmetamethod = function(_, name, fn)
            if name ~= "__namecall" then return nil end
            hookFn = fn
            return function(self, ...)
                if cur == "InvokeServer" then return invoke0(self, ...) end
                return fire0(self, ...)
            end
        end
        getnamecallmethod = function() return cur end
        checkcaller = function() return not SIM.gameScript end
        local function via(method, orig)
            return function(self, ...)
                if not hookFn then return orig(self, ...) end
                local prev = cur
                cur = method
                local r = table.pack(pcall(hookFn, self, ...))
                cur = prev
                if not r[1] then error(r[2], 2) end
                return table.unpack(r, 2, r.n)
            end
        end
        M.FireServer, M.InvokeServer = via("FireServer", fire0), via("InvokeServer", invoke0)
        Cap.hook, Cap.checkcaller, HS.installed = true, true, false

        local RS = game:GetService("ReplicatedStorage")
        local mods = RS:FindFirstChild("Modules") or Instance.new("Folder")
        mods.Name = "Modules"
        mods.Parent = RS
        local net = Instance.new("Folder")
        net.Name = "Net"
        net.Parent = mods
        local input = Instance.new("RemoteEvent")
        input.Name = "UE/BoatInput"
        input.Parent = net

        local P = playerModule()
        local b, seat = setup(H)
        X.pm.controls, X.pm.t = nil, -1e9
        local srv = { fwd = false, turn = 0, t = -1e9, idle = 0 }
        SIM.D(input).server = function(buf)
            if typeof(buf) ~= "buffer" or buffer.len(buf) < 2 then return end
            local f, tn = buffer.readu8(buf, 0), buffer.readu8(buf, 1)
            srv.fwd, srv.turn, srv.t = f == 1, (tn == 1 and 1) or (tn == 2 and -1) or 0, SIM.now
            if f == 0 then srv.idle = srv.idle + 1 end
        end
        local S = server(b, seat, function()
            if SIM.now - srv.t > 0.3 then return false, 0 end
            return srv.fwd, srv.turn
        end)
        -- the game's own boat script: ten times a second while you sit, what your hands do
        local hand = { f = 0, t = 0 }
        local alive = true
        task.spawn(function()
            while alive do
                if SIM.seatOf() == seat then
                    local buf = buffer.create(2)
                    buffer.writeu8(buf, 0, hand.f)
                    buffer.writeu8(buf, 1, hand.t)
                    SIM.gameScript = true
                    pcall(function() input:FireServer(buf) end)
                    SIM.gameScript = false
                end
                task.wait(0.1)
            end
        end)
        set("Misc/Remote logger", true) -- puts the hub's hook in (the remote logger is the simplest switch that does)
        set("Misc/Remote logger", false)
        -- the user drives by hand: forward, a little left, a little right, then lets go
        P.vec, hand.f, hand.t = Vector3.new(0, 0, -1), 1, 0
        SIM.run(1.5)
        P.vec, hand.t = Vector3.new(-0.6, 0, -0.8), 1
        SIM.run(0.8)
        P.vec, hand.t = Vector3.new(0.6, 0, -0.8), 2
        SIM.run(0.8)
        P.vec, hand.f, hand.t = Vector3.zero, 0, 0
        SIM.run(1)
        local B = X.bdrive
        check("boat input: the hub kept the game's buffers from your driving (forward, left, right and idle)", #B.fwd > 0 and #B.left > 0 and #B.right > 0
            and B.idle ~= nil and B.remote == input, string.format("forward %d, left %d, right %d, idle %s", #B.fwd, #B.left, #B.right, tostring(B.idle ~= nil)))
        local st = X.bdriveStatus()
        check("boat input: Sea diagnose shows the bytes of your forward input", st:find("buffer[2] 01 00", 1, true) ~= nil, st)

        local mark = #SIM.hubLog
        set("Sea/Auto sea event", true)
        SIM.run(9) -- the keys and the joystick get their tries first
        local idle0 = srv.idle
        local d0 = (flat(b:GetPivot().Position) - flat(to)).Magnitude
        SIM.run(10)
        local d1 = (flat(b:GetPivot().Position) - flat(to)).Magnitude
        local idleDuring = srv.idle - idle0
        check("boat input: after the keys and the joystick, your own input moves the boat", logFind(mark, "your own recorded boat input (UE/BoatInput) moves the boat") ~= nil
            and d0 - d1 > 200, string.format("%.0f studs nearer | %s", d0 - d1, tostring(logFind(mark, "game controls:"))))
        check("boat input: the game's own idle input is held back while the hub sends yours", idleDuring == 0, string.format("%d idle buffers reached the server", idleDuring))
        set("Sea/Auto sea event", false)
        SIM.run(0.3)
        local idle1 = srv.idle
        SIM.run(1) -- still seated: the game's script goes on sending
        check("boat input: switched off, the game's own input goes through again", srv.idle > idle1 and HS.dropRemote == nil,
            string.format("%d idle buffers after", srv.idle - idle1))
        finish(H, set, S)
        alive = false
        SIM.run(0.2)
        M.FireServer, M.InvokeServer = fire0, invoke0
        Cap.hook, Cap.checkcaller, HS.installed = saved.hook, saved.cc, saved.installed
        hookmetamethod, getnamecallmethod, checkcaller = nil, nil, nil
        net:Destroy()
        P.mod:Destroy()
        X.pm.controls, X.pm.t = nil, -1e9
    end

    -- 4. the turn keys work the other way round on this boat: the hub sees the goal drift off and turns the other way
    do
        local b, seat = setup(H)
        local S = server(b, seat, function()
            return SIM.keys[KC.W] == true, (SIM.keys[KC.D] and 1 or 0) - (SIM.keys[KC.A] and 1 or 0)
        end)
        local mark = #SIM.hubLog
        sail(H, set, 16, b, to)
        local ang = angleTo(b:GetPivot(), to)
        check("server-owned boat, swapped turn keys: the hub learns to turn the other way and faces the zone",
            logFind(mark, "turning the other way") ~= nil and ang < 30, string.format("%.0f degrees off | %s", ang, tostring(logFind(mark, "turning"))))
        finish(H, set, S)
    end

    X.bdrive.sign, X.bdrive.works, X.bdrive.tried = 1, nil, {}
    set("Sea/How to get there", "Fly me there (no boat)")
    game.PlaceId = place0
end })
