--!nocheck
-- 9.2h Christmas checks: the chimney round of the tester's 9.2g report ("it just randomly teleports you to the sky and
-- doesn't do the chimney quests"), Santa vs a decoration, deep shafts, no fireproximityprompt, priority, self-test.
-- The world here is invented for the checks (no game data): chimney Parts with a ProximityPrompt in a "Chimneys" group,
-- a smoke part named chimney high above them, a "Santa" sleigh in the sky.
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}

-- Roblox API the hub falls back to without fireproximityprompt (the sim has none)
SIM.methods.InputHoldBegin = function(pp)
    SIM.holdBegins = (SIM.holdBegins or 0) + 1
    if SIM.onPrompt then SIM.onPrompt(pp) end
end
SIM.methods.InputHoldEnd = function() end

local function part(name, size, pos, parent)
    local p = Instance.new("Part")
    p.Name = name
    p.Size = size
    p.CFrame = CFrame.new(pos)
    p.Parent = parent
    return p
end
local function prompt(parent, hold)
    local pp = Instance.new("ProximityPrompt")
    pp.HoldDuration = hold or 1
    pp.MaxActivationDistance = 8
    pp.Parent = parent
    return pp
end
local function logFrom(i0, pat)
    for i = i0, #SIM.hubLog do if SIM.hubLog[i]:find(pat, 1, true) then return SIM.hubLog[i] end end
    return nil
end
-- runs until the round's last log line or the time is up; returns the highest and lowest Y the player was at
local function runRound(set, i0, maxT, wantLine)
    local t0, hi, lo = SIM.now, -1e9, 1e9
    set("Christmas/Auto chimney delivery", true)
    while SIM.now - t0 < maxT do
        SIM.run(0.05)
        local y = SIM.char.HumanoidRootPart.Position.Y
        hi, lo = math.max(hi, y), math.min(lo, y)
        if logFrom(i0, wantLine) then break end
    end
    return hi, lo, SIM.now - t0
end
local function santaNPC(pos)
    local santa = Instance.new("Model")
    santa.Name = "Santa Claus"
    local hrp = part("HumanoidRootPart", Vector3.new(2, 2, 1), pos, santa)
    Instance.new("Humanoid").Parent = santa
    local pp = prompt(hrp, 2)
    santa.Parent = workspace.NPCs
    return santa, pp
end

