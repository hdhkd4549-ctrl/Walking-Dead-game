--!nocheck
-- 9.2n, found when the whole version was read again: a farm far under the sea. The Submerged Island (level 2600 and up)
-- lies about 2,000 studs under the sea in two public scripts; its depth was never measured in the game. Up to 9.2m every
-- farm point down there was lifted over the sea, and the first version of the Christmas house watch took the place for a
-- chimney room and let go of the flight after every short stutter.
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}
local V, D = Vector3.new, SIM.D

table.insert(SIM.extraTests, { name = "a farm 2,000 studs under the sea (9.2n)", fn = function(H, reg, set, check, arena, threadErrors)
    local X, Farm, m0 = H.X, H.Farm, #SIM.errors + 1
    local keepRay, floorY = SIM.raycast, -2150
    arena(0)
    set("Farm/Auto farm by level", false)
    set("Farm/Auto farm nearest (any mob)", false)
    H.clearGoal()
    SIM.clearMobs()
    -- the sea at Y 0, the island's ground at -2150
    SIM.raycast = function(origin, dir)
        local toY = origin.Y + dir.Y
        if origin.Y > 0 and toY < 0 then return { Position = V(origin.X, 0, origin.Z), Material = Enum.Material.Water, Normal = Vector3.yAxis, Distance = origin.Y } end
        if origin.Y > floorY and toY < floorY then return { Position = V(origin.X, floorY, origin.Z), Material = Enum.Material.Grass, Normal = Vector3.yAxis, Distance = origin.Y - floorY } end
        return nil
    end
    local function root() return SIM.char and SIM.char:FindFirstChild("HumanoidRootPart") end
    local function y() local r = root() return r and D(r)._props.CFrame.Position.Y or 0 end
    SIM.placePlayer(V(10899, -2145, 9279))
    for i = 1, 4 do SIM.spawnMob("Reef Bandit", V(10920 + i * 10, -2147, 9279), 1e7, { moves = false }) end
    if Farm.wet then Farm.wet.t, Farm.wet.cells = -1e9, {} end
    SIM.run(3) -- the arrival itself is over
    -- gravity as in the game while noclip is on: whoever is let go falls through the floor
    local function gravity(dt)
        local r = root()
        if not r then return end
        dt = dt or SIM.dt
        local p = D(r)._props
        local v = p.AssemblyLinearVelocity
        v = V(v.X, v.Y - 196.2 * dt, v.Z)
        local at = p.CFrame.Position
        local ny = at.Y + v.Y * dt
        if r.CanCollide ~= false and ny < floorY + 3 then ny, v = floorY + 3, V(v.X, 0, v.Z) end
        p.CFrame = CFrame.new(at.X, ny, at.Z) * p.CFrame.Rotation
        p.AssemblyLinearVelocity = v
        SIM.follow(SIM.char)
    end
    table.insert(SIM.postFrame, gravity)
    set("Farm/Auto farm nearest (any mob)", true)
    SIM.run(5)
    local at = y()
    SIM.resetStats()
    SIM.run(3)
    check("under the sea: the farm stays down there with its enemies and hits them", at > -2150 and at < -2080 and SIM.stats.counted > 20,
        string.format("Y %.0f, %d hits in 3 s | %s", at, SIM.stats.counted, tostring(Farm.status)))
    -- one frame of 0.4 s, as on a phone
    SIM.step(0.4)
    SIM.resetStats()
    local low = 1e9
    for _ = 1, 180 do
        SIM.step()
        low = math.min(low, y())
    end
    check("under the sea: a stutter does not let go of you", low > -2160 and SIM.stats.counted > 20, string.format("lowest Y %.0f, %d hits in 3 s", low, SIM.stats.counted))
    set("Farm/Auto farm nearest (any mob)", false)
    for i = #SIM.postFrame, 1, -1 do if SIM.postFrame[i] == gravity then table.remove(SIM.postFrame, i) end end
    H.clearGoal()
    SIM.clearMobs()
    SIM.raycast = keepRay
    if Farm.wet then Farm.wet.t, Farm.wet.cells = -1e9, {} end
    SIM.placePlayer(V(0, 20, 0))
    SIM.run(1)
    check("under the sea: no thread errors", #threadErrors(m0) == 0, threadErrors(m0)[1])
end })
