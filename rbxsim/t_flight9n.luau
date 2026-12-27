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

local SCEN = {
    { name = "window 300/s over 1 s, ping 120", o = { trips = 6, ping = 0.12, rules = { { kind = "window", limit = 300, window = 1 } } } },
    { name = "window 300/s over 1 s, ping 260", o = { trips = 6, ping = 0.26, rules = { { kind = "window", limit = 300, window = 1 } } } },
    { name = "checkpoint 300/s each 1 s, ping 120", o = { trips = 6, ping = 0.12, rules = { { kind = "checkpoint", limit = 300, every = 1 } } } },
    { name = "burst: refill 300/s, reserve 120", o = { trips = 6, ping = 0.2, rules = { { kind = "burst", rate = 300, reserve = 120 } } } },
    { name = "step 40, uneven 15-60 FPS + hitches", o = { trips = 4, ping = 0.12, uneven = true, rules = { { kind = "step", max = 40 } } } },
    { name = "window 300, uneven 15-60 FPS + hitches", o = { trips = 6, ping = 0.16, uneven = true, rules = { { kind = "window", limit = 300, window = 1 } } } },
    { name = "step 100, 0.5 s stalls", o = { trips = 4, ping = 0.12, stallEvery = 6, rules = { { kind = "step", max = 100 } } } },
    { name = "step 100, 0.5 s stalls, late ping stat", o = { trips = 4, ping = 0.12, stallEvery = 6, lateStat = true, rules = { { kind = "step", max = 100 } } } },
    { name = "burst 380+120, 0.5 s stalls, uneven", o = { trips = 4, ping = 0.16, stallEvery = 6, uneven = true, rules = { { kind = "burst", rate = 380, reserve = 120 } } } },
    { name = "no rule, steady 60 FPS", o = { trips = 2 } },
    { name = "no rule, steady 20 FPS", o = { trips = 2, fps = 20 } },
}

table.insert(SIM.extraTests, { name = "flight 9.2n: trips against invented server rules", fn = function(H, reg, set, check, arena, threadErrors)
    arena(0)
    for _, s in ipairs(SCEN) do
        local r = bench(H, s.o)
        s.res = r
        say(string.format("  bench %-44s %d/%d trips, %6.1f s, %3d pull-backs, %6.0f studs lost | %s", s.name, r.arrived, s.o.trips, r.t, r.pulls, r.lost, words(r)))
    end
    check("bench ran", true)
end })
