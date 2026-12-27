-- rbxsim checks for One Click's small fixes (9.2i), from the user's Delta log (Sea 3, Dec 2026): a 2x XP code the
-- server refused was counted as sent, and stopping One Click was followed by "Auto farm: Pick a mob first".
SIM.extraTests = SIM.extraTests or {}
local say = SIM.realPrint
local function logSince(i0, text)
    for i = i0, #SIM.hubLog do if SIM.hubLog[i]:find(text, 1, true) then return SIM.hubLog[i] end end
    return nil
end
local function farmsOn(H)
    local S = H.State
    return string.format("level %s, nearest %s, selected mob %s (mob %s), bosses %s", tostring(S.levelFarm), tostring(S.farmAny), tostring(S.farmMob), tostring(S.mob), tostring(S.farmBoss))
end

table.insert(SIM.extraTests, { name = "one click: stop and the Christmas priority (9.2i)", fn = function(H, reg, set, check, arena, threadErrors)
    local P, OC = H.X.xmasPriority, H.X.oc
    check("one click: One Click and the Christmas priority are reachable", P ~= nil and OC ~= nil)
    if not (P and OC) then return end
    arena(3, 3000)
    local i0 = #SIM.hubLog + 1
    -- 1. One Click runs its farm (here the nearest-mob farm, as it does without quest data; its own start would move
    -- seas in the sim), and a priority job takes the wheel and pauses that farm. The job is "self test" (the Test
    -- tab's), which the priority loop does not hand back by itself as it does a chimney round whose toggle is off.
    set("Farm/Auto farm nearest (any mob)", true)
    OC.on = true
    SIM.run(0.5)
    local ran = H.State.farmAny == true
    P.take("self test", "test job")
    SIM.run(0.5)
    local paused = not (H.State.levelFarm or H.State.farmAny)
    -- the user taps One Click to stop it while the job holds the wheel
    SIM.spawnThread(OC.tapMax)
    SIM.run(1)
    local stopped = OC.on == false
    P.give("self test")
    SIM.run(1)
    say("  info  " .. farmsOn(H) .. " | " .. tostring(logSince(i0, "priority: self test done")))
    check("one click: the test ran One Click and the job paused its farm", ran and paused, string.format("ran %s, paused %s", tostring(ran), tostring(paused)))
    check("one click: a tap while a priority job holds the wheel stops One Click (9.2h started it again)", stopped, tostring(logSince(i0, "One Click: Auto farm to max")))
    check("one click: after that stop the job's end switches no farm back on", not (H.State.levelFarm or H.State.farmAny or H.State.farmMob), farmsOn(H))
    -- 2. the restore list never turns the selected-mob farm on without a mob
    H.State.mob = nil
    set("Farm/Mob", "Bandit")
    set("Farm/Auto farm selected mob", true)
    P.take("self test", "test job 2")
    SIM.run(0.5)
    local pausedMob = H.State.farmMob == false
    H.State.mob = nil -- the mob choice is gone meanwhile (cleared, or a farm that set it was stopped)
    local i1 = #SIM.hubLog + 1
    P.give("self test")
    SIM.run(1)
    check("one click: a job's end does not turn the selected-mob farm on when no mob is chosen", pausedMob and not H.State.farmMob, farmsOn(H) .. " | " .. tostring(logSince(i1, "priority: self test done")))
    check("one click: so no 'Pick a mob first' warning", logSince(i0, "Pick a mob first") == nil, tostring(logSince(i0, "Pick a mob first")))
    set("Farm/Auto farm selected mob", false)
    -- 3. Panic during a job: nothing comes back on when the job gives the wheel back
    set("Farm/Auto farm nearest (any mob)", true)
    P.take("self test", "test job 3")
    SIM.run(0.5)
    H.X.panic()
    SIM.run(0.5)
    P.give("self test")
    SIM.run(1)
    check("one click: after Panic a job's end switches no farm back on", not (H.State.levelFarm or H.State.farmAny or H.State.farmMob), farmsOn(H))
    set("Farm/Auto farm nearest (any mob)", false)
    set("Farm/Kill aura", false)
    set("Farm/Hit storm", false)
    set("Farm/Freeze mobs", false)
    SIM.run(0.5)
end })
