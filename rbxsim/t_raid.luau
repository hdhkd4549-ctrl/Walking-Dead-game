--!nocheck
-- 9.2h raids: a raid that ended must not fly you anywhere, and automatic starts wait for a real new raid.
-- The raid world here is invented after the names the hub reads (recalled from public scripts): the islands are
-- Workspace._WorldOrigin.Locations["Island N"], the timer is PlayerGui.Main.TopHUDList.RaidTimer, the buttons are
-- Map.CircleIsland.RaidSummon2 (chip raid) and Map.CircleIsland.RaidSummon (the Law raid).
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}

-- an [err] line this test makes on purpose: check it reached the Console, then take it out of the run-wide error check
local function takeErr(pattern)
    local log = SIM.hubLog or {}
    for i = #log, 1, -1 do
        if string.find(log[i], pattern) then
            table.remove(log, i)
            return true
        end
    end
    return false
end

table.insert(SIM.extraTests, { name = "raids", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State, Config = H.X, H.State, H.Config
    local lp = game:GetService("Players").LocalPlayer
    arena(0)
    local WS = workspace
    local wo = WS:FindFirstChild("_WorldOrigin")
    if not wo then
        wo = Instance.new("Folder")
        wo.Name = "_WorldOrigin"
        wo.Parent = WS
    end
    local loc = wo:FindFirstChild("Locations")
    if not loc then
        loc = Instance.new("Folder")
        loc.Name = "Locations"
        loc.Parent = wo
    end
    local hud = Instance.new("Frame")
    hud.Name = "TopHUDList"
    hud.Parent = lp.PlayerGui.Main
    local timer = Instance.new("Frame")
    timer.Name = "RaidTimer"
    timer.Visible = false
    timer.Parent = hud
    local function islands(from)
        local t = {}
        for i = 1, 3 do
            local p = Instance.new("Part")
            p.Name = "Island " .. i
            p.Position = from + Vector3.new(i * 250, 0, 0)
            p.Parent = loc
            t[i] = p
        end
        return t
    end
    local function clearIslands()
        for _, c in ipairs(loc:GetChildren()) do
            if string.match(c.Name, "^Island %d+$") then c:Destroy() end
        end
    end
    local function me() return SIM.char.HumanoidRootPart.Position end
    -- samples every frame for `sec` seconds: did a raid trip run, and how far did you move
    local function watch(sec)
        local trips, start, maxMove = {}, me(), 0
        local n = math.floor(sec / SIM.dt + 0.5)
        for _ = 1, n do
            SIM.step()
            local g = State.goal
            if g and string.sub(g.key, 1, 4) == "raid" then trips[g.key] = (trips[g.key] or 0) + 1 end
            maxMove = math.max(maxMove, (me() - start).Magnitude)
        end
        local keys = {}
        for k, v in pairs(trips) do keys[#keys + 1] = k .. " x" .. v end
        return #keys == 0, table.concat(keys, ", "), maxMove
    end

    set("Raids/Start raids automatically", false)
    set("Raids/Buy a chip before starting", false)
    set("Raids/Auto raid", true)
    SIM.run(0.5)

    -- 1. a raid runs (timer shown, islands near you): the farm flies you to island 1
    local first = islands(Vector3.new(0, 10, 0))
    timer.Visible = true
    SIM.run(2)
    check("raid: the timer plus islands near you start raid mode", State.raidMode == true and X.raidState == true, X.raidStatus())
    SIM.run(3)
    check("raid: with no enemy alive you wait over island 1", (me() - first[1].Position).Magnitude < 80, string.format("%.0f studs from island 1", (me() - first[1].Position).Magnitude))

    -- 2. the raid ends but its islands stay on the map: no trip anywhere, the status says so
    SIM.placePlayer(Vector3.new(0, 10, 0))
    timer.Visible = false
    SIM.run(2)
    check("raid over: raid mode switches off when the timer goes", State.raidMode == false and X.raidState == false, X.raidStatus())
    local none, trips, moved = watch(15)
    check("raid over: no raid trip in the 15 s after it, islands still on the map", none, trips)
    check("raid over: you stay where you are", moved < 5, string.format("moved %.0f studs", moved))
    check("raid over: the status says it is waiting for a new raid", string.find(X.raidStatus(), "waiting for a new one", 1, true) ~= nil, X.raidStatus())

    -- 3. another player's raid far away (islands 9000 studs off, timer hidden) does nothing either
    local far = islands(Vector3.new(9000, 10, 0))
    none, trips = watch(4)
    check("someone else's raid far away: no raid mode, no trip", none and State.raidMode == false, trips)
    for _, p in ipairs(far) do p:Destroy() end

    -- 4. builds without the timer: the ended raid's islands still do not count, new islands near you do
    hud.Parent = nil
    SIM.run(1)
    check("no timer on screen: the status says the islands decide", string.find(X.raidStatus(), "no raid timer", 1, true) ~= nil, X.raidStatus())
    none, trips = watch(4)
    check("no timer: the ended raid's islands do not start raid mode again", none and State.raidMode == false, trips)
    for _, p in ipairs(first) do p:Destroy() end
    local second = islands(Vector3.new(0, 10, 300))
    SIM.run(2)
    check("no timer: new islands near you start raid mode", State.raidMode == true, X.raidStatus())
    for _, p in ipairs(second) do p:Destroy() end
    SIM.run(2)
    check("no timer: raid mode ends when the islands go", State.raidMode == false, X.raidStatus())
    SIM.placePlayer(Vector3.new(0, 10, 0))
    hud.Parent = lp.PlayerGui.Main
    clearIslands()

    -- 5. automatic starts: no chip in the bag means no trip to the button
    local map = WS.Map
    local circle = Instance.new("Model")
    circle.Name = "CircleIsland"
    circle.Parent = map
    local function button(name, pos)
        local m = Instance.new("Model")
        m.Name = name
        m.Parent = circle
        local b = Instance.new("Model")
        b.Name = "Button"
        b.Parent = m
        local part = Instance.new("Part")
        part.Name = "Main"
        part.Position = pos
        part.Parent = b
        local cd = Instance.new("ClickDetector")
        cd.Parent = part
        return cd
    end
    local law = button("RaidSummon", Vector3.new(40, 10, 40)) -- first on the map, the wrong one for a chip raid
    local chipBtn = button("RaidSummon2", Vector3.new(60, 10, -40))
    X.summonCD, X.summonMissT = nil, nil
    check("summon button: the chip raid's RaidSummon2 is chosen over the Law raid's RaidSummon", X.findSummon(true) == chipBtn,
        tostring(X.summonCD and X.summonCD.Parent.Parent.Parent.Name))
    local presses, pressT = {}, {}
    local startsRaid = true
    local prevClick = SIM.onClick
    SIM.onClick = function(cd)
        presses[#presses + 1] = cd
        pressT[#pressT + 1] = SIM.now
        if cd == chipBtn and startsRaid then
            for _, t in ipairs(lp.Backpack:GetChildren()) do
                if string.find(string.lower(t.Name), "microchip", 1, true) then t:Destroy() end
            end
            task.delay(2, function()
                islands(Vector3.new(0, 10, -300))
                timer.Visible = true
            end)
        end
        if prevClick then prevClick(cd) end
    end
    Config.Raid.StartTimeout = 6
    set("Raids/Start raids automatically", true)
    none, trips = watch(14)
    check("auto start without a chip: no trip to the summon button", none and #presses == 0, trips)
    check("auto start without a chip: the status says why", string.find(X.raidStatus(), "no chip", 1, true) ~= nil, X.raidStatus())

    -- 6. with a chip: one trip, one press of the right button, then the raid runs
    local chip = Instance.new("Tool")
    chip.Name = "Flame Microchip"
    chip.Parent = lp.Backpack
    SIM.run(14)
    check("auto start with a chip: the chip raid button is pressed once", #presses == 1 and presses[1] == chipBtn, #presses .. " press(es)")
    SIM.run(4)
    check("auto start: the raid that started is picked up", State.raidMode == true, X.raidStatus())
    timer.Visible = false
    SIM.run(2)
    check("auto start: raid mode ends with the raid", State.raidMode == false, X.raidStatus())
    none, trips = watch(14)
    check("after the raid, chip used up: no trip and no press", none and #presses == 1, trips .. " | presses " .. #presses)
    clearIslands()

    -- 7. presses that start nothing: three tries, then automatic starts switch themselves off
    startsRaid = false
    chip = Instance.new("Tool")
    chip.Name = "Flame Microchip"
    chip.Parent = lp.Backpack
    local before = #presses
    for _ = 1, 8 do
        SIM.run(10)
        if not State.raidAutoStart then break end
    end
    local pressed = #presses - before
    check("presses that start no raid: automatic starts stop after 3", pressed == Config.Raid.MaxFailedStarts and State.raidAutoStart == false,
        pressed .. " press(es), auto start " .. tostring(State.raidAutoStart))
    local e = reg("Raids/Start raids automatically")
    check("the Start raids automatically switch shows off", e and e.obj.Get() == false)
    check("automatic starts switched off: the Console says why", takeErr("^%[err%] Raid: 3 raid starts in a row did not work"))
    local gap = math.huge
    for i = before + 2, #pressT do gap = math.min(gap, pressT[i] - pressT[i - 1]) end
    check("presses that start no raid: each waits for the raid before the next", gap >= Config.Raid.StartTimeout, string.format("shortest gap %.1f s", gap))

    -- 8. the area's self test
    local fails = {}
    X.selfTest["raid"](function(kind, text) if kind == "fail" then fails[#fails + 1] = text end end, {})
    check("raid self test passes in the sim", #fails == 0, fails[1])

    set("Raids/Auto raid", false)
    SIM.onClick = prevClick
    Config.Raid.StartTimeout = 40
    chip:Destroy()
    circle:Destroy()
    hud:Destroy()
    clearIslands()
    SIM.placePlayer(Vector3.new(0, 10, 0))
    SIM.run(0.5)
end })