table.insert(SIM.extraTests, { name = "christmas chimneys (9.2h)", fn = function(H, reg, set, check, arena, threadErrors)
    getfenv() -- the hub reads executor functions as globals: this makes the sim see fireproximityprompt = nil below
    SIM.rules.mobsAttack = false
    -- 1. the report: a "Chimneys" group, three chimney Parts with their own prompt, a smoke part 300 studs up
    do
        arena(0)
        local base = Vector3.new(-2600, 20, 2600)
        local santa = santaNPC(base)
        local sleigh = Instance.new("Model")
        sleigh.Name = "Santa's Sleigh" -- a decoration in the sky: no Humanoid, no prompt
        part("Body", Vector3.new(10, 4, 20), base + Vector3.new(0, 480, -30), sleigh)
        sleigh.Parent = workspace.Map
        local group = Instance.new("Model")
        group.Name = "Chimneys"
        local used, prompts = {}, {}
        for i = 1, 3 do
            local c = part("Chimney", Vector3.new(6, 12, 6), base + Vector3.new(40 * i, 0, 40), group)
            prompts[i] = prompt(c, 1)
        end
        part("ChimneySmoke", Vector3.new(4, 4, 4), base + Vector3.new(80, 300, 40), group)
        group.Parent = workspace.Map
        SIM.onPrompt = function(pp)
            used[pp] = (used[pp] or 0) + 1
            for _, q in ipairs(prompts) do
                if q == pp and pp.Enabled then
                    pp.Enabled = false -- invented: a chimney takes the gift once
                    SIM.candy.Value = SIM.candy.Value + 5
                end
            end
        end
        SIM.placePlayer(base + Vector3.new(0, 5, 12))
        local i0 = #SIM.hubLog + 1
        local hi, _, took = runRound(set, i0, 40, "chimney round finished")
        set("Christmas/Auto chimney delivery", false)
        SIM.onPrompt = nil
        local n = 0
        for _, q in ipairs(prompts) do if used[q] then n = n + 1 end end
        check("chimneys: never sent to the sky (max 10 studs over a chimney top)", hi <= base.Y + 6 + 10, string.format("highest Y %.0f, chimney tops at %.0f", hi, base.Y + 6))
        check("chimneys: each chimney Part's own prompt is used", n == 3, n .. " of 3 prompts used")
        check("chimneys: the smoke part named chimney is skipped", logFrom(i0, ", 1 skipped (") ~= nil, tostring(logFrom(i0, "chimneys: ")))
        local line = logFrom(i0, "chimney 1/3: ")
        check("chimneys: the log names the chosen chimney and why", line ~= nil and line:find("Chimneys.Chimney", 1, true) ~= nil and line:find("it has prompt x1", 1, true) ~= nil, tostring(line))
        check("chimneys: done is decided by a sign (Candy)", logFrom(i0, "3 with a sign of a delivery") ~= nil and logFrom(i0, "result: Candy +5") ~= nil, tostring(logFrom(i0, "chimney round finished")))
        local sl = logFrom(i0, "Santa: ")
        check("Santa: the NPC is chosen, not the sleigh in the sky", sl ~= nil and sl:find("NPCs.Santa Claus", 1, true) ~= nil, tostring(sl))
        check("chimneys: the round is quick", took < 20, string.format("%.1f s", took))
        group:Destroy()
        sleigh:Destroy()
        santa:Destroy()
    end
    -- 2. a deep shaft (200 studs) with a touch part inside, and no fireproximityprompt: the prompt's own InputHoldBegin
    do
        arena(0)
        local base = Vector3.new(-1400, 20, 2600) -- near the sim's North Pole, like every chimney the round looks at
        local santa = santaNPC(base)
        local c = part("Chimney", Vector3.new(6, 200, 6), base + Vector3.new(50, -90, 0), workspace.Map) -- top at Y 30
        local zone = part("Drop", Vector3.new(4, 2, 4), base + Vector3.new(50, -2, 0), c)
        Instance.new("TouchTransmitter").Parent = zone
        local pp = prompt(part("Lid", Vector3.new(6, 1, 6), base + Vector3.new(50, 9.5, 0), c), 1)
        local fpp = fireproximityprompt
        fireproximityprompt = nil
        SIM.holdBegins = 0
        local got = 0
        SIM.onPrompt = function(q) if q == pp then got = got + 1 end end
        SIM.placePlayer(base + Vector3.new(0, 5, 12))
        local i0 = #SIM.hubLog + 1
        local zoneD = 1e9
        local t0 = SIM.now
        set("Christmas/Auto chimney delivery", true)
        local lo = 1e9
        while SIM.now - t0 < 30 do
            SIM.run(0.05)
            local p = SIM.char.HumanoidRootPart.Position
            lo = math.min(lo, p.Y)
            zoneD = math.min(zoneD, (p - zone.Position).Magnitude)
            if logFrom(i0, "chimney round finished") then break end
        end
        local endY = SIM.char.HumanoidRootPart.Position.Y
        set("Christmas/Auto chimney delivery", false)
        fireproximityprompt = fpp
        SIM.onPrompt = nil
        check("chimneys: a deep shaft goes at most 30 studs down", lo >= 30 - 32, string.format("lowest Y %.0f, top 30", lo))
        check("chimneys: the touch part inside is reached", zoneD < 3, string.format("closest %.1f studs", zoneD))
        check("chimneys: taken back up over the chimney after the drop", endY >= 30, string.format("Y %.0f at the end, top 30", endY))
        check("chimneys: without fireproximityprompt the prompt's InputHoldBegin is used", got > 0 and SIM.holdBegins > 0, got .. " uses, " .. SIM.holdBegins .. " InputHoldBegin")
        c:Destroy()
        santa:Destroy()
    end
end })

