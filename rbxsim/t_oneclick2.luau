--!nocheck
-- 9.2j One Click, the user's rule (Dec 2026): a new account, at level 10: go to the Skylands, farm the level 150 enemies
-- until level 40, then go where it needs to grind normally (quests for the level). Earlier checks only asked
-- X.ocBoostLevel; this runs the whole thing. Everything here is invented for the sim: a Quests module in the layout the
-- hub parses (questName -> { [index] = { LevelReq, Task = { [mob] = count } } }), quest givers, a quest window at
-- PlayerGui.Main.Quest, the server's StartQuest rule (within 30 studs of the giver) and 3 levels per level 150 kill.
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}

table.insert(SIM.extraTests, { name = "one click level 10 to 40 boost, end to end (9.2j)", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State, Farm = H.X, H.State, H.Farm
    local Q, OC = X.questDB, X.oc
    local RS = game:GetService("ReplicatedStorage")
    local lp = game:GetService("Players").LocalPlayer
    local say = SIM.realPrint
    SIM.rules.mobsAttack = false
    SIM.rules.moveCheck = false
    arena(0)
    local keep = { level = SIM.level.Value, autoSea = OC.autoSea, useCodes = OC.useCodes, spawnMob = SIM.spawnMob, commF = SIM.commF, tpReset = State.tpReset }
    OC.autoSea, OC.useCodes = false, false

    local HOME, SKY, DESERT = SIM.islands[1].pos, SIM.islands[2].pos, SIM.islands[3].pos
    local QUESTS = {
        SimStartQuest = { mob = "Sim Bandit", need = 5, level = 1, giver = HOME + Vector3.new(40, 2, 0), camp = HOME + Vector3.new(60, 0, 60) },
        SimPirateQuest = { mob = "Sim Brute", need = 5, level = 40, giver = DESERT + Vector3.new(40, 2, 0), camp = DESERT + Vector3.new(60, 0, 60) },
        SimSkyQuest = { mob = "Sim Sky Bandit", need = 7, level = 150, giver = SKY + Vector3.new(40, 2, 0), camp = SKY + Vector3.new(60, 0, 60) },
    }
    local module = {}
    for name, d in pairs(QUESTS) do module[name] = { [1] = { LevelReq = d.level, Task = { [d.mob] = d.need } } } end
    local qm = Instance.new("ModuleScript")
    qm.Name = "Quests"
    SIM.D(qm).moduleValue = module
    qm.Parent = RS
    Q.rebuild()
    for name, d in pairs(QUESTS) do Q.givers[name .. ":1"] = d.giver end
    check("one click 2: the invented quest data is read (3 quests)", #Q.entries == 3, Q.source .. ", " .. #Q.entries)

    -- the quest window (the sim's own PlayerGui.Main.Quest, hidden) and the server's quest rules
    local win = lp:FindFirstChild("PlayerGui"):FindFirstChild("Main"):FindFirstChild("Quest")
    local winWas = win.Visible
    win.Visible = false
    local title = Instance.new("TextLabel")
    title.Name = "Title"
    title.Text = ""
    title.Parent = win
    local srv = { active = nil, starts = {}, exp = true, kills = {} }
    local function show()
        local a = srv.active
        win.Visible = a ~= nil
        title.Text = a and string.format("Defeat %d %s (%d/%d)", a.need, a.mob, a.done, a.need) or ""
    end
    SIM.commF = function(cmd, ...)
        if cmd == "StartQuest" then
            local name, idx = ...
            local d = QUESTS[name]
            local me = SIM.char.HumanoidRootPart.Position
            local near = d and (me - d.giver).Magnitude <= 30
            srv.starts[#srv.starts + 1] = { name = tostring(name), near = near, at = me, level = SIM.level.Value }
            if d and near and idx == 1 and SIM.level.Value >= d.level then
                srv.active = { name = name, mob = d.mob, need = d.need, done = 0 }
                show()
                return 1
            end
            return 0
        elseif cmd == "AbandonQuest" then
            srv.active = nil
            show()
            return true
        end
        if keep.commF then return keep.commF(cmd, ...) end
        return nil
    end
    local function onKill(st)
        srv.kills[st.name] = (srv.kills[st.name] or 0) + 1
        if st.name == "Sim Sky Bandit" and srv.exp then SIM.level.Value = math.min(SIM.level.Value + 3, 120) end
        local a = srv.active
        if a and st.name == a.mob then
            a.done = a.done + 1
            if a.done >= a.need then srv.active = nil end
            show()
        end
    end
    SIM.spawnMob = function(name, pos, hp, opts)
        local m, st = keep.spawnMob(name, pos, hp, opts)
        if QUESTS.SimStartQuest.mob == name or QUESTS.SimPirateQuest.mob == name or QUESTS.SimSkyQuest.mob == name then st.onKill = onKill end
        return m, st
    end
    local function spawnAll()
        for _, d in pairs(QUESTS) do
            for i = 1, 4 do SIM.spawnMob(d.mob, d.camp + Vector3.new(i * 6, 2, 0), 1500, { moves = false }) end
        end
    end
    local function hor(a, b) return (Vector3.new(a.X, 0, a.Z) - Vector3.new(b.X, 0, b.Z)).Magnitude end
    local function startsOf(name, from)
        local n, near = 0, 0
        for i = from + 1, #srv.starts do
            if srv.starts[i].name == name then
                n = n + 1
                if srv.starts[i].near then near = near + 1 end
            end
        end
        return n, near
    end
    local function logHas(from, text)
        for i = from + 1, #SIM.hubLog do if SIM.hubLog[i]:find(text, 1, true) then return SIM.hubLog[i] end end
        return nil
    end

    -- 1. level 10: One Click goes to the Sky island and farms its level 150 mob without that quest
    SIM.level.Value = 10
    spawnAll()
    local mark, s0 = #SIM.hubLog, #srv.starts
    SIM.spawnThread(OC.tapMax)
    local t0, onSky, skyTarget, otherTarget = SIM.now, false, false, nil
    while SIM.now - t0 < 90 do
        SIM.run(0.2)
        local p = SIM.char.HumanoidRootPart.Position
        if hor(p, SKY) < 400 and p.Y > 600 then onSky = true end
        local tg = Farm.target
        if tg and tg.Parent then
            if X.baseName(tg.Name) == "Sim Sky Bandit" then skyTarget = true elseif SIM.level.Value < 40 then otherTarget = tg.Name end
        end
        if onSky and (srv.kills["Sim Sky Bandit"] or 0) >= 2 then break end
    end
    local skyStarts = startsOf("SimSkyQuest", s0)
    say(string.format("  info  level 10: %.0f s, on the Sky island %s, Sky Bandit kills %d, level now %d, other target %s",
        SIM.now - t0, tostring(onSky), srv.kills["Sim Sky Bandit"] or 0, SIM.level.Value, tostring(otherTarget)))
    check("one click 2: at level 10 it goes to the Sky island and fights the level 150 mob", OC.on and onSky and skyTarget and otherTarget == nil,
        string.format("One Click %s, on the island %s, sky target %s, other %s | %s", tostring(OC.on), tostring(onSky), tostring(skyTarget), tostring(otherTarget), tostring(Farm.status)))
    check("one click 2: the level 150 mob dies and the level rises (no quest taken for it)", (srv.kills["Sim Sky Bandit"] or 0) >= 2 and SIM.level.Value > 10 and skyStarts == 0,
        string.format("%d kills, level %d, %d StartQuest for the sky quest", srv.kills["Sim Sky Bandit"] or 0, SIM.level.Value, skyStarts))
    check("one click 2: it says what it farms and until which level", logHas(mark, "farming Sim Sky Bandit (the level 150 quest's mob) until level 40") ~= nil,
        tostring(logHas(mark, "One Click")))

    -- 2. level 39 still boosted; 40: the level 40 quest, taken at its giver, then its mob
    srv.exp = false
    SIM.level.Value = 39
    SIM.run(2)
    local still = Farm.target and X.baseName(Farm.target.Name) == "Sim Sky Bandit"
    check("one click 2: level 39 still farms the level 150 mob", X.ocBoostLevel(39) == 150 and still, tostring(Farm.target and Farm.target.Name))
    local s1 = #srv.starts
    SIM.level.Value = 40
    local t1, gotQuest, bruteTarget = SIM.now, false, false
    while SIM.now - t1 < 120 do
        SIM.run(0.2)
        if srv.active and srv.active.name == "SimPirateQuest" then gotQuest = true end
        local tg = Farm.target
        if gotQuest and tg and tg.Parent and X.baseName(tg.Name) == "Sim Brute" then bruteTarget = true end
        if gotQuest and bruteTarget and (srv.kills["Sim Brute"] or 0) >= 1 then break end
    end
    local n40, near40 = startsOf("SimPirateQuest", s1)
    say(string.format("  info  level 40: %.0f s, StartQuest %d (%d at the giver), Brute kills %d", SIM.now - t1, n40, near40, srv.kills["Sim Brute"] or 0))
    check("one click 2: at level 40 it takes the level 40 quest at its giver", gotQuest and near40 >= 1, string.format("%d asks, %d at the giver | %s", n40, near40, tostring(Farm.status)))
    check("one click 2: then it farms that quest's mob", bruteTarget and (srv.kills["Sim Brute"] or 0) >= 1, string.format("target %s, %d kills", tostring(Farm.target and Farm.target.Name), srv.kills["Sim Brute"] or 0))

    -- 3. level 9: the normal level 1 quest
    local s2 = #srv.starts
    SIM.level.Value = 9
    srv.active = nil
    show()
    local t2, got9, bandit = SIM.now, false, false
    while SIM.now - t2 < 120 do
        SIM.run(0.2)
        if srv.active and srv.active.name == "SimStartQuest" then got9 = true end
        local tg = Farm.target
        if got9 and tg and tg.Parent and X.baseName(tg.Name) == "Sim Bandit" then bandit = true end
        if got9 and bandit then break end
    end
    check("one click 2: at level 9 it does the normal quest (no boost)", got9 and bandit and X.ocBoostLevel(9) == nil,
        string.format("quest %s, target %s, %.0f s", tostring(got9), tostring(Farm.target and Farm.target.Name), SIM.now - t2))
    SIM.spawnThread(OC.tapMax) -- off
    SIM.run(1)
    check("one click 2: One Click off again", not OC.on, tostring(OC.on))

    -- 4. Teleport and reset on: the trip to the far level 150 mob is an island trip and ends on the island, not in the sea
    srv.active = nil
    show()
    srv.exp = false
    SIM.placePlayer(HOME + Vector3.new(0, 20, 0))
    SIM.level.Value = 10
    set("Farm/Teleport and reset (islands)", true)
    local T = X.tpr
    local tprWas = { good = T.good, failed = table.clone(T.failed or {}), fails = T.fails, uses = T.uses, cool = T.cool, last = T.last,
        places = table.clone(T.places or {}), history = table.clone(T.history or {}), lastOk = T.lastOk, doneT = T.doneT }
    T.cool = 0
    local deaths0, mark4 = SIM.deaths, #SIM.hubLog
    SIM.spawnThread(OC.tapMax)
    -- X.tpr.run puts the old body on the island before it dies: only the new, living character counts
    local t3, onSky2, killAfter = SIM.now, false, false
    local k3
    while SIM.now - t3 < 60 do
        SIM.run(0.2)
        local hum = SIM.char:FindFirstChildOfClass("Humanoid")
        local p = SIM.char.HumanoidRootPart.Position
        if not onSky2 and SIM.deaths > deaths0 and hum and hum.Health > 0 and not T.active and hor(p, SKY) < 400 and p.Y > 600 then
            onSky2, k3 = true, srv.kills["Sim Sky Bandit"] or 0
        end
        if onSky2 and (srv.kills["Sim Sky Bandit"] or 0) > k3 then killAfter = true break end
    end
    local p4 = SIM.char.HumanoidRootPart.Position
    local ground = SIM.raycast(p4 + Vector3.new(0, 5, 0), Vector3.new(0, -3000, 0))
    say(string.format("  info  teleport and reset: %.0f s, deaths %d, at %s | %s", SIM.now - t3, SIM.deaths - deaths0, tostring(p4), tostring(T.last)))
    check("one click 2: with Teleport and reset the boost trip resets near the Sky island instead of flying the whole way", SIM.deaths - deaths0 == 1 and onSky2,
        string.format("%d reset(s), new character on the island %s, %.0f s | %s", SIM.deaths - deaths0, tostring(onSky2), SIM.now - t3, tostring(T.last)))
    check("one click 2: after the reset it fights the level 150 mob there", killAfter, string.format("%d kills after the respawn", (srv.kills["Sim Sky Bandit"] or 0) - (k3 or 0)))
    check("one click 2: the trip ends on land, not in the sea", ground ~= nil and ground.Material ~= Enum.Material.Water, tostring(ground and ground.Material))
    set("Farm/Teleport and reset (islands)", false)
    local t5 = SIM.now
    while T.active and SIM.now - t5 < 30 do SIM.run(0.2) end
    for k, v in pairs(tprWas) do T[k] = v end
    T.save()

    -- 5. fighting styles alongside: the boost keeps going, the weapon change does not stop One Click
    local fsKey = "One Click/Get every fighting style (up to Godhuman)"
    if reg(fsKey) then
        -- the styles' back-off and inventory read are per session: put back afterwards for the styles test that follows
        local FS = X.fs
        local fsWas, fsTop = {}, { inv = type(FS.inv) == "table" and table.clone(FS.inv) or FS.inv, invTypes = table.clone(FS.invTypes or {}), invN = FS.invN,
            invT = FS.invT, invWhy = FS.invWhy, held = FS.held, training = FS.training }
        for name, k in pairs(FS.styles) do fsWas[name] = table.clone(k) end
        local k0 = srv.kills["Sim Sky Bandit"] or 0
        set(fsKey, true)
        local t4, okRun, other, left = SIM.now, true, nil, nil
        while SIM.now - t4 < 15 do
            SIM.run(0.25)
            if not (OC.on and State.levelFarm) then okRun = false end
            local tg = Farm.target
            if tg and tg.Parent and X.baseName(tg.Name) ~= "Sim Sky Bandit" then other = tg.Name end
            if hor(SIM.char.HumanoidRootPart.Position, SKY) > 600 then left = SIM.char.HumanoidRootPart.Position end
        end
        local k1 = (srv.kills["Sim Sky Bandit"] or 0) - k0
        check("one click 2: with Get every fighting style on, One Click keeps the level 150 boost", okRun and OC.on and k1 >= 1 and other == nil and left == nil,
            string.format("One Click %s, level farm %s, %d kills in 15 s, other target %s, left the island at %s, weapon %s", tostring(OC.on), tostring(State.levelFarm), k1,
                tostring(other), tostring(left), tostring(State.weaponType)))
        set(fsKey, false)
        SIM.run(0.5)
        for name, was in pairs(fsWas) do
            local k = FS.styles[name]
            for f in pairs(k) do k[f] = nil end
            for f, v in pairs(was) do k[f] = v end
        end
        for f, v in pairs(fsTop) do FS[f] = v end
    end
    if OC.on then SIM.spawnThread(OC.tapMax) end
    SIM.run(1)

    -- back as it was
    SIM.commF, SIM.spawnMob = keep.commF, keep.spawnMob
    OC.autoSea, OC.useCodes = keep.autoSea, keep.useCodes
    State.tpReset = keep.tpReset
    SIM.level.Value = keep.level
    for name in pairs(QUESTS) do Q.givers[name .. ":1"] = nil end
    qm:Destroy()
    title:Destroy()
    win.Visible = winWas
    Q.rebuild()
    Q.missing, Q.avail = {}, {}
    SIM.clearMobs()
    H.clearGoal()
    SIM.run(0.5)
end })
