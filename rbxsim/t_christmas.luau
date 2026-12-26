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