-- priority (9.2h, the user: "make auto chimney delivery and auto collect north pole gift prioritied")
table.insert(SIM.extraTests, { name = "christmas priority (9.2h)", fn = function(H, reg, set, check, arena, threadErrors)
    SIM.rules.mobsAttack = false
    local P = H.X.xmasPriority
    local CE = H.Config.ChristmasEvent
    local FARM = "Farm/Auto farm nearest (any mob)"
    local function farmOn() local e = H.X.regFind(FARM) return e and e.obj.Get() == true end
    local base = Vector3.new(-2600, 20, 2600)
    local function world(n)
        local santa = santaNPC(base)
        local list, prompts = {}, {}
        for i = 1, n do
            local c = part("Chimney", Vector3.new(6, 12, 6), base + Vector3.new(60 * i, 0, 40), workspace.Map)
            list[i], prompts[c] = c, prompt(c, 1)
        end
        SIM.onPrompt = function(pp)
            for _, q in pairs(prompts) do
                if q == pp and pp.Enabled then
                    pp.Enabled = false
                    SIM.candy.Value = SIM.candy.Value + 5
                end
            end
        end
        return function()
            SIM.onPrompt = nil
            santa:Destroy()
            for _, c in ipairs(list) do c:Destroy() end
        end
    end
    local function fruitAt(pos)
        local t = Instance.new("Tool")
        t.Name = "Kilo Fruit"
        part("Handle", Vector3.new(1, 1, 1), pos, t)
        t.Parent = workspace
        return t
    end
    -- invented pickup rule: a fruit within 4 studs of you leaves the workspace (picked up)
    local pickup = function()
        for _, c in ipairs(workspace:GetChildren()) do
            local h = c.Name == "Kilo Fruit" and c:FindFirstChild("Handle")
            if h and (h.Position - SIM.char.HumanoidRootPart.Position).Magnitude < 4 then c.Parent = nil end
        end
    end
    table.insert(SIM.postFrame, pickup)
    local s0, e0 = CE.FreeFruitStart, CE.FreeFruitEnd
    CE.FreeFruitStart, CE.FreeFruitEnd = os.time() - 60, os.time() + 3600 -- the window is open for these checks

    -- 1. a chimney round pauses the farm and gives it back
    do
        arena(2, 1e6)
        local done = world(2)
        set(FARM, true)
        SIM.run(1)
        local i0 = #SIM.hubLog + 1
        set("Christmas/Auto chimney delivery", true)
        local paused, label = true, nil
        local t0 = SIM.now
        while SIM.now - t0 < 30 do
            SIM.run(0.1)
            if logFrom(i0, "chimney round finished") then break end
            if P.owner == "chimney delivery" then
                label = label or P.text()
                if farmOn() then paused = false end
            end
        end
        SIM.run(1.5)
        check("priority: a chimney round pauses the farm", paused and label ~= nil, tostring(label))
        check("priority: the label says what has priority", label ~= nil and label:find("Priority: chimney delivery (", 1, true) == 1, tostring(label))
        check("priority: after the round the farm is on again", farmOn() and P.owner == nil and logFrom(i0, "switched back on: " .. FARM) ~= nil, P.text())
        check("priority: the farm does not switch chimney delivery off", H.X.regFind("Christmas/Auto chimney delivery").obj.Get() == true)
        set("Christmas/Auto chimney delivery", false)
        set(FARM, false)
        done()
    end
    -- 2. the free fruit pauses the farm, is picked up, the farm comes back
    do
        arena(2, 1e6)
        set(FARM, true)
        set("Christmas/Auto grab the free North Pole fruit", true)
        SIM.run(1)
        local i0 = #SIM.hubLog + 1
        local f = fruitAt(Vector3.new(-1950, 8, 3050)) -- near the sim's North Pole
        local paused = false
        local t0 = SIM.now
        while SIM.now - t0 < 25 do
            SIM.run(0.1)
            if P.owner == "free fruit" and not farmOn() then paused = true end
            if logFrom(i0, "free fruit: Kilo Fruit") then break end
        end
        SIM.run(1)
        check("priority: the free fruit pauses the farm", paused)
        check("priority: the free fruit is picked up", f.Parent ~= workspace and logFrom(i0, "free fruit: Kilo Fruit picked up") ~= nil, tostring(logFrom(i0, "free fruit: ")))
        check("priority: after the fruit the farm is on again", farmOn() and P.owner == nil, P.text())
        set(FARM, false)
        if f.Parent then f:Destroy() end
    end
    -- 3. a fruit that appears during a chimney round goes first; the round goes on after it and finishes
    do
        arena(0)
        local done = world(3)
        SIM.placePlayer(base + Vector3.new(0, 5, 12))
        local i0 = #SIM.hubLog + 1
        set("Christmas/Auto chimney delivery", true)
        local t0, f = SIM.now, nil
        while SIM.now - t0 < 45 do
            SIM.run(0.1)
            if not f and logFrom(i0, "chimney 1/3 result") then f = fruitAt(base + Vector3.new(100, 8, -120)) end
            if logFrom(i0, "chimney round finished") then break end
        end
        local took = logFrom(i0, "priority: free fruit takes the wheel")
        check("priority: the fruit takes the wheel from a chimney round", took ~= nil and took:find("from chimney delivery", 1, true) ~= nil, tostring(took))
        check("priority: the round goes on after the fruit and finishes", logFrom(i0, "chimney delivery takes the wheel (back after free fruit)") ~= nil
            and logFrom(i0, "chimney round finished, visited 3, 3 with a sign") ~= nil, tostring(logFrom(i0, "chimney round finished")))
        check("priority: that fruit is picked up", f ~= nil and f.Parent ~= workspace)
        set("Christmas/Auto chimney delivery", false)
        if f and f.Parent then f:Destroy() end
        done()
    end
    set("Christmas/Auto grab the free North Pole fruit", false)
    CE.FreeFruitStart, CE.FreeFruitEnd = s0, e0
    for i, fn in ipairs(SIM.postFrame) do if fn == pickup then table.remove(SIM.postFrame, i) break end end
    SIM.run(0.5)
    check("priority: nothing holds the wheel at the end", P.owner == nil, P.text())
end })

