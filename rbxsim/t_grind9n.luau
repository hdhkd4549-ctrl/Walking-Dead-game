--!nocheck
-- 9.2n the time around the hitting while the level farm does its quests (One Click's farm): the way to the giver, the asking,
-- the way back and an empty camp. The user: "make it faster ... just make it do everything fast".
-- EVERY RULE HERE IS INVENTED FOR THE SIM, nothing was measured in Blox Fruits: one giver with two quests and a camp for each,
-- how far from him StartQuest is taken, how late the server sees where you are, how late the quest window shows, how long a
-- killed enemy stays away, from how far a camp is loaded, that a death keeps the quest. Quest, mob and place names are made up.
-- The same file with --hub <an older BrandzHub10.lua> shows the difference; the [trip] lines are the numbers.
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}
local D, V = SIM.D, Vector3.new
local GIVER = V(0, 40, 0)
local BEST = { key = "SimLateQuest:2", index = 2, mob = "Sim Baker", level = 2200, camp = V(230, 40, 110) } -- 255 studs from the giver
local SIDE = { key = "SimLateQuest:1", index = 1, mob = "Sim Cook", level = 2175, camp = V(-190, 40, 130) } -- 230 from him, 420 from the other camp
local W = {}

local function me()
    local r = SIM.char and SIM.char:FindFirstChild("HumanoidRootPart")
    return r and D(r)._props.CFrame.Position
