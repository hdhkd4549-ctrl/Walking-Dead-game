--!nocheck
-- 9.2n Christmas deliveries from the chimney to the fireplace. The tester's 9.2m report (Dec 27 2026, phone, no log): auto
-- chimney "doesnt let you in the chimney it goes under it and doesn't even let you in"; "when you turn it off and do get in
-- the quest It doesnt auto do the quest It just starts flying you to no where"; the user: "The talking to the NPCs, it
-- doesn't work".
-- Names of objects and calls come from the user's 9.2i report (see t_xmas2). EVERY SERVER RULE HERE IS INVENTED, shaped
-- after fan guides (Dec 2026), nothing was measured in the game:
--   * you fall (SIM.rules.playerGravity) and a chimney is hollow: let go in its mouth you are under the roof a second later
--   * ChimneyJump counts only within 6 studs of an open mouth while a round runs; the house is made for you at the jump, at
--     the same place every time, and its second half comes 0.6 s later
--   * "plain": Give Gift takes the present; "elves": Give Gift opens a dialogue with Special Delivery and coal; "snow": the
--     resident's "?" reacts only to a real tap, then three snowmen have to be beaten; "tyrant": he takes no damage before he
--     got the present; "empty": "Nobody's home right now. Try another chimney!"
--   * Give Gift is on only while you stand at the gift spot; you leave through ExitZone (the fireplace)
-- A pass says how the hub behaves under these rules, not that the real game lets it.
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}
local V3 = Vector3.new

local function part(name, size, pos, parent)
    local p = Instance.new("Part")
    p.Name = name
    p.Size = size
    p.CFrame = CFrame.new(pos)
    p.Anchored = true
    p.Parent = parent
    return p
end
local function logFrom(i0, pat)
    for i = i0 + 1, #SIM.hubLog do if SIM.hubLog[i]:find(pat, 1, true) then return SIM.hubLog[i] end end
    return nil
end
local function countLog(i0, pat)
    local n = 0
    for i = i0 + 1, #SIM.hubLog do if SIM.hubLog[i]:find(pat, 1, true) then n = n + 1 end end
    return n
end