-- self-test probe: the quick one only looks, the live one opens the nearest gift
table.insert(SIM.extraTests, { name = "christmas self-test (9.2h)", fn = function(H, reg, set, check, arena, threadErrors)
    SIM.rules.mobsAttack = false
    arena(0)
    local probe = H.X.selfTest and H.X.selfTest["christmas"]
    check("self-test: the christmas probe is registered", type(probe) == "function")
    if type(probe) ~= "function" then return end
    -- the two gift kinds of the user's 9.2g log: ChristmasGiftBox in ChristmasGiftBoxes, GiftBox in ChristmasGiftBox
    local f1, f2 = Instance.new("Folder"), Instance.new("Folder")
    f1.Name, f2.Name = "ChristmasGiftBoxes", "ChristmasGiftBox"
    f1.Parent, f2.Parent = workspace, workspace
    SIM.spawnGift(Vector3.new(40, 8, 0), { name = "ChristmasGiftBox", parent = f1, hits = 1, elves = 0, candy = 10 })
    SIM.spawnGift(Vector3.new(-200, 8, 40), { name = "GiftBox", parent = f2, hits = 1, elves = 0, candy = 10 })
    local santa = santaNPC(Vector3.new(-2600, 20, 2600))
    local c = part("Chimney", Vector3.new(6, 12, 6), Vector3.new(-2540, 20, 2640), workspace.Map)
    prompt(c, 1)
    SIM.placePlayer(Vector3.new(0, 10, 0))
    SIM.run(0.3)
    local lines = {}
    local function report(kind, text) lines[#lines + 1] = kind .. " " .. text end
    local function has(pat) for _, l in ipairs(lines) do if l:find(pat, 1, true) then return l end end return nil end
    local pos0, hits0, prompts0 = SIM.char.HumanoidRootPart.Position, SIM.stats.hitCalls, SIM.prompts or 0
    local done = false
    task.spawn(function() probe(report, {}) done = true end)
    local t0 = SIM.now
    while not done and SIM.now - t0 < 25 do SIM.run(0.1) end
    check("self-test quick: finishes", done, string.format("%.1f s", SIM.now - t0))
    check("self-test quick: both gift kinds with folder and distance", has("1 x Model:ChristmasGiftBox@ChristmasGiftBoxes in Workspace.ChristmasGiftBoxes, nearest 40 studs") ~= nil
        and has("1 x Model:GiftBox@ChristmasGiftBox in Workspace.ChristmasGiftBox, nearest 204 studs") ~= nil, table.concat(lines, " | "))
    check("self-test quick: Santa, chimney prompt and North Pole", has("Santa: Workspace.NPCs.Santa Claus") ~= nil and has("prompt \"\" hold 1.0 s, reach 8") ~= nil
        and has("North Pole: Workspace.Map.North Pole") ~= nil, tostring(has("chimney 1:")))
    check("self-test quick: Candy value and where it is", has("pass Candy: ") ~= nil, tostring(has("Candy")))
    check("self-test quick: does not move, hit or use prompts", (SIM.char.HumanoidRootPart.Position - pos0).Magnitude < 1 and SIM.stats.hitCalls == hits0 and (SIM.prompts or 0) == prompts0,
        string.format("moved %.1f, hit calls +%d, prompts +%d", (SIM.char.HumanoidRootPart.Position - pos0).Magnitude, SIM.stats.hitCalls - hits0, (SIM.prompts or 0) - prompts0))
    -- live: the farm is on; it pauses for the gift and comes back
    arena(2, 1e6)
    set("Farm/Auto farm nearest (any mob)", true)
    SIM.run(0.5)
    SIM.placePlayer(Vector3.new(30, 10, 0))
    lines, done = {}, false
    task.spawn(function() probe(report, { live = true }) done = true end)
    t0 = SIM.now
    while not done and SIM.now - t0 < 30 do SIM.run(0.1) end
    SIM.run(0.5)
    local e = H.X.regFind("Farm/Auto farm nearest (any mob)")
    check("self-test live: opens the nearest gift", has("pass live: Workspace.ChristmasGiftBoxes.ChristmasGiftBox opened") ~= nil, tostring(has("live:")))
    check("self-test live: under 25 s and the farm is back on", done and SIM.now - t0 < 25 and e.obj.Get() == true and H.X.xmasPriority.owner == nil,
        string.format("%.1f s, farm %s, %s", SIM.now - t0, tostring(e.obj.Get()), H.X.xmasPriority.text()))
    set("Farm/Auto farm nearest (any mob)", false)
    f1:Destroy()
    f2:Destroy()
    santa:Destroy()
    c:Destroy()
end })

-- 9.2h Learn Christmas calls, the replay, the no-gift stop and a chimney room. Santa here is like the user's log: an NPC
-- with nothing to interact with. rbxsim has no hookmetamethod: a stand-in namecall hook runs for these checks (every
-- FireServer / InvokeServer passes through the hub's hook function; checkcaller is false only while SIM.gameScript is set,
-- which is how a call of the game's own scripts is told apart here). All server rules below are invented.
table.insert(SIM.extraTests, { name = "christmas learn calls (9.2h)", fn = function(H, reg, set, check, arena, threadErrors)
    getfenv()
    SIM.rules.mobsAttack = false
    local X, CE, Cap = H.X, H.Config.ChristmasEvent, H.Cap
    local L, C = X.xmasLearn, X.xmasC
    check("learn: recorder, replay and room lookup exist", type(L) == "table" and type(C) == "table" and type(X.xmasCapture) == "function"
        and type(X.inChimneyRoom) == "function" and type(Cap) == "table")
    if not (L and C and Cap) then return end
    local HS = getgenv().BFHub_HookState
    local M = SIM.methods
    local fire0, invoke0 = M.FireServer, M.InvokeServer
    local saved = { hook = Cap.hook, cc = Cap.checkcaller, installed = HS.installed, commF = SIM.commF }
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
    local function asGame(fn)
        SIM.gameScript = true
        local ok, e = pcall(fn)
        SIM.gameScript = false
        if not ok then error(e, 2) end
    end
    local function count(i0, pat)
        local n = 0
        for i = i0, #SIM.hubLog do if SIM.hubLog[i]:find(pat, 1, true) then n = n + 1 end end
        return n
    end
    local function until_(i0, pat, maxT, n)
        local t0 = SIM.now
        while SIM.now - t0 < maxT and count(i0, pat) < (n or 1) do SIM.run(0.1) end
        return count(i0, pat) >= (n or 1)
    end

    arena(0)
    local base = Vector3.new(-2600, 20, 2600)
    local santa = Instance.new("Model")
    santa.Name = "Santa Claus"
    local santaRoot = part("HumanoidRootPart", Vector3.new(2, 2, 1), base, santa)
    Instance.new("Humanoid").Parent = santa
    santa.Parent = workspace.NPCs
    local chims = {}
    for i = 1, 2 do chims[i] = part("Chimney", Vector3.new(6, 12, 6), base + Vector3.new(60 * i, 0, 40), workspace.Map) end
    local remotes = game:GetService("ReplicatedStorage").Remotes
    local commF = remotes.CommF_
    local chimRemote = Instance.new("RemoteEvent")
    chimRemote.Name = "SimChimneyDrop"
    chimRemote.Parent = remotes
    local bp = SIM.backpackOf()
    local function gifts()
        local n = 0
        for _, t in ipairs(bp:GetChildren()) do if t.Name == "Gift" then n = n + 1 end end
        return n
    end
    local function giveGifts(k) for _ = 1, k do local t = Instance.new("Tool") t.Name = "Gift" t.Parent = bp end end
    local function dropGifts() for _, t in ipairs(bp:GetChildren()) do if t.Name == "Gift" then t:Destroy() end end end
    -- invented server: CommF_ ("SimSanta", "Batch", Santa) hands over 3 gifts; the chimney remote ("Drop", chimney)
    -- takes one gift for 5 Candy
    local santaCalls, drops = {}, {}
    SIM.commF = function(cmd, ...)
        if cmd == "SimSanta" then
            local a = table.pack(...)
            santaCalls[#santaCalls + 1] = { by = SIM.gameScript and "game" or "hub", what = a[1], ref = a[2] }
            if a[1] == "Batch" and a[2] == santa then giveGifts(3) end
            return true
        end
        if saved.commF then return saved.commF(cmd, ...) end
        return nil
    end
    SIM.D(chimRemote).server = function(what, chimney)
        drops[#drops + 1] = { by = SIM.gameScript and "game" or "hub", ref = chimney }
        if what == "Drop" and chimney and chimney.Name == "Chimney" then
            for _, t in ipairs(bp:GetChildren()) do
                if t.Name == "Gift" then
                    t:Destroy()
                    SIM.candy.Value = SIM.candy.Value + 5
                    break
                end
            end
        end
    end

    -- 1. the recorder: the game's calls at Santa and at a chimney are recorded and learned, the hub's own are not
    SIM.placePlayer(base + Vector3.new(0, 5, 40))
    local i0 = #SIM.hubLog + 1
    set("Christmas/Learn Christmas calls", true)
    SIM.run(0.6)
    check("learn: the toggle installs the one namecall hook and turns it on", HS.installed == true and HS.enabled == true and H.State.learnXmas == true,
        string.format("installed %s, enabled %s", tostring(HS.installed), tostring(HS.enabled)))
    SIM.placePlayer(base + Vector3.new(0, 3, 5))
    SIM.run(0.5)
    check("learn: next to Santa opens a recording window", count(i0, "learn: you are next to Workspace.NPCs.Santa Claus") == 1, tostring(logFrom(i0, "learn: ")))
    asGame(function() commF:InvokeServer("SimSanta", "Batch", santa) end)
    commF:InvokeServer("SimSanta", "HubOwn", santa) -- checkcaller says: the hub
    Cap.checkcaller = false
    asGame(function() X.fireOwn(commF, "InvokeServer", table.pack("SimSanta", "HubOwn2", santa)) end) -- X.own says: the hub
    Cap.checkcaller = true
    SIM.run(1)
    check("learn: the game's call at Santa is logged with path and arguments",
        logFrom(i0, 'learn [santa] ReplicatedStorage.Remotes.CommF_:InvokeServer("SimSanta", "Batch", <Workspace.NPCs.Santa Claus>)') ~= nil, tostring(logFrom(i0, "learn [")))
    check("learn: the hub's own calls are not recorded (checkcaller and X.own)", count(i0, "HubOwn") == 0 and #L.calls == 1, #L.calls .. " recorded")
    local bs = L.best.santa
    check("learn: it becomes the Santa call (it names Santa, 3 gift tools after it)", bs ~= nil and bs.mentions == true and bs.gave == 3, bs and C.evidence(bs) or "none")
    local file = SIM.fs[CE.LearnFile]
    check("learn: the calls are saved to a file", file ~= nil and file:find("best santa call: ReplicatedStorage.Remotes.CommF_:InvokeServer(\"SimSanta\"", 1, true) ~= nil,
        file and file:sub(1, 160) or "no file")
    SIM.placePlayer(chims[1].Position + Vector3.new(0, 8, 0))
    SIM.run(0.5)
    asGame(function() chimRemote:FireServer("Drop", chims[1]) end)
    SIM.run(1)
    local bc = L.best.chimney
    check("learn: the game's chimney call is learned (it names the chimney, a gift and Candy went)", bc ~= nil and bc.mentions and bc.took
        and logFrom(i0, 'learn [chimney] ReplicatedStorage.Remotes.SimChimneyDrop:FireServer("Drop", <Workspace.Map.Chimney>)') ~= nil, bc and C.evidence(bc) or tostring(logFrom(i0, "learn [")))

    -- 2. the round sends the learned calls: to Santa (no prompt) and at each chimney, with the object it is at
    dropGifts()
    SIM.run(0.5)
    local n0, sc0, d0 = L.n, #santaCalls, #drops
    SIM.placePlayer(base + Vector3.new(0, 5, 30))
    i0 = #SIM.hubLog + 1
    set("Christmas/Auto chimney delivery", true)
    until_(i0, "chimney round finished", 40)
    set("Christmas/Auto chimney delivery", false)
    local hubSanta, hubDrops, seenChim = 0, 0, {}
    for i = sc0 + 1, #santaCalls do if santaCalls[i].by == "hub" and santaCalls[i].what == "Batch" and santaCalls[i].ref == santa then hubSanta = hubSanta + 1 end end
    for i = d0 + 1, #drops do if drops[i].by == "hub" then hubDrops = hubDrops + 1 seenChim[drops[i].ref] = true end end
    check("replay: Santa without a prompt gets the learned call", hubSanta >= 1 and logFrom(i0, "Santa has no prompt: sent the learned Santa call") ~= nil
        and logFrom(i0, "after Santa: gift tools 0 -> 3") ~= nil, hubSanta .. " call(s); " .. tostring(logFrom(i0, "after Santa")))
    check("replay: each chimney gets the learned call with that chimney", hubDrops >= 2 and seenChim[chims[1]] and seenChim[chims[2]], hubDrops .. " call(s)")
    check("replay: both chimneys show the delivery", logFrom(i0, "chimney round finished, visited 2, 2 with a sign of a delivery") ~= nil, tostring(logFrom(i0, "chimney round finished")))
    check("replay: what the hub sends is not recorded", L.n == n0, (L.n - n0) .. " new record(s)")

    -- 3. no gift, no prompt, nothing learned: the round stops at Santa, says once what helps, and starts on a gift
    set("Christmas/Learn Christmas calls", false)
    L.best = {}
    dropGifts()
    SIM.placePlayer(base + Vector3.new(0, 5, 30))
    i0 = #SIM.hubLog + 1
    set("Christmas/Auto chimney delivery", true)
    local stop1 = until_(i0, "chimney round stopped before the chimneys", 30)
    C.nextBatch = 0 -- the next try at once
    local stop2 = until_(i0, "chimney round stopped before the chimneys", 30, 2)
    check("no gifts: the round stops before the chimneys, also the next time", stop1 and stop2 and count(i0, "chimney 1/") == 0, tostring(logFrom(i0, "after Santa")))
    check("no gifts: told once to talk to Santa by hand with Learn Christmas calls on",
        count(i0, "talk to Santa by hand with Learn Christmas calls on, then send the Console") == 1, count(i0, "talk to Santa by hand") .. " time(s)")
    local i1 = #SIM.hubLog + 1
    giveGifts(1)
    check("no gifts: a gift in hand starts the round again", until_(i1, "chimney round: you hold gifts now, starting", 5), tostring(logFrom(i1, "chimney round")))
    set("Christmas/Auto chimney delivery", false)
    dropGifts()

    -- 4. a chimney that puts you in a chimney room (as the user's log suggests): the presents are used, you get out.
    -- The room is above the sea here: in rbxsim a room under the sea level is taken for the sea by water safety (it holds
    -- you 6 studs over the water when a goal ends there); that is for water safety to check with X.inChimneyRoom.
    chims[2]:Destroy()
    local chim = chims[1]
    chim:SetAttribute("SimDelivered", false)
    prompt(santaRoot, 1) -- Santa has a prompt here: the round goes on
    local rooms = Instance.new("Folder")
    rooms.Name = "ChristmasChimneyRooms"
    local room = Instance.new("Model")
    room.Name = "ChimneyRoom"
    local floorPos = base + Vector3.new(0, 380, 0)
    part("Floor", Vector3.new(60, 2, 60), floorPos, room)
    part("Ceiling", Vector3.new(60, 2, 60), floorPos + Vector3.new(0, 30, 0), room)
    local present = Instance.new("Model")
    present.Name = "Present"
    local box = part("Box", Vector3.new(2, 2, 2), floorPos + Vector3.new(10, 2, 0), present)
    local pp = prompt(box, 1)
    present.Parent = room
    part("GiftAnchor", Vector3.new(2, 1, 2), floorPos + Vector3.new(-10, 1.5, 0), room)
    room.Parent = rooms
    rooms.Parent = workspace.Map
    local candy0, taken = SIM.candy.Value, false
    SIM.onPrompt = function(q)
        if q == pp and present.Parent then
            SIM.candy.Value = SIM.candy.Value + 5
            present:Destroy()
        end
    end
    -- invented: once you are inside the chimney's shaft, the game puts you in the room
    local cp = chim.Position
    local function shaft()
        if taken then return end
        local p = SIM.char.HumanoidRootPart.Position
        if math.abs(p.X - cp.X) < 3 and math.abs(p.Z - cp.Z) < 3 and p.Y < cp.Y + 3 and p.Y > cp.Y - 8 then
            taken = true
            SIM.placePlayer(floorPos + Vector3.new(0, 4, 0))
        end
    end
    table.insert(SIM.postFrame, shaft)
    SIM.placePlayer(base + Vector3.new(0, 5, 30))
    i0 = #SIM.hubLog + 1
    set("Christmas/Auto chimney delivery", true)
    until_(i0, "chimney round finished", 40)
    set("Christmas/Auto chimney delivery", false)
    local endY = SIM.char.HumanoidRootPart.Position.Y
    check("room: X.inChimneyRoom knows the room and nothing else", X.inChimneyRoom(floorPos + Vector3.new(0, 4, 0)) == room and X.inChimneyRoom(base) == nil)
    check("room: the room is not taken for a chimney", logFrom(i0, "chimneys: 1 to visit") ~= nil, tostring(logFrom(i0, "chimneys: ")))
    check("room: noticed after the drop", taken and logFrom(i0, "chimney 1/1 room: you are inside Workspace.Map.ChristmasChimneyRooms.ChimneyRoom") ~= nil,
        tostring(logFrom(i0, "room: ")))
    check("room: the present's prompt is used and it goes", present.Parent == nil and SIM.candy.Value > candy0
        and logFrom(i0, "1/2 Model Workspace.Map.ChristmasChimneyRooms.ChimneyRoom.Present") ~= nil, tostring(logFrom(i0, "1/2 ")))
    check("room: the GiftAnchor is visited last", logFrom(i0, "2/2 Part Workspace.Map.ChristmasChimneyRooms.ChimneyRoom.GiftAnchor") ~= nil, tostring(logFrom(i0, "2/2 ")))
    check("room: out again over the chimney, and the round counts it", endY >= cp.Y + 6 and logFrom(i0, "chimney 1/1 room: out at") ~= nil
        and logFrom(i0, "chimney round finished, visited 1, 1 with a sign") ~= nil, string.format("Y %.0f; %s", endY, tostring(logFrom(i0, "chimney round finished"))))
    for i, fn in ipairs(SIM.postFrame) do if fn == shaft then table.remove(SIM.postFrame, i) break end end

    -- 5. the probe dumps Santa's insides, chimney attributes, the room tree, Candy candidates and learned calls, bounded
    local lines = {}
    local done = false
    task.spawn(function() X.selfTest["christmas"](function(kind, text) lines[#lines + 1] = kind .. " " .. text end, {}) done = true end)
    local t0 = SIM.now
    while not done and SIM.now - t0 < 25 do SIM.run(0.1) end
    local function has(pat) for _, l in ipairs(lines) do if l:find(pat, 1, true) then return l end end return nil end
    local function section(from, to)
        local a, b
        for i, l in ipairs(lines) do
            if not a and l:find(from, 1, true) then a = i end
            if a and not b and to and l:find(to, 1, true) then b = i end
        end
        return a and ((b or #lines + 1) - a) or 0
    end
    check("probe: Santa's insides with his prompt", done and has("santa dump: ") ~= nil and has("ProximityPrompt Workspace.NPCs.Santa Claus.HumanoidRootPart.ProximityPrompt") ~= nil,
        tostring(has("santa ")))
    check("probe: every chimney attribute", has("chimney 1 Workspace.Map.Chimney: {SimDelivered=false}") ~= nil, tostring(has("  chimney 1 ")))
    check("probe: the chimney room tree", has("chimney rooms: 1 in Workspace.Map.ChristmasChimneyRooms") ~= nil and has("room Workspace.Map.ChristmasChimneyRooms.ChimneyRoom (Model)") ~= nil
        and has("Part GiftAnchor at") ~= nil, tostring(has("room ")))
    check("probe: Candy candidates and learned calls", has("Candy candidates: ") ~= nil and has("IntValue Players.SimPlayer.Data.Candy = ") ~= nil and has("learn christmas calls: hook yes") ~= nil,
        tostring(has("Candy candidates")))
    check("probe: each section is at most 41 lines", section("santa dump:", "chimney attributes:") <= 41 and section("chimney attributes:", "chimney rooms:") <= 41
        and section("chimney rooms:", "Candy candidates:") <= 41, string.format("%d, %d, %d", section("santa dump:", "chimney attributes:"),
        section("chimney attributes:", "chimney rooms:"), section("chimney rooms:", "Candy candidates:")))

    -- back as it was
    SIM.onPrompt = nil
    SIM.commF = saved.commF
    M.FireServer, M.InvokeServer = fire0, invoke0
    Cap.hook, Cap.checkcaller, HS.installed = saved.hook, saved.cc, saved.installed
    hookmetamethod, getnamecallmethod, checkcaller = nil, nil, nil
    L.best = {}
    rooms:Destroy()
    chim:Destroy()
    chimRemote:Destroy()
    santa:Destroy()
    SIM.run(0.5)
    check("learn: nothing holds the wheel and learning is off at the end", X.xmasPriority.owner == nil and L.on == false and H.State.learnXmas == false, X.xmasPriority.text())
end })
