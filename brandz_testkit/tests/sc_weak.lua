-- Weak character among mobs that hit back. PULL = works | ignored, SREACH = how far the server counts my hits
local cfg = WORLD.cfg
cfg.mreach = MREACH or 12
cfg.mdps = MDPS or 30
cfg.playerHP = PLAYERHP or 400
cfg.regen = 0.02
cfg.chase = true
WORLD.build("plain")
-- spread camp: only mobs that really come together can be hit at once
WORLD.camp1.radius = RADIUS or 55
for _, mob in ipairs(WORLD.liveMobs()) do mob.model:Destroy() mob.dead = true WORLD.camp1.alive = WORLD.camp1.alive - 1 end
for k = 1, 6 do WORLD.spawnMob(WORLD.camp1, k) end
MOCK.loadHub()
MOCK.step(4)
MOCK.reg("Farm/Mob").Set("Bandit")
MOCK.set("Farm/Bring mobs", BRING ~= false)
MOCK.set("Farm/Auto farm selected mob", true)
local T = DURATION or 300
MOCK.step(T)
metric("kills", WORLD.kills)
metric("deaths", WORLD.deaths)
metric("pulls", WORLD.pulls or 0)
print("way: " .. HX.fastStatus() .. " | pullBad " .. tostring(HFarm.pullBad) .. " proof " .. tostring(HFarm.pullProof))
if VERBOSE then MOCK.dumpLog(30) end
MOCK.report(string.format("sc_weak pull=%s sreach=%s", tostring(cfg.pull), tostring(cfg.sreach)))