end
-- o: level, n (enemies per camp), count (kills a quest needs), back / sideBack (s until a killed one is there again), see (a camp
-- is loaded within that many studs, nil = always), accept (studs from the giver), lag (s the server is behind with your place),
-- window (s until the quest window shows a change), side = false (no second quest), at (where you start), hp
function W.open(H, set, o)
    local X, State, Farm = H.X, H.State, H.Farm
    local Q, OC, lp = X.questDB, X.oc, game:GetService("Players").LocalPlayer
    local new = SIM.newInstance
    math.randomseed(o.seed or 7)
    local keep = { place = game.PlaceId, level = SIM.level.Value, commF = SIM.commF, raycast = SIM.raycast, islands = SIM.islands, attack = SIM.rules.mobsAttack, move = SIM.rules.moveCheck,
        back = SIM.rules.respawnTime, near = SIM.rules.respawnNear, team = lp.Team, tpReset = State.tpReset, height = State.height, givers = Q.givers, spots = Farm.spots, seen = Farm.seen,
        kills = Farm.killsBy, bringAll = State.bringAll }
    W.H, W.set, W.keep, W.o = H, set, keep, o
    SIM.clearMobs()
    SIM.rules.mobsAttack, SIM.rules.moveCheck, SIM.rules.respawnTime, SIM.rules.respawnNear = false, false, 1, false
    game.PlaceId, SIM.level.Value = 7449423635, o.level or BEST.level
    SIM.islands = { { name = "Sim Grind", pos = GIVER } }
    State.tpReset, State.height = false, 25
    local team = Instance.new("Team")
    team.Name = "Pirates"
    lp.Team = team
    -- the quests in the layout the hub reads
    local need = o.count or 6
    local mod = { SimLateQuest = { { LevelReq = SIDE.level, Task = { [SIDE.mob] = need } }, { LevelReq = BEST.level, Task = { [BEST.mob] = need } } } }
    if o.side == false then mod.SimLateQuest[1] = { LevelReq = 1, Task = { ["Sim Nobody"] = need } } end
    local qm = new("ModuleScript", "Quests", game:GetService("ReplicatedStorage"))
    D(qm).moduleValue = mod
    Q.rebuild()
    -- nothing learned but the giver
    Q.givers, Q.missing, Q.avail, Q.pauseUntil, Q.guide, Q.fails, Q.picked = { [BEST.key] = GIVER }, {}, {}, {}, nil, {}, {}
    for _, k in ipairs({ "win", "blind", "gotKey", "gotKills", "gotT", "lookT", "looking", "holdKey", "reason", "short", "diedOnWay", "remoteTries", "remoteOk", "farOk", "farNo", "settle", "other" }) do Q[k] = nil end
    Q.accepted, Q.asked, Q.fell = 0, 0, 0
    Farm.qRun, Farm.qRetry, Farm.qRetryKey, Farm.pt, Farm.target = nil, 0, nil, nil, nil
    Farm.spots, Farm.seen, Farm.killsBy, Farm.camps, Farm.whyTold, Farm.alive = {}, {}, {}, {}, {}, nil
    for m in pairs(Farm.blacklist) do Farm.blacklist[m] = nil end
    -- the place
    local wo = workspace:FindFirstChild("_WorldOrigin")
    local madeWo = wo == nil
    if madeWo then wo = new("Folder", "_WorldOrigin", workspace) end
    local loc, sps = new("Folder", "Locations", wo), new("Folder", "EnemySpawns", wo)
    local zone = new("Part", "Sim Grind", loc)
    zone.Size, zone.CFrame = V(1200, 300, 1200), CFrame.new(GIVER)
    local npc = new("Model", "Sim Quest Man", workspace.NPCs)
    local np = new("Part", "HumanoidRootPart", npc)
    np.CFrame = CFrame.new(GIVER)
    D(npc)._props.PrimaryPart = np
    SIM.raycast = function(origin) return { Position = V(origin.X, 37, origin.Z), Material = Enum.Material.Grass, Normal = Vector3.yAxis, Distance = origin.Y - 37 } end
    -- the quest window: a HUD of its own, found by its text
    local hud = new("ScreenGui", "SimHud", lp.PlayerGui)
    local fr = new("Frame", "Tracker", hud)
    local t1, t2 = new("TextLabel", "A", fr), new("TextLabel", "B", fr)
    local mq = lp.PlayerGui.Main:FindFirstChild("Quest")
    if mq then mq.Parent = nil end
    local srv = { starts = {}, taken = {}, done = {}, hits = {}, abandons = 0, back = o.back or 6 }
    W.srv = srv
    local function show()
        local a = srv.active
        fr.Visible = a ~= nil
        t1.Text = a and ("Defeat " .. a.mob) or ""
        t2.Text = a and string.format("%d/%d", a.done, a.need) or ""
    end
    show()
    local trail = {}
    SIM.commF = function(cmd, ...)
        if cmd == "StartQuest" then
            local name, idx = ...
            local st = mod[name] and mod[name][idx]
            local past = me()
            for _, p in ipairs(trail) do if p.t <= SIM.now - (o.lag or 0.1) then past = p.p end end
            local r = { t = SIM.now, key = tostring(name) .. ":" .. tostring(idx), d = (me() - GIVER).Magnitude, stood = W.arriveT and SIM.now - W.arriveT, best = W.living(BEST), side = W.living(SIDE), level = SIM.level.Value }
            srv.starts[#srv.starts + 1] = r
            r.low = st and SIM.level.Value < st.LevelReq
            if not st or (past - GIVER).Magnitude > (srv.accept or o.accept or 30) or r.low or srv.active then return 0 end
            r.ok = true
            local mob, n = next(st.Task)
            srv.active = { key = r.key, mob = mob, need = n, done = 0, t = SIM.now }
            srv.taken[#srv.taken + 1] = { t = SIM.now, key = r.key, d = r.d }
            task.delay(srv.window or o.window or 0.1, show)
            return 1
        elseif cmd == "AbandonQuest" then
            srv.abandons = srv.abandons + 1
            srv.active = nil
            show()
            return true
        end
        return keep.commF and keep.commF(cmd, ...) or nil
    end
    -- the camps
    local slots = {}
    W.slots = slots
    for _, c in ipairs({ BEST, SIDE }) do
        for i = 1, (c == SIDE and o.side == false) and 0 or (o.n or 6) do
            local a, r = (i - 1) * 2.39996, 40 * math.sqrt((i - 0.5) / (o.n or 6))
            local s = { c = c, pos = c.camp + V(math.cos(a) * r, 0, math.sin(a) * r), upAt = 0 }
            slots[#slots + 1] = s
            if not o.see then new("Part", c.mob, sps).CFrame = CFrame.new(s.pos) end
        end
        -- a camp that is not loaded from everywhere: its places are known from an earlier visit
        if o.see then Farm.spots[c.mob] = { c.camp } Farm.seen[c.mob] = true end
    end
    function W.living(c)
        local n = 0
        for _, s in ipairs(slots) do if s.c == c and SIM.now >= s.upAt and not (c == SIDE and srv.sideGone) then n = n + 1 end end
        return n
    end
    function W.gone(s)
        local st = s.st
        s.st = nil
        if not st then return end
        st.onKill = nil
        if st.model.Parent then st.model:Destroy() end
        for k = #SIM.mobs, 1, -1 do if SIM.mobs[k] == st then table.remove(SIM.mobs, k) end end
    end
    local function killed(s)
        s.st = nil
        s.upAt = SIM.now + (s.c == SIDE and o.sideBack or srv.back)
        local a = srv.active
        srv.hits[#srv.hits + 1] = { t = SIM.now, mob = s.c.mob }
        if a and a.mob == s.c.mob then
            a.done = a.done + 1
            if a.done >= a.need then
                srv.active = nil
                srv.done[#srv.done + 1] = { t = SIM.now, key = a.key, near = srv.near or math.huge }
                srv.near = math.huge
            end
            task.delay(srv.window or o.window or 0.1, show)
        end
    end
    W.frame = function()
        local p = me()
        if not p then return end
        trail[#trail + 1] = { t = SIM.now, p = p }
        if #trail > 90 then table.remove(trail, 1) end
        if #SIM.calls > 20000 then SIM.calls = {} end
        srv.near = math.min(srv.near or math.huge, (p - GIVER).Magnitude) -- the nearest you came to the giver during this quest
        if (p - (GIVER + V(0, 2, 3))).Magnitude < 5 then W.arriveT = W.arriveT or SIM.now else W.arriveT = nil end
        for _, s in ipairs(slots) do
            local here = not o.see or (p - s.c.camp).Magnitude <= o.see
            if s.st and not s.st.model.Parent then s.st = nil end
            if s.c == SIDE and srv.sideGone then here = false end
            if here and not s.st and SIM.now >= s.upAt then
                local _, st = SIM.spawnMob(s.c.mob, s.pos, o.hp or 300, { respawn = false, moves = false })
                s.st, st.onKill = st, function() killed(s) end
            elseif not here and s.st then
                W.gone(s)
            end
        end
    end
    table.insert(SIM.postFrame, W.frame)
    W.arriveT = nil
    SIM.placePlayer(o.at or GIVER + V(20, 5, 20))
    SIM.run(0.4)
    W.i0 = #SIM.hubLog
    W.undo = function()
        srv.over = true
        for i = #SIM.postFrame, 1, -1 do if SIM.postFrame[i] == W.frame then table.remove(SIM.postFrame, i) end end
        for _, s in ipairs(slots) do W.gone(s) end
        for _, x in ipairs({ qm, npc, hud, loc, sps, team }) do x:Destroy() end
        if madeWo then wo:Destroy() end
        if mq then mq.Parent = lp.PlayerGui.Main end
    end
    return srv
end
function W.farm(on)
    if on then
        W.set("Farm/Weapon", "Melee")
        W.set("Farm/Fast attack", true)
        W.set("Farm/Hit storm", true)
        W.set("Farm/Bring mobs", true)
    end
    W.set("Farm/Auto farm by level", on)
end
function W.close()
    local H, keep = W.H, W.keep
    local X, State, Farm = H.X, H.State, H.Farm
    local Q, lp = X.questDB, game:GetService("Players").LocalPlayer
    W.farm(false)
    W.set("Farm/Hit storm", false)
    W.set("Farm/Fast attack", false)
    SIM.run(0.5)
    H.clearGoal()
    W.undo()
    game.PlaceId, SIM.level.Value, SIM.commF, SIM.raycast, SIM.islands = keep.place, keep.level, keep.commF, keep.raycast, keep.islands
    SIM.rules.mobsAttack, SIM.rules.moveCheck, SIM.rules.respawnTime, SIM.rules.respawnNear = keep.attack, keep.move, keep.back, keep.near
    lp.Team = keep.team
    State.tpReset, State.height, State.bringAll = keep.tpReset, keep.height, keep.bringAll
    Q.givers, Farm.spots, Farm.seen, Farm.killsBy, Farm.camps, Farm.alive = keep.givers, keep.spots, keep.seen, keep.kills, {}, nil
    for _, k in ipairs({ "win", "gotKey", "reason", "remoteTries", "remoteOk", "farOk", "farNo", "settle", "other" }) do Q[k] = nil end
    Q.pauseUntil, Q.missing, Q.picked = {}, {}, {}
    Q.rebuild()
    SIM.clearMobs()
    SIM.placePlayer(V(0, 20, 0))
    SIM.run(0.5)
end
-- runs until fn() is true or the time is up; the seconds it took, or nil
function W.till(limit, fn)
    local t0 = SIM.now
    while SIM.now - t0 < limit do
        SIM.step()
        if fn() then return SIM.now - t0 end
    end
    return nil
end
function W.quests(n, limit) return W.till(limit or 300, function() return #W.srv.done >= n end) end
function W.log(text)
    for i = W.i0 + 1, #SIM.hubLog do if string.find(SIM.hubLog[i], text, 1, true) then return SIM.hubLog[i] end end
    return nil
end
-- how many StartQuest calls match: far (from more than 60 studs), refused, of one quest; since: from that time on
function W.calls(f)
    local n = 0
    for _, r in ipairs(W.srv.starts) do
        if (not f.far or r.d > 60) and (f.ok == nil or (r.ok == true) == f.ok) and (not f.key or r.key == f.key) and r.t >= (f.since or 0) then n = n + 1 end
    end
    return n
end
function W.gap()
    local g, a = math.huge, W.srv.starts
    for i = 2, #a do g = math.min(g, a[i].t - a[i - 1].t) end
    return g
end
-- the letters of the finished quests: B = the best one, s = the giver's other one
function W.order()
    local t = {}
    for _, d in ipairs(W.srv.done) do t[#t + 1] = d.key == BEST.key and "B" or "s" end
    return table.concat(t)
end
local function run(name, fn)
    table.insert(SIM.extraTests, { name = name, fn = function(H, reg, set, check, arena, threadErrors)
        arena(0)
        local ok, err = pcall(fn, H, set, check)
        if W.srv and not W.srv.over then W.close() end
        arena(0)
        if not ok then error(err, 0) end
    end })
end

-- ============================================================================ the way back to a camp that is empty
run("grind: back to the camp after every quest (9.2n)", function(H, set, check)
    -- 1. the whole camp dies with the quest, and nothing of the camp is loaded from the giver. 9.2m stood beside the giver
    -- after the second quest: its patrol still waited for a flight the quest attempt had replaced
    local srv = W.open(H, set, { see = 200, back = 4, side = false })
    W.farm(true)
    W.quests(5, 90)
    local n = #srv.done
    check("grind: a camp that is not loaded from the giver is reached after every quest", n >= 5, string.format("%d quests in 90 s | %s", n, tostring(H.Farm.status)))
    W.close()

    -- 2. a death on the way to the empty camp: the farm flies on after the respawn
    srv = W.open(H, set, { see = 200, back = 6, side = false })
    W.farm(true)
    W.quests(1, 60)
    W.till(20, function() return srv.active ~= nil end)
    local kills = #srv.hits
    W.till(10, function() return State == nil and H.State.goal ~= nil and H.State.goal.key == "spawn" end)
    SIM.char.Humanoid.Health = 0
    local t = W.till(30, function() return #srv.hits > kills end)
    check("grind: after a death on the way to an empty camp the farm flies on", t ~= nil, t and string.format("%.1f s", t) or "stands there | " .. tostring(H.Farm.status))
    W.close()

    -- 3. a flight of yours is let finish, then the farm goes back to waiting at its camp
    srv = W.open(H, set, { see = 200, back = 25, side = false })
    W.farm(true)
    W.quests(1, 60)
    W.till(20, function() return srv.active ~= nil end)
    W.till(5, function() return (me() - BEST.camp).Magnitude < 60 end)
    local to = V(-500, 60, -400)
    H.travelTo(CFrame.new(to))
    local there = W.till(8, function() return (me() - to).Magnitude < 6 end)
    local back = W.till(12, function() return (me() - BEST.camp).Magnitude < 60 end)
    check("grind: your own flight is not taken over by the waiting farm", there ~= nil, there and string.format("%.1f s", there) or H.X.v3s(me()))
    check("grind: after it the farm goes back to its camp", back ~= nil, back and string.format("%.1f s", back) or "stands at " .. H.X.v3s(me()))
end)

-- ============================================================================ the time at the giver
run("grind: how long it stands at the giver (9.2n)", function(H, set, check)
    local srv = W.open(H, set, { back = 1, n = 8, side = false })
    W.farm(true)
    W.quests(10, 200)
    local first, last, k = nil, 0, 0
    for _, r in ipairs(srv.starts) do
        if r.stood and r.ok then
            first = first or r.stood
            k = k + 1
            if k > 6 then last = math.max(last, r.stood) end
        end
    end
    SIM.realPrint(string.format("  [trip] at the giver: asked %.2f s after arriving at first, %.2f s at the end | %d quests, %.1f s each", first or -1, last, #srv.done, #srv.done > 1 and (srv.done[#srv.done].t - srv.done[1].t) / (#srv.done - 1) or 0))
    check("grind: the wait before asking gets shorter while the first question works", k >= 8 and first >= 0.4 and last <= 0.3, string.format("%d asked, first %.2f s, last ones at most %.2f s", k, first or -1, last))
    check("grind: one question per quest", W.calls({ since = srv.done[1] and srv.done[1].t or 0 }) <= #srv.done, string.format("%d calls for %d quests", W.calls({}), #srv.done))
    W.close()

    -- a server that is 0.35 s behind: a question asked too early is refused once, then never that early again
    srv = W.open(H, set, { back = 1, n = 8, lag = 0.35, accept = 12, side = false })
    W.farm(true)
    W.quests(12, 260)
    local late = srv.done[7] and srv.done[7].t or 0
    check("grind: a server that sees you later is asked later", #srv.done >= 12 and W.calls({ ok = false, since = late }) == 0 and W.calls({ ok = false }) <= 4,
        string.format("%d quests, %d refused, %d of them after the 7th quest", #srv.done, W.calls({ ok = false }), W.calls({ ok = false, since = late })))
    check("grind: never more than one quest call in 1.5 s", W.gap() >= 1.5, string.format("shortest gap %.2f s over %d calls", W.gap(), #srv.starts))
end)

-- ============================================================================ asking from the camp
run("grind: asking for the next quest from the camp (9.2n)", function(H, set, check)
    -- 1. a server that takes the quest from 400 studs away. The farm was started twice on another island: 9.2m spent its two
    -- tests there and flew to the giver for every quest after that
    local srv = W.open(H, set, { back = 2, n = 8, accept = 400, side = false, at = GIVER + V(1500, 20, 0) })
    W.farm(true)
    SIM.run(0.8)
    W.farm(false)
    SIM.run(0.5)
    SIM.placePlayer(GIVER + V(1500, 20, 0))
    W.farm(true)
    W.quests(6, 150)
    local flights = 0
    for i = 4, #srv.done do if srv.done[i].near < 60 then flights = flights + 1 end end
    check("grind: a server that takes the quest from the camp gets no flight to the giver", #srv.done >= 6 and flights == 0, string.format("%d quests, %d of the last %d with a flight to him", #srv.done, flights, math.max(#srv.done - 3, 0)))
    W.close()

    -- 2. a server that wants you beside him: at most two tests, then no more
    srv = W.open(H, set, { back = 2, n = 8, side = false })
    W.farm(true)
    W.quests(8, 200)
    check("grind: a server that wants you beside the giver is tested twice at most", #srv.done >= 8 and W.calls({ far = true }) <= 2, string.format("%d quests, %d calls from far away", #srv.done, W.calls({ far = true })))
    W.close()

    -- 3. a Christmas job takes the wheel while the answer is on its way: no more calls until it is done, and a question that was
    -- cut short is no refusal
    local P = H.X.xmasPriority
    srv = W.open(H, set, { back = 2, n = 8, accept = 400, side = false })
    W.farm(true)
    W.quests(2, 60)
    srv.accept, srv.window = 1, 3 -- the third question will not be answered in time
    local n0 = #srv.starts
    W.till(20, function() return #srv.starts > n0 end)
    local far = srv.starts[#srv.starts] and srv.starts[#srv.starts].d or 0
    P.take("self test", "a house, says the test")
    srv.accept, srv.window = nil, nil
    n0 = #srv.starts
    SIM.run(5)
    local during, on = #srv.starts - n0, H.State.levelFarm
    P.give("self test")
    local d0 = #srv.done
    W.till(60, function() return #srv.done >= d0 + 2 end)
    local near = math.huge
    for i = d0 + 1, #srv.done do near = math.min(near, srv.done[i].near) end
    check("grind: the question went out from the camp", far > 60, string.format("%.0f studs from the giver", far))
    check("grind: no quest call while a Christmas job has the wheel", during == 0 and on == false, string.format("%d calls, level farm %s", during, tostring(on)))
    check("grind: a question that was cut short is no refusal", #srv.done >= d0 + 2 and near > 60, string.format("%d quests after it, nearest to the giver %.0f studs", #srv.done - d0, near))

    -- 4. the same for a raid and a sea trip (they switch the level farm off)
    n0 = #srv.starts
    H.State.raidMode = true
    SIM.run(4)
    local raid = #srv.starts - n0
    H.State.raidMode = false
    if H.X.takeWheel then H.X.takeWheel("sea") end
    SIM.run(4)
    check("grind: no quest call during a raid or a sea trip", raid == 0 and #srv.starts - n0 <= 1, string.format("raid %d, both %d", raid, #srv.starts - n0))
end)

-- ============================================================================ the giver's other quest
run("grind: the giver's other quest while the camp is empty (9.2n)", function(H, set, check)
    local Q = H.X.questDB
    -- 8 kills a quest, 6 enemies a camp, 12 s until they are back: every quest needs two rounds of the camp
    local function eight(alone)
        local srv = W.open(H, set, { back = 12, sideBack = 12, count = 8 })
        local real = Q.otherFor
        if alone then Q.otherFor = function() return nil end end
        W.farm(true)
        W.quests(9, 420)
        local a, b = srv.done[1], srv.done[#srv.done]
        local each = #srv.done > 1 and (b.t - a.t) / (#srv.done - 1) or 999
        local order, bad, low = W.order(), 0, 0
        for _, r in ipairs(srv.starts) do
            if r.key == SIDE.key and r.best > 0 then bad = bad + 1 end
            if r.low then low = low + 1 end
        end
        Q.otherFor = real
        SIM.realPrint(string.format("  [trip] %s: %.1f s per quest, order %s", alone and "the best quest only" or "with the giver's other quest", each, order))
        local gap = W.gap()
        W.close()
        return each, order, bad, gap, #srv.done
    end
    local with, order, bad, gap, n = eight(false)
    local alone = eight(true)
    check("grind: an empty camp is bridged with the giver's other quest", n >= 9 and string.find(order, "s", 1, true) ~= nil and with <= alone * 0.8, string.format("%.1f s per quest instead of %.1f s, order %s", with, alone, order))
    check("grind: the best quest comes back as soon as its camp is alive", string.find(order, "ss", 1, true) == nil and bad == 0, string.format("order %s, %d times the other one with the best camp alive", order, bad))
    check("grind: the other quest costs no extra quest calls", gap >= 1.5, string.format("shortest gap %.2f s", gap))

    -- a camp that is back quickly: no other quest
    local srv = W.open(H, set, { back = 3, count = 6 })
    W.farm(true)
    W.quests(6, 120)
    check("grind: a camp that is back quickly keeps its quest", #srv.done >= 6 and W.calls({ key = SIDE.key }) == 0, W.order())
    W.close()

    -- too low for the other quest: at 2190 the lower one is the best, the other one is never asked for
    srv = W.open(H, set, { back = 12, sideBack = 12, count = 8, level = 2190 })
    W.farm(true)
    W.quests(5, 260)
    check("grind: never a quest the account is too low for", #srv.done >= 5 and W.calls({ key = BEST.key }) == 0, string.format("order %s, %d calls for the level 2200 quest at level 2190", W.order(), W.calls({ key = BEST.key })))
    W.close()

    -- the other camp runs dry (another player was faster) while the best one is back: back to the best quest at once
    srv = W.open(H, set, { back = 10, sideBack = 10, count = 8 })
    W.farm(true)
    local side = W.till(120, function() return srv.active ~= nil and srv.active.key == SIDE.key end)
    srv.sideGone = true
    local t = side and W.till(30, function() return srv.active ~= nil and srv.active.key == BEST.key end)
    check("grind: an other quest without enemies gives the wheel back to the best one", t ~= nil and t < 15, side and (t and string.format("%.1f s", t) or "still waiting for it") or "the other quest was never taken")
end)
