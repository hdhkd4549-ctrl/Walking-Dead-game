--!nocheck
-- rbxsim checks for the flight area (9.2n): long trips against a server that pulls you back, on uneven frames and a bad
-- connection.
-- EVERY SERVER RULE IN THIS FILE IS AN INVENTION. What Blox Fruits really checks, how often, with which limits and where
-- it puts you back is not known; nobody measured it. The rules only say whether the hub finds a pace that a server of
-- that kind accepts and stays there. The invented parts:
--   the link     the client sends its position at most 20 times a second; it reaches the server after half the ping, and
--                a correction needs the other half to come back; until you show up at the corrected place the server
--                ignores what you sent before
--   "window"     the average speed over the last second may not pass a limit
--   "step"       two position updates may not lie further apart than a limit
--   "burst"      a studs budget that refills at a fixed rate and holds only a small reserve
--   "checkpoint" once a second: further from the last checkpoint than allowed puts you back at that checkpoint
--   the frames   15 to 60 FPS at random, a 0.3 s hitch every 3 s or so
--   the stalls   the server sees nothing for 0.5 s, then your next position; the ping stat climbs while nothing answers
--                ("late" stat: it stays frozen until the stall is over and then shows the spike)
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}
local V3 = Vector3.new
local D = SIM.D
local say = SIM.realPrint
local function root() return SIM.char and SIM.char:FindFirstChild("HumanoidRootPart") end
local function pos() local r = root() return r and D(r)._props.CFrame.Position end
-- the same frames, jitter and stalls for every build (Park-Miller)
local function rng(seed)
    local s = seed
    return function()
        s = (s * 16807) % 2147483647
        return s / 2147483647
    end
end
local function pingStat() return game:GetService("Stats").Network.ServerStatsItem["Data Ping"] end

-- ============================================================================ the invented server
local srv = { on = false }
local function stalled(t)
    for _, s in ipairs(srv.stalls or {}) do
        if t >= s.at and t < s.at + s.len then return s end
    end
    return nil
end
local function forget(p, t)
    srv.hist = { { t = t, p = p } }
    srv.good, srv.goodT = p, t
    srv.check = { t = t, p = p }
end
local function pullTo(p, t)
    srv.pulls = srv.pulls + 1
    srv.wait, srv.waitT = p, t
    srv.fix, srv.fixAt = p, t + srv.oneWay
end
local rules = {}
function rules.window(r, p, t)
    local old = srv.hist[1]
    for i = #srv.hist, 1, -1 do
        if t - srv.hist[i].t >= r.window then old = srv.hist[i] break end
    end
    local span = t - old.t
    return span >= r.window * 0.4 and (p - old.p).Magnitude / span > r.limit, srv.good
end
function rules.step(r, p) return (p - srv.good).Magnitude > r.max, srv.good end
function rules.burst(r, p, t)
    srv.tokens = math.min(r.reserve, (srv.tokens or r.reserve) + (t - srv.goodT) * r.rate)
    local cost = (p - srv.good).Magnitude
    if cost > srv.tokens then return true, srv.good end
    srv.tokens = srv.tokens - cost
    return false
end
function rules.checkpoint(r, p, t)
    if t - srv.check.t < r.every then return false end
    local bad = (p - srv.check.p).Magnitude > r.limit * (t - srv.check.t)
    local back = srv.check.p
    if not bad then srv.check = { t = t, p = p } end
    return bad, back
