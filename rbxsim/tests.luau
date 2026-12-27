--!nocheck
-- rbxsim tests for BrandzHub. Run: python3 rbxsim/run.py BrandzHub10.lua
-- Each test sets the world's rules, drives the hub through its own controls (win.Registry) and checks what the
-- "server" saw. Results say how the hub behaves under these invented rules, not how the real game reacts.
local SIM = SIM
SIM.trace = false
local results = {}
local function say(...) SIM.realPrint(...) end
local function check(name, ok, detail)
    results[#results + 1] = { name = name, ok = ok and true or false, detail = detail }
    say(string.format("  %s  %s%s", ok and "PASS" or "FAIL", name, detail and ("  (" .. detail .. ")") or ""))
end
SIM.check = check

local H
local function reg(key)
    for _, e in ipairs(H.win.Registry) do if e.key == key then return e end end
    return nil
end
local function set(key, v)
    local e = reg(key)
    if not e then check("control exists: " .. key, false) return false end
    local ok, err = pcall(e.obj.Set, v)
    if not ok then check("control works: " .. key, false, tostring(err)) end
    SIM.run(0.1)
    return ok
end
SIM.setReg = set
-- [err] lines that only say the fake world lacks a game system (no Haki shop in rbxsim)
local expectedErr = { "^%[err%] Auto Haki: Haki did not turn on" }
local function hubErrors(since)
    local out = {}
    local lines = SIM.hubLog or H.Log.lines
    for i = since or 1, #lines do
        local l = lines[i]
        local kind = type(l) == "table" and (l.kind or l[1]) or nil
        local text = type(l) == "table" and (l.text or l[2] or l.msg) or tostring(l)
        local expected = false
        for _, pat in ipairs(expectedErr) do if type(text) == "string" and string.find(text, pat) then expected = true end end
        if not expected and (kind == "err" or (type(text) == "string" and string.find(text, "^%[?err"))) then out[#out + 1] = tostring(text) end
    end
    return out
end
local function logMark() return #(SIM.hubLog or H.Log.lines) + 1 end
local function logHas(pattern, since)
    local lines = SIM.hubLog or H.Log.lines
    for i = since or 1, #lines do
        local l = lines[i]
        local text = type(l) == "table" and (l.text or l[2] or l.msg) or tostring(l)
        if type(text) == "string" and string.find(text, pattern) then return text end
    end
    return nil
end
local function allOff()
    for _, k in ipairs({ "Farm/Hit storm", "Farm/Freeze mobs", "Farm/Kill aura", "Farm/Bring mobs", "Farm/Auto farm nearest (any mob)", "Farm/Auto farm by level" }) do
        local e = reg(k)
        if e then pcall(e.obj.Set, false) end
    end
    SIM.run(0.3)
end
local function threadErrors(since)
    local out = {}
    for i = since or 1, #SIM.errors do out[#out + 1] = SIM.errors[i] end
    return out
end

local function section(name) say("\n== " .. name) end

-- ============================================================================ load
section("load")
local errMark = #SIM.errors + 1
SIM.spawnThread(SIM.HUB)
SIM.run(6)
H = SIM.hub
check("hub finished loading", H ~= nil, H and ("v" .. tostring(H.VERSION)) or "SIM.hub not set: the hub stopped before its last line")
if not H then
    for _, e in ipairs(threadErrors(errMark)) do say(e) end
    return results
end
-- every later hub log line is kept here too (the hub keeps only 150)
SIM.hubLog = {}
for _, l in ipairs(H.Log.lines) do SIM.hubLog[#SIM.hubLog + 1] = l end
local logAdd = H.Log.add
H.Log.add = function(kind, msg)
    SIM.hubLog[#SIM.hubLog + 1] = "[" .. tostring(kind) .. "] " .. tostring(msg)
    return logAdd(kind, msg)
end
if os.getenv and os.getenv("RBXSIM_LOG") then for _, l in ipairs(SIM.hubLog) do say("  log  " .. l) end end
local loadErrs = threadErrors(errMark)
check("no thread errors while loading", #loadErrs == 0, #loadErrs > 0 and loadErrs[1]:sub(1, 400) or nil)
local herr = hubErrors()
check("no 'err' lines in the hub log after load", #herr == 0, #herr > 0 and table.concat(herr, " || "):sub(1, 600) or nil)
check("control registry filled", #H.win.Registry > 50, #H.win.Registry .. " controls")
for _, k in ipairs({ "Farm/Hit storm", "Farm/Storm calls per frame", "Farm/Freeze mobs", "Farm/Fast attack", "Farm/Kill aura", "Christmas/Auto open gifts" }) do
    check("control " .. k, reg(k) ~= nil)
end

-- a fresh arena for each combat test
local function arena(n, hp, opts)
    allOff()
    SIM.clearMobs()
    SIM.placePlayer(Vector3.new(0, 10, 0))
    local hum = SIM.char.Humanoid
    hum.Health = hum.MaxHealth
    SIM.equip(SIM.tools.combat)
    for i = 1, n do
        SIM.spawnMob("Bandit", Vector3.new(math.cos(i) * 12, 10, math.sin(i) * 12), hp or 3000, opts)
    end
    SIM.run(0.2)
    SIM.resetStats()
end
local function dps(seconds)
    local d0, k0 = SIM.stats.dmg, SIM.stats.kills
    SIM.run(seconds)
    return (SIM.stats.dmg - d0) / seconds, SIM.stats.kills - k0
end

-- ============================================================================ hit storm
section("hit storm")
SIM.rules.mobsAttack = false
arena(4, 1e6)
SIM.rules.countParts, SIM.rules.maxHitsPerSec = false, nil
local m0 = #SIM.errors + 1
set("Farm/Storm: auto calls", false)
set("Farm/Storm calls per frame", 1)
set("Farm/Hit storm", true)
local rate1 = dps(3)
local calls1 = SIM.stats.hitCalls / 3.1
check("storm sends RegisterHit every frame", calls1 > 50, string.format("%.0f calls/s at 60 fps", calls1))
check("storm sends RegisterAttack before hits", SIM.stats.attackCalls >= SIM.stats.hitCalls * 0.9, SIM.stats.attackCalls .. " attacks, " .. SIM.stats.hitCalls .. " hits")
local last = SIM.lastCall(SIM.netRemotes.hit)
local pairsN = last and type(last.args[2]) == "table" and #last.args[2] or 0
local perMob = {}
for _, pr in ipairs(last and last.args[2] or {}) do perMob[pr[1]] = (perMob[pr[1]] or 0) + 1 end
local desc = {}
for m, n in pairs(perMob) do desc[#desc + 1] = m.Name .. "=" .. n end
check("one RegisterHit holds every body part of all 4 mobs", pairsN == 4 * 12, pairsN .. " pairs (4 mobs x 12 parts): " .. table.concat(desc, " "))
check("hit id is UserId digits 2-4 + 5 chars", last and type(last.args[4]) == "string" and last.args[4]:sub(1, 3) == "234", last and tostring(last.args[4]))
check("keyed twin accepted by the server", SIM.stats.keyedCalls > 10 and SIM.stats.keyedBad == 0, SIM.stats.keyedCalls .. " keyed, " .. SIM.stats.keyedBad .. " rejected")
check("storm deals damage (one hit per mob per call)", rate1 > 0, string.format("%.0f dmg/s", rate1))
local lbl = H.X.stormStatus()
check("storm label reports hitting", lbl:find("hitting") ~= nil, lbl)
set("Farm/Storm calls per frame", 3)
SIM.resetStats()
local rate3 = dps(3)
check("3 calls per frame: about 3x the damage when the server has no limit", rate3 > rate1 * 2.5, string.format("%.0f vs %.0f dmg/s", rate3, rate1))
-- a server that counts every part
SIM.rules.countParts = true
set("Farm/Storm calls per frame", 1)
SIM.resetStats()
local rateParts = dps(2)
check("if the server counts every part, all parts multiply damage", rateParts > rate1 * 10, string.format("%.0f vs %.0f dmg/s", rateParts, rate1))
SIM.rules.countParts = false
-- a server with a hit budget: more calls do nothing, and the hub must not break
SIM.rules.maxHitsPerSec = 30
set("Farm/Storm calls per frame", 6)
SIM.resetStats()
local rateCap = dps(3)
check("with a 30 hits/s server limit, damage stays at the limit", rateCap <= 30 * SIM.rules.dmg * 1.1 and rateCap > 0,
    string.format("%.0f dmg/s, limit %d", rateCap, 30 * SIM.rules.dmg))
SIM.rules.maxHitsPerSec = nil
-- weapon gating
SIM.equip(SIM.tools.gun)
SIM.run(0.2)
SIM.resetStats()
SIM.run(1)
check("no storm hits while holding a gun", SIM.stats.hitCalls == 0, SIM.stats.hitCalls .. " calls")
check("label says to hold a weapon", H.X.stormStatus():find("hold a melee") ~= nil, H.X.stormStatus())
SIM.equip(SIM.tools.katana)
SIM.run(0.5)
check("sword works again", SIM.stats.hitCalls > 10, SIM.stats.hitCalls .. " calls")
-- range
SIM.placePlayer(Vector3.new(500, 10, 500))
SIM.run(0.2)
SIM.resetStats()
SIM.run(1)
check("no storm hits with no mob in range", SIM.stats.hitCalls == 0, H.X.stormStatus())
SIM.placePlayer(Vector3.new(0, 10, 0))
-- kills real mobs
arena(5, 2000)
set("Farm/Storm calls per frame", 2)
set("Farm/Hit storm", true)
local _, kills = dps(4)
check("storm kills a group of 2000 HP mobs", kills >= 5, kills .. " kills in 4 s")
-- turning it off stops it
set("Farm/Hit storm", false)
SIM.resetStats()
SIM.run(1)
check("storm off: no more calls", SIM.stats.hitCalls == 0, SIM.stats.hitCalls .. " calls")
-- auto calls: climbs where more calls do more, stays low where the server has a budget
set("Farm/Storm: auto calls", true)
set("Farm/Storm calls per frame", 6)
arena(4, 1e7)
H.X.storm.level = 1
set("Farm/Hit storm", true)
SIM.run(12)
check("auto calls climbs to 6 when the server has no limit", H.X.storm.level == 6, H.X.stormStatus())
set("Farm/Hit storm", false)
SIM.rules.maxHitsPerSec = 60
arena(4, 1e7)
set("Farm/Hit storm", true)
SIM.run(15)
check("auto calls steps back down under a 60 hits/s budget", H.X.storm.level <= 2, H.X.stormStatus())
set("Farm/Hit storm", false)
check("auto calls level saved to BFHub_storm.json", SIM.fs["BFHub_storm.json"] ~= nil, SIM.fs["BFHub_storm.json"])
set("Farm/Hit storm", true)
check("level kept after switching the storm off and on", H.X.storm.level == H.X.storm.savedLevel, tostring(H.X.storm.level))
set("Farm/Hit storm", false)
SIM.rules.maxHitsPerSec = nil
check("storm toggle raised no thread errors", #threadErrors(m0) == 0, threadErrors(m0)[1])

-- the live seed answer is a string of digits: keyed hits must still go out
SIM.rules.seedAsString = true
arena(3, 1e6)
H.X.key.bad = 0
local kSent = H.X.key.sent
set("Farm/Hit storm", true)
SIM.run(2)
set("Farm/Hit storm", false)
check("keyed hit works when the seed comes back as a string", H.X.key.sent > kSent + 20 and SIM.stats.keyedBad == 0, (H.X.key.sent - kSent) .. " sent, " .. SIM.stats.keyedBad .. " rejected")
SIM.rules.seedAsString = false
-- calls that only report enemies are never learned as hits
do
    local ep = Instance.new("RemoteEvent")
    ep.Name = "RE/EnemyPlaces"
    ep.Parent = game:GetService("ReplicatedStorage").Modules.Net
    local before = H.X.fast.hit
    H.X.fastCapture(ep, "FireServer", table.pack({ SIM.mobs[1].model }))
    check("RE/EnemyPlaces is not learned as a hit call", H.X.fast.hit == before)
    H.X.fastCapture(SIM.keyedRemote, "FireServer", table.pack("coded", 1, SIM.mobs[1].hrp, { { SIM.mobs[1].model, SIM.mobs[1].hrp } }))
    check("the keyed remote is not copied as a hit call", H.X.fast.hit == before)
    ep:Destroy()
end

-- compare with the Auto engine (kill aura) under the same rules
section("storm vs auto engine")
arena(4, 1e6)
set("Farm/Fast attack", true)
set("Farm/Kill aura", true)
SIM.run(8) -- the Auto engine measures and climbs first
SIM.resetStats()
local rateAuto = dps(4)
set("Farm/Kill aura", false)
arena(4, 1e6)
set("Farm/Storm calls per frame", 6)
set("Farm/Hit storm", true)
SIM.run(10) -- auto calls climbs first, like the Auto engine above
SIM.resetStats()
local rateStorm = dps(4)
set("Farm/Hit storm", false)
say(string.format("  info  auto engine (kill aura) %.0f dmg/s, storm auto %.0f dmg/s", rateAuto, rateStorm))
check("storm (auto calls) is at least as fast as the Auto engine", rateStorm >= rateAuto * 0.95, string.format("%.0f vs %.0f", rateStorm, rateAuto))

-- ============================================================================ freeze mobs
section("freeze mobs")
arena(4, 1e6)
SIM.rules.clientOwnable = true
SIM.run(1)
local function moved(secs)
    local start = {}
    for _, st in ipairs(SIM.mobs) do start[st] = st.serverCF.Position end
    SIM.run(secs)
    local mx = 0
    for st, p in pairs(start) do if st.model.Parent then mx = math.max(mx, (st.serverCF.Position - p).Magnitude) end end
    return mx
end
-- out of chase range, so they wander
for i, st in ipairs(SIM.mobs) do
    st.spawn = Vector3.new(60 + i * 10, 10, 0)
    st.wanderT = 0
    st.serverCF = CFrame.new(st.spawn)
    st.hrp.CFrame = st.serverCF
end
local free = moved(2)
check("mobs walk around without freeze", free > 5, string.format("%.1f studs", free))
local m1 = #SIM.errors + 1
set("Farm/Freeze mobs", true)
SIM.run(0.2)
local held = moved(3)
check("frozen mobs stay still (server position)", held < 0.5, string.format("%.2f studs in 3 s", held))
check("freeze label counts the held mobs", H.X.freezeStatus():find("holding 4") ~= nil, H.X.freezeStatus())
check("frozen mob WalkSpeed is 0", SIM.mobs[1].hum.WalkSpeed == 0)
-- server-owned mobs cannot be held and are reported
SIM.clearMobs()
SIM.spawnMob("Bandit", Vector3.new(10, 10, 0), 1e6, { ownable = false })
SIM.spawnMob("Bandit", Vector3.new(-10, 10, 0), 1e6, { ownable = true })
SIM.run(0.5)
check("a server-simulated mob is reported, not counted as held", H.X.freezeStatus():find("holding 1") and H.X.freezeStatus():find("1 near you"), H.X.freezeStatus())
-- release
local ownedMob = SIM.mobs[2]
set("Farm/Freeze mobs", false)
SIM.run(0.2)
check("freeze off gives the WalkSpeed back", ownedMob.hum.WalkSpeed == 16, tostring(ownedMob.hum.WalkSpeed))
check("freeze raised no thread errors", #threadErrors(m1) == 0, threadErrors(m1)[1])
-- freeze + storm together kill a pack
arena(6, 3000)
set("Farm/Freeze mobs", true)
set("Farm/Hit storm", true)
local _, k2 = dps(5)
check("storm + freeze kill a pack of 6", k2 >= 6, k2 .. " kills in 5 s")
allOff()

-- ============================================================================ One Click
section("one click")
arena(3, 3000)
local m2 = #SIM.errors + 1
local okTap = H.X.oc and type(H.X.oc.tapMax) == "function"
check("One Click 'Auto farm to max' reachable", okTap)
if okTap then
    local bringBefore, allBefore = H.State.bring, H.State.bringAll
    SIM.spawnThread(H.X.oc.tapMax)
    SIM.run(3)
    check("One Click turned the hit storm on", H.State.storm == true)
    check("One Click turned freeze mobs on", H.State.freezeMobs == true)
    check("One Click: every kind of mob is pulled in and hit (\"multi everything\")", H.State.bringAll == true and H.State.fastMulti == 20 and H.State.stormRange >= 60,
        string.format("bring all %s, multi %s, storm range %s", tostring(H.State.bringAll), tostring(H.State.fastMulti), tostring(H.State.stormRange)))
    SIM.spawnThread(H.X.oc.tapMax)
    SIM.run(1)
    check("second tap: freeze off", H.State.freezeMobs == false)
    check("second tap: storm stays on like kill aura", H.State.storm == true)
    check("second tap: Bring and Bring every kind are back to what they were before the start", H.State.bringAll == allBefore and H.State.bring == bringBefore,
        string.format("before %s/%s, now %s/%s", tostring(bringBefore), tostring(allBefore), tostring(H.State.bring), tostring(H.State.bringAll)))
end
check("One Click raised no thread errors", #threadErrors(m2) == 0, threadErrors(m2)[1])
allOff()

-- ============================================================================ Christmas
if SIM.christmasTests then SIM.christmasTests(H, reg, set, check, arena, threadErrors, logHas, logMark) end

if SIM.travelTests then SIM.travelTests(H, reg, set, check, arena, threadErrors) end

if SIM.featureTests then SIM.featureTests(H, reg, set, check, arena, threadErrors) end

-- 9.2h: area test files rbxsim/t_<area>.luau add { name = ..., fn = function(H, reg, set, check, arena, threadErrors) } here
for _, t in ipairs(SIM.extraTests or {}) do
    SIM.realPrint("\n== " .. tostring(t.name))
    local m0 = #SIM.errors + 1
    local ok, err = pcall(t.fn, H, reg, set, check, arena, threadErrors)
    check(tostring(t.name) .. ": test file ran to its end", ok, ok and nil or tostring(err))
    check(tostring(t.name) .. ": no thread errors", #threadErrors(m0) == 0, threadErrors(m0)[1])
end

-- God mode = hit storm
section("god mode")
arena(3, 1e6)
H.X.god.rate = nil -- fresh pace, as after a new start
set("Farm/Hit speed", "God mode")
SIM.run(0.5)
check("God mode turns the hit storm on at 6 calls max", H.State.storm == true and H.State.stormCalls == 6, H.X.stormStatus())
SIM.resetStats()
local since = SIM.now
SIM.run(1)
local shapes = {}
for _, c in ipairs(SIM.calls) do
    if c.remote == SIM.netRemotes.hit and c.t >= since then shapes[c.args.n] = (shapes[c.args.n] or 0) + 1 end
end
local beats = shapes[2] or 0
check("God mode sends vihieufarm part 1 hits (head, list) on its beat", beats >= 8 and beats <= 21, beats .. " beats in 1 s (start pace 10, slider 20)")
check("God mode sends vihieufarm part 3 hits: one per mob per beat", (shapes[5] or 0) == beats * 3, tostring(shapes[5]) .. " calls for 3 mobs")
check("God mode sends one storm hit per beat", (shapes[4] or 0) == beats, tostring(shapes[4]) .. " calls")
local godDps = SIM.stats.dmg
say(string.format("  info  God mode damage in 1 s (3 mobs, no server limit): %.0f; %s", godDps, H.X.stormStatus()))
set("Farm/Hit speed", "Normal")
SIM.run(0.5)
check("leaving God mode turns the storm off", H.State.storm == false)
SIM.resetStats()
SIM.run(1)
check("after God mode no hit calls remain", SIM.stats.hitCalls == 0, SIM.stats.hitCalls .. " calls")
allOff()

-- ============================================================================ unload
section("unload")
set("Farm/Hit storm", true)
set("Farm/Freeze mobs", true)
SIM.run(0.5)
local m3 = #SIM.errors + 1
H.unload()
SIM.run(0.5)
SIM.resetStats()
SIM.run(1)
check("unload stops every hit", SIM.stats.hitCalls == 0, SIM.stats.hitCalls .. " calls")
check("unload disconnects storm and freeze", H.X.storm.conn == nil and H.X.frz.conn == nil)
check("unload raised no thread errors", #threadErrors(m3) == 0, threadErrors(m3)[1])

-- ============================================================================ summary
local errs = hubErrors(1)
say(string.format("\nhub log: %d lines, %d of them [err]", #SIM.hubLog, #errs))
for i = 1, math.min(#SIM.hubLog, 80) do say("  log  " .. SIM.hubLog[i]) end
check("no [err] lines in the hub log over the whole run", #errs == 0, #errs .. " lines")
local pass, fail = 0, 0
for _, r in ipairs(results) do if r.ok then pass = pass + 1 else fail = fail + 1 end end
say(string.format("\n%d passed, %d failed, %d hub thread errors in total, sim time %.1f s", pass, fail, #SIM.errors, SIM.now))
if fail > 0 then
    say("failed:")
    for _, r in ipairs(results) do if not r.ok then say("  - " .. r.name .. (r.detail and (": " .. r.detail) or "")) end end
end
if #SIM.errors > 0 then
    say("first thread error:\n" .. SIM.errors[1]:sub(1, 1200))
end
SIM.exitCode = fail > 0 and 1 or 0
