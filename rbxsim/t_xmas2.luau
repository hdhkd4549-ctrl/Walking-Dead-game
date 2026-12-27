--!nocheck
-- 9.2j Christmas deliveries as the user's 9.2i report recorded them: Map.CandyCane.ChristmasEvent.ChristmasChimney models
-- with a Part Mouth (attribute Open = true, House on the model), Remotes.ChristmasEvent:FireServer("ChimneyJump", Mouth,
-- server time), Remotes.ChristmasSanta:InvokeServer("Status"), Remotes.OnTalkToNPC:FireServer(Santa), the room's
-- GiftAnchor.GiveGift prompt (off until you stand there), ExitZone, the player's GiftCount attribute, Workspace.ChimneyElves.
-- The names and calls are from that report. What the server does with the calls is invented here: the report showed the
-- calls the game sent, not the server's rules (talking to Santa gives 2 gifts, a jump needs an open mouth and a gift,
-- Give Gift takes one and closes that chimney, ExitZone puts you back up).
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}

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
local function callsTo(remote, since)
    local out = {}
    for _, c in ipairs(SIM.calls) do
        if c.remote == remote and c.t >= since then out[#out + 1] = c end
    end
    return out
end

table.insert(SIM.extraTests, { name = "christmas deliveries v2 (9.2j)", fn = function(H, reg, set, check, arena, threadErrors)
    local X = H.X
    local C = X.xmasC
    local lp = game:GetService("Players").LocalPlayer
    local RS = game:GetService("ReplicatedStorage")
    SIM.rules.mobsAttack = false
    arena(0)
    set("Christmas/Auto chimney delivery", false)
    SIM.run(0.5)
    -- none of the older checks' Santas or chimneys
    for _, n in ipairs(workspace.NPCs:GetChildren()) do
        if n.Name:lower():find("santa", 1, true) then n:Destroy() end
    end

    -- the village by the sim's North Pole (-2000, 5, 3000)
    local village = Instance.new("Model")
    village.Name = "CandyCane"
    village.Parent = workspace.Map
    local ev = Instance.new("Folder")
    ev.Name = "ChristmasEvent"
    ev.Parent = village
    local mouths = {}
    for i, pos in ipairs({ Vector3.new(-1950, 40, 2950), Vector3.new(-2060, 40, 3070) }) do
        local ch = Instance.new("Model")
        ch.Name = "ChristmasChimney"
        ch:SetAttribute("House", "House" .. i)
        ch.Parent = ev
        part("Brick", Vector3.new(6, 20, 6), pos - Vector3.new(0, 11, 0), ch)
        local m = part("Mouth", Vector3.new(4, 1, 4), pos, ch)
        m:SetAttribute("Open", true)
        mouths[i] = m
    end
    local santa = Instance.new("Model")
    santa.Name = "Santa Claus"
    part("HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.new(-1990, 10, 2990), santa)
    Instance.new("Humanoid").Parent = santa
    santa.Parent = workspace.NPCs

    -- the room, deep under the map as in the report (one box near (-1842, -6115, -15157))
    local roomsF = Instance.new("Folder")
    roomsF.Name = "ChristmasChimneyRooms"
    roomsF.Parent = workspace.Map
    local room = Instance.new("Model")
    room.Name = "ChimneyRoom"
    room.Parent = roomsF
    local base = Vector3.new(-1842, -6115, -15157)
    part("Floor", Vector3.new(200, 2, 200), base, room)
    part("Ceiling", Vector3.new(200, 2, 200), base + Vector3.new(0, 120, 0), room)
    local anchor = part("GiftAnchor", Vector3.new(4, 4, 4), base + Vector3.new(0, 3, 0), room)
    local give = Instance.new("ProximityPrompt")
    give.Name = "GiveGift"
    give.ActionText, give.ObjectText, give.HoldDuration, give.MaxActivationDistance = "Give Gift", "Elves on Break", 0, 12
    give.Enabled = false
    give.Parent = anchor
    local exitZ = part("ExitZone", Vector3.new(10, 1, 10), base + Vector3.new(60, 2, 0), room)
    Instance.new("TouchTransmitter").Parent = exitZ
    part("CannonSeat", Vector3.new(4, 1, 4), base + Vector3.new(-60, 2, 0), room)
    local elves = Instance.new("Folder")
    elves.Name = "ChimneyElves"
    elves.Parent = workspace
    local elf = Instance.new("Model")
    elf.Name = "Elf"
    part("HumanoidRootPart", Vector3.new(2, 2, 1), base + Vector3.new(10, 3, 10), elf)
    Instance.new("Humanoid").Parent = elf
    elf.Parent = elves

    -- the remotes, with the invented server side
    local remotes = RS:FindFirstChild("Remotes")
    local jumpRE = Instance.new("RemoteEvent")
    jumpRE.Name = "ChristmasEvent"
    jumpRE.Parent = remotes
    local santaRF = Instance.new("RemoteFunction")
    santaRF.Name = "ChristmasSanta"
    santaRF.Parent = remotes
    local talkRE = Instance.new("RemoteEvent")
    talkRE.Name = "OnTalkToNPC"
    talkRE.Parent = remotes
    lp:SetAttribute("GiftCount", 0)
    lp:SetAttribute("NewGiftCount", 0)
    lp:SetAttribute("ChristmasDeliveriesAvailable", true)
    local srv = { santaGives = true, cur = nil, entered = 0, given = 0, out = 0, badJump = 0 }
    local function root() return SIM.char.HumanoidRootPart end
    SIM.D(santaRF).server = function(what)
        if what == "Status" then return { GiftCount = lp:GetAttribute("GiftCount"), Available = true } end
        return nil
    end
    SIM.D(talkRE).server = function(npc)
        if npc == santa and srv.santaGives and (root().Position - santa.HumanoidRootPart.Position).Magnitude < 30 and lp:GetAttribute("GiftCount") == 0 then
            lp:SetAttribute("GiftCount", 2)
        end
    end
    SIM.D(jumpRE).server = function(what, mouth, t)
        if what ~= "ChimneyJump" then return end
        local ok = typeof(mouth) == "Instance" and mouth:GetAttribute("Open") == true and (root().Position - mouth.Position).Magnitude < 15
            and type(t) == "number" and math.abs(t - SIM.unix()) < 5 and (lp:GetAttribute("GiftCount") or 0) > 0
        if not ok then srv.badJump = srv.badJump + 1 return end
        srv.cur, srv.entered = mouth, srv.entered + 1
        SIM.placePlayer(base + Vector3.new(0, 8, 30))
    end
    local prevPrompt, prevTouch, prevServer = SIM.onPrompt, SIM.onTouch, SIM.server
    SIM.onPrompt = function(pp)
        if pp == give then
            if give.Enabled and srv.cur and (root().Position - anchor.Position).Magnitude < 14 and lp:GetAttribute("GiftCount") > 0 then
                lp:SetAttribute("GiftCount", lp:GetAttribute("GiftCount") - 1)
                srv.cur:SetAttribute("Open", false)
                srv.given = srv.given + 1
            end
        elseif prevPrompt then
            prevPrompt(pp)
        end
    end
    SIM.onTouch = function(a, b, n)
        if b == exitZ and n == 0 and srv.cur then
            srv.out = srv.out + 1
            local back = srv.cur.Position + Vector3.new(0, 8, 10)
            srv.cur = nil
            SIM.placePlayer(back)
        elseif prevTouch then
            prevTouch(a, b, n)
        end
    end
    SIM.server = function(dt)
        if prevServer then prevServer(dt) end
        -- the game turns Give Gift on while you stand at the anchor
        give.Enabled = srv.cur ~= nil and (root().Position - anchor.Position).Magnitude < 12
    end

    -- the room's elves are no enemies (they took no damage from 110 hits in the user's game)
    local bandit = SIM.spawnMob("Bandit", Vector3.new(60, 10, 0), 3000, { moves = false, respawn = false })
    check("v2: the room's elves count as no enemy, a real enemy still does", X.notEnemy(elf) == true and X.notEnemy(bandit) == false)
    SIM.clearMobs()

    -- 1. a full round: Santa gives 2 gifts, both chimneys are delivered, out by ExitZone both times
    local char0 = SIM.char
    local mark, t0 = #SIM.hubLog, SIM.now
    C.nextBatch, C.waitGifts = 0, false
    C.v2.failed, C.v2.noGive = {}, 0
    local given0, rooms0, left0 = C.v2.given, C.v2.rooms, C.v2.left
    set("Christmas/Auto chimney delivery", true)
    local deepest = 1e9
    while SIM.now - t0 < 90 and not logFrom(mark, "deliveries: round over") do
        SIM.run(0.1)
        deepest = math.min(deepest, root().Position.Y)
    end
    local over = logFrom(mark, "deliveries: round over")
    SIM.realPrint("  info  " .. tostring(logFrom(mark, "deliveries: gifts:")))
    SIM.realPrint("  info  " .. tostring(over))
    check("v2: the round sees 2 delivery chimneys, 2 open", logFrom(mark, "deliveries: 2 delivery chimney(s), 2 open") ~= nil, tostring(logFrom(mark, "delivery chimney")))
    local st = callsTo(santaRF, t0)
    local tk = callsTo(talkRE, t0)
    check("v2: asks Santa's status and talks to him (the game's own two calls)", #st >= 1 and st[1].args[1] == "Status" and #tk >= 1 and tk[1].args[1] == santa,
        string.format("%d status, %d talk", #st, #tk))
    local jumps = callsTo(jumpRE, t0)
    local j1 = jumps[1]
    check("v2: ChimneyJump is sent with the chimney's Mouth and the server time", j1 ~= nil and j1.args[1] == "ChimneyJump" and j1.args[2].Name == "Mouth"
        and type(j1.args[3]) == "number" and math.abs(j1.args[3] - SIM.unix()) < 120, j1 and string.format("%s, %s, %s", tostring(j1.args[1]), tostring(j1.args[2]), tostring(j1.args[3])) or "no call")
    check("v2: both gifts given in the room (GiveGift), both chimneys closed", srv.given == 2 and lp:GetAttribute("GiftCount") == 0
        and mouths[1]:GetAttribute("Open") == false and mouths[2]:GetAttribute("Open") == false and C.v2.given - given0 == 2,
        string.format("server gave %d, GiftCount %s, hub counted %d", srv.given, tostring(lp:GetAttribute("GiftCount")), C.v2.given - given0))
    check("v2: in a room twice and out by ExitZone both times", srv.entered == 2 and srv.out == 2 and C.v2.rooms - rooms0 == 2 and C.v2.left - left0 == 2,
        string.format("entered %d, out %d, hub: rooms %d, out %d", srv.entered, srv.out, C.v2.rooms - rooms0, C.v2.left - left0))
    check("v2: the round says 2 gifts given, and no ChimneyJump was refused", over ~= nil and over:find("2 chimney(s) entered, 2 gift(s) given", 1, true) ~= nil and srv.badJump == 0,
        tostring(over) .. " | refused " .. srv.badJump)
    check("v2: no reset and no death, and not left in the room", SIM.char == char0 and SIM.char.Humanoid.Health > 0 and not X.inChimneyRoom(root().Position) and deepest < -5000,
        string.format("deepest Y %.0f, now %s", deepest, tostring(root().Position)))
    check("v2: the chimney job let go of the wheel after the round", X.xmasPriority.owner == nil or SIM.now - t0 < 0, X.xmasPriority.text())

    -- 2. Santa gives nothing: one chimney is tried, the game does not take you in, the round ends and waits a minute
    srv.santaGives = false
    for _, m in ipairs(mouths) do m:SetAttribute("Open", true) end
    local mark2, t2 = #SIM.hubLog, SIM.now
    C.nextBatch = 0
    C.v2.failed = {} -- 9.2n: a delivered chimney rests; here a new batch begins
    local bad0 = srv.badJump
    while SIM.now - t2 < 60 and not logFrom(mark2, "deliveries: round over") do SIM.run(0.1) end
    local over2 = logFrom(mark2, "deliveries: round over")
    SIM.realPrint("  info  " .. tostring(logFrom(mark2, "did not take you in")))
    check("v2 without gifts: one chimney tried, the refusal is logged with the reason", logFrom(mark2, "did not take you in (Mouth Open true, gifts 0)") ~= nil and srv.badJump - bad0 >= 1,
        tostring(logFrom(mark2, "chimney 1/1")))
    check("v2 without gifts: the round ends with 0 given and the next one in 60 s", over2 ~= nil and over2:find("0 gift(s) given", 1, true) ~= nil and over2:find("next round in 60 s", 1, true) ~= nil,
        tostring(over2))
    check("v2 without gifts: no reset, not in a room", SIM.char == char0 and not X.inChimneyRoom(root().Position))

    -- 3. no chimney open: no jump at all, a look again in a minute
    for _, m in ipairs(mouths) do m:SetAttribute("Open", false) end
    local mark3, t3 = #SIM.hubLog, SIM.now
    C.nextBatch = 0
    while SIM.now - t3 < 20 and not logFrom(mark3, "no open chimney") and not logFrom(mark3, "2 delivery chimney(s), 0 open") do SIM.run(0.1) end
    SIM.run(1)
    check("v2: no open chimney, no ChimneyJump", logFrom(mark3, "2 delivery chimney(s), 0 open") ~= nil and #callsTo(jumpRE, t3) == 0,
        tostring(logFrom(mark3, "delivery chimney")))

    -- 4. the Test tab lines
    local lines = {}
    local stDone = false
    task.spawn(function()
        X.selfTest["christmas"](function(kind, text) lines[#lines + 1] = text end, {})
        stDone = true
    end)
    local ts = SIM.now
    while not stDone and SIM.now - ts < 30 do SIM.run(0.1) end
    check("self-test: finishes", stDone, string.format("%.1f s", SIM.now - ts))
    local function has(p)
        for _, l in ipairs(lines) do if l:find(p, 1, true) then return l end end
        return nil
    end
    check("self-test: the delivery chimneys with House and Open", has("delivery chimneys (ChristmasEvent.ChristmasChimney.Mouth): 2, 0 open") ~= nil and has("| House House1 | Open false") ~= nil,
        tostring(has("delivery chimneys")))
    check("self-test: remotes, attributes and Santa's status reply", has("remote Remotes.ChristmasEvent: RemoteEvent found") ~= nil and has("remote Modules.Net.RE/ServerSeat: RemoteEvent found") ~= nil
        and has("your attributes: GiftCount = 0") ~= nil and has("Santa's status") ~= nil and has("GiftCount=0") ~= nil, tostring(has("Santa's status")))
    check("self-test: deliveries this session", has("deliveries this session:") ~= nil and has("gift(s) given") ~= nil, tostring(has("deliveries this session")))

    set("Christmas/Auto chimney delivery", false)
    SIM.run(1)
    check("v2: off again, nothing holds the wheel", X.xmasPriority.owner == nil, X.xmasPriority.text())

    -- back as it was
    SIM.onPrompt, SIM.onTouch, SIM.server = prevPrompt, prevTouch, prevServer
    for _, a in ipairs({ "GiftCount", "NewGiftCount", "ChristmasDeliveriesAvailable" }) do lp:SetAttribute(a, nil) end
    village:Destroy()
    roomsF:Destroy()
    elves:Destroy()
    santa:Destroy()
    jumpRE:Destroy()
    santaRF:Destroy()
    talkRE:Destroy()
    C.rooms(true)
    C.nextBatch = 0
    SIM.run(0.5)
end })

-- 9.2j Farm candy: every kind of enemy on the Christmas island, nothing elsewhere (the user: "it doesn't even go for all mobs")
table.insert(SIM.extraTests, { name = "christmas farm candy (9.2j)", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State, Farm = H.X, H.State, H.Farm
    SIM.rules.mobsAttack = false
    arena(0)
    local np = Vector3.new(-2000, 5, 3000)
    local near = SIM.spawnMob("Bandit", Vector3.new(30, 10, 0), 3000, { moves = false, respawn = false }) -- next to you, far from the island
    local a = SIM.spawnMob("Candy Pirate", np + Vector3.new(40, 5, 0), 3000, { moves = false, respawn = false })
    local b = SIM.spawnMob("Snow Demon", np + Vector3.new(-40, 5, 30), 3000, { moves = false, respawn = false })
    local farm0 = State.farmAny
    set("Farm/Auto farm selected mob", true)
    SIM.run(0.3)
    set("Christmas/Farm candy: every mob on the Christmas island", true)
    check("farm candy: on, with Bring every kind and the nearest-any farm; the other farm is stopped", State.farmArea ~= nil and State.farmAny == true
        and State.bringAll == true and not State.farmMob and not State.levelFarm,
        string.format("area %s, farm any %s, bring all %s, selected-mob farm %s", tostring(State.farmArea), tostring(State.farmAny), tostring(State.bringAll), tostring(State.farmMob)))
    local t0, sawNear, onIsland = SIM.now, false, false
    while SIM.now - t0 < 25 do
        SIM.run(0.2)
        if Farm.target == near then sawNear = true end
        if Farm.target == a or Farm.target == b then onIsland = true end
        if onIsland and (SIM.char.HumanoidRootPart.Position - np).Magnitude < 300 then break end
    end
    check("farm candy: the enemy next to you is skipped, an island enemy is the target", onIsland and not sawNear,
        string.format("target %s, near seen %s, %.0f studs from the island", Farm.target and Farm.target.Name or "none", tostring(sawNear),
            (SIM.char.HumanoidRootPart.Position - np).Magnitude))
    check("farm candy: the farm went to the island", (SIM.char.HumanoidRootPart.Position - np).Magnitude < 300)
    set("Christmas/Farm candy: every mob on the Christmas island", false)
    SIM.run(0.5)
    check("farm candy: off clears the area and the farm it started", State.farmArea == nil and State.farmAny == false and X.farmAreaNow(nil, false) == nil,
        string.format("area %s, farm any %s (was %s)", tostring(State.farmArea), tostring(State.farmAny), tostring(farm0)))
    -- no North Pole in this sea: the switch turns itself back off
    local npm = workspace.Map:FindFirstChild("North Pole")
    npm.Parent = nil
    set("Christmas/Farm candy: every mob on the Christmas island", true)
    SIM.run(0.5)
    local e = reg("Christmas/Farm candy: every mob on the Christmas island")
    npm.Parent = workspace.Map
    X.xmasNP = nil
    check("farm candy: without a North Pole it says so and switches itself off", e and e.obj.Get() == false and State.farmArea == nil and State.farmAny == false,
        string.format("switch %s, area %s", tostring(e and e.obj.Get()), tostring(State.farmArea)))
    SIM.clearMobs()
end })
