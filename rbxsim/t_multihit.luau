--!nocheck
-- 9.2l multi-hit, from the user's 9.2k report ("the last hit calls named 5 enemies, 0 of them lost HP | by distance from
-- you: 50+: 5 sent, 0 dmg | bring on (every kind), 4 pulled", the client controlled 5 of 5). Every server rule here is
-- invented (rbxsim), none was seen in the game:
--   * hits count only within 35 studs of your root (SIM.rules.range = 35)
--   * the leash: the server puts a mob back on its spawn when it is more than 150 studs from it
--   * the push (only where a test says so): two mobs this client simulates, closer than 2 studs to each other and both with
--     a colliding part, are pushed 25 studs apart in the physics step - my reading of the 9.2k report (every pulled mob was
--     put on the target's very CFrame), not something seen in the game
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}

local function addTest(t) table.insert(SIM.extraTests, t) end

-- the invented rules on top of the sim's physics; returns the counters and a function that takes them off again
local function rules(push)
    local D = SIM.D
    local phys0 = SIM.physics
    local stats = { leash = 0, push = 0 }
    local function collides(model)
        for _, p in ipairs(model:GetChildren()) do
            if p:IsA("BasePart") and p.CanCollide then return true end
        end
        return false
    end
    SIM.physics = function(dt)
        phys0(dt)
        for _, st in ipairs(SIM.mobs) do
            if st.model.Parent and (st.serverCF.Position - st.spawn).Magnitude > 150 then
                local cf = CFrame.new(st.spawn)
                D(st.hrp)._props.CFrame = cf
                st.serverCF = cf
                stats.leash = stats.leash + 1
            end
        end
        if push then
            local live = {}
            for _, st in ipairs(SIM.mobs) do
                if st.model.Parent and D(st.hum)._props.Health > 0 and SIM.ownerOf(st.hrp) == "client" then live[#live + 1] = st end
            end
            for i = 1, #live do
                for j = i + 1, #live do
                    local a, b = live[i], live[j]
                    local pa, pb = D(a.hrp)._props.CFrame.Position, D(b.hrp)._props.CFrame.Position
                    if (pa - pb).Magnitude < 2 and collides(a.model) and collides(b.model) then
                        local ang = j * 1.7
                        local cf = CFrame.new(pb + Vector3.new(math.cos(ang) * 25, 0, math.sin(ang) * 25))
                        D(b.hrp)._props.CFrame = cf
                        b.serverCF = cf
                        stats.push = stats.push + 1
                    end
                end
            end
        end
    end
    return stats, function() SIM.physics = phys0 end
end

-- every hit call (RegisterHit and the keyed twin): how many sim mobs it named, how many of those lost HP in that call, how
-- far the farthest named one was
local function watchHits()
    local D = SIM.D
    local rec = { calls = {} }
    local function count(pairsIn, call)
        local before = {}
        local me = SIM.char and SIM.char:FindFirstChild("HumanoidRootPart")
        local far = 0
        if type(pairsIn) == "table" then
            for _, pr in ipairs(pairsIn) do
                local m = type(pr) == "table" and pr[1]
                local st = SIM.isInstance(m) and SIM.mobState(m)
                if st and before[st] == nil then
                    before[st] = D(st.hum)._props.Health
                    if me then far = math.max(far, (st.serverCF.Position - D(me)._props.CFrame.Position).Magnitude) end
                end
            end
        end
        call()
        local n, hurt = 0, 0
        for st, hp in pairs(before) do
            n = n + 1
            if D(st.hum)._props.Health < hp then hurt = hurt + 1 end
        end
        rec.calls[#rec.calls + 1] = { n = n, hurt = hurt, far = far, t = SIM.now }
    end
    local hit, keyed = SIM.netRemotes.hit, SIM.keyedRemote
    local srvH, srvK = D(hit).server, D(keyed).server
    D(hit).server = function(head, pairsIn, ...)
        local a = table.pack(head, pairsIn, ...)
        count(pairsIn, function() srvH(table.unpack(a, 1, a.n)) end)
    end
    D(keyed).server = function(coded, check, head, pairsIn, ...)
        local a = table.pack(coded, check, head, pairsIn, ...)
        count(pairsIn, function() srvK(table.unpack(a, 1, a.n)) end)
    end
    function rec.stop() D(hit).server, D(keyed).server = srvH, srvK end
    function rec.perCall(since)
        local c, h = 0, 0
        for _, x in ipairs(rec.calls) do
            if x.n > 0 and (not since or x.t >= since) then c, h = c + 1, h + x.hurt end
        end
        return c > 0 and h / c or 0, c
    end
    function rec.farthest(since)
        local f = 0
        for _, x in ipairs(rec.calls) do if not since or x.t >= since then f = math.max(f, x.far) end end
        return f
    end
    return rec
end

local function farmOff(set)
    set("Farm/Auto farm nearest (any mob)", false)
    set("Farm/Bring every kind of mob", false)
    set("Farm/Bring mobs", false)
end

-- a pack of 6 on a line up to 125 studs from the first (each pulled at most 125 studs from its spawn: inside the leash),
-- and 2 mobs 250 and 290 studs out (pulled onto the pack they are past the leash: the server puts them back). 9.2n gathers
-- the pack at its middle (62 studs) instead of its edge, so they stand 60 studs farther out than in 9.2l's test
local function packTest(H, set, check, arena, push, label, freeze)
    local X, State = H.X, H.State
    SIM.rules.mobsAttack = false
    local range0 = SIM.rules.range
    arena(0)
    SIM.rules.range = 35
    if X.hold then X.hold.told, X.hold.leash = {}, setmetatable({}, { __mode = "k" }) end -- the leash line is once per kind
    if X.pk then X.pk.bad, X.pk.badN, X.pk.ok, X.pk.probe = nil, 0, nil, nil end -- 9.2n: the limit seen in the test before
    H.Farm.pullGlide, H.Farm.pullBad = nil, nil
    local st, off = rules(push)
    local pack = {}
    for i = 0, 5 do
        local _, s = SIM.spawnMob("Bandit", Vector3.new(i * 25, 10, 0), 8000, { moves = false, respawn = false })
        pack[#pack + 1] = s
    end
    local farA = select(2, SIM.spawnMob("Bandit", Vector3.new(250, 10, 0), 900, { moves = false, respawn = false }))
    local farB = select(2, SIM.spawnMob("Bandit", Vector3.new(290, 10, 0), 900, { moves = false, respawn = false }))
    SIM.placePlayer(Vector3.new(-10, 30, 0))
    SIM.run(0.2)
    SIM.resetStats()
    local n0 = #SIM.hubLog
    local rec = watchHits()
    if freeze then set("Farm/Freeze mobs", true) end
    set("Farm/Bring mobs", true)
    set("Farm/Bring every kind of mob", true)
    set("Farm/Auto farm nearest (any mob)", true)
    local t0, cleared = SIM.now, nil
    local function packAlive()
        local n = 0
        for _, s in ipairs(pack) do if s.model.Parent and SIM.D(s.hum)._props.Health > 0 then n = n + 1 end end
        return n
    end
    local spread, heldSeen = nil, nil
    while SIM.now - t0 < 60 do
        SIM.run(0.5)
        if not spread and SIM.now - t0 >= 1 and packAlive() >= 3 then
            -- 1 s in: how far apart the pulled pack members still alive are
            local alive = {}
            for _, s in ipairs(pack) do if s.model.Parent and SIM.D(s.hum)._props.Health > 0 then alive[#alive + 1] = s end end
            local p0, far = alive[1].serverCF.Position, 0
            for _, s in ipairs(alive) do far = math.max(far, (s.serverCF.Position - p0).Magnitude) end
            spread = far
            heldSeen = X.hold and X.hold.held or nil
        end
        if packAlive() == 0 then cleared = SIM.now - t0 break end
    end
    local perCall, calls = rec.perCall()
    rec.stop()
    local leashLine
    for i = n0 + 1, #SIM.hubLog do
        if string.find(SIM.hubLog[i], "was put back", 1, true) then leashLine = SIM.hubLog[i] end
    end
    -- no tug of war: put back a few times, then left. 9.2n pulls one again once the pack stands near enough to its spawn, so
    -- it may stand somewhere else than at its spawn in the end
    local farLeft = st.leash <= 8
    farmOff(set)
    if freeze then set("Farm/Freeze mobs", false) end
    SIM.run(0.8)
    -- collisions back on every part of the mobs left once the farm stopped
    local stillOff = 0
    for _, s in ipairs(SIM.mobs) do
        if s.model.Parent then
            for _, p in ipairs(s.model:GetChildren()) do
                if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" and not p.CanCollide then stillOff = stillOff + 1 end
            end
        end
    end
    SIM.realPrint(string.format("  [numbers] %s: pack of 6 cleared in %s | %.2f enemies hurt per call (%d calls) | pack spread at 1 s: %s | pushes %d, leash resets %d",
        label, cleared and string.format("%.1f s", cleared) or "not in 60 s", perCall, calls, spread and string.format("%.0f studs", spread) or "?", st.push, st.leash))
    off()
    SIM.rules.range = range0
    SIM.clearMobs()
    return { cleared = cleared, perCall = perCall, spread = spread, held = heldSeen, leashLine = leashLine, farLeft = farLeft, stillOff = stillOff, pushes = st.push }
end

addTest({ name = "multi-hit: a pulled pack held in a ring, server range 35 (9.2l)", fn = function(H, reg, set, check, arena, threadErrors)
    local r = packTest(H, set, check, arena, false, "range 35 + leash")
    check("pack (range 35): the 6 are cleared within 40 s", r.cleared ~= nil and r.cleared <= 40, r.cleared and string.format("%.1f s", r.cleared) or "not cleared")
    check("pack (range 35): calls hurt 2 or more enemies on average", r.perCall >= 2, string.format("%.2f per call", r.perCall))
    check("pack (range 35): the pulled pack sits within 8 studs of the target", r.spread ~= nil and r.spread <= 8, tostring(r.spread))
    check("pack (range 35): the 2 mobs past the leash are not tugged at (8 resets at most), and that is logged", r.leashLine ~= nil and r.farLeft,
        tostring(r.leashLine))
    check("pack (range 35): every part collides again once the farm stops", r.stillOff == 0, r.stillOff .. " parts still off")
end })

addTest({ name = "multi-hit: stacked mobs pushed apart, server range 35 (9.2l)", fn = function(H, reg, set, check, arena, threadErrors)
    local r = packTest(H, set, check, arena, true, "range 35 + leash + push")
    check("push rule: the pulled mobs are never stacked with colliding parts (no push)", r.pushes == 0, r.pushes .. " pushes")
    check("push rule: the 6 are cleared within 40 s", r.cleared ~= nil and r.cleared <= 40, r.cleared and string.format("%.1f s", r.cleared) or "not cleared")
    check("push rule: calls hurt 2 or more enemies on average", r.perCall >= 2, string.format("%.2f per call", r.perCall))
end })

addTest({ name = "multi-hit: the pack with Freeze mobs on (9.2l)", fn = function(H, reg, set, check, arena, threadErrors)
    -- One Click turns Freeze mobs on: it must not drag a mob the server keeps near its spawn back onto the pack every frame
    local r = packTest(H, set, check, arena, true, "range 35 + leash + push, Freeze mobs on", true)
    check("freeze: the 6 are cleared within 40 s", r.cleared ~= nil and r.cleared <= 40, r.cleared and string.format("%.1f s", r.cleared) or "not cleared")
    check("freeze: calls hurt 2 or more enemies on average", r.perCall >= 2, string.format("%.2f per call", r.perCall))
    check("freeze: the 2 mobs past the leash are found and not tugged at (8 resets at most)", r.leashLine ~= nil and r.farLeft, tostring(r.leashLine))
end })

addTest({ name = "freeze: an enemy the server moved away is held there, not dragged back (9.2n)", fn = function(H, reg, set, check, arena, threadErrors)
    SIM.rules.mobsAttack = false
    arena(0)
    local s = select(2, SIM.spawnMob("Bandit", Vector3.new(20, 10, 0), 900, { moves = false, respawn = false }))
    SIM.placePlayer(Vector3.new(0, 10, 0))
    set("Farm/Freeze mobs", true)
    SIM.run(0.5)
    local held = H.X.frz.held
    local cf = CFrame.new(90, 10, 0)
    SIM.D(s.hrp)._props.CFrame, s.serverCF = cf, cf
    SIM.run(0.5)
    local d = (s.serverCF.Position - cf.Position).Magnitude
    check("freeze: held at first, and after the server put it 70 studs away it is held there", held == 1 and H.X.frz.held == 1 and d < 1, string.format("held %d, then %d, %.1f studs from where the server put it", held, H.X.frz.held, d))
    set("Farm/Freeze mobs", false)
    SIM.clearMobs()
end })

-- enemies the client cannot pull (the server simulates them) 45-55 studs from you: named in the hit range of 60, never
-- counted under the range of 35, so the calls stop naming them, and name them again once the server counts them
addTest({ name = "multi-hit: names only enemies within the distance that counts (9.2l)", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State = H.X, H.State
    if not X.mh then check("multi-hit learner exists (X.mh)", false) return end
    SIM.rules.mobsAttack = false
    local range0 = SIM.rules.range
    arena(0)
    SIM.rules.range = 35
    for i = 1, 3 do SIM.spawnMob("Bandit", Vector3.new(i * 3, 10, 0), 1e7, { moves = false, respawn = false }) end
    for i = 1, 4 do
        local a = i * 1.4
        SIM.spawnMob("Bandit", Vector3.new(math.cos(a) * 42, 10, math.sin(a) * 42), 1e7, { moves = false, respawn = false, ownable = false })
    end
    SIM.placePlayer(Vector3.new(0, 35, 0))
    SIM.run(0.2)
    local M = X.mh
    M.cut, M.cutB, M.gap, M.pS, M.pH, M.probeUntil, M.winT, M.probeAt = nil, nil, 20, nil, nil, -1e9, -1e9, 0
    local rec = watchHits()
    set("Farm/Bring mobs", true)
    set("Farm/Bring every kind of mob", true)
    set("Farm/Auto farm nearest (any mob)", true)
    local t0 = SIM.now
    while SIM.now - t0 < 25 and not M.cut do SIM.run(0.5) end
    local cutAt = SIM.now - t0
    check("learner: a band beyond the server's 35 studs is found and cut", M.cut ~= nil and M.cut >= 40 and M.cut <= 50,
        string.format("cut %s after %.1f s", tostring(M.cut), cutAt))
    local tCut = SIM.now
    local f = X.fast
    local s0 = {}
    for b = 0, 9 do s0[b] = f.sent[b] or 0 end
    SIM.run(0.2)
    for b = 0, 9 do s0[b] = f.sent[b] or 0 end
    SIM.run(6) -- the next check of the full range is 20 s after the cut
    local beyond, near = 0, 0
    for b = 0, 9 do
        local d = (f.sent[b] or 0) - s0[b]
        if M.cutB and b >= M.cutB then beyond = beyond + d else near = near + d end
    end
    local far = 0
    for _, c in ipairs(rec.calls) do if c.t >= tCut + 0.2 then far = math.max(far, c.far) end end
    check("learner: after the cut the calls name no enemy beyond it", M.cut ~= nil and beyond == 0 and near > 0 and far <= M.cut + 1,
        string.format("names beyond %s: %d, nearer: %d, farthest named %.0f studs", tostring(M.cut), beyond, near, far))
    check("learner: the hover stays inside the cut", M.cut ~= nil and X.standoff() <= M.cut - 3, string.format("%.0f studs", X.standoff()))
    -- the once-a-minute line, while at the target
    X.fast.mhLog = -1e9
    local n0 = #SIM.hubLog
    SIM.run(1)
    local line
    for i = n0 + 1, #SIM.hubLog do if string.find(SIM.hubLog[i], "multi-hit: the last hit calls named", 1, true) then line = SIM.hubLog[i] end end
    check("log: the multi-hit line has the bands of the last minute, the learned distance and the hold", line ~= nil
        and string.find(line, "last minute:", 1, true) ~= nil and string.find(line, "hits count out to: " .. tostring(M.cut), 1, true) ~= nil
        and string.find(line, "held on their spots", 1, true) ~= nil, tostring(line))
    -- the server counts them again: the next check names them, they lose HP, the cut goes
    SIM.rules.range = 65
    M.probeAt = SIM.now
    local t1 = SIM.now
    while SIM.now - t1 < 5 and M.cut do SIM.run(0.25) end
    check("learner: once far enemies lose HP again the whole range is named again", M.cut == nil, string.format("cut %s", tostring(M.cut)))
    rec.stop()
    farmOff(set)
    -- not written while flying to the target
    SIM.placePlayer(Vector3.new(0, 35, 400))
    SIM.run(0.1)
    check("log: no multi-hit line from far away (X.mhInPlace)", not X.mhInPlace())
    SIM.rules.range = range0
    M.cut, M.cutB = nil, nil
    SIM.clearMobs()
end })
