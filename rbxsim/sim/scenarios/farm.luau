-- Auto farm by level for a few virtual minutes; prints a timeline of what the farm and the fake server saw.
local Sim, phase = ...
local opt = Sim.options
if phase == "setup" then
    local cfg = Sim.world.cfg
    cfg.level = tonumber(opt.level or "10")
    if opt.pull then cfg.pullWorks = opt.pull == "1" end
    if opt.keyed then cfg.keyedHits = opt.keyed == "1" cfg.netHits = opt.keyed ~= "1" end
    if opt.nethits then cfg.netHits = opt.nethits == "1" end
    if opt.near then cfg.questNear = tonumber(opt.near) end
    if opt.snap then cfg.snapBackSpeed = tonumber(opt.snap) end
    if opt.dmg then cfg.mobDamage = tonumber(opt.dmg) end
    if opt.others then cfg.otherPlayers = tonumber(opt.others) end
    return
end
Sim.loadModule("report.luau", Sim)
local W = Sim.world
local fmt = string.format
local path = opt.hub or "../BrandzHub9.lua"
local src = __host.readfile(path)
Sim.hubSource = src
local patched, n = string.gsub(src, "\nGENV%.BFHub = {", "\nGENV.__BZ_TEST = { win = win, State = State, Log = Log, X = X, Farm = Farm, QuestDB = QuestDB, UI = UI }\nGENV.BFHub = {", 1)
assert(n == 1, "test hook not applied")
Sim.execute(patched, "@" .. (string.match(path, "[^/]+$") or "hub.lua"))
local hub = Sim.genv.__BZ_TEST
Sim.hub = hub
Sim.run(4)
local logAll = {}
do
    local add = hub.Log.add
    hub.Log.add = function(kind, msg)
        logAll[#logAll + 1] = fmt("%7.1f [%s] %s", Sim.now, tostring(kind), tostring(msg))
        return add(kind, msg)
    end
end
local toasts = {}
do
    local nfy = hub.win.Notify
    hub.win.Notify = function(title, text, kind)
        toasts[#toasts + 1] = fmt("%7.1f <%s> %s: %s", Sim.now, tostring(kind), tostring(title), tostring(text))
        return nfy(title, text, kind)
    end
end
local function reg(key)
    for _, e in ipairs(hub.win.Registry) do if e.key == key then return e.obj end end
    error("no control " .. key)
end
for kv in string.gmatch(opt.set or "", "[^;]+") do
    local k, v = string.match(kv, "^(.-)=(.*)$")
    local o = reg(k)
    if v == "true" then v = true elseif v == "false" then v = false elseif tonumber(v) then v = tonumber(v) end
    o.Set(v)
    print("set " .. k .. " = " .. tostring(v))
end
local mode = opt.mode or "level"
local toggleKey = ({ level = "Farm/Auto farm by level", any = "Farm/Auto farm nearest (any mob)", mob = "Farm/Auto farm selected mob" })[mode]
reg(toggleKey).Set(true)
local total = tonumber(opt.secs or "300")
local step = tonumber(opt.every or "15")
local lastKills, lastHits = 0, 0
local data = W.data
local function lvl() return Sim.getProp(data.level, "Value") end
local startLevel = lvl()
print(fmt("start: level %d, beli %d, mode %s, %ds virtual", startLevel, Sim.getProp(data.beli, "Value"), mode, total))
print("   t  lvl  kills hits(net/click/keyed) swings regAtk rej far thr  snap deaths  quest                       fast        status")
local deaths = 0
local prevDied = Sim.onHumanoidDied
local t0 = Sim.now
while Sim.now - t0 < total do
    Sim.run(step)
    local char = W.character
    local hrp = char and Sim.findChild(char, "HumanoidRootPart")
    local q = W.quest
    local hb = W.hitsBy or {}
    local fast = hub.X.fast or {}
    print(fmt("%4.0f %4d %6d %5d(%d/%d/%d) %6d %6d %3d %3d %3d %5d %6d  %-27s %-11s %s",
        Sim.now - t0, lvl(), W.kills, W.hits or 0, hb.net or 0, hb.click or 0, hb.keyed or 0, W.swings or 0, W.attacksRegistered or 0,
        W.rejectedHits or 0, W.farHits or 0, W.throttledHits or 0, W.snapBacks or 0, W.deaths or 0,
        q and fmt("%s %d/%d", q.mob, q.done, q.count) or "-", tostring(fast.phase) .. "/" .. tostring(fast.method),
        tostring(hub.Farm.status)))
end
print("")
print(fmt("== result: level %d -> %d, kills %d, quests done %d, level ups %d, beli %d, snap-backs %d, deaths %d",
    startLevel, lvl(), W.kills, W.questsDone or 0, W.levelUps or 0, Sim.getProp(data.beli, "Value"), W.snapBacks or 0, W.deaths or 0))
local byName = {}
for k, v in pairs(W.killsByName) do byName[#byName + 1] = k .. "=" .. v end
table.sort(byName)
print("   kills by mob: " .. table.concat(byName, " "))
local cl = {}
for _, c in ipairs(W.commLog) do
    local a = {}
    for i, v in ipairs(c.args) do a[i] = tostring(v) end
    cl[#cl + 1] = fmt("%7.1f %s(%s)", c.t, c.cmd, table.concat(a, ", "))
end
print(fmt("== CommF_ calls: %d (last 25)", #cl))
for i = math.max(1, #cl - 24), #cl do print("   " .. cl[i]) end
print(fmt("== hub log (%d lines, last %s)", #logAll, opt.loglines or "60"))
for i = math.max(1, #logAll - tonumber(opt.loglines or "60") + 1), #logAll do print("  " .. logAll[i]) end
print(fmt("== toasts (%d, last 30)", #toasts))
for i = math.max(1, #toasts - 29), #toasts do print("  " .. toasts[i]) end
local rc = {}
for k, v in pairs(Sim.remoteCounts) do rc[#rc + 1] = { k = k, v = v } end
table.sort(rc, function(a, b) return a.v > b.v end)
print("== remote calls by remote")
for _, e in ipairs(rc) do print(fmt("  %6d  %s", e.v, e.k)) end
local shown, want = 0, opt.showcalls
if want then
    print("== last calls matching '" .. want .. "'")
    for i = #Sim.remoteCalls, 1, -1 do
        local c = Sim.remoteCalls[i]
        if string.find(c.key, want, 1, true) then
            print(fmt("  %7.2f %s (%s)", c.t, c.key, string.sub(c.args, 1, 200)))
            shown += 1
            if shown >= 12 then break end
        end
    end
end
Sim.report.errors(40)
Sim.report.notes()