table.insert(SIM.extraTests, { name = "christmas houses (9.2n)", fn = function(H, reg, set, check, arena, threadErrors)
    getfenv()
    local X = H.X
    local C = X.xmasC
    local lp = game:GetService("Players").LocalPlayer
    local RS = game:GetService("ReplicatedStorage")
    local pg = lp:FindFirstChild("PlayerGui")
    local CHIM, FARM, HELP = "Christmas/Auto chimney delivery", "Farm/Auto farm nearest (any mob)", "Christmas/Do the house for me"
    arena(0)
    set(CHIM, false)
    SIM.run(0.5)
    for _, n in ipairs(workspace.NPCs:GetChildren()) do
        if n.Name:lower():find("santa", 1, true) then n:Destroy() end
    end
    local rules0 = { grav = SIM.rules.playerGravity, attack = SIM.rules.mobsAttack, dps = SIM.rules.mobDps }
    SIM.rules.playerGravity, SIM.rules.mobsAttack, SIM.rules.mobDps = true, true, 5

    -- executor stand-ins: getconnections over the sim's signals; taps land on what is at x, y (the top bar is 36 px high)
    getconnections = function(signal)
        local out = {}
        for _, c in ipairs(rawget(signal, "_conns") or {}) do
            if rawget(c, "_on") then
                local fn = rawget(c, "_fn")
                out[#out + 1] = { Function = fn, Fire = function(_, ...) return fn(...) end }
            end
        end
        return out
    end
    local tapFns, mouse0 = {}, SIM.methods.SendMouseButtonEvent
    SIM.methods.SendMouseButtonEvent = function(_, x, y, _, down)
        SIM.vimClicks = (SIM.vimClicks or 0) + 1
        if down then return end
        for b, fn in pairs(tapFns) do
            local p, s = b.AbsolutePosition, b.AbsoluteSize
            if b.Visible and x >= p.X and x <= p.X + s.X and y - 36 >= p.Y and y - 36 <= p.Y + s.Y then fn() return end
        end
    end

    -- ------------------------------------------------------------------ the world
    local center = V3(-2000, 5, 3000)
    local base = V3(-1842, -6115, -15157)
    local ray0 = SIM.raycast
    SIM.raycast = function(o, d)
        if math.abs(o.X - base.X) < 80 and math.abs(o.Z - base.Z) < 80 and o.Y > base.Y and o.Y < base.Y + 200 then
            return { Position = V3(o.X, base.Y + 1, o.Z), Material = Enum.Material.Wood, Normal = Vector3.yAxis, Distance = o.Y - base.Y - 1 }
        end
        if (V3(o.X, 0, o.Z) - V3(center.X, 0, center.Z)).Magnitude < 400 and o.Y > 4 then
            return { Position = V3(o.X, 5, o.Z), Material = Enum.Material.Snow, Normal = Vector3.yAxis, Distance = o.Y - 5 }
        end
        return ray0(o, d)
    end
    local village = Instance.new("Model")
    village.Name = "CandyCane"
    village.Parent = workspace.Map
    local ev = Instance.new("Folder")
    ev.Name = "ChristmasEvent"
    ev.Parent = village
    local mouths, kindOf = {}, {}
    local function chimney(kind, pos)
        local ch = Instance.new("Model")
        ch.Name = "ChristmasChimney"
        ch:SetAttribute("House", kind)
        ch.Parent = ev
        for _, o in ipairs({ V3(3, 0, 0), V3(-3, 0, 0), V3(0, 0, 3), V3(0, 0, -3) }) do part("Wall", V3(1, 20, 1), pos + o - V3(0, 10, 0), ch) end
        local m = part("Mouth", V3(4, 1, 4), pos, ch)
        m:SetAttribute("Open", true)
        mouths[kind], kindOf[m] = m, kind
    end
    chimney("empty", center + V3(20, 35, 20))
    chimney("plain", center + V3(60, 35, 30))
    chimney("elves", center + V3(100, 35, -10))
    chimney("snow", center + V3(60, 35, -70))
    chimney("tyrant", center + V3(-10, 35, -110))
    local function npc(name, pos, parent)
        local m = Instance.new("Model")
        m.Name = name
        local r = part("HumanoidRootPart", V3(2, 2, 1), pos, m)
        Instance.new("Humanoid").Parent = m
        m.Parent = parent
        return m, r
    end
    -- the Candy shop's Santa stands nearer than the one with the deliveries
    local claws = npc("Santa Claws", center + V3(-10, 3, 10), workspace.NPCs)
    local santa, sroot = npc("Santa Claus", center + V3(-70, 3, 40), workspace.NPCs)
    local roomsF = Instance.new("Folder")
    roomsF.Name = "ChristmasChimneyRooms"
    roomsF.Parent = workspace.Map
    local elvesF = Instance.new("Folder")
    elvesF.Name = "ChimneyElves"
    elvesF.Parent = workspace
    local remotes = RS:FindFirstChild("Remotes")
    local function remote(class, name)
        local r = Instance.new(class)
        r.Name = name
        r.Parent = remotes
        return r
    end
    local jumpRE, santaRF, talkRE = remote("RemoteEvent", "ChristmasEvent"), remote("RemoteFunction", "ChristmasSanta"), remote("RemoteEvent", "OnTalkToNPC")
    lp:SetAttribute("GiftCount", 0)
    lp:SetAttribute("NewGiftCount", 0)
    lp:SetAttribute("ChristmasDeliveriesAvailable", true)

    -- ------------------------------------------------------------------ the game's screen
    local hidden = Instance.new("ScreenGui") -- menus that are closed: 8200 objects before the dialogue
    hidden.Name = "ClosedMenus"
    local hf = Instance.new("Frame")
    hf.Visible = false
    hf.Parent = hidden
    for _ = 1, 8200 do Instance.new("Frame").Parent = hf end
    hidden.Parent = pg
    local gui = Instance.new("ScreenGui")
    gui.Name = "SimHud"
    gui.Parent = pg
    local note = Instance.new("TextLabel")
    note.Name, note.Text, note.Visible = "Notice", "", false
    note.Parent = gui
    local noteN = 0
    local function say(text, seconds)
        noteN = noteN + 1
        local mine = noteN
        note.Text, note.Visible = text, true
        task.delay(seconds or 3, function() if noteN == mine then note.Visible = false end end)
    end
    local q = Instance.new("TextButton")
    q.Name, q.Text, q.Visible = "TalkIcon", "?", false
    q.Size, q.Position = UDim2.fromOffset(60, 60), UDim2.fromOffset(600, 500)
    q.Parent = gui
    local qFn
    tapFns[q] = function() if qFn then qFn() end end
    local dlg
    local function closeDlg() if dlg then dlg:Destroy() dlg = nil end end
    -- the text is typed out letter by letter, the options are there from the start
    local function openDlg(text, options)
        closeDlg()
        local g = Instance.new("ScreenGui")
        g.Name = "Dialogue"
        local l = Instance.new("TextLabel")
        l.Name, l.Text = "Line", ""
        l.Parent = g
        for i, o in ipairs(options) do
            local b = Instance.new("TextButton")
            b.Name, b.Text = "Option" .. i, o[1]
            b.Size, b.Position = UDim2.fromOffset(200, 40), UDim2.fromOffset(500, 200 + i * 50)
            b.BackgroundColor3 = o[2] or Color3.fromRGB(60, 60, 60)
            b.Activated:Connect(function() if dlg == g then o[3]() end end)
            b.Parent = g
        end
        g.Parent = pg
        dlg = g
        task.spawn(function()
            for i = 1, #text, 2 do
                if dlg ~= g then return end
                l.Text = string.sub(text, 1, i + 1)
                task.wait(0.03)
            end
        end)
    end
    local GREEN, RED = Color3.fromRGB(70, 200, 90), Color3.fromRGB(210, 60, 60)

    -- ------------------------------------------------------------------ the invented server
    local srv = { round = true, left = 4, delivered = 0, byKind = {}, entered = 0, out = 0, bad = 0, coal = 0, santa = 0, claws = 0, flown = 0, under = 0, empty = 0 }
    local house
    local function root() return SIM.char and SIM.char:FindFirstChild("HumanoidRootPart") end
    local function dist(p) local r = root() return r and (r.Position - p).Magnitude or 1e9 end
    local function leaveHouse(toMouth)
        local h = house
        house = nil
        qFn, q.Visible = nil, false
        closeDlg()
        for _, m in ipairs(h.mobs) do if m.Parent then m:Destroy() end end
        elvesF:ClearAllChildren()
        h.room:Destroy()
        if toMouth then SIM.placePlayer(h.mouth.Position + V3(0, 6, 8)) end
    end
    local function deliver(text)
        house.done = true
        srv.delivered, srv.left = srv.delivered + 1, srv.left - 1
        srv.byKind[house.kind] = (srv.byKind[house.kind] or 0) + 1
        house.mouth:SetAttribute("Open", false)
        say(text)
    end
    -- late: the room itself reaches you this many s after the game moved you
    local function enter(kind, late)
        local room = Instance.new("Model")
        room.Name = "ChimneyRoom"
        local h = { kind = kind, mouth = mouths[kind], room = room, mobs = {}, t = SIM.now }
        house = h
        part("Floor", V3(160, 2, 160), base, room)
        h.exit = part("ExitZone", V3(10, 2, 10), base + V3(60, 2, 0), room)
        Instance.new("TouchTransmitter").Parent = h.exit
        srv.entered = srv.entered + 1
        local function put()
            SIM.placePlayer(base + V3(0, 6, 40))
            root().AssemblyLinearVelocity = V3(0, 0, 0)
        end
        if late then
            task.delay(late, function()
                if house ~= h then return end
                room.Parent = roomsF
                if dist(base) < 300 then put() end -- you fell a bit while there was no floor
            end)
        else
            room.Parent = roomsF
        end
        put()
        task.delay(0.6, function()
            if house ~= h then return end
            part("Ceiling", V3(160, 2, 160), base + V3(0, 60, 0), room)
            part("CannonSeat", V3(4, 1, 4), base + V3(-60, 2, 0), room)
            h.anchor = part("GiftAnchor", V3(4, 4, 4), base + V3(0, 3, -20), room)
            h.give = Instance.new("ProximityPrompt")
            h.give.Name, h.give.ActionText, h.give.ObjectText, h.give.HoldDuration, h.give.MaxActivationDistance = "GiveGift", "Give Gift", "Resident", 0, 12
            h.give.Enabled = false
            h.give.Parent = h.anchor
            if kind == "elves" then
                for i = 1, 7 do npc("Elf", base + V3(-30 + i * 8, 3, -30), elvesF) end
            elseif kind == "snow" then
                h.flake, h.flakeRoot = npc("Little Flake", base + V3(-30, 3, 0), room)
            elseif kind == "tyrant" then
                h.tyrant = SIM.spawnMob("Father Tyrant", base + V3(0, 4, -40), 3000, { moves = false, respawn = false })
                h.mobs[1] = h.tyrant
            end
        end)
    end
    SIM.D(santaRF).server = function(what)
        if what == "Status" then return { Limit = 8, Left = srv.left, Round = srv.round, Owned = 1, Reset = SIM.unix() + 1500 } end
        return nil
    end
    local function santaTalk(who)
        if who == claws then
            srv.claws = srv.claws + 1
            openDlg("Welcome to my Candy shop!", { { "Trade 10 stockings", GREEN, function() srv.traded = true closeDlg() end }, { "Leave", RED, closeDlg } })
        elseif who == santa and dist(sroot.Position) < 15 then
            srv.santa = srv.santa + 1
            openDlg("Ho ho ho! Can you deliver the presents?", {
                { "No thanks", RED, closeDlg },
                { "Sure, I'll help!", GREEN, function() srv.round = true closeDlg() end },
            })
        end
    end
    SIM.D(talkRE).server = function(who) santaTalk(who) end
    SIM.D(jumpRE).server = function(what, mouth, t)
        if what ~= "ChimneyJump" or house then return end
        if not (srv.round and srv.left > 0 and typeof(mouth) == "Instance" and mouth:GetAttribute("Open") and dist(mouth.Position) < 6 and type(t) == "number") then
            srv.bad = srv.bad + 1
            return
        end
        local kind = kindOf[mouth]
        if kind == "empty" then
            srv.empty = srv.empty + 1
            say("Nobody's home right now. Try another chimney!", 4)
            return
        end
        task.delay(0.25, function() if not house then enter(kind) end end)
    end
    local saved = { onPrompt = SIM.onPrompt, onTouch = SIM.onTouch, server = SIM.server }
    SIM.onPrompt = function(pp)
        local h = house
        if not (h and pp == h.give) then if saved.onPrompt then saved.onPrompt(pp) end return end
        if not h.give.Enabled or h.done or h.given then return end
        if h.kind == "plain" then
            h.given = true
            task.delay(0.4, function() if house == h then deliver(string.format("Delivered! %d/8", 8 - srv.left + 1)) end end)
        elseif h.kind == "elves" then
            openDlg("What did you bring us?", {
                { "Some coal", nil, function() srv.coal = srv.coal + 1 closeDlg() end },
                { "Special Delivery", nil, function()
                    h.given = true
                    openDlg("Oh, thank you! Now we can go on working.", { { "Next", nil, function() closeDlg() deliver("All done here!") end } })
                end },
            })
        elseif h.kind == "tyrant" then
            h.given = true
            say("Father Tyrant is angry!", 2)
        end
    end
    SIM.onTouch = function(a, b, n)
        if house and b == house.exit and n == 0 and dist(house.exit.Position) < 12 then
            srv.out = srv.out + 1
            leaveHouse(true)
        elseif saved.onTouch then
            saved.onTouch(a, b, n)
        end
    end
    local function snowTalk()
        local h = house
        openDlg("Three snowmen wrecked my house! Can you beat them?", {
            { "No thanks", RED, closeDlg },
            { "Sure, I'll help!", GREEN, function()
                closeDlg()
                if h.fight then return end
                h.fight = true
                for i = 1, 3 do h.mobs[i] = SIM.spawnMob("Snowman", base + V3(-10 + i * 12, 4, 20), 1500, { moves = false, respawn = false }) end
            end },
        })
    end
    SIM.server = function(dt)
        if saved.server then saved.server(dt) end
        local r = root()
        if not r then return end
        local h = house
        if h then
            if h.give then h.give.Enabled = not h.done and not h.given and h.kind ~= "snow" and dist(h.anchor.Position) < 12 end
            if h.kind == "snow" then
                q.Visible = h.flakeRoot ~= nil and not h.fight and not dlg and dist(h.flakeRoot.Position) < 10
                qFn = snowTalk
            elseif h.kind == "tyrant" and h.tyrant and not h.given then
                h.tyrant.Humanoid.Health = h.tyrant.Humanoid.MaxHealth -- cannot be hurt yet
            end
            if not h.done and #h.mobs > 0 and (h.kind ~= "tyrant" or h.given) then
                local alive = 0
                for _, m in ipairs(h.mobs) do if m.Parent and m.Humanoid.Health > 0 then alive = alive + 1 end end
                if alive == 0 then deliver("All done here!") end
            end
            -- outside the house without the fireplace: somebody flew you away
            if dist(base) > 700 and SIM.now - h.t > 1 then
                srv.flown = srv.flown + 1
                leaveHouse(false)
            end
        else
            q.Visible = dist(sroot.Position) < 10 and not dlg
            qFn = function() santaTalk(santa) end
            -- under the opening of a chimney, inside its shaft
            for _, m in pairs(mouths) do
                local d = r.Position - m.Position
                if math.abs(d.X) < 3 and math.abs(d.Z) < 3 and d.Y < -6 then srv.under = srv.under + 1 break end
            end
        end
    end
    local function reset(o)
        if house then leaveHouse(false) end
        for _, m in pairs(mouths) do m:SetAttribute("Open", true) end
        for k, v in pairs({ round = true, left = 4, delivered = 0, byKind = {}, entered = 0, out = 0, bad = 0, coal = 0, santa = 0, claws = 0, flown = 0, under = 0, empty = 0 }) do srv[k] = v end
        for k, v in pairs(o or {}) do srv[k] = v end
        closeDlg()
        SIM.char.Humanoid.Health = SIM.char.Humanoid.MaxHealth
        SIM.placePlayer(center + V3(0, 4, 0))
        root().AssemblyLinearVelocity = V3(0, 0, 0)
        C.nextBatch, C.waitGifts = 0, false
        C.v2.failed, C.v2.done, C.v2.noGive, C.v2.st, C.v2.lastStatus, C.v2.lastTalk = {}, {}, 0, nil, nil, nil
        SIM.run(1.2)
        return #SIM.hubLog, SIM.now
    end
    -- out of any house, the wheel given back, the farm off
    local function calm()
        if house then leaveHouse(false) SIM.placePlayer(center + V3(0, 4, 0)) end
        local t0 = SIM.now
        while SIM.now - t0 < 6 and X.xmasPriority.owner ~= nil do SIM.run(0.1) end
        set(FARM, false)
        SIM.run(0.3)
    end
    -- runs until fn() is true, at most maxT seconds; the seconds it took, nil when it never was
    local function untilT(maxT, fn)
        local t0 = SIM.now
        while SIM.now - t0 < maxT do
            if fn() then return SIM.now - t0 end
            SIM.run(0.1)
        end
        return fn() and maxT or nil
    end

    -- ------------------------------------------------------------------ 1. a whole round, every kind of house
    local char0 = SIM.char
    local mark = reset()
    set(CHIM, true)
    local took = untilT(260, function() return logFrom(mark, "deliveries: round over") ~= nil end)
    set(CHIM, false)
    SIM.run(1)
    local kinds = {}
    for k, n in pairs(srv.byKind) do kinds[#kinds + 1] = k .. " x" .. n end
    table.sort(kinds)
    SIM.realPrint(string.format("  info  round: %s, %.0f s | delivered %d (%s), entered %d, out by the fireplace %d, refused %d, coal %d, flown out %d, frames under a chimney %d",
        took and "over" or "not over", took or 260, srv.delivered, table.concat(kinds, ", "), srv.entered, srv.out, srv.bad, srv.coal, srv.flown, srv.under))
    for i = mark + 1, #SIM.hubLog do
        if SIM.hubLog[i]:find("deliveries: chimney", 1, true) then SIM.realPrint("  info  " .. SIM.hubLog[i]:sub(1, 420)) end
    end
    check("houses: a running round goes straight to the chimneys, Santa is not asked", srv.santa == 0 and srv.claws == 0, string.format("Santa %d, the Candy shop %d", srv.santa, srv.claws))
    check("houses: held in the mouth, never under a chimney, no ChimneyJump refused", srv.under == 0 and srv.bad == 0 and srv.entered >= 1,
        string.format("%d frames under a chimney, %d refused, %d entered", srv.under, srv.bad, srv.entered))
    check("houses: Give Gift only: delivered", srv.byKind.plain == 1)
    check("houses: the elves' dialogue: Special Delivery, never the coal", srv.byKind.elves == 1 and srv.coal == 0, "coal " .. srv.coal)
    check("houses: a \"?\" that only a real tap opens, then three snowmen beaten", srv.byKind.snow == 1)
    check("houses: Father Tyrant gets the present first and is beaten then", srv.byKind.tyrant == 1)
    check("houses: all 4 deliveries in one round, out by the fireplace each time", srv.delivered == 4 and srv.entered == 4 and srv.out == 4,
        string.format("delivered %d, entered %d, out %d", srv.delivered, srv.entered, srv.out))
    check("houses: nobody home: noticed, that chimney rests", srv.empty == 1 and logFrom(mark, "nobody is home") ~= nil, string.format("%d knock(s)", srv.empty))
    check("houses: never flown out of a house, no death", srv.flown == 0 and SIM.char == char0, string.format("%d time(s)", srv.flown))
    check("houses: the round waits for the next batch afterwards", logFrom(mark, "Left=0") ~= nil, tostring(logFrom(mark, "deliveries: round over")))

    -- ------------------------------------------------------------------ 2. by hand, with Auto chimney delivery off
    if reg(HELP) then set(HELP, true) end
    mark = reset({ left = 8 })
    SIM.spawnMob("Bandit", V3(20, 10, 0), 30000, { moves = false, respawn = false })
    set(FARM, true)
    enter("elves") -- you went down yourself
    local done2 = untilT(60, function() return srv.delivered == 1 and not house end)
    local farmBack = untilT(5, function() return reg(FARM).obj.Get() == true end)
    check("by hand: the hub does the house you are in and walks out, the farm waits", done2 ~= nil and srv.out == 1 and srv.flown == 0 and srv.coal == 0,
        string.format("%s, delivered %d, out %d, flown out %d", done2 and string.format("%.0f s", done2) or "not done in 60 s", srv.delivered, srv.out, srv.flown))
    check("by hand: the farm goes on once you are out", farmBack ~= nil and done2 ~= nil)
    calm()
    -- the same with a room that reaches you 0.7 s after the jump
    reset({ left = 8 })
    set(FARM, true)
    SIM.run(0.5)
    enter("elves", 0.7)
    local late2 = untilT(60, function() return srv.delivered == 1 and not house end)
    check("by hand: a room that loads 0.7 s late: the farm does not fly you out of it either", late2 ~= nil and srv.out == 1 and srv.flown == 0,
        string.format("%s, out %d, flown out %d", late2 and string.format("%.0f s", late2) or "not done in 60 s", srv.out, srv.flown))
    calm()

    -- ------------------------------------------------------------------ 3. switched off inside a house
    mark = reset({ left = 8 })
    set(FARM, true)
    SIM.run(0.2)
    set(CHIM, true)
    local in3 = untilT(60, function() return house ~= nil and house.give ~= nil end)
    set(CHIM, false)
    local farmIn = false
    local done3 = untilT(60, function()
        if house and reg(FARM).obj.Get() == true then farmIn = true end
        return srv.delivered >= 1 and not house
    end)
    check("switched off inside a house: no flight to nowhere, the house is finished, the farm waits until you are out", in3 ~= nil and done3 ~= nil and srv.flown == 0 and srv.out == 1
        and not farmIn, string.format("in after %s s, delivered %d, out %d, flown out %d, farm on inside %s", tostring(in3 and math.floor(in3)), srv.delivered, srv.out, srv.flown, tostring(farmIn)))
    calm()
    SIM.clearMobs()

    -- ------------------------------------------------------------------ 4. you move yourself: the hub lets go
    if reg(HELP) then
        mark = reset({ left = 8 })
        enter("elves")
        untilT(10, function() return C.inHouse == true end)
        SIM.run(0.6)
        SIM.char.Humanoid.MoveDirection = V3(1, 0, 0)
        SIM.run(1)
        SIM.char.Humanoid.MoveDirection = V3(0, 0, 0)
        SIM.run(0.5)
        local p0 = root().Position
        SIM.run(6)
        check("your own move: the hub lets go and stays off in this house", house ~= nil and C.inHouse ~= true and (root().Position - p0).Magnitude < 1 and srv.delivered == 0,
            string.format("moved %.1f studs, delivered %d", (root().Position - p0).Magnitude, srv.delivered))
        check("your own move: said once", countLog(mark, "the house is yours") == 1)
        -- 5. in a house already when Auto chimney delivery goes on: this house first
        set(CHIM, true)
        local done5 = untilT(60, function() return srv.delivered >= 1 and not house end)
        set(CHIM, false)
        check("in a house already: Auto chimney delivery does this one first, no flight out of it", done5 ~= nil and srv.flown == 0 and srv.byKind.elves == 1 and srv.out == 1,
            string.format("%s, delivered %d, flown out %d", done5 and string.format("%.0f s", done5) or "not in 60 s", srv.delivered, srv.flown))
    else
        check("your own move: the hub lets go and stays off in this house", false, "no helper in this build")
    end

    -- Panic inside a house stops the helper too ("Do the house for me" starts on, Panic keeps such settings)
    if X.panic and reg(HELP) then
        mark = reset({ left = 8 })
        enter("elves")
        untilT(10, function() return C.inHouse == true end)
        X.panic()
        SIM.run(0.5)
        local p1 = root().Position
        SIM.run(5)
        check("Panic in a house: the helper stops too", house ~= nil and C.inHouse ~= true and (root().Position - p1).Magnitude < 1 and X.xmasPriority.owner == nil,
            string.format("moved %.1f studs, %s", (root().Position - p1).Magnitude, X.xmasPriority.text()))
        calm()
    end

    -- ------------------------------------------------------------------ 6. no round is running: Santa Claus, not the shop
    mark = reset({ round = false, left = 2 })
    set(CHIM, true)
    local took6 = untilT(150, function() return srv.delivered >= 2 and not house end)
    set(CHIM, false)
    SIM.run(1)
    SIM.realPrint("  info  " .. tostring(logFrom(mark, "deliveries: gifts:")))
    check("no round yet: Santa Claus is asked once and said yes to, never the Candy shop", srv.santa == 1 and srv.claws == 0 and srv.round == true and srv.traded == nil,
        string.format("Santa %d, shop %d", srv.santa, srv.claws))
    check("no round yet: then the 2 deliveries that are left", took6 ~= nil and srv.delivered == 2 and srv.flown == 0, string.format("%d in %s s", srv.delivered, tostring(took6 and math.floor(took6))))

    -- ------------------------------------------------------------------ 7. far away: the village is there only near it
    calm()
    mark = reset({ left = 1 })
    for k, m in pairs(mouths) do if k ~= "elves" then m:SetAttribute("Open", false) end end
    C.v2.seenAt = nil
    village.Parent = nil
    SIM.placePlayer(V3(0, 13, 0))
    SIM.run(1.5)
    local stream = function()
        if village.Parent == nil and dist(center) < 900 then task.delay(2, function() village.Parent = workspace.Map end) end
    end
    table.insert(SIM.postFrame, stream)
    set(CHIM, true)
    local took7 = untilT(90, function() return srv.delivered >= 1 and not house end)
    set(CHIM, false)
    for i, fn in ipairs(SIM.postFrame) do if fn == stream then table.remove(SIM.postFrame, i) break end end
    village.Parent = workspace.Map
    check("far away: flies to the island, waits for the chimneys to load, delivers", took7 ~= nil and srv.flown == 0 and srv.under == 0,
        string.format("%s s, delivered %d | %s", tostring(took7 and math.floor(took7)), srv.delivered, tostring(logFrom(mark, "delivery chimney"))))

    -- ------------------------------------------------------------------ 8. the diary in the Test tab
    if C.diary then
        local lines, stDone = {}, false
        task.spawn(function() X.selfTest["christmas"](function(_, text) lines[#lines + 1] = text end, {}) stDone = true end)
        untilT(30, function() return stDone end)
        local function has(p) for _, l in ipairs(lines) do if l:find(p, 1, true) then return l end end return nil end
        check("Test tab: the last houses with what happened in them", stDone and has("house diary: 3 visit(s)") ~= nil and has("result: ") ~= nil and has("last house: ") ~= nil, tostring(has("house diary")))
        check("Test tab: where the round flies to", has("the round flies to: the delivery chimneys at") ~= nil, tostring(has("the round flies to")))
    else
        check("Test tab: the last houses with what happened in them", false, "no diary in this build")
    end
    check("houses: nothing holds the wheel at the end", untilT(5, function() return X.xmasPriority.owner == nil end) ~= nil, X.xmasPriority.text())

    -- back as it was
    if house then leaveHouse(false) end
    closeDlg()
    SIM.onPrompt, SIM.onTouch, SIM.server, SIM.raycast = saved.onPrompt, saved.onTouch, saved.server, ray0
    SIM.rules.playerGravity, SIM.rules.mobsAttack, SIM.rules.mobDps = rules0.grav, rules0.attack, rules0.dps
    SIM.methods.SendMouseButtonEvent = mouse0
    getconnections = nil
    for _, o in ipairs({ village, claws, santa, roomsF, elvesF, jumpRE, santaRF, talkRE, hidden, gui }) do o:Destroy() end
    for _, a in ipairs({ "GiftCount", "NewGiftCount", "ChristmasDeliveriesAvailable" }) do lp:SetAttribute(a, nil) end
    SIM.placePlayer(V3(0, 13, 0))
    root().AssemblyLinearVelocity = V3(0, 0, 0)
    C.rooms(true)
    C.nextBatch = 0
    C.v2.seenAt, C.v2.st, C.v2.found = nil, nil, nil
    SIM.run(1.5)
end })
