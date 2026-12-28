--!nocheck
-- 9.2n the level farm for new accounts. What came in (Dec 27 2026, build 9.2m, on a phone, no log): "for a level 12
-- account it doesn't even do a quest for them", "auto farm just doesn't get a quest", "it just starts flying you to no
-- where".
-- EVERY RULE HERE IS INVENTED FOR THE SIM. Nothing below was measured in Blox Fruits:
--   * a streaming First Sea: an island's NPCs, enemies, spawn points and ground exist only while you are within LOAD
--     studs of it (the user's log only says that workspace.Map holds the islands near you)
--   * StartQuest is accepted within 30 studs of the quest's NPC, at the needed level, with no other quest open; a starter
--     quest only for its own team; the answers are made-up texts
--   * a death cancels the open quest; a finished quest gives a few levels; an NPC's name says nothing about quests
--   * the quest window is not at PlayerGui.Main.Quest (as in the user's self test) unless a check says so
-- Quest names, levels, mobs and places follow the public table that Config.FirstSeaQuests was recalled from; the NPCs
-- stand a few studs beside those places, so a check can tell a table position from a real NPC's position.
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}
local V = Vector3.new

local LOAD = 1300
local SPAWN = { pirate = V(1010, 20, 1470), marine = V(-2650, 28, 2060) }
-- island: centre, spawn (where you come back), ground height, NPCs that give quests, camps
local ISLES = {
    { name = "Sim Pirate Start", c = V(1060, 16, 1550), spawn = SPAWN.pirate, y = 14 },
    { name = "Sim Marine Start", c = V(-2710, 24, 2104), spawn = SPAWN.marine, y = 22 },
    { name = "Sim Jungle", c = V(-1400, 36, -100), spawn = V(-1640, 40, 100), y = 34 },
    { name = "Sim Pirate Village", c = V(-1130, 6, 3950), spawn = V(-1180, 8, 3780), y = 3 },
    { name = "Sim Desert", c = V(1000, 6, 4400), spawn = V(900, 9, 4330), y = 4 },
    { name = "Sim Snow Village", c = V(1350, 88, -1350), spawn = V(1400, 90, -1250), y = 86 },
    { name = "Sim Sky", c = V(-4900, 296, -2800), spawn = V(-4860, 300, -2700), y = 290 },
}
-- quest: giver NPC, team of a starter quest, steps { level, mob, count, camp, levels a finished quest gives }
local QUESTS = {
    BanditQuest1 = { isle = 1, npc = V(1064.5, 16.5, 1546.2), team = "Pirates", steps = { { 1, "Bandit", 5, V(1130, 18, 1630), 3 } } },
    MarineQuest = { isle = 2, npc = V(-2704.5, 25.5, 2107.9), team = "Marines", steps = { { 1, "Trainee", 5, V(-2790, 26, 2160), 3 } } },
    JungleQuest = { isle = 3, npc = V(-1602.6, 37, 149.2), steps = { { 10, "Monkey", 6, V(-1460, 40, 30), 5 }, { 15, "Gorilla", 8, V(-1140, 40, -510), 8 },
        { 20, "Sim Gorilla Boss", 1, V(-1000, 40, -600), 5 } } },
    BuggyQuest1 = { isle = 4, npc = V(-1136.4, 5.5, 3828), steps = { { 30, "Pirate", 8, V(-1110, 9, 3920), 6 }, { 40, "Brute", 8, V(-1150, 12, 4310), 6 } } },
    DesertQuest = { isle = 5, npc = V(890, 6.5, 4389), steps = { { 60, "Desert Bandit", 8, V(930, 8, 4490), 6 } } },
    SnowQuest = { isle = 6, npc = V(1385.6, 89, -1302.2), steps = { { 90, "Snow Bandit", 7, V(1350, 89, -1400), 6 } } },
    SkyQuest = { isle = 7, npc = V(-4843, 717, -2623), steps = { { 150, "Sky Bandit", 7, V(-4950, 298, -2890), 6 } } },
}

local W = {} -- the world, built by W.open, taken down by W.close
function W.open(H, set)
    local X, State, Farm = H.X, H.State, H.Farm
    local Q, OC = X.questDB, X.oc
    local RS, lp = game:GetService("ReplicatedStorage"), game:GetService("Players").LocalPlayer
    local D = SIM.D
    local new = SIM.newInstance
    local keep = { level = SIM.level.Value, autoSea = OC.autoSea, useCodes = OC.useCodes, spawnMob = SIM.spawnMob, commF = SIM.commF, raycast = SIM.raycast,
        islands = SIM.islands, team = lp.Team, givers = Q.givers, spots = Farm.spots, seen = Farm.seen, kills = Farm.killsBy, tpReset = State.tpReset, mobsAttack = SIM.rules.mobsAttack, moveCheck = SIM.rules.moveCheck,
        respawnTime = SIM.rules.respawnTime, respawnNear = SIM.rules.respawnNear, guide = Q.guide, win = Q.win, accepted = Q.accepted, asked = Q.asked, last = Q.last, bring = State.bring }
    W.keep, W.H, W.set = keep, H, set
    SIM.rules.mobsAttack, SIM.rules.moveCheck, SIM.rules.respawnTime, SIM.rules.respawnNear = false, false, 1, true
    State.tpReset = false
    OC.autoSea, OC.useCodes = false, false
    SIM.islands = {}
    for _, i in ipairs(ISLES) do SIM.islands[#SIM.islands + 1] = { name = i.name, pos = i.spawn } end

    -- the quest data, in the layout the hub reads
    local module = {}
    for name, q in pairs(QUESTS) do
        module[name] = {}
        for i, s in ipairs(q.steps) do module[name][i] = { LevelReq = s[1], Task = { [s[2]] = s[3] } } end
    end
    W.module = module
    W.qm = new("ModuleScript", "Quests", RS)
    D(W.qm).moduleValue = module
    Q.rebuild()

    -- _WorldOrigin: every island's zone is always there, the spawn points only near you
    W.wo = workspace:FindFirstChild("_WorldOrigin")
    W.madeWo = W.wo == nil
    if W.madeWo then W.wo = new("Folder", "_WorldOrigin", workspace) end
    W.loc = new("Folder", "Locations", W.wo)
    for _, i in ipairs(ISLES) do
        local p = new("Part", i.name, W.loc)
        p.Size = V(800, 300, 800)
        p.CFrame = CFrame.new(i.c)
    end
    W.sp = new("Folder", "EnemySpawns", W.wo)

    -- server
    local srv = { active = nil, starts = {}, refuse = {}, kills = {}, hp = {}, never = {}, gone = {}, visited = {}, isleT = {}, abandons = 0, deadly = nil, teams = {}, noNpc = {} }
    W.srv = srv
    local function me()
        local r = SIM.char and SIM.char:FindFirstChild("HumanoidRootPart")
        return r and D(r)._props.CFrame.Position
    end
    W.me = me
    -- the quest window: "other" = a HUD of this build with the mob and the count in two labels, "main" = PlayerGui.Main.Quest,
    -- "none" = nothing on screen tells
    local pg = lp:FindFirstChild("PlayerGui")
    W.mainQuest = pg.Main:FindFirstChild("Quest")
    W.mainWas = W.mainQuest.Visible
    W.hud = new("ScreenGui", "SimHud", pg)
    local fr = new("Frame", "Tracker", W.hud)
    W.t1, W.t2 = new("TextLabel", "A", fr), new("TextLabel", "B", fr)
    W.mt = new("TextLabel", "Title", W.mainQuest)
    function W.show()
        local a = srv.active
        fr.Visible = a ~= nil and W.gui == "other"
        W.t1.Text = a and ("Defeat " .. a.mob) or ""
        W.t2.Text = a and string.format("%d/%d", a.done, a.need) or ""
        W.mainQuest.Visible = a ~= nil and W.gui == "main"
        W.mt.Text = a and string.format("Defeat %d %s (%d/%d)", a.need, a.mob, a.done, a.need) or ""
    end
    function W.setGui(kind)
        W.gui = kind
        W.mainQuest.Parent = kind == "main" and pg.Main or nil
        W.hud.Enabled = kind == "other"
        W.show()
    end
    SIM.commF = function(cmd, ...)
        if cmd == "StartQuest" then
            local name, idx = ...
            local q, key = QUESTS[name], tostring(name) .. ":" .. tostring(idx)
            local s = q and q.steps[idx]
            local r = { key = key, t = SIM.now, level = SIM.level.Value, dist = q and me() and (me() - q.npc).Magnitude or 1e9 }
            srv.starts[#srv.starts + 1] = r
            r.answer = (not s and "no such quest (sim)") or srv.refuse[key] or srv.refuse["*"]
                or (r.dist > 30 and "too far from the giver (sim)") or (r.level < s[1] and "level too low (sim)")
                or (q.team and lp.Team and q.team ~= lp.Team.Name and "other team (sim)")
                or (srv.active and srv.active.key ~= key and "another quest is open (sim)") or nil
            if r.answer then return r.answer end
            r.ok = true
            srv.active = { key = key, mob = s[2], need = s[3], done = 0, gain = s[5] }
            W.show()
            return 1
        elseif cmd == "AbandonQuest" then
            srv.abandons = srv.abandons + 1
            srv.active = nil
            W.show()
            return true
        elseif cmd == "SetTeam" then
            local t = tostring((...))
            srv.teams[#srv.teams + 1] = t
            if W.onTeam then return W.onTeam(t) end
            return true
        end
        if keep.commF then return keep.commF(cmd, ...) end
        return nil
    end
    local function onKill(st)
        srv.kills[st.name] = (srv.kills[st.name] or 0) + 1
        local a = srv.active
        if a and st.name == a.mob then
            a.done = a.done + 1
            if a.done >= a.need then
                srv.active = nil
                srv.finished = (srv.finished or 0) + 1
                if srv.exp ~= false then SIM.level.Value = SIM.level.Value + a.gain end
            end
            W.show()
        elseif srv.boostExp and st.name == "Sky Bandit" then
            SIM.level.Value = math.min(SIM.level.Value + srv.boostExp, 39)
        end
    end
    SIM.spawnMob = function(name, pos, hp, opts)
        local m, st = keep.spawnMob(name, pos, hp, opts)
        st.onKill = onKill
        return m, st
    end

    -- streaming
    local live = {}
    W.live = live
    local function hor(a, b) return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2) end
    W.hor = hor
    local function load(i)
        local L = { things = {}, mobs = {}, t = SIM.now }
        live[i] = L
        for name, q in pairs(QUESTS) do
            if q.isle == i then
                if not srv.noNpc[name] then
                    local npc = new("Model", "Sim Villager " .. string.sub(name, 1, 3), workspace.NPCs)
                    local p = new("Part", "HumanoidRootPart", npc)
                    p.CFrame = CFrame.new(q.npc)
                    D(npc)._props.PrimaryPart = p
                    L.things[#L.things + 1] = npc
                end
                for _, s in ipairs(q.steps) do
                    for k = 1, s[3] == 1 and 0 or 4 do
                        local at = s[4] + V((k % 2) * 40 - 20, 0, (k > 2 and 1 or 0) * 40 - 20)
                        if not srv.gone[s[2]] then
                            local sp = new("Part", s[2] .. " [Lv. " .. s[1] .. "]", W.sp)
                            sp.CFrame = CFrame.new(at)
                            L.things[#L.things + 1] = sp
                            local _, st = SIM.spawnMob(s[2], at, srv.hp[s[2]] or 300, { moves = false })
                            L.mobs[#L.mobs + 1] = st
                        end
                    end
                end
            end
        end
    end
    local function unload(i)
        local L = live[i]
        live[i] = nil
        for _, t in ipairs(L.things) do t:Destroy() end
        for k = #SIM.mobs, 1, -1 do
            local st = SIM.mobs[k]
            if hor(st.spawn, ISLES[i].c) < 1200 then
                st.respawn = false
                if st.model.Parent then st.model:Destroy() end
                table.remove(SIM.mobs, k)
            end
        end
    end
    W.unloadAll = function() for i in pairs(live) do unload(i) end end
    local lastDeaths = SIM.deaths
    W.frame = function(dt)
        if SIM.deaths ~= lastDeaths then
            lastDeaths = SIM.deaths
            if srv.active then srv.active = nil W.show() end
        end
        local p = me()
        if not p then return end
        for i, isl in ipairs(ISLES) do
            local d = hor(p, isl.c)
            if d <= LOAD and not live[i] then
                -- the world needs a moment to load after you arrive (SLOW seconds)
                srv.isleT[i] = srv.isleT[i] or SIM.now
                if SIM.now - srv.isleT[i] >= (srv.slow or 0) then load(i) end
            elseif d > LOAD then
                srv.isleT[i] = nil
                if live[i] then unload(i) end
            end
            if d < 500 and srv.visited[#srv.visited] ~= i then srv.visited[#srv.visited + 1] = i end
        end
        -- a place that kills a weak account: near the mob named srv.deadly you lose all your HP within srv.deadlyFor s
        if srv.deadly then
            local close = false
            for _, st in ipairs(SIM.mobs) do
                if st.name == srv.deadly and st.model.Parent and (st.serverCF.Position - p).Magnitude < 220 then close = true break end
            end
            local hum = SIM.char:FindFirstChildOfClass("Humanoid")
            if close and hum and hum.Health > 0 then
                hum.Health = math.max(hum.Health - hum.MaxHealth * dt / (srv.deadlyFor or 3), 0)
            end
        end
    end
    table.insert(SIM.postFrame, W.frame)
    SIM.raycast = function(origin, dir)
        for i, isl in ipairs(ISLES) do
            if live[i] and hor(origin, isl.c) < 700 then
                return { Position = V(origin.X, isl.y, origin.Z), Material = Enum.Material.Grass, Normal = Vector3.yAxis, Distance = origin.Y - isl.y }
            end
        end
        if origin.Y > 0 and origin.Y + dir.Y < 0 then
            return { Position = V(origin.X, 0, origin.Z), Material = Enum.Material.Water, Normal = Vector3.yAxis, Distance = origin.Y }
        end
        return nil
    end
    W.setGui("other")
end
-- a new account: nothing learned, nothing seen, nothing tried; standing at `at` with only the Combat tool
function W.fresh(level, team, at)
    local H, srv = W.H, W.srv
    local X, State, Farm = H.X, H.State, H.Farm
    local Q, OC = X.questDB, X.oc
    local lp = game:GetService("Players").LocalPlayer
    -- One Click off: a tap while its farm is already off starts it again, so tap until it is off
    for _ = 1, 3 do if OC.on then SIM.spawnThread(OC.tapMax) SIM.run(1) end end
    assert(not OC.on, "One Click did not stop")
    W.set("Farm/Auto farm by level", false)
    W.set("Farm/Auto farm nearest (any mob)", false)
    SIM.run(0.3)
    H.clearGoal()
    W.unloadAll()
    SIM.clearMobs()
    for k in pairs(srv.isleT) do srv.isleT[k] = nil end
    srv.active, srv.starts, srv.refuse, srv.kills, srv.hp, srv.gone, srv.visited, srv.abandons, srv.deadly, srv.teams, srv.noNpc, srv.exp, srv.boostExp, srv.slow, srv.finished =
        nil, {}, {}, {}, {}, {}, {}, 0, nil, {}, {}, nil, nil, nil, 0
    W.onTeam = nil
    W.setGui("other")
    if W.teamObj then W.teamObj:Destroy() W.teamObj = nil end
    if team then
        W.teamObj = Instance.new("Team")
        W.teamObj.Name = team
        lp.Team = W.teamObj
    else
        lp.Team = nil
    end
    for _, t in pairs(SIM.tools) do t.Parent = t == SIM.tools.combat and lp.Backpack or nil end
    Q.givers, Q.missing, Q.avail, Q.pauseUntil, Q.guide = {}, {}, {}, {}, nil
    Q.win, Q.blind, Q.gotKey, Q.gotKills, Q.gotT, Q.lookT, Q.looking, Q.holdKey = nil, nil, nil, nil, nil, nil, nil, nil
    Q.remoteTries, Q.remoteOk, Q.accepted, Q.asked, Q.last = nil, nil, 0, 0, "nothing asked yet"
    Farm.qRun, Farm.qRetry, Farm.qFails, Farm.pt, Farm.target = nil, 0, 0, nil, nil
    Farm.spots, Farm.seen, Farm.killsBy, Farm.blacklist = {}, {}, {}, {}
    Farm.noQuestT, Farm.noSpotT, Farm.boost, Farm.noBring = nil, nil, nil, nil
    Farm.wet.cells = {}
    -- 9.2n's own memory
    Q.fails, Q.picked, Q.reason, Q.short, Q.fell, Q.diedOnWay = {}, {}, nil, nil, 0, nil
    Q.farOk, Q.farNo, Q.settle = nil, nil, nil
    Farm.whyTold, Farm.reason, Farm.qRetryKey, Farm.loadLook, Farm.farToldT = {}, nil, nil, nil, nil
    Farm.menuT, Farm.teamT, Farm.teamTries, Farm.teamAnswer, Farm.deaths = nil, nil, nil, nil, 0
    OC.boostTold, OC.trial, OC.boostOff, OC.deaths = nil, nil, nil, 0
    X.guard.flee, X.guard.dodge, X.guard.lift, X.guard.noFlee = false, false, 0, 0
    X.guard.pullMax, X.guard.pullT = 30, 0 -- after a death fewer mobs are pulled for some minutes: not for the next test
    SIM.level.Value = level
    if at then
        SIM.placePlayer(at)
        local hum = SIM.char.Humanoid
        hum.Health = hum.MaxHealth
    end
    SIM.run(0.6) -- the island around you loads
    srv.starts = {}
    W.mark = #SIM.hubLog
end
function W.close()
    local H, keep = W.H, W.keep
    local X, State, Farm = H.X, H.State, H.Farm
    local Q, OC = X.questDB, X.oc
    local lp = game:GetService("Players").LocalPlayer
    W.fresh(keep.level, nil, V(0, 20, 0))
    for i = #SIM.postFrame, 1, -1 do if SIM.postFrame[i] == W.frame then table.remove(SIM.postFrame, i) end end
    W.unloadAll()
    SIM.commF, SIM.spawnMob, SIM.raycast, SIM.islands = keep.commF, keep.spawnMob, keep.raycast, keep.islands
    SIM.rules.mobsAttack, SIM.rules.moveCheck, SIM.rules.respawnTime, SIM.rules.respawnNear = keep.mobsAttack, keep.moveCheck, keep.respawnTime, keep.respawnNear
    OC.autoSea, OC.useCodes = keep.autoSea, keep.useCodes
    State.tpReset = keep.tpReset
    W.mainQuest.Parent = lp.PlayerGui.Main
    W.mainQuest.Visible = W.mainWas
    W.mt:Destroy()
    W.hud:Destroy()
    W.qm:Destroy()
    W.sp:Destroy()
    W.loc:Destroy()
    if W.madeWo then W.wo:Destroy() end
    lp.Team = keep.team
    for _, t in pairs(SIM.tools) do t.Parent = lp.Backpack end
    Q.givers, Farm.spots, Farm.seen, Farm.killsBy, Q.guide = keep.givers, keep.spots, keep.seen, keep.kills, keep.guide
    Q.win, Q.accepted, Q.asked, Q.last = keep.win, keep.accepted, keep.asked, keep.last
    Farm.blacklist = setmetatable({}, { __mode = "k" })
    Q.rebuild()
    SIM.level.Value = keep.level
    SIM.clearMobs()
    H.clearGoal()
    SIM.placePlayer(V(0, 20, 0))
    SIM.run(0.5)
end
-- runs until fn() is true or the time is up; returns the seconds it took, or nil
function W.till(limit, fn)
    local t0 = SIM.now
    while SIM.now - t0 < limit do
        SIM.run(0.2)
        if fn() then return SIM.now - t0 end
    end
    return nil
end
function W.took(key) for _, r in ipairs(W.srv.starts) do if r.key == key and r.ok then return r end end return nil end
function W.asks(key)
    local n, last = 0, nil
    for _, r in ipairs(W.srv.starts) do if r.key == key or key == nil then n, last = n + 1, r end end
    return n, last
end
function W.log(text, from)
    for i = (from or W.mark) + 1, #SIM.hubLog do if string.find(SIM.hubLog[i], text, 1, true) then return SIM.hubLog[i] end end
    return nil
end
function W.count(text, from)
    local n = 0
    for i = (from or W.mark) + 1, #SIM.hubLog do if string.find(SIM.hubLog[i], text, 1, true) then n = n + 1 end end
    return n
end
function W.path()
    local out = {}
    for _, i in ipairs(W.srv.visited) do out[#out + 1] = ISLES[i].name:sub(5) end
    return table.concat(out, " > ")
end
function W.say(what)
    local H, srv = W.H, W.srv
    local seq = {}
    for i, r in ipairs(srv.starts) do
        if i <= 12 then seq[#seq + 1] = r.key .. (r.ok and " taken" or (" (" .. tostring(r.answer) .. ")")) end
    end
    SIM.realPrint(string.format("  info  %s: level %d, at %s, way: %s | asked: %s | open: %s | status: %s", what, SIM.level.Value, H.X.v3s(W.me()), W.path(),
        #seq > 0 and table.concat(seq, ", ") or "never", srv.active and srv.active.key or "none", tostring(H.Farm.status)))
end
local function farmOn(set)
    set("Farm/Fast attack", true)
    set("Farm/Hit storm", true)
    set("Farm/Auto farm by level", true)
end
-- change: alters the world's tables before it is built and returns a function that puts them back
local function run(name, fn, change)
    table.insert(SIM.extraTests, { name = name, fn = function(H, reg, set, check, arena, threadErrors)
        arena(0)
        local back = change and change()
        W.open(H, set)
        local ok, err = pcall(fn, H, reg, set, check)
        arena(0)
        W.close()
        if back then back() end
        if not ok then error(err, 0) end
    end })
end

-- ============================================================================ the quest for the level and team
run("low level: the right quest on an island that is not loaded (9.2n)", function(H, reg, set, check)
    local X, Farm, srv = H.X, H.Farm, W.srv
    local Q = X.questDB

    -- 1. level 12, standing on the pirates' first island; its quest is given on the Jungle island, which is not loaded.
    -- No learned giver, no guide. This is the reported account.
    W.fresh(12, "Pirates", SPAWN.pirate)
    farmOn(set)
    local t = W.till(60, function() return W.took("JungleQuest:1") ~= nil end)
    W.say("level 12")
    check("low level: level 12 takes the level 10 quest on the unloaded Jungle island", t ~= nil, t and string.format("%.0f s", t) or "not within 60 s | " .. tostring(Farm.status))
    check("low level: level 12 goes straight there, no other island on the way", W.path() == "Pirate Start > Jungle", W.path())
    local k = W.till(20, function() return (srv.kills.Monkey or 0) >= 2 end)
    check("low level: then it farms that quest's mob", k ~= nil, string.format("%d Monkeys, target %s", srv.kills.Monkey or 0, tostring(Farm.target and Farm.target.Name)))
    local r = W.took("JungleQuest:1")
    check("low level: it asked beside the real NPC, not beside the table's position", r ~= nil and r.dist < 6, r and string.format("%.1f studs from the NPC", r.dist) or "never")
    check("low level: the trip said where it goes and why", W.log("Quest JungleQuest #1 (Monkey): flying to its giver, First Sea table (not loaded from here)") ~= nil, tostring(W.log("JungleQuest")))

    -- 2. level 1 on each team
    W.fresh(1, "Pirates", SPAWN.pirate)
    farmOn(set)
    t = W.till(40, function() return W.took("BanditQuest1:1") ~= nil and (srv.kills.Bandit or 0) >= 2 end)
    W.say("level 1 pirate")
    check("low level: a level 1 pirate takes the pirates' starter quest and farms it", t ~= nil, tostring(Farm.status))
    check("low level: a pirate never asks for the marines' starter quest", W.asks("MarineQuest:1") == 0, W.asks("MarineQuest:1") .. " asks")
    W.fresh(1, "Marines", SPAWN.marine)
    farmOn(set)
    t = W.till(40, function() return W.took("MarineQuest:1") ~= nil and (srv.kills.Trainee or 0) >= 2 end)
    W.say("level 1 marine")
    check("low level: a level 1 marine takes the marines' starter quest and farms it", t ~= nil, tostring(Farm.status))
    check("low level: a marine never asks for the pirates' starter quest and stays on the island", W.asks("BanditQuest1:1") == 0 and W.path() == "Marine Start",
        W.asks("BanditQuest1:1") .. " asks, " .. W.path())
    -- a marine who stands somewhere else when the farm starts (nothing of his island is loaded)
    W.fresh(5, "Marines", V(-900, 60, 1200))
    farmOn(set)
    t = W.till(40, function() return W.took("MarineQuest:1") ~= nil end)
    W.say("level 5 marine, out at sea")
    check("low level: a marine out at sea flies to his own starter quest", t ~= nil and W.path() == "Marine Start", W.path() .. " | " .. tostring(Farm.status))

    -- 3. from one quest to the next: 9 -> 10 (another island), 15 (same giver), 30 (another island)
    W.fresh(8, "Pirates", SPAWN.pirate)
    farmOn(set)
    t = W.till(260, function() return W.took("BuggyQuest1:1") ~= nil and (srv.kills.Pirate or 0) >= 1 end)
    W.say("levels 8 to 30")
    local order, last = {}, nil
    for _, s in ipairs(srv.starts) do if s.ok and s.key ~= last then order[#order + 1] = s.key last = s.key end end
    local seq = table.concat(order, " > ")
    check("low level: the quests follow the level: starter, Monkey, Gorilla, Pirate", t ~= nil and seq == "BanditQuest1:1 > JungleQuest:1 > JungleQuest:2 > BuggyQuest1:1", seq .. " | level " .. SIM.level.Value)
    check("low level: a boss quest is not picked while its boss is not there", W.asks("JungleQuest:3") == 0, W.asks("JungleQuest:3") .. " asks")

    -- 4. a slow phone: the island's NPCs and mobs come 4 s after you arrive
    W.fresh(12, "Pirates", SPAWN.pirate)
    srv.slow = 4
    farmOn(set)
    t = W.till(70, function() return W.took("JungleQuest:1") ~= nil and (srv.kills.Monkey or 0) >= 1 end)
    W.say("level 12, slow loading")
    check("low level: an island that needs 4 s to load is waited for", t ~= nil and W.path() == "Pirate Start > Jungle", W.path() .. " | " .. tostring(Farm.status))

    -- 5. the game's PlayerGui.Main.Quest build, for the same trip
    W.fresh(12, "Pirates", SPAWN.pirate)
    W.setGui("main")
    farmOn(set)
    t = W.till(60, function() return W.took("JungleQuest:1") ~= nil and (srv.kills.Monkey or 0) >= 1 end)
    check("low level: the same with the quest window at PlayerGui.Main.Quest", t ~= nil, tostring(Farm.status))
end)

-- ============================================================================ positions
run("low level: spawn points, table and guide (9.2n)", function(H, reg, set, check)
    local X, Farm, srv = H.X, H.Farm, W.srv
    local Q, T = X.questDB, H.Config.FirstSeaQuests
    check("first sea table: it is there", type(T) == "table" and next(T) ~= nil)
    if type(T) ~= "table" then T = {} end
    local n, bad = 0, {}
    for key, f in pairs(T) do
        n = n + 1
        if not (string.find(key, "^%w+:%d+$") and type(f.mob) == "string" and typeof(f.giver) == "Vector3" and typeof(f.camp) == "Vector3") then bad[#bad + 1] = key end
    end
    check("first sea table: every row has a quest, a mob, a giver and a camp", n >= 7 and #bad == 0, n .. " rows, bad: " .. table.concat(bad, ", "))
    check("first sea table: one starter quest per team", T["BanditQuest1:1"] and T["MarineQuest:1"] and T["BanditQuest1:1"].team == "Pirates" and T["MarineQuest:1"].team == "Marines")

    -- "Bandit" is also inside "Desert Bandit", "Snow Bandit" and "Sky Bandit": the farm flew to those islands
    W.fresh(5, "Pirates", SPAWN.pirate)
    local extra = {}
    for _, d in ipairs({ { "Desert Bandit [Lv. 60]", V(930, 8, 4490) }, { "Snow Bandit [Lv. 90]", V(1350, 89, -1400) }, { "Sky Bandit [Lv. 150]", V(-4950, 298, -2890) } }) do
        local p = SIM.newInstance("Part", d[1], W.sp)
        p.CFrame = CFrame.new(d[2])
        extra[#extra + 1] = p
    end
    local far = 0
    for _, p in ipairs((Farm.placesFor("Bandit"))) do if W.hor(p, ISLES[1].c) > 600 then far = far + 1 end end
    check("spawn points: \"Bandit\" does not take the Desert, Snow and Sky Bandits' islands", far == 0 and #(Farm.placesFor("Bandit")) > 0, far .. " places on other islands of " .. #(Farm.placesFor("Bandit")))
    -- with only the others' spawn points loaded the starter quest is not "here" because of them
    W.sp.Parent = nil
    local only = SIM.newInstance("Folder", "EnemySpawns", W.wo)
    for _, p in ipairs(extra) do p.Parent = only end
    far = 0
    for _, p in ipairs((Farm.placesFor("Bandit"))) do if W.hor(p, ISLES[1].c) > 600 then far = far + 1 end end
    check("spawn points: with only their spawns loaded, \"Bandit\" still means the first island", far == 0, far .. " places on other islands")
    -- a spawn name in a form nobody knows still counts
    local odd = SIM.newInstance("Part", "Monkey Spawn 3", only)
    odd.CFrame = CFrame.new(-1460, 40, 30)
    local mp = Farm.placesFor("Monkey")
    check("spawn points: an unknown name form is still found by the mob's name", #mp == 1 and (mp[1] - odd.Position).Magnitude < 1, #mp .. " places")
    mp = Farm.placesFor("Monkey [Lv. 14]")
    check("spawn points: a mob name with its level tag finds them too", #mp == 1 and (mp[1] - odd.Position).Magnitude < 1, #mp .. " places")
    only:Destroy()
    W.sp.Parent = W.wo

    -- the table is a fallback only: not when the game lists another mob for that quest, and not for a quest it does not list
    if Q.fallback then
        W.fresh(12, "Pirates", SPAWN.pirate)
        local jq = nil
        for _, q in ipairs(Q.entries) do if q.quest == "JungleQuest" and q.index == 1 then jq = q end end
        check("first sea table: used for the quest the game lists", jq ~= nil and Q.fallback(jq) ~= nil)
        check("first sea table: not used when the game names another mob", Q.fallback({ quest = "JungleQuest", index = 1, mob = "Sim Ape", minLevel = 10, count = 6 }) == nil)
        local place = game.PlaceId
        game.PlaceId = 7449423635
        check("first sea table: not used in the Third Sea", Q.fallback(jq) == nil)
        Q.avail = {}
        check("Third Sea: a mob that is not here is still \"not here\"", Q.pick(12) ~= nil and Q.pick(12).mob == "Bandit", tostring(Q.pick(12) and Q.pick(12).mob))
        game.PlaceId = place
        Q.avail = {}
    else
        check("first sea table: the hub can use it (QuestDB.fallback)", false)
    end

    -- the guide: both starters have the same level; the marine's must not be the pirates' giver (3800 studs away)
    W.fresh(3, "Marines", SPAWN.marine)
    local gm = SIM.newInstance("ModuleScript", "GuideModule", game:GetService("ReplicatedStorage"))
    SIM.D(gm).moduleValue = { Data = { NPCList = { a = { Position = QUESTS.BanditQuest1.npc, Levels = { 1 } }, b = { Position = QUESTS.MarineQuest.npc, Levels = { 1 } } } } }
    local mq, bq
    for _, q in ipairs(Q.entries) do if q.quest == "MarineQuest" then mq = q elseif q.quest == "BanditQuest1" then bq = q end end
    local gm1, gb1 = Q.guideFor(mq), Q.guideFor(bq)
    check("guide: two givers for the same level: each team gets its own", gm1 and gb1 and (gm1 - QUESTS.MarineQuest.npc).Magnitude < 1 and (gb1 - QUESTS.BanditQuest1.npc).Magnitude < 1,
        tostring(gm1) .. " / " .. tostring(gb1))
    gm:Destroy()
    Q.guide = nil

    -- learned goes before everything else, also when it is wrong: then the next source is tried
    W.fresh(12, "Pirates", SPAWN.pirate)
    Q.givers["JungleQuest:1"] = V(1000, 20, 1700)
    farmOn(set)
    local t = W.till(80, function() return W.took("JungleQuest:1") ~= nil end)
    SIM.run(2) -- the hub sees the quest window a moment later
    W.say("a wrong learned giver")
    check("giver order: a learned giver that is wrong is tried, then the table's island", t ~= nil, tostring(Farm.status))
    check("giver order: what worked is remembered in its place", t ~= nil and Q.givers["JungleQuest:1"] and (Q.givers["JungleQuest:1"] - QUESTS.JungleQuest.npc).Magnitude < 30, tostring(Q.givers["JungleQuest:1"]))
end)

-- ============================================================================ the Skylands somewhere else
-- a newer public script has the Sky Bandits 1,780 studs away from the place in the table (camp2 there). Which one the game has
-- now is unknown, so both have to be found: this world has them at the second place, with nothing at the first
run("low level: the Sky Bandits stand at the table's second place (9.2n)", function(H, reg, set, check)
    local Farm, srv, OC = H.Farm, W.srv, H.X.oc
    W.fresh(12, "Pirates", SPAWN.pirate)
    SIM.spawnThread(OC.tapMax)
    local t = W.till(120, function() return (srv.kills["Sky Bandit"] or 0) >= 3 end)
    W.say("boost at level 12, the Skylands moved")
    check("second place: One Click at level 12 finds and farms the Sky Bandits there", t ~= nil, (t and string.format("%.0f s", t) or "not within 120 s") .. " | " .. tostring(Farm.status))
    W.fresh(155, "Pirates", SPAWN.pirate)
    farmOn(set)
    t = W.till(200, function() return W.took("SkyQuest:1") ~= nil end)
    W.say("level 155, the Skylands moved")
    check("second place: the quest giver is looked for there as well", t ~= nil, (t and string.format("%.0f s", t) or "not within 200 s") .. " | " .. tostring(Farm.status))
end, function()
    local isle, q = ISLES[7], QUESTS.SkyQuest
    local c, spawn, y, npc, at = isle.c, isle.spawn, isle.y, q.npc, q.steps[1][4]
    isle.c, isle.spawn, isle.y, q.npc, q.steps[1][4] = V(-5000, 296, -1000), V(-4980, 300, -900), 270, V(-4900, 290, -900), V(-4973.7, 280.7, -1119.4)
    return function() isle.c, isle.spawn, isle.y, q.npc, q.steps[1][4] = c, spawn, y, npc, at end
end)

-- ============================================================================ One Click's boost
run("low level: One Click's boost and what happens when it does not work (9.2n)", function(H, reg, set, check)
    local X, Farm, srv, OC = H.X, H.Farm, W.srv, H.X.oc
    local Q, B = X.questDB, H.Config.OneClickBoost

    -- 1. the user's rule stays: level 12, the Sky island is not loaded: go there and farm the level 150 mobs, no quest
    W.fresh(12, "Pirates", SPAWN.pirate)
    srv.boostExp = 1
    SIM.spawnThread(OC.tapMax)
    local t = W.till(70, function() return (srv.kills["Sky Bandit"] or 0) >= 3 end)
    W.say("boost at level 12")
    check("boost: level 12 flies to the unloaded Sky island and farms the level 150 mobs", t ~= nil, (t and string.format("%.0f s", t) or "not within 70 s") .. " | " .. W.path())
    check("boost: no quest is taken for them", W.asks() == 0, W.asks() .. " asks")
    local st = X.stateText()
    check("boost: the state line says that no quest is on purpose", string.find(st, "no quest", 1, true) ~= nil, st)

    -- 2. they cannot be killed: the normal quest for the level, said once, tried again some levels later
    W.fresh(12, "Pirates", SPAWN.pirate)
    srv.hp["Sky Bandit"], srv.exp = 1e12, false
    SIM.spawnThread(OC.tapMax)
    t = W.till(260, function() return W.took("JungleQuest:1") ~= nil and (srv.kills.Monkey or 0) >= 1 end)
    W.say("boost without a kill")
    check("boost without a kill: it changes to the quest for level 12", t ~= nil, (t and string.format("%.0f s", t) or "not within 260 s") .. " | " .. tostring(Farm.status))
    local line = W.log("no kill of Sky Bandit")
    check("boost without a kill: it says so in plain words", line ~= nil and line:find("Doing the quests for your level instead, next try at level 17", 1, true) ~= nil, tostring(line))
    SIM.run(20)
    check("boost without a kill: it says it once", W.count("no kill") == 1, W.count("no kill") .. " lines")
    check("boost without a kill: it stays with the quest", X.ocBoostLevel(12) == nil and W.path():sub(-6) == "Jungle", W.path())
    local retry = 12 + (tonumber(B.RetryLevels) or 0)
    srv.hp["Sky Bandit"] = nil
    srv.boostExp = 1
    local m2 = #SIM.hubLog
    -- the level comes while a quest attempt is under way, before its flight: it must not take him back to its giver
    Q.remoteTries, Q.remoteOk, Q.farOk, Q.farNo = 0, nil, nil, nil
    local under = W.till(90, function() return Farm.qRun ~= nil and tostring(Farm.status):find("from here", 1, true) ~= nil end)
    SIM.level.Value = retry
    t = W.till(90, function() return (srv.kills["Sky Bandit"] or 0) >= 1 end)
    W.say("boost tried again")
    check("boost: tried again after " .. tostring(B.RetryLevels) .. " levels, also in the middle of a quest attempt", B.RetryLevels ~= nil and under ~= nil and t ~= nil and W.log("again", m2) ~= nil,
        (t and string.format("%.0f s", t) or "not within 90 s") .. " | " .. tostring(W.log("One Click", m2)))

    -- 3. he dies there again and again
    W.fresh(12, "Pirates", SPAWN.pirate)
    srv.hp["Sky Bandit"], srv.deadly, srv.exp = 1e12, "Sky Bandit", false
    local d0 = SIM.deaths
    SIM.spawnThread(OC.tapMax)
    t = W.till(200, function() return W.took("JungleQuest:1") ~= nil end)
    W.say("boost that kills")
    check("boost that kills: after a few deaths it does the quest for level 12", t ~= nil and SIM.deaths - d0 <= 5, string.format("%d deaths, %s", SIM.deaths - d0, tostring(Farm.status)))
    check("boost that kills: it says how often he died", W.log("you died 3 times at Sky Bandit without a level") ~= nil, tostring(W.log("died")))
    srv.deadly = nil

    -- 4. the rule's own edges are as before
    OC.trial, OC.boostOff = nil, nil
    local on = OC.on
    OC.on = true
    check("boost: from 10 to 39, as the user set it", X.ocBoostLevel(9) == nil and X.ocBoostLevel(10) == 150 and X.ocBoostLevel(39) == 150 and X.ocBoostLevel(40) == nil)
    OC.on = on
end)

-- ============================================================================ why
run("low level: it says why it does not work (9.2n)", function(H, reg, set, check)
    local X, Farm, srv = H.X, H.Farm, W.srv
    local Q = X.questDB
    local function warned(text) for i = W.mark + 1, #SIM.hubLog do local l = SIM.hubLog[i] if l:find("^%[warn%]") and l:find(text, 1, true) then return l end end return nil end

    -- 1. the server refuses the quest, and the quest window shows that none is open
    W.fresh(12, "Pirates", SPAWN.pirate)
    W.setGui("main")
    srv.refuse["JungleQuest:1"] = "Sim says no 77"
    farmOn(set)
    local t = W.till(120, function() return warned("Sim says no 77") ~= nil end)
    W.say("refused")
    check("refused quest: one warning names the quest and the server's answer", t ~= nil and warned("Sim says no 77"):find("JungleQuest", 1, true) ~= nil, tostring(warned("Sim says no 77")))
    t = W.till(60, function() return W.took("BanditQuest1:1") ~= nil and (srv.kills.Bandit or 0) >= 2 end)
    W.say("refused, later")
    check("refused quest: a lower quest is done meanwhile", t ~= nil, tostring(Farm.status))
    -- the same on a build where nothing on screen tells whether a quest is open (no window was ever seen)
    W.fresh(12, "Pirates", SPAWN.pirate)
    srv.refuse["JungleQuest:1"] = "Sim says no 78"
    farmOn(set)
    t = W.till(60, function() return warned("Sim says no 78") ~= nil and (srv.kills.Monkey or 0) >= 2 end)
    W.say("refused, no window known")
    check("refused, but nothing on screen tells: it says what was asked and answered, and farms that mob", t ~= nil and warned("Sim says no 78"):find("no quest window shows it", 1, true) ~= nil,
        tostring(warned("Sim says no 78")))
    -- everything is refused, level 1: farm the mob without the quest, say it, no tour of the islands
    W.fresh(1, "Pirates", SPAWN.pirate)
    W.setGui("main")
    srv.refuse["*"] = "Sim closed"
    farmOn(set)
    t = W.till(90, function() return warned("Sim closed") ~= nil and (srv.kills.Bandit or 0) >= 3 end)
    SIM.run(60)
    W.say("everything refused")
    check("everything refused: the mob is farmed without the quest and the reason is said", t ~= nil and warned("without the quest") ~= nil, tostring(warned("Sim closed")))
    check("everything refused: it stays on its island", W.path() == "Pirate Start", W.path())
    local shown = false
    W.till(15, function() shown = shown or X.stateText():find("no quest: the server refused it, answer \"Sim closed\"", 1, true) ~= nil return shown end)
    check("everything refused: the state line says why", shown, X.stateText())
    check("everything refused: the reason is not repeated all the time", W.count("Sim closed") <= 14 and (function()
        local n = 0
        for i = W.mark + 1, #SIM.hubLog do if SIM.hubLog[i]:find("^%[warn%]") and SIM.hubLog[i]:find("Sim closed", 1, true) then n = n + 1 end end
        return n
    end)() == 1, W.count("Sim closed") .. " lines with the answer")

    -- the same at level 12: one lower quest is tried, then it stays with its own quest's mob
    W.fresh(12, "Pirates", SPAWN.pirate)
    W.setGui("main")
    srv.refuse["*"] = "Sim closed"
    farmOn(set)
    SIM.run(240)
    W.say("everything refused, level 12")
    check("everything refused, level 12: one other giver is tried, no tour of all of them", W.path() == "Pirate Start > Jungle > Pirate Start > Jungle" and (srv.kills.Monkey or 0) >= 5,
        W.path() .. ", " .. (srv.kills.Monkey or 0) .. " Monkeys")

    -- 2. no quest NPC anywhere: which places were tried
    W.fresh(12, "Pirates", SPAWN.pirate)
    W.setGui("main")
    srv.noNpc.JungleQuest = true
    srv.refuse["JungleQuest:1"] = "nobody here (sim)"
    farmOn(set)
    t = W.till(120, function() return warned("JungleQuest") ~= nil end)
    W.say("no NPC")
    local l = warned("JungleQuest") or ""
    check("no giver found: the warning says so and names the places tried", t ~= nil and l:find("no quest NPC", 1, true) ~= nil and l:find("First Sea table", 1, true) ~= nil, l)

    -- 3. the mob is nowhere
    W.fresh(12, "Pirates", SPAWN.pirate)
    srv.gone.Monkey = true
    farmOn(set)
    t = W.till(120, function() return warned("Monkey") ~= nil end)
    W.say("no mob")
    check("mob not found: the warning names it and where it looked", t ~= nil and warned("Monkey"):find("not found", 1, true) ~= nil, tostring(warned("Monkey")))
    t = W.till(90, function() return (srv.kills.Bandit or 0) >= 2 end)
    check("mob not found: the next lower quest is done instead", t ~= nil and W.took("BanditQuest1:1") ~= nil, tostring(Farm.status))
    check("mob not found: not for the whole session, only for some minutes", type(Q.missing.Monkey) == "number", tostring(Q.missing.Monkey))

    -- 4. no quest data at all
    W.fresh(12, "Pirates", SPAWN.pirate)
    W.qm.Parent = nil
    Q.rebuild()
    set("Farm/Auto farm by level", true)
    check("no quest data: said as a warning, the switch goes back off", warned("quest data") ~= nil and H.State.levelFarm == false, tostring(warned("quest data") or W.log("quest data")))
    -- the module comes a moment after the hub started: switching on reads it again
    W.qm.Parent = game:GetService("ReplicatedStorage")
    set("Farm/Auto farm by level", true)
    check("quest data that loads later is read when you switch the farm on", H.State.levelFarm == true and Q.count() > 0, Q.count() .. " quests")

    -- 5. the level cannot be read
    W.fresh(12, "Pirates", SPAWN.pirate)
    local data = SIM.level.Parent
    farmOn(set)
    SIM.level.Parent = nil
    SIM.run(3)
    check("no level: the status says it", tostring(Farm.status):lower():find("level", 1, true) ~= nil and warned("level") ~= nil, tostring(Farm.status))
    SIM.level.Parent = data
    t = W.till(60, function() return W.took("JungleQuest:1") ~= nil end)
    check("no level: it goes on when the level is there", t ~= nil, tostring(Farm.status))
end)

-- ============================================================================ a new account's first minutes
run("low level: no team, deaths, no quest window (9.2n)", function(H, reg, set, check)
    local X, Farm, srv = H.X, H.Farm, W.srv
    local Q = X.questDB
    local lp = game:GetService("Players").LocalPlayer
    local D = SIM.D

    -- 1. the team menu: no team, no character. SetTeam gives both (invented)
    W.fresh(1, nil, SPAWN.pirate)
    W.unloadAll()
    local char = SIM.char
    char.Parent = nil
    D(lp)._props.Character = nil
    W.onTeam = function(name)
        if W.teamObj then return "already" end
        W.teamObj = Instance.new("Team")
        W.teamObj.Name = name
        lp.Team = W.teamObj
        task.delay(1, function()
            char.Parent = workspace.Characters
            D(lp)._props.Character = char
            SIM.placePlayer(SPAWN.pirate)
            SIM.fire(lp, "CharacterAdded", char)
        end)
        return true
    end
    farmOn(set)
    local t = W.till(60, function() return W.took("BanditQuest1:1") ~= nil end)
    W.say("no team")
    check("new account: without a team it joins one and then takes the starter quest", t ~= nil and srv.teams[1] == "Pirates", table.concat(srv.teams, ", ") .. " | " .. tostring(Farm.status))
    check("new account: it says that it joins a team, once", W.count("joining Pirates") == 1, tostring(W.log("team")))
    if D(lp)._props.Character == nil then
        char.Parent = workspace.Characters
        D(lp)._props.Character = char
        SIM.placePlayer(SPAWN.pirate)
        SIM.fire(lp, "CharacterAdded", char)
        SIM.run(0.5)
    end

    -- 2. dying: back to the giver, the quest is taken again
    W.fresh(12, "Pirates", SPAWN.pirate)
    farmOn(set)
    t = W.till(60, function() return W.took("JungleQuest:1") ~= nil and (srv.kills.Monkey or 0) >= 1 end)
    local n1 = W.asks("JungleQuest:1")
    SIM.char.Humanoid.Health = 0
    SIM.run(1.5)
    local t2 = W.till(60, function() return srv.active ~= nil and srv.active.key == "JungleQuest:1" and W.asks("JungleQuest:1") > n1 end)
    W.say("after a death")
    check("death: the farm comes back and takes the quest again", t ~= nil and t2 ~= nil, tostring(Farm.status))

    -- 3. dying on the way to the giver is no refusal
    W.fresh(12, "Pirates", SPAWN.pirate)
    farmOn(set)
    for _ = 1, 2 do
        SIM.run(2.5)
        SIM.char.Humanoid.Health = 0
        SIM.run(1.6)
    end
    t = W.till(60, function() return W.took("JungleQuest:1") ~= nil end)
    W.say("deaths on the way")
    check("death on the way: not counted as a refused quest", t ~= nil and next(Q.pauseUntil) == nil, tostring(Farm.status))
    -- but a way that kills every time must not go on for ever
    W.fresh(12, "Pirates", SPAWN.pirate)
    farmOn(set)
    local dead = 0
    t = W.till(120, function()
        local hum, root = SIM.char:FindFirstChild("Humanoid"), SIM.char:FindFirstChild("HumanoidRootPart")
        if hum and root and hum.Health > 0 and (root.Position - SPAWN.pirate).Magnitude > 900 then
            hum.Health = 0
            dead = dead + 1
        end
        return W.took("BanditQuest1:1") ~= nil
    end)
    W.say("a way that kills")
    local said = W.log("you died 3 times on the way to the giver of quest JungleQuest #1")
    check("a way that kills every time: after 3 deaths a lower quest, and it is said", t ~= nil and dead == 3 and said ~= nil and said:find("[warn]", 1, true) ~= nil, dead .. " deaths, " .. tostring(said))

    -- switched off while it asks, on a build without a quest window: nothing is assumed or said after that
    W.fresh(12, "Pirates", SPAWN.pirate)
    W.setGui("none")
    farmOn(set)
    t = W.till(60, function() return W.asks("JungleQuest:1") >= 2 end)
    set("Farm/Auto farm by level", false)
    local mark = #SIM.hubLog
    SIM.run(3)
    check("switched off while it asks: no word about a quest afterwards", t ~= nil and W.log("no quest window shows it", mark) == nil and not tostring(Farm.status):find("asked at", 1, true), tostring(Farm.status))

    -- 4. a build where nothing on screen shows the quest: taken, farmed, and dropped before the next one
    W.fresh(12, "Pirates", SPAWN.pirate)
    W.setGui("none")
    farmOn(set)
    t = W.till(60, function() return W.took("JungleQuest:1") ~= nil and (srv.kills.Monkey or 0) >= 2 end)
    W.say("no quest window")
    check("no quest window: the quest is taken once and its mob farmed", t ~= nil and W.asks("JungleQuest:1") <= 3, W.asks("JungleQuest:1") .. " asks | " .. tostring(Farm.status))
    srv.exp = false
    if srv.active then srv.active.need, srv.active.done = 50, 1 end
    SIM.level.Value = 16
    t = W.till(60, function() return W.took("JungleQuest:2") ~= nil end)
    W.say("no quest window, next quest")
    check("no quest window: the old quest is dropped before the next one is asked for", t ~= nil and srv.abandons >= 1, srv.abandons .. " times dropped | " .. tostring(Farm.status))
end)

-- ============================================================================ Test tab
run("low level: the Test tab's level farm lines (9.2n)", function(H, reg, set, check)
    local X, Farm, srv, OC = H.X, H.Farm, W.srv, H.X.oc
    local probe = X.selfTest["level farm"]
    check("Test tab: there is a level farm area", type(probe) == "function")
    if type(probe) ~= "function" then return end
    local function lines()
        local out = {}
        local R = setmetatable({}, { __call = function(_, kind, text) out[#out + 1] = kind .. " " .. tostring(text) end })
        local p0 = W.me()
        local n0 = #srv.starts
        local ok, err = pcall(probe, R, { live = false })
        return table.concat(out, "\n"), ok, err, (W.me() - p0).Magnitude, #srv.starts - n0
    end
    W.fresh(12, "Pirates", SPAWN.pirate)
    local all, ok, err, moved, asked = lines()
    SIM.realPrint("  info  the lines for a level 12 pirate with the farm off:\n    " .. all:gsub("\n", "\n    "))
    check("Test tab: it runs, moves nobody and asks for nothing", ok and moved < 1 and asked == 0, tostring(err))
    check("Test tab: quest name, level and mob", all:find("JungleQuest #1, 6 x Monkey, from level 10", 1, true) ~= nil, "")
    check("Test tab: where the giver's position comes from, with the distance", string.find(all, "giver: from the fallback, the First Sea table %(%-1598, 36, 153%), %d+ studs away") ~= nil, "")
    check("Test tab: where the camp comes from", string.find(all, "camp: 1 place%(s%) from the fallback, the First Sea table, nearest %d+ studs away") ~= nil, "")
    check("Test tab: whether the boost is active and why", all:find("boost: off", 1, true) ~= nil, "")
    check("Test tab: team and character", all:find("Pirates", 1, true) ~= nil, "")
    -- while it runs: One Click's boost, then a refusal
    SIM.spawnThread(OC.tapMax)
    SIM.run(3)
    all = lines()
    check("Test tab: the boost is named while it is on", all:find("boost: ON", 1, true) ~= nil and all:find("Sky Bandit", 1, true) ~= nil, "")
    SIM.spawnThread(OC.tapMax)
    SIM.run(1)
    W.fresh(12, "Pirates", SPAWN.pirate)
    W.setGui("main")
    srv.refuse["JungleQuest:1"] = "Sim says no 88"
    farmOn(set)
    W.till(90, function() return W.log("Sim says no 88") ~= nil and W.asks("JungleQuest:1") >= 2 end)
    SIM.run(10)
    all = lines()
    check("Test tab: the last refusal with the server's answer", all:find("Sim says no 88", 1, true) ~= nil, "")
    set("Farm/Auto farm by level", false)
    -- beside the real NPC
    W.fresh(12, "Pirates", V(-1640, 40, 100))
    all = lines()
    check("Test tab: a loaded quest NPC goes before the table", all:find("giver: from NPC (Sim Villager Jun)", 1, true) ~= nil, "")
    -- an account whose quest nobody knows a place for
    W.fresh(200, "Pirates", SPAWN.pirate)
    all = lines()
    check("Test tab: a level 200 account still gets its lines", all:find("level 200", 1, true) ~= nil, all)
end)
