WORLD.build("plain")
MOCK.loadHub()
MOCK.step(5)
MOCK.reg("Farm/Mob").Set("Bandit")
MOCK.set("Farm/Auto farm selected mob", true)
MOCK.step(20)
local k0 = WORLD.kills
-- the Enemies folder disappears and comes back
local enemies = WORLD.enemies
enemies.Parent = nil
MOCK.step(5)
enemies.Parent = workspace
MOCK.step(20)
check("edge: farm goes on after the Enemies folder came back", WORLD.kills > k0, WORLD.kills - k0)
-- a mob with a broken position
local bad = MOCK.rig("Bandit", WORLD.enemies, Vector3.new(0 / 0, 0 / 0, 0 / 0), 100)
MOCK.step(5)
local p = WORLD.root.Position
check("edge: a NaN mob does not move me to NaN", p.X == p.X and p.Y == p.Y)
bad:Destroy()
-- death and respawn
local k1 = WORLD.kills
WORLD.hum.Health = 0
MOCK.step(30)
check("edge: farm goes on after death", WORLD.kills > k1, WORLD.kills - k1)
-- the character is removed without dying
WORLD.char:Destroy()
MOCK.step(1)
WORLD.spawnChar()
MOCK.step(20)
check("edge: farm goes on after the character was replaced", WORLD.kills > k1 + 2)
check("edge: no thread errors", #MOCK.errors == 0, #MOCK.errors)
local n = 0
for _, l in ipairs(HLog.lines) do if string.find(l, "hub:%d+:") then n = n + 1 end end
check("edge: no runtime errors in the log", n == 0, n)
MOCK.report("check_edge")
