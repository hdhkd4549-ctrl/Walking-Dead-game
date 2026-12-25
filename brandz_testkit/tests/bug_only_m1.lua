-- Open bug A1: the server counts only my own punches (the game's own swing call). 20 damage/s is possible on one mob.
local cfg = WORLD.cfg
cfg.mode = "only_m1"
cfg.hitDmg = 6
cfg.swingCd = 0.3
WORLD.build("plain")
local c = WORLD.camp1
c.radius = 45
for _, mob in ipairs(WORLD.liveMobs()) do mob.model:Destroy() mob.dead = true c.alive = c.alive - 1 end
c.hp = 160
for k = 1, 3 do WORLD.spawnMob(c, k * 2) end
MOCK.loadHub()
MOCK.step(4)
MOCK.reg("Farm/Mob").Set("Bandit")
MOCK.set("Farm/Auto farm selected mob", true)
local T = DURATION or 300
local fight, settled, samples = 0, 0, 0
local dmg0 = WORLD.dmg
for s = 1, T * 10 do
    MOCK.step(0.1)
    if WORLD.alive() then
        local me = WORLD.root.Position
        local near = false
        for _, mob in ipairs(WORLD.liveMobs()) do if (mob.srv - me).Magnitude < 60 then near = true break end end
        if near then fight = fight + 0.1 end
    end
    samples = samples + 1
    if HX.fast.phase == "use" then settled = settled + 1 end
end
local rate = (WORLD.dmg - dmg0) / math.max(fight, 1)
local pct = settled / samples * 100
metric("kills", WORLD.kills)
metric("dmg_per_s_fighting", string.format("%.1f", rate))
metric("settled_pct", string.format("%.0f", pct))
print("way: " .. HX.fastStatus())
bug("only my punches count: damage/s >= 17 of the 20 possible", rate >= 17, string.format("%.1f", rate))
bug("only my punches count: settled on one way >= 90% of the time", pct >= 90, string.format("%.0f%%", pct))
MOCK.report("bug_only_m1")
