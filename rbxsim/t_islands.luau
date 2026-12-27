--!nocheck
-- 9.2k every island (the user's 9.2k report, Sea 3: "It doesn't mark all islands, which one is supposed to go to"):
-- 1. a Locations zone whose part's centre lies deep (a big zone part) is an island by its top; a small marker 6000 studs
--    under the map and a zone that ends under the sea are skipped, with the reason
-- 2. one entry per island: a map model and a spawn part on a zone's island join that zone's entry
-- 3. an island not loaded from where you stand (no ground under it from far away) lands on its spawn part, and the
--    ground is checked on arrival; one with nothing loaded and no spawn part waits, then says so
-- 4. Teleport and reset lands on the spawn part of an island not loaded from here; the test trip finds an island
-- 5. World > Island lists them and its label says where the trip lands
-- Invented world: zone sizes, the loading distance and the ground heights are made up here.
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}

table.insert(SIM.extraTests, { name = "islands: every island with a landing (9.2k)", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State = H.X, H.State
    local T, I = X.tpr, X.islands
    SIM.rules.mobsAttack = false
    SIM.rules.moveCheck = false
    arena(0)
    check("islands: the catalogue exists", type(I) == "table" and type(I.build) == "function" and type(I.go) == "function" and type(I.settle) == "function")
    if type(I) ~= "table" then return end

    local made = {}
    local function part(name, parent, cf, size)
        local p = Instance.new("Part")
        p.Name = name
        p.CFrame = cf
        if size then p.Size = size end
        p.Parent = parent
        made[#made + 1] = p
        return p
    end
    local wo = workspace:FindFirstChild("_WorldOrigin")
    local madeWo = wo == nil
    if madeWo then wo = Instance.new("Folder") wo.Name = "_WorldOrigin" wo.Parent = workspace end
    local loc = wo:FindFirstChild("Locations")
    local madeLoc = loc == nil
    if madeLoc then loc = Instance.new("Folder") loc.Name = "Locations" loc.Parent = wo end
    local ps = wo:FindFirstChild("PlayerSpawns")
    local madePs = ps == nil
    if madePs then ps = Instance.new("Folder") ps.Name = "PlayerSpawns" ps.Parent = wo end
    local map = workspace:FindFirstChild("Map")

    -- the world: Sim Hydra (zone centre 1500 under the sea, top 200 above it; its ground at Y 30), a map model on it,
    -- Sim Far Isle (loaded only within 1500 studs; ground at Y 21) with a spawn part, Sim Ghost Isle (never loads, no
    -- spawn part), a small room 6000 under the map and a reef zone that ends under the sea
    part("Sim Hydra", loc, CFrame.new(6000, -1500, 6000), Vector3.new(1600, 3400, 1600))
    part("Sim Far Isle", loc, CFrame.new(9000, -800, -9000), Vector3.new(1200, 2000, 1200))
    part("Sim Ghost Isle", loc, CFrame.new(-9000, 50, -9000), Vector3.new(800, 100, 800))
    part("Sim Observatory", loc, CFrame.new(-1042, -6000, -14517), Vector3.new(200, 100, 200))
    part("Sim Reef", loc, CFrame.new(-7000, -300, 7000), Vector3.new(600, 200, 600))
    local town = Instance.new("Model")
    town.Name = "Sim Hydra Town"
    local townBase = part("Base", town, CFrame.new(6100, 40, 6050), Vector3.new(300, 4, 300))
    town.PrimaryPart = townBase
    town.Parent = map
    local spawnPart = part("Part", ps, CFrame.new(9100, 25, -9050))
    local raycast0 = SIM.raycast
    local function near(o, cx, cz, r) return (Vector3.new(o.X, 0, o.Z) - Vector3.new(cx, 0, cz)).Magnitude < r end
    SIM.raycast = function(origin, dir)
        if near(origin, 6000, 6000, 800) then
            return { Position = Vector3.new(origin.X, 30, origin.Z), Material = Enum.Material.Grass, Normal = Vector3.yAxis, Distance = origin.Y - 30 }
        end
        if near(origin, 9000, -9000, 600) then
            local hrp = SIM.char and SIM.char:FindFirstChild("HumanoidRootPart")
            local at = hrp and hrp.Position or Vector3.zero
            if not near(at, 9000, -9000, 1500) then return nil end -- not loaded from far away
            return { Position = Vector3.new(origin.X, 21, origin.Z), Material = Enum.Material.Grass, Normal = Vector3.yAxis, Distance = origin.Y - 21 }
        end
        if near(origin, -9000, -9000, 400) then return nil end
        return raycast0(origin, dir)
    end
    local function rebuild()
        I.t, T.cache.t, T.spawnCache.t = -1e9, -1e9, -1e9
        return I.build(true)
    end

    -- 1 + 2
    SIM.placePlayer(Vector3.new(0, 20, 0))
    SIM.step()
    local list = rebuild()
    local byName, count = {}, {}
    for _, e in ipairs(list) do
        byName[e.name] = e
        count[e.name] = (count[e.name] or 0) + 1
    end
    local hyd = byName["Sim Hydra"]
    check("islands: a zone whose centre is deep under the sea is an island (by its top), landing on its ground",
        hyd ~= nil and hyd.landKind == "ground" and hyd.loaded == true and math.abs(hyd.land.Y - 34) < 1,
        hyd and string.format("%s at %s", tostring(hyd.landKind), X.v3s(hyd.land)) or ("missing; " .. I.probe))
    local skippedText = table.concat(I.skipped, "; ")
    check("islands: a room 6000 under the map and a zone that ends under the sea are skipped, with the reason",
        byName["Sim Observatory"] == nil and byName["Sim Reef"] == nil and skippedText:find("Sim Observatory (Locations zone, top at Y -5950: a room under the map)", 1, true) ~= nil
        and skippedText:find("Sim Reef (Locations zone, top at Y -200: under the sea)", 1, true) ~= nil, skippedText)
    check("islands: the map model on a zone's island joins that island (one entry)",
        byName["Sim Hydra Town"] == nil and hyd ~= nil and table.find(hyd.srcs, "Map") ~= nil and #hyd.models == 1, hyd and table.concat(hyd.srcs, ", ") or "")
    local far = byName["Sim Far Isle"]
    check("islands: the spawn part on a zone's island joins it, no extra entry", far ~= nil and #far.spawns == 1 and byName["Player spawn"] == nil
        and table.find(far.srcs, "player spawn") ~= nil, far and table.concat(far.srcs, ", ") or "missing")
    local once = true
    for n, k in pairs(count) do if k > 1 then once = false end end
    check("islands: every name once, the sim's own islands too", once and byName.Home ~= nil and byName.Desert ~= nil and byName["Sky Island"] ~= nil
        and byName["North Pole"] ~= nil, table.concat(I.names(), ", "))
    local pnames = {}
    for _, p in ipairs(T.islandPoints()) do pnames[p.name] = true end
    check("islands: the island points have the deep-centred zone and keep the spawn part", pnames["Sim Hydra"] == true and pnames["Part (player spawn)"] == true
        and not pnames["Sim Observatory"], T.cache.probe)

    -- 3. not loaded from here: its spawn part; arrival checks the ground
    check("islands: an island not loaded from here lands on its spawn part", far ~= nil and far.landKind == "spawn" and far.loaded == false
        and (far.land - (spawnPart.Position + Vector3.new(0, 4, 0))).Magnitude < 0.5 and far.landWhy:find("spawn part", 1, true) ~= nil,
        far and (tostring(far.landKind) .. ": " .. tostring(far.landWhy)) or "missing")
    local ghost = byName["Sim Ghost Isle"]
    check("islands: an island with nothing loaded and no spawn part lands above its centre, over the sea", ghost ~= nil and ghost.landKind == "top"
        and ghost.land.Y >= X.mv.waterLevel() + 50, ghost and (tostring(ghost.landKind) .. " at " .. X.v3s(ghost.land)) or "missing")
    State.smooth = false
    local mark = #SIM.hubLog
    I.go(far)
    SIM.run(1.5)
    local arrived
    for i = mark + 1, #SIM.hubLog do
        if SIM.hubLog[i]:find("islands: arrived at Sim Far Isle", 1, true) or SIM.hubLog[i]:find("islands: Sim Far Isle: ground at Y", 1, true) then arrived = SIM.hubLog[i] end
    end
    local hrp = SIM.char:FindFirstChild("HumanoidRootPart")
    check("islands: the trip to it ends over its ground, found on arrival", arrived ~= nil and hrp and (hrp.Position - spawnPart.Position).Magnitude < 200,
        tostring(arrived) .. " | at " .. X.v3s(hrp and hrp.Position))
    mark = #SIM.hubLog
    I.go(ghost)
    SIM.run(0.5)
    local y0 = hrp.Position.Y
    SIM.run(H.Config.Islands.ArriveWait + 1)
    local warned
    for i = mark + 1, #SIM.hubLog do
        if SIM.hubLog[i]:find("islands: no ground under you", 1, true) and SIM.hubLog[i]:find("Sim Ghost Isle did not load here", 1, true) then warned = SIM.hubLog[i] end
    end
    check("islands: no ground on arrival: it holds you above the sea, then says so", warned ~= nil and math.abs(hrp.Position.Y - y0) < 5
        and y0 >= X.mv.waterLevel() + 40, tostring(warned) .. string.format(" | Y %.0f -> %.0f", y0, hrp.Position.Y))
    State.smooth = true

    -- 4. Teleport and reset: the spawn part of an island not loaded from here
    SIM.placePlayer(Vector3.new(0, 20, 0))
    SIM.step()
    rebuild()
    local dest = spawnPart.Position + Vector3.new(0, State.islandHeight, 0)
    local spot, why = T.landSpot(dest, Vector3.new(0, 20, 0))
    check("teleport and reset: an island not loaded from here: it dies over its spawn part", spot ~= nil and spot.spawnLanding == true
        and (spot.pos - (spawnPart.Position + Vector3.new(0, 4, 0))).Magnitude < 0.5 and spot.name == "Sim Far Isle", spot and spot.why or tostring(why))
    local tgt, tw = T.testTarget()
    check("teleport and reset: the test trip finds an island with a landing", tgt ~= nil and tgt.spot ~= nil, tgt and (tgt.name .. ": " .. tgt.spot.why) or tostring(tw))

    -- 5. World > Island
    local dd = reg("World/Island")
    check("World > Island: the dropdown and its label exist", dd ~= nil and H.UI.islandLbl ~= nil)
    if dd then
        set("World/Island", "Sim Far Isle")
        check("World > Island: the label says where the trip lands", type(I.lastLabel) == "string" and I.lastLabel:find("Sim Far Isle: lands on its spawn part", 1, true) ~= nil,
            tostring(I.lastLabel))
    end
    local names = I.names()
    check("World > Island: the list has the islands not loaded here", table.find(names, "Sim Far Isle") ~= nil and table.find(names, "Sim Hydra") ~= nil
        and table.find(names, "Sim Ghost Isle") ~= nil and table.find(names, "Sim Observatory") == nil, table.concat(names, ", "))
    check("Test tab probe: the islands line", I.probe:find("islands: ", 1, true) == 1 and I.probe:find("on a spawn part 1", 1, true) ~= nil, I.probe)

    -- clean up
    SIM.raycast = raycast0
    for _, p in ipairs(made) do pcall(function() p:Destroy() end) end
    pcall(function() town:Destroy() end)
    if madePs then ps:Destroy() end
    if madeLoc then loc:Destroy() end
    if madeWo then wo:Destroy() end
    I.t, T.cache.t, T.spawnCache.t = -1e9, -1e9, -1e9
    I.lastLabel = nil
    SIM.placePlayer(Vector3.new(0, 20, 0))
    SIM.step()
end })
