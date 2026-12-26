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