end
local function receive(m)
    local t, p = m.at, m.p
    if srv.wait then
        if (p - srv.wait).Magnitude <= 20 then
            srv.wait = nil
            forget(p, t)
            srv.tokens = srv.tokens and math.min(srv.tokens, 40)
        elseif t - srv.waitT > 1.5 then
            pullTo(srv.wait, t) -- you never came back
        end
        return
    end
    if not srv.good then forget(p, t) return end
    for _, r in ipairs(srv.rules) do
        local bad, back = rules[r.kind](r, p, t)
        if bad then pullTo(back, t) return end
    end
    srv.good, srv.goodT = p, t
    srv.hist[#srv.hist + 1] = { t = t, p = p }
    while #srv.hist > 60 do table.remove(srv.hist, 1) end
end
local prevServer = SIM.server
SIM.server = function(dt)
    if prevServer then prevServer(dt) end
    if not srv.on then return end
    local hrp, t = root(), SIM.now
    if not hrp then return end
    local st = stalled(t)
    if srv.fixAt and t >= srv.fixAt and not st then
        srv.lost = srv.lost + (pos() - srv.fix).Magnitude
        srv.fixAt = nil
        D(hrp)._props.CFrame = CFrame.new(srv.fix) * D(hrp)._props.CFrame.Rotation
        SIM.follow(SIM.char)
    end
    if t >= srv.nextSend then
        srv.nextSend = t + srv.every
        if not st then srv.up[#srv.up + 1] = { at = t + srv.oneWay, p = pos() } end
    end
    while srv.up[1] and srv.up[1].at <= t do receive(table.remove(srv.up, 1)) end
    -- the ping stat, ten times a second
    if t >= srv.nextStat then
        srv.nextStat = t + 0.1
        local ms = srv.ping * 1000 * (0.9 + 0.2 * srv.rand())
        if st then
            srv.lastStall = t
            ms = srv.lateStat and srv.stat or math.max(ms, (t - st.at) * 1000)
        elseif srv.lateStat and srv.lastStall and t - srv.lastStall < 0.3 then
            ms = ms + 500
        end
        srv.stat = ms
        pingStat().Value = ms
    end
end
local function serverOn(o)
    srv.on, srv.rules, srv.ping, srv.oneWay = true, o.rules or {}, o.ping or 0.12, (o.ping or 0.12) / 2
    srv.every, srv.nextSend, srv.nextStat = 1 / 20, 0, 0
    srv.up, srv.hist, srv.good, srv.goodT, srv.check, srv.tokens = {}, {}, nil, nil, nil, nil
    srv.wait, srv.fix, srv.fixAt, srv.lastStall, srv.stat = nil, nil, nil, nil, srv.ping * 1000
    srv.pulls, srv.lost = 0, 0
    srv.lateStat, srv.rand = o.lateStat, rng(77)
    srv.stalls = {}
end
local function serverOff()
    srv.on, srv.stalls = false, {}
    pingStat().Value = 50
end

-- ============================================================================ trips
local function reset(H)
    H.clearGoal()
    local rb = H.X.rb
    H.X.mv.hold, H.X.mv.hadGoal = nil, false
    H.X.rbEndTrip("test")
    if H.X.rbForget then pcall(H.X.rbForget, "test") end
    rb.snaps, rb.pauseUntil, rb.learned, rb.cap = {}, 0, nil, nil
    H.State.speed, H.State.tpReset, H.State.waterSafe = 350, false, true
    SIM.rules.moveCheck = false
    local L = H.X.fl and H.X.fl.link -- what it learned about the ping stat belongs to the test before
    if L then L.base, L.dev, L.gap, L.changes, L.alarms, L.bad, L.goodT, L.endT, L.spent, L.offT = nil, 10, 0.1, 0, 0, nil, nil, -1e9, 0, -1e9 end
end
-- there and back between two points over the sea, o.trips times; returns { t, pulls, lost, first = {...}, max, speeds }
local function bench(H, o)
    reset(H)
    SIM.placePlayer(V3(0, 60, 0))
    SIM.run(0.5)
    serverOn(o)
    local rand = rng(o.seed or 5)
    local nextHitch, nextStall = SIM.now + 2, SIM.now + 2.5
    local res = { t = 0, pulls = 0, lost = 0, flown = 0, trips = {}, arrived = 0, steps = {} }
    local far = V3(0, 60, o.len or 7000)
    local overshoot = 0
    for i = 1, o.trips do
        local dest = i % 2 == 1 and far or V3(0, 60, 0)
        local dir = (dest - pos()).Unit
        local t0, p0, l0 = SIM.now, srv.pulls, srv.lost
        local arrived = false
        H.travelTo(CFrame.new(dest), function() arrived = true end)
        while not arrived and SIM.now - t0 < 120 do
            local dt = SIM.dt
            if o.uneven then
                dt = 1 / 60 + (1 / 15 - 1 / 60) * rand()
                if SIM.now >= nextHitch then
                    dt = 0.3
                    nextHitch = SIM.now + 2.5 + rand()
                end
            elseif o.fps then
                dt = 1 / o.fps
            end
            if o.stallEvery and SIM.now >= nextStall then
                srv.stalls = { { at = SIM.now, len = o.stallLen or 0.5 } }
                nextStall = SIM.now + o.stallEvery * (0.8 + 0.4 * rand())
            end
            local before = pos()
            SIM.step(dt)
            local after = pos()
            if o.each then o.each(before, after, dt) end
            overshoot = math.max(overshoot, (after - dest):Dot(dir))
        end
        local tr = { t = SIM.now - t0, pulls = srv.pulls - p0, lost = srv.lost - l0, arrived = arrived, speed = H.X.rb.speedNow }
        res.trips[i] = tr
        res.t, res.pulls, res.lost = res.t + tr.t, res.pulls + tr.pulls, res.lost + tr.lost
        if arrived then res.arrived = res.arrived + 1 end
        H.clearGoal()
        -- a second on the spot between two trips, the server still watching
        for _ = 1, 60 do SIM.step() end
    end
    res.overshoot = overshoot
    serverOff()
    reset(H)
    return res
end
local function words(r)
    local parts = {}
    for _, t in ipairs(r.trips) do parts[#parts + 1] = string.format("%.0fs/%d@%.0f", t.t, t.pulls, t.speed or 0) end
    return table.concat(parts, " ")
end

-- max: pull-backs allowed in all trips together; the build before this file (9.2m) needs more in every one with a max.
-- time: seconds for one trip of 7000 studs at 350 (20 s in the ideal case)
local SCEN = {
    { name = "window 300/s over 1 s, ping 120", max = 3, o = { trips = 6, ping = 0.12, rules = { { kind = "window", limit = 300, window = 1 } } } },
    { name = "window 300/s over 1 s, ping 260", full = true, o = { trips = 6, ping = 0.26, rules = { { kind = "window", limit = 300, window = 1 } } } },
    { name = "checkpoint 300/s each 1 s, ping 120", max = 3, o = { trips = 6, ping = 0.12, rules = { { kind = "checkpoint", limit = 300, every = 1 } } } },
    { name = "burst: refill 300/s, reserve 120", max = 3, o = { trips = 6, ping = 0.2, rules = { { kind = "burst", rate = 300, reserve = 120 } } } },
    { name = "step 40, uneven 15-60 FPS + hitches", full = true, o = { trips = 4, ping = 0.12, uneven = true, rules = { { kind = "step", max = 40 } } } },
    { name = "window 300, uneven 15-60 FPS + hitches", full = true, o = { trips = 6, ping = 0.16, uneven = true, rules = { { kind = "window", limit = 300, window = 1 } } } },
    { name = "step 100, 0.5 s stalls", max = 6, o = { trips = 4, ping = 0.12, stallEvery = 6, rules = { { kind = "step", max = 100 } } } },
    { name = "step 100, 0.5 s stalls, late ping stat", full = true, o = { trips = 4, ping = 0.12, stallEvery = 6, lateStat = true, rules = { { kind = "step", max = 100 } } } },
    { name = "burst 380+120, 0.5 s stalls, uneven", max = 5, o = { trips = 4, ping = 0.16, stallEvery = 6, uneven = true, rules = { { kind = "burst", rate = 380, reserve = 120 } } } },
    { name = "no rule, steady 60 FPS", max = 0, time = 21, o = { trips = 2 } },
    { name = "no rule, steady 20 FPS", max = 0, time = 21, o = { trips = 2, fps = 20 } },
}
SIM.flightFull = false -- true: every rule with all its trips (the table of the report), about 1400 s of sim time

local function near(a, b, e) return math.abs(a - b) <= (e or 1e-3) end
local function logFind(from, text)
    for i = from + 1, #SIM.hubLog do if SIM.hubLog[i]:find(text, 1, true) then return SIM.hubLog[i] end end
    return nil
end
local function putAt(p)
    D(root())._props.CFrame = CFrame.new(p) * D(root())._props.CFrame.Rotation
    SIM.follow(SIM.char)
end

table.insert(SIM.extraTests, { name = "flight 9.2n: trips against invented server rules", fn = function(H, reg, set, check, arena, threadErrors)
    arena(0)
    for _, s in ipairs(SCEN) do
        if SIM.flightFull or not s.full then
            if not SIM.flightFull then s.o.trips = math.min(s.o.trips, 3) end
            local r = bench(H, s.o)
            say(string.format("  bench %-44s %d/%d trips, %6.1f s, %3d pull-backs, %6.0f studs lost | %s", s.name, r.arrived, s.o.trips, r.t, r.pulls, r.lost, words(r)))
            check("trips: " .. s.name .. ": all arrive, nothing overshoots", r.arrived == s.o.trips and r.overshoot < 0.1, string.format("%d of %d, %.2f studs too far", r.arrived, s.o.trips, r.overshoot))
            if s.max and not SIM.flightFull then
                check("trips: " .. s.name .. ": at most " .. s.max .. " pull-backs in " .. s.o.trips .. " trips", r.pulls <= s.max, r.pulls .. " pull-backs, " .. words(r))
            end
            if s.time then check("trips: " .. s.name .. ": the set speed is really flown", r.t / s.o.trips < s.time, string.format("%.1f s a trip", r.t / s.o.trips)) end
        end
    end
end })

table.insert(SIM.extraTests, { name = "flight 9.2n: the speed that got pulled is remembered", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State, rb = H.X, H.State, H.X.rb
    reset(H)
    -- the bookkeeping alone, without flying: 24 trips against a limit the hub cannot know; pull-backs come at once
    local g = { key = "travel", speed = 350, get = function() return CFrame.new(0, 60, 9000) end }
    local function trips(limit, n)
        local pulls, best = 0, 0
        for _ = 1, n do
            X.travelSpeed(g, V3(0, 60, 0), V3(0, 60, 9000))
            for _ = 1, 40 do
                if rb.speedNow <= limit then break end
                pulls = pulls + 1
                SIM.now = SIM.now + 2
                X.onSnapBack(g, 100)
                X.travelSpeed(g, V3(0, 60, 0), V3(0, 60, 9000))
            end
            best = rb.speedNow
            SIM.now = SIM.now + 25
            if rb.trip then rb.trip.flown = 9000 end
            X.rbEndTrip("test")
        end
        return pulls, best
    end
    local pulls, best = trips(300, 24)
    check("a limit of 300: at most 5 pull-backs in 24 trips, and it flies close under it (9.2m climbs back into it all the time)", pulls <= 5 and best >= 280,
        string.format("%d pull-backs, the last trip at %d", pulls, best))
    local st = X.rbStatus()
    check("the status names the speed that got pulled", st:find("pulled back at", 1, true) ~= nil, st)
    local okF, file = pcall(function() return game:GetService("HttpService"):JSONDecode(SIM.fs[H.Config.AntiSnap.File]) end)
    local c = okF and type(file.ceil) == "table" and file.ceil[tostring(game.PlaceId)]
    check("the ceiling is kept in the file of the place", type(c) == "table" and c.v > 300 and c.v <= 350, tostring(SIM.fs[H.Config.AntiSnap.File]))
    -- pull-backs that come after 12 s of clean flight at any speed are not the speed's doing
    reset(H)
    for _ = 1, 10 do
        X.travelSpeed(g, V3(0, 60, 0), V3(0, 60, 9000))
        SIM.now = SIM.now + 12
        rb.cleanT = 12
        X.onSnapBack(g, 100)
        SIM.now = SIM.now + 12
        if rb.trip then rb.trip.flown = 9000 end
        X.rbEndTrip("test")
    end
    X.travelSpeed(g, V3(0, 60, 0), V3(0, 60, 9000))
    check("late pull-backs that come at every speed do not slow you down for good", rb.speedNow >= 320, tostring(rb.speedNow))
    trips(300, 1)
    -- days later the ceiling has faded and the full speed is tried again
    if c and rb.ceils then
        local mine = rb.ceils[tostring(game.PlaceId)]
        mine.t = mine.t - 60 * 24 * 3600
        trips(1000, 6)
        check("the ceiling fades: after a long time clean trips reach the full speed again", rb.learned == nil, tostring(rb.learned))
    else
        check("the ceiling fades: after a long time clean trips reach the full speed again", false, "no ceiling in this build")
    end
    pcall(X.rbForget, "test")
    -- saved settings that load by themselves are no new choice of speed: what the pull-backs taught stays; your own pick drops it
    local cfg, file, speed0, ws0 = H.Config, H.Config.SettingsFile, H.State.speed, H.State.ws
    local keep, travel, walk = SIM.fs[file], reg("Farm/Travel speed (uncalibrated)").obj.Get(), reg("Player/Walk speed value").obj.Get()
    X.rbLearn(210)
    SIM.fs[file] = [[{"autoload":true,"values":{"Misc/Speed":"350"}}]]
    X.loadSettings(true)
    SIM.run(0.2)
    check("settings that load at the start keep the learned speed", rb.learned == 210 and H.State.speed == 350, tostring(rb.learned))
    set("Misc/Speed", "350")
    check("your own pick of a speed drops the learned one", rb.learned == nil, tostring(rb.learned))
    SIM.fs[file] = keep
    reg("Farm/Travel speed (uncalibrated)").obj.Set(travel)
    reg("Player/Walk speed value").obj.Set(walk)
    H.State.speed, H.State.ws = speed0, ws0
    pcall(X.rbForget, "test")
    reset(H)
end })

table.insert(SIM.extraTests, { name = "flight 9.2n: ramp, settling, stalls", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State, rb = H.X, H.State, H.X.rb
    local stat = pingStat()
    local function start(to, speed)
        reset(H)
        SIM.placePlayer(V3(0, 60, 0))
        SIM.run(0.5)
        H.travelTo(CFrame.new(to))
        if speed then State.goal.speed = speed end
    end
    -- 1. a trip starts with a ramp, a short goal does not
    start(V3(0, 60, 5000))
    SIM.run(0.1)
    local d1 = pos().Z
    SIM.run(0.9)
    local z = pos().Z
    SIM.run(0.5)
    check("a trip starts with a ramp: under 25 studs in the first 0.1 s (35 at full speed), full speed after 1 s", d1 > 3 and d1 < 25 and near((pos().Z - z) / 0.5, 350, 8),
        string.format("%.1f studs, then %.0f studs/s", d1, (pos().Z - z) / 0.5))
    start(V3(0, 46, 0), 40)
    local t0 = SIM.now
    while State.goal and SIM.now - t0 < 3 do SIM.step() end
    check("a goal 14 studs away at 40 studs/s is not slowed (0.35 s)", SIM.now - t0 < 0.42, string.format("%.2f s", SIM.now - t0))

    -- it slows down before the goal and lands on it
    start(V3(0, 60, 1000))
    local steps, p0 = {}, pos()
    while State.goal and SIM.now - t0 < 20 do
        SIM.step()
        steps[#steps + 1], p0 = (pos() - p0).Magnitude, pos()
    end
    local n = #steps
    check("a trip slows down before its goal: the last 3 frames are shorter than half a full one (5.8 studs)", math.max(steps[n], steps[n - 1], steps[n - 2]) < 2.9 and near((pos() - V3(0, 60, 1000)).Magnitude, 0, 0.01),
        string.format("%.1f %.1f %.1f studs", steps[n - 2], steps[n - 1], steps[n]))

    -- a pull-back on a slow way (a chimney drop) says nothing about the travel speed
    reset(H)
    local l0 = rb.learned
    X.onSnapBack({ speed = 40, get = function() return CFrame.new(0, 0, 0) end }, 30)
    check("a pull-back at 40 studs/s does not slow the trips", rb.learned == l0 and (rb.ceils == nil or rb.ceils[tostring(game.PlaceId)] == nil), tostring(rb.learned))

    -- 2. one small pull-back is noticed, and the wait after it follows the ping
    local function pulled(ping)
        stat.Value = ping
        start(V3(0, 60, 9000))
        for i = 1, 90 do stat.Value = ping + i % 2 SIM.step() end
        local n0, at = rb.total, pos() - V3(0, 0, 40)
        putAt(at)
        local t = SIM.now
        while SIM.now - t < 2 do
            SIM.step()
            stat.Value = ping + SIM.frame % 2
            if (pos() - at).Magnitude > 1 then break end
        end
        return rb.total - n0, SIM.now - t
    end
    local n1, w1 = pulled(60)
    local n2, w2 = pulled(300)
    check("a pull-back of 40 studs at 350 is noticed (9.2m: nothing under 70)", n1 == 1 and n2 == 1, string.format("%d and %d counted", n1, n2))
    check("the wait after a pull-back follows the ping: short at 60 ms, long at 300 ms (9.2m: 0.35 s always)", w1 < 0.25 and w2 > 0.45, string.format("%.2f s and %.2f s", w1, w2))

    -- 3. a stall: the ping stat climbs, or stands still although it changed all the time before
    local function stall(late)
        start(V3(0, 60, 9000))
        for i = 1, 180 do if i % 6 == 0 then stat.Value = 100 + i % 7 end SIM.step() end
        local a = pos()
        for i = 1, 60 do
            if not late and i % 6 == 0 then stat.Value = 100 + i / 60 * 1000 end
            SIM.step()
        end
        local far = (pos() - a).Magnitude
        for i = 1, 90 do if i % 6 == 0 then stat.Value = 100 + i % 7 end SIM.step() end
        local b = pos()
        SIM.run(0.2)
        return far, (pos() - b).Magnitude / 0.2
    end
    local f1, v1 = stall(false)
    local f2, v2 = stall(true)
    check("a stall of 1 s: it hovers after a moment instead of flying on (350 studs in 9.2m)", f1 < 150 and f2 < 150, string.format("%.0f and %.0f studs", f1, f2))
    check("and flies on when it is over", v1 > 300 and v2 > 300, string.format("%.0f and %.0f studs/s", v1, v2))
    -- a ping stat that stands still for good must not hold you
    start(V3(0, 60, 7000))
    stat.Value = 80
    t0 = SIM.now
    while State.goal and SIM.now - t0 < 60 do SIM.step() end
    check("a ping stat that never changes holds you once at most", SIM.now - t0 < 24, string.format("%.1f s for 7000 studs", SIM.now - t0))
    -- a connection that spikes for half of every second: it must not hover all the time
    start(V3(0, 60, 21000))
    t0 = SIM.now
    while State.goal and SIM.now - t0 < 120 do
        if SIM.frame % 6 == 0 then stat.Value = ((SIM.now - t0) % 1 < 0.5 and 400 or 80) + SIM.frame % 7 end
        SIM.step()
    end
    check("a ping that spikes all the time costs at most 10 s of a trip of 60 s", SIM.now - t0 < 70, string.format("%.1f s", SIM.now - t0))
    stat.Value = 50
    reset(H)
end })

table.insert(SIM.extraTests, { name = "flight 9.2n: one writer, soft hover, no progress", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State = H.X, H.State
    reset(H)
    -- 1. manual fly lets go while a goal is on
    SIM.placePlayer(V3(0, 60, 0))
    State.fly = true
    SIM.run(0.2)
    local own = root():FindFirstChildOfClass("BodyVelocity") ~= nil
    H.travelTo(CFrame.new(0, 60, 3000))
    SIM.run(0.3)
    local during = root():FindFirstChildOfClass("BodyVelocity") or root():FindFirstChildOfClass("BodyGyro")
    H.clearGoal()
    SIM.run(0.2)
    local after = root():FindFirstChildOfClass("BodyVelocity") ~= nil
    State.fly = false
    check("manual fly lets go of you while a trip is on, and comes back after it", own and not during and after, string.format("%s, %s, %s", tostring(own), tostring(during), tostring(after)))
    for _, c in ipairs(root():GetChildren()) do if c.ClassName == "BodyVelocity" or c.ClassName == "BodyGyro" then c:Destroy() end end

    -- 2. a goal with an endless speed (Orbit) far away is flown to, not jumped to
    reset(H)
    SIM.placePlayer(V3(0, 60, 0))
    SIM.run(0.2)
    H.setGoal("orbit", function() return CFrame.new(0, 60, 1500) end, 1e5, false)
    local top = 0
    for _ = 1, 360 do
        local a = pos()
        SIM.step()
        top = math.max(top, (pos() - a).Magnitude)
    end
    check("a far goal with an endless speed (Orbit) is flown to (9.2m: one jump)", top < 20 and near((pos() - V3(0, 60, 1500)).Magnitude, 0, 0.5), string.format("longest step %.0f studs", top))

    -- 3. hovering over a goal that trembles
    local rand, off = rng(9), V3(0, 0, 0)
    H.setGoal("hovertest", function() return CFrame.new(V3(0, 60, 1500) + off) end, 350, false)
    SIM.run(0.5)
    local mine, its = 0, 0
    for _ = 1, 240 do
        local a, o = pos(), off
        off = V3(rand() - 0.5, rand() - 0.5, rand() - 0.5)
        SIM.step()
        mine, its = mine + (pos() - a).Magnitude, its + (off - o).Magnitude
    end
    check("a trembling goal does not shake you: you move less than half as much (9.2m: just as much)", mine < its * 0.5, string.format("%.0f of %.0f studs in 4 s", mine, its))
    off = V3(0, 0, 0)
    local t0 = SIM.now
    while SIM.now - t0 < 3 do off = V3(0, 0, (SIM.now - t0) * 30) SIM.step() end
    check("a goal that walks away at 30 studs/s is followed within 4 studs", (pos() - V3(0, 60, 1500) - off).Magnitude < 4, string.format("%.1f studs behind", (pos() - V3(0, 60, 1500) - off).Magnitude))
    H.clearGoal()

    -- 4. something holds you in place: after 10 s the Console says so
    reset(H)
    SIM.placePlayer(V3(0, 60, 0))
    SIM.run(0.2)
    local m0 = #SIM.hubLog
    H.travelTo(CFrame.new(0, 60, 4000))
    t0 = SIM.now
    while SIM.now - t0 < 13 do
        SIM.step()
        if SIM.frame % 30 == 0 then putAt(V3(0, 60, 0)) end
    end
    local line = logFind(m0, "hardly closer to the travel goal")
    check("no progress for 10 s: the Console says where, what for and what holds you", line ~= nil and line:find("studs to go", 1, true) ~= nil and line:find("pull-backs by the server", 1, true) ~= nil, tostring(line))
    H.clearGoal()
    reset(H)
    -- 5. the Test tab
    local rep = {}
    local okT, errT = pcall(function() X.selfTest["flight"](function(_, t) rep[#rep + 1] = t end, {}) end)
    local all = table.concat(rep, "\n")
    check("Test tab: FPS, ping, anti-lag, speed, ceiling, pull-backs per 1000 studs, stalls, last trip", okT and all:find("FPS, ping", 1, true) ~= nil and all:find("anti-lag", 1, true) ~= nil
        and all:find("per 1000 studs", 1, true) ~= nil and all:find("ceiling", 1, true) ~= nil and all:find("stalls", 1, true) ~= nil and all:find("last trip", 1, true) ~= nil, okT and all or tostring(errT))
    H.X.rbForget("test")
end })

table.insert(SIM.extraTests, { name = "anti-lag 9.2n: one tap", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State = H.X, H.State
    local Lighting, ter = game:GetService("Lighting"), workspace:FindFirstChildOfClass("Terrain")
    arena(0)
    check("Misc > Performance > Anti-lag (one tap) exists and starts off", State.antiLag == false, tostring(State.antiLag))
    if not X.al then return end
    local map = Instance.new("Folder")
    map.Name = "SimEffects"
    local fx = {}
    local function effect(class, on, parent)
        local e = Instance.new(class)
        e.Enabled = on
        e.Parent = parent
        fx[#fx + 1] = { e = e, on = on }
        return e
    end
    for i = 1, 300 do
        local p = Instance.new("Part")
        p.CanCollide = i % 2 == 0
        p.Name = "Rock" .. i
        p.Parent = map
        effect(({ "ParticleEmitter", "Trail", "Beam" })[i % 3 + 1], i % 5 ~= 0, p)
        if i % 50 == 0 then Instance.new("ProximityPrompt").Parent = p end
    end
    map.Parent = workspace
    local mine = effect("ParticleEmitter", true, root())
    local blur = Instance.new("BlurEffect")
    blur.Enabled = true
    blur.Parent = Lighting
    D(Lighting)._props.GlobalShadows = true
    if ter then ter.WaterWaveSize, ter.WaterWaveSpeed, ter.WaterReflectance = 0.15, 10, 0.8 sethiddenproperty(ter, "Decoration", true) end
    local function exact() -- everything as it was before
        for _, f in ipairs(fx) do if f.e.Enabled ~= f.on then return false, f.e:GetFullName() end end
        for _, p in ipairs(map:GetChildren()) do
            if p:IsA("BasePart") and p.CanCollide ~= (tonumber(p.Name:match("%d+")) % 2 == 0) then return false, p.Name end
        end
        if not (blur.Enabled and Lighting.GlobalShadows) then return false, "Lighting" end
        if ter and not (near(ter.WaterWaveSize, 0.15) and near(ter.WaterWaveSpeed, 10) and near(ter.WaterReflectance, 0.8) and gethiddenproperty(ter, "Decoration") == true) then return false, "Terrain" end
        return true
    end
    local calls, inFrame, worst = 0, 0, 0
    local hide = X.al.hide
    X.al.hide = function(d) inFrame = inFrame + 1 return hide(d) end
    set("Misc/Anti-lag (one tap)", true)
    for _ = 1, 120 do worst, inFrame = math.max(worst, inFrame), 0 SIM.step() end
    X.al.hide = hide
    local left = 0
    for _, f in ipairs(fx) do if f.e.Enabled and f.e ~= mine then left = left + 1 end end
    check("on: every effect in the world is off, yours stay on", left == 0 and mine.Enabled, string.format("%d left | %s", left, X.al.status()))
    check("on: screen effects, shadows, grass and waves are off", not blur.Enabled and Lighting.GlobalShadows == false and (not ter or (ter.WaterWaveSize == 0 and gethiddenproperty(ter, "Decoration") == false)), "")
    check("the map is looked at in slices, never all in one frame", worst > 0 and worst <= H.Config.AntiLag.Slice * 2, worst .. " instances in the busiest frame")
    -- effects that come later: soon off; one that left the world is forgotten
    local late = effect("Trail", true, map)
    local gone = effect("Beam", true, map)
    local glow = Instance.new("BlurEffect")
    glow.Enabled = true
    glow.Parent = Lighting
    SIM.run(2.3)
    check("on: effects that come later go off too", not late.Enabled and not gone.Enabled and not glow.Enabled, "")
    gone:Destroy()
    SIM.run(1.5)
    check("an effect that left the world is forgotten", X.al.has[gone] == nil, "")
    fx[#fx] = nil
    -- the user's own toggles keep what they asked for
    set("Misc/Disable shadows", true)
    set("Misc/Anti-lag (one tap)", false)
    SIM.run(0.2)
    check("off: Disable shadows, switched on by hand, stays", Lighting.GlobalShadows == false, "")
    set("Misc/Disable shadows", false)
    local ok, what = exact()
    check("off: everything is exactly as before", ok and glow.Enabled, tostring(what))
    set("Misc/Anti-lag (one tap)", true)
    SIM.run(0.05) -- in the middle of the walk
    X.al.set(false)
    ok, what = exact()
    check("off in the middle of the walk: everything is exactly as before", ok, tostring(what))
    set("Misc/Anti-lag (one tap)", false)
    set("Misc/Disable particle emitters", true)
    SIM.run(1)
    local n = 0
    for _, f in ipairs(fx) do if f.e.ClassName ~= "ParticleEmitter" and f.e.Enabled ~= f.on then n = n + 1 end end
    set("Misc/Disable particle emitters", false)
    ok, what = exact()
    check("Disable particle emitters alone touches only those and puts them back", n == 0 and ok, n .. " others, " .. tostring(what))
    -- unloading with both switches on
    set("Misc/Low graphics", true)
    set("Misc/Anti-lag (one tap)", true)
    SIM.run(1)
    local was = not blur.Enabled
    X.cleanup()
    ok, what = exact()
    check("unload with Low graphics and Anti-lag on: everything is exactly as before", was and ok and glow.Enabled and State.antiLag == false, tostring(what))
    set("Misc/Anti-lag (one tap)", false)
    set("Misc/Low graphics", false)
    map:Destroy()
    mine:Destroy()
    blur:Destroy()
    glow:Destroy()
end })
