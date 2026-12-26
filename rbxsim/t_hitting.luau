--!nocheck
-- 9.2h hitting and farm checks (area: hitting and farm). Invented sim situations, nothing measured in Roblox.
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}
table.insert(SIM.extraTests, { name = "hitting and farm (9.2h)", fn = function(H, reg, set, check, arena, threadErrors)
    local say = SIM.realPrint
    local Q, State = H.X.questDB, H.State

    -- 1. "Auto farm level keeps going even when you turn it off": the quest worker flies to a far giver, the farm is
    -- switched off during the flight; no flight may come back (9.2g: the camp flight set a new goal after the stop).
    arena(0)
    SIM.rules.moveCheck = false
    SIM.spawnMob("Bandit", Vector3.new(2500, 10, 0), 1e6, { moves = false, respawn = false })
    SIM.run(1) -- the mob-spot loop remembers the Bandit camp
    SIM.placePlayer(Vector3.new(0, 30, 0))
    local q = { quest = "SimQuest", index = 1, mob = "Bandit", minLevel = 1, count = 5, giver = Vector3.new(-3000, 20, 0) }
    -- levelFarm is on only within this frame: the farm watchdog (1 s loop) would start the real farm otherwise
    State.levelFarm = true
    H.Farm.qRun, H.Farm.qRetry = nil, 0
    Q.gotKey = nil
    Q.remoteTries, Q.remoteOk = 2, false -- skip "ask from anywhere" (it waits 1.2 s for the window first)
    Q.keep(q)
    SIM.runThreads() -- the worker starts its flight before its first wait (no time passes, no loop runs)
    local flying = State.goal and State.goal.key or "none"
    -- what the toggle's off path does (refreshFarmLoop): farm flags off, quest goals cleared, the worker let go
    State.levelFarm = false
    H.Farm.qRun = nil
    H.clearGoal("quest")
    local again, p0 = nil, SIM.char.HumanoidRootPart.Position
    for _ = 1, 120 do
        SIM.run(0.1)
        if State.goal and string.sub(State.goal.key, 1, 5) == "quest" then again = State.goal.key end
    end
    local moved = (SIM.char.HumanoidRootPart.Position - p0).Magnitude
    check("farm by level: on the way to the quest giver", string.sub(flying, 1, 5) == "quest", flying)
    check("farm switched off mid-flight: no quest flight comes back", again == nil, tostring(again))
    check("farm switched off mid-flight: you stop where you are", moved < 5, string.format("%.0f studs moved after the stop", moved))
    SIM.clearMobs()
end })
