--!nocheck
-- Fake Blox Fruits server. Every rule here is an ASSUMPTION used to test the hub, not a fact about the game.
-- Tests change WORLD.cfg before WORLD.build(...) to describe how the server behaves.

WORLD = {}
local W = WORLD
local M = MOCK
local P = M.P
local V = Vector3.new

local function g(name, default)
    local v = getfenv(0)[name]
    if v == nil then return default end
    return v
end

W.cfg = {
    sreach = g("SREACH", 60),        -- server counts my hits up to this distance (my root to mob root)
    mreach = g("MREACH", 0),         -- mobs hurt me up to this distance (0 = mobs never attack)
    mdps = g("MDPS", 12),            -- damage per second per mob in reach
    pull = g("PULL", "works"),       -- 'works' = pulled mobs really move on the server, 'ignored' = only on my screen
    mode = g("MODE", "net"),         -- 'net' every valid hit call counts | 'token' only calls with a fresh game token | 'only_m1' only my own swings
    hitDmg = g("HITDMG", 5),         -- damage per accepted hit per target
    rate = g("RATE", 8),             -- accepted hits per second per target
    maxTargets = g("MAXTARGETS", 8), -- targets per hit call
    swingCd = g("SWINGCD", 0.3),     -- server cooldown of the normal swing
    swingReach = g("SWINGREACH", 6), -- the game's own swing hits enemies this close
    slowLimit = g("SLOWLIMIT", nil), -- calls per second above which the server ignores all hits for 1 s
    hiccup = g("HICCUP", false),     -- nothing counts for 5 s every 25 s
    shield = g("SHIELD", 0),         -- new mobs cannot be hurt for this many seconds
    hangEvery = g("HANGEVERY", 0),   -- every Nth CommF_ call never answers
    stream = g("STREAM", 0),         -- mobs farther than this are not loaded on the client (0 = all loaded)
    respawn = g("RESPAWN", 5),       -- mob respawn time
    playerHP = g("PLAYERHP", 5000),
    regen = g("REGEN", 0.01),        -- share of max HP regained per second
    level = g("LEVEL", 1),
    team = g("TEAM", "Pirates"),
    remoteQuest = g("REMOTEQUEST", false), -- StartQuest works from anywhere
    questReach = 20,
    questHold = g("QUESTHOLD", 0),   -- seconds you must stand at the giver before it answers
    callLimit = g("CALLLIMIT", 0),   -- more CommF_ calls than this in 10 s block CommF_ for 30 s
    deathEvery = g("DEATHEVERY", 0), -- the player dies every N seconds
    maxSpeed = g("MAXSPEED", 0),     -- moving faster than this snaps the player back (0 = never)
    giftReach = g("GIFTREACH", 12),
    giftKind = g("KIND", "clean"),   -- 'clean' box vanishes | 'messy' box stays, enemies late in another folder | 'silent' only Candy
    lvNames = g("LVNAMES", false),   -- mob names carry " [Lv. N]"
    place = g("PLACE", 4442272183),
    -- 'key' mode follows the public script vihieufarm (an assumption, not the real server): a hit counts only with the twin call
    -- on the remote that has an "Id" attribute, its name xor-coded with the server time digit and bxor(Id + 909090, seed * 2)
    keyRemotes = g("KEYREMOTES", nil), -- the keyed remotes exist (default: only in 'key' mode)
    seedMode = g("SEEDMODE", "changing"), -- 'changing' = a new seed per call, 'constant' = the same seed all the time
    spamPenalty = g("SPAMPENALTY", 0.35), -- a call on an empty per-target bucket drains it by this much (0 = extra calls are only ignored)
    mobHp = g("MOBHP", nil),          -- hp of the plain-world Bandits (100)
    clickTool = g("CLICKTOOL", false), -- the weapon has a LeftClickRemote that hurts the enemy it points at (counts in every mode)
}
local cfg = W.cfg
W.mobs, W.mobOf, W.camps, W.quests, W.givers, W.gifts, W.giftOf = {}, {}, {}, {}, {}, {}, {}
W.kills, W.killsBy, W.deaths, W.questsDone, W.dmg, W.calls = 0, {}, 0, 0, 0, { commf = 0 }
W.log = {}
W.active = nil -- active quest { def=, progress= }
W.candy = 0
W.snapbacks = 0
W.travel = nil

local ws = M.workspace
local RS = M.ReplicatedStorage
local function folder(name, parent) return M.inst("Folder", name, parent) end

-- ---------------------------------------------------------------------------
-- static map
-- ---------------------------------------------------------------------------
function W.buildMap()
    P[M.game].props.PlaceId = cfg.place
    W.enemies = folder("Enemies", ws)
    W.npcs = folder("NPCs", ws)
    W.chars = folder("Characters", ws)
    W.map = folder("Map", ws)
    W.origin = folder("_WorldOrigin", ws)
    W.locations = folder("Locations", W.origin)
    W.spawns = folder("EnemySpawns", W.origin)
    W.boats = folder("Boats", ws)
    local remotes = folder("Remotes", RS)
    W.commf = M.inst("RemoteFunction", "CommF_", remotes)
    W.commE = M.inst("RemoteEvent", "CommE", remotes)
    W.redeem = M.inst("RemoteFunction", "Redeem", remotes)
    W.r712 = M.inst("RemoteEvent", "712", remotes)
    local mods = folder("Modules", RS)
    local net = folder("Net", mods)
    W.regAttack = M.inst("RemoteEvent", "RE/RegisterAttack", net)
    W.regHit = M.inst("RemoteEvent", "RE/RegisterHit", net)
    if cfg.keyRemotes or (cfg.keyRemotes == nil and cfg.mode == "key") then
        local util = folder("Util", RS)
        W.keyRemote = M.inst("RemoteEvent", "Kq9x", util)
        W.keyRemote:SetAttribute("Id", 4821)
        W.seedRF = M.inst("RemoteFunction", "seed", net)
    end
    local teams = M.services.Teams
    W.teamPirates = M.inst("Team", "Pirates", teams)
    W.teamMarines = M.inst("Team", "Marines", teams)
    W.spawnPos = V(0, 10, 0)
    W.island("Spawn Island", V(0, 0, 0))
end
function W.island(name, pos)
    return M.part(name, W.locations, pos, V(200, 2, 200))
end

-- ---------------------------------------------------------------------------
-- the player
-- ---------------------------------------------------------------------------
function W.makePlayer(name)
    local plr = M.newInstance("Player")
    P[plr].props.Name = name or "TestUser"
    P[plr].props.DisplayName = name or "TestUser"
    P[plr].props.UserId = 424242
    plr.Parent = M.Players
    P[M.Players].props.LocalPlayer = plr
    W.player = plr
    local data = folder("Data", plr)
    W.data = data
    M.inst("IntValue", "Level", data, { Value = cfg.level })
    M.inst("IntValue", "Points", data, { Value = 0 })
    M.inst("IntValue", "Beli", data, { Value = 1000 })
    M.inst("IntValue", "Fragments", data, { Value = 0 })
    M.inst("IntValue", "Exp", data, { Value = 0 })
    M.inst("StringValue", "Race", data, { Value = "Human" })
    M.inst("StringValue", "DevilFruit", data, { Value = "" })
    W.candyValue = M.inst("IntValue", "Candy", data, { Value = 0 })
    W.level = cfg.level
    local stats = folder("Stats", data)
    for _, s in ipairs({ "Melee", "Defense", "Sword", "Gun", "Demon Fruit" }) do
        local f = folder(s, stats)
        M.inst("IntValue", "Level", f, { Value = 1 })
    end
    W.backpack = M.inst("Backpack", "Backpack", plr)
    W.pgui = M.inst("PlayerGui", "PlayerGui", plr)
    M.inst("PlayerScripts", "PlayerScripts", plr)
    -- the game's own HUD: no Main.Quest on this build (measured), the quest text sits somewhere else
    W.mainGui = M.inst("ScreenGui", "Main", W.pgui)
    W.questBox = M.inst("Frame", "QuestBox", W.mainGui, { Visible = false, Size = UDim2.fromOffset(300, 60) })
    local container = M.inst("Frame", "Container", W.questBox, { Size = UDim2.fromScale(1, 1) })
    W.questTitle = M.inst("TextLabel", "QuestTitle", container, { Text = "", Size = UDim2.fromScale(1, 0.5) })
    W.xpBar = M.inst("TextLabel", "XPText", W.mainGui, { Text = "", Size = UDim2.fromOffset(200, 20) })
    P[plr].props.Team = cfg.team == "Marines" and W.teamMarines or (cfg.team and W.teamPirates or nil)
    W.spawnChar()
    return plr
end
function W.tool(name, tip)
    if cfg.clickTool then
        local t = W.toolRaw(name, tip)
        W.clickRemote = M.inst("RemoteEvent", "LeftClickRemote", t)
        return t
    end
    return W.toolRaw(name, tip)
end
function W.toolRaw(name, tip)
    local t = M.inst("Tool", name, nil, { ToolTip = tip })
    M.part("Handle", t, V(0, 0, 0), V(1, 1, 1))
    t.Parent = W.backpack
    return t
end
function W.spawnChar()
    local plr = W.player
    local char = M.rig(P[plr].props.Name, nil, W.spawnPos, cfg.playerHP)
    W.char, W.root, W.hum = char, char.HumanoidRootPart, char.Humanoid
    W.hum.WalkSpeed = 16
    char.Parent = W.chars
    P[plr].props.Character = char
    W.lastRootPos = W.root.Position
    if #W.backpack:GetChildren() == 0 and not W.noTools then W.tool("Combat", "Melee") end
    M.signal(plr, "CharacterAdded"):Fire(char)
end
function W.alive()
    return W.char and W.char.Parent and W.hum and W.hum.Health > 0
end
function W.dieSoon()
    if W.dying then return end
    W.dying = true
    W.deaths = W.deaths + 1
    task.delay(1, function()
        if W.char then W.char:Destroy() end
        P[W.player].props.Character = nil
        task.delay(4, function()
            W.dying = false
            W.spawnChar()
        end)
    end)
end

-- ---------------------------------------------------------------------------
-- mobs
-- ---------------------------------------------------------------------------
function W.addCamp(c)
    c.count = c.count or 5
    c.hp = c.hp or 100
    c.radius = c.radius or 15
    c.level = c.level or 1
    c.alive = 0
    W.camps[#W.camps + 1] = c
    if c.spawnPoint ~= false then M.part(c.mob, W.spawns, c.pos, V(1, 1, 1)).Transparency = 1 end
    for k = 1, c.count do W.spawnMob(c, k) end
    return c
end
function W.spawnMob(c, k)
    local ang = (k or math.random(1, 100)) * 2.4
    local pos = c.pos + V(math.cos(ang) * c.radius, 3, math.sin(ang) * c.radius)
    local name = cfg.lvNames and (c.mob .. " [Lv. " .. c.level .. "]") or c.mob
    local m = M.rig(name, nil, pos, c.hp)
    local mob = { model = m, camp = c, srv = pos, home = pos, born = M.t, bucket = 1, hits = 0, byPlayer = false, root = m.HumanoidRootPart, hum = m.Humanoid }
    W.mobs[#W.mobs + 1] = mob
    W.mobOf[m] = mob
    c.alive = c.alive + 1
    m.Parent = c.folder or W.enemies
    mob.shown = true
    mob.hum.Died:Connect(function() W.mobDied(mob) end)
    return mob
end
function W.mobDied(mob)
    if mob.dead then return end
    mob.dead = true
    local c = mob.camp
    c.alive = c.alive - 1
    if mob.byPlayer then
        W.kills = W.kills + 1
        local base = c.mob
        W.killsBy[base] = (W.killsBy[base] or 0) + 1
        if c.onKill then c.onKill(mob) end
        W.questProgress(base)
        W.addXp(c.xp or 0.02)
    end
    task.delay(0.3, function() if mob.model.Parent ~= nil or mob.hiddenParent then mob.model:Destroy() end end)
    if c.respawn ~= false then
        task.delay(c.respawnTime or cfg.respawn, function()
            if not W.stopped then W.spawnMob(c) end
        end)
    end
end
function W.liveMobs()
    local out = {}
    for _, mob in ipairs(W.mobs) do if not mob.dead then out[#out + 1] = mob end end
    return out
end
-- the client moved a part: a mob root moved by the hub is a "pull"
M.onMove = function(part, old, new)
    if part == W.root then return end
    local m = P[part].parent
    local mob = m and W.mobOf[m]
    if mob and part == mob.root and not mob.serverMoving then
        W.pulls = (W.pulls or 0) + 1
        if cfg.pull == "works" then mob.srv = new.Position end
    end
end
local function serverPlace(mob, pos)
    mob.srv = pos
    mob.serverMoving = true
    M.placeRig(mob.model, CFrame.new(pos))
    mob.serverMoving = false
end

-- ---------------------------------------------------------------------------
-- quests
-- ---------------------------------------------------------------------------
function W.addQuest(q)
    q.count = q.count or 5
    q.req = q.req or 0
    q.gain = q.gain or 2
    W.quests[#W.quests + 1] = q
    if q.giver and q.npc ~= false then
        local n = M.rig(q.npcName or ("Quest Giver " .. #W.quests), W.npcs, q.giver, 100)
        W.givers[#W.givers + 1] = n
    end
    return q
end
function W.publishQuests(withGuide)
    local data = {}
    for _, q in ipairs(W.quests) do
        data[q.quest] = data[q.quest] or {}
        data[q.quest][q.index] = { Name = q.mob .. "s", LevelReq = q.req, Task = { [q.mob] = q.count }, Experience = 1000, Beli = 100 }
    end
    W.questModule = M.inst("ModuleScript", "Quests", RS)
    P[W.questModule].module = data
    if withGuide then
        local list = {}
        for _, q in ipairs(W.quests) do
            if q.giver and not list[q.quest] then
                list[q.quest] = true
            end
        end
        local npcList = {}
        local seen = {}
        for _, q in ipairs(W.quests) do
            if q.giver and not seen[q.quest] then
                seen[q.quest] = true
                local levels = {}
                for _, o in ipairs(W.quests) do if o.quest == q.quest then levels[#levels + 1] = o.req end end
                npcList[CFrame.new(q.giver)] = { Levels = levels, InternalQuestName = q.quest, NPCName = "Quest Giver" }
            end
        end
        local gm = M.inst("ModuleScript", "GuideModule", RS)
        P[gm].module = { Data = { NPCList = npcList } }
    end
end
function W.findQuest(name, idx)
    for _, q in ipairs(W.quests) do
        if q.quest == name and q.index == idx then return q end
    end
    return nil
end
function W.showQuest()
    local a = W.active
    if not a then
        W.questBox.Visible = false
        return
    end
    W.questBox.Visible = true
    W.questTitle.Text = string.format("Defeat %d %ss (%d/%d)", a.def.count, a.def.mob, a.progress, a.def.count)
end
function W.questProgress(mobName)
    local a = W.active
    if not a or a.def.mob ~= mobName then return end
    a.progress = a.progress + 1
    if a.progress >= a.def.count then
        W.questsDone = W.questsDone + 1
        W.active = nil
        W.addXp(a.def.gain)
        if a.def.onDone then a.def.onDone() end
    end
    W.showQuest()
end
function W.addXp(levels)
    W.level = math.min(W.level + levels, W.maxLevel or 2800)
    local lv = W.data.Level
    local newLv = math.floor(W.level)
    if newLv > lv.Value then
        W.data.Points.Value = W.data.Points.Value + (newLv - lv.Value) * 3
        lv.Value = newLv
    end
    if W.level >= 2800 then W.xpBar.Text = "Secret Levels Available!" end
end
function W.dist(a, b) return (a - b).Magnitude end

-- ---------------------------------------------------------------------------
-- server: CommF_ and friends
-- ---------------------------------------------------------------------------
W.commLog = {}
local function commf(entry, cmd, ...)
    local args = { ... }
    W.calls.commf = W.calls.commf + 1
    W.commLog[#W.commLog + 1] = { t = M.t, cmd = cmd, a = args[1], b = args[2] }
    if cfg.hangEvery > 0 and W.calls.commf % cfg.hangEvery == 0 then return M.HANG end
    if cfg.callLimit > 0 then
        W.recent = W.recent or {}
        local keep = {}
        for _, t in ipairs(W.recent) do if M.t - t < 10 then keep[#keep + 1] = t end end
        keep[#keep + 1] = M.t
        W.recent = keep
        if #keep > cfg.callLimit then W.blockedUntil = M.t + 30 end
        if M.t < (W.blockedUntil or 0) then return "Slow down" end
    end
    if cmd == "StartQuest" then
        local q = W.findQuest(args[1], args[2])
        if not q then return 0 end
        if W.level < q.req then return 0 end
        if W.active then return 2 end
        if not cfg.remoteQuest and not q.anywhere then
            if not (W.alive() and q.giver and W.dist(W.root.Position, q.giver) <= cfg.questReach) then return 3 end
            -- tease: the server sees you next to the giver only after you stood there for a moment
            if cfg.questHold > 0 and M.t - (W.nearGiverT or M.t) < cfg.questHold then return 3 end
        end
        if q.refuse then return 3 end
        W.active = { def = q, progress = 0 }
        W.showQuest()
        W.questsTaken = (W.questsTaken or 0) + 1
        return 1
    elseif cmd == "AbandonQuest" then
        W.active = nil
        W.showQuest()
        return true
    elseif cmd == "AddPoint" then
        local n = math.min(args[2] or 1, W.data.Points.Value)
        W.data.Points.Value = W.data.Points.Value - n
        local st = W.data.Stats:FindFirstChild(args[1])
        if st then st.Level.Value = st.Level.Value + n end
        return n
    elseif cmd == "Buso" then
        if W.char and not W.char:FindFirstChild("HasBuso") then M.inst("Folder", "HasBuso", W.char) end
        return true
    elseif cmd == "SetTeam" then
        P[W.player].props.Team = args[1] == "Marines" and W.teamMarines or W.teamPirates
        return true
    elseif cmd == "TravelMain" or cmd == "TravelDressrosa" or cmd == "TravelZou" then
        W.travel = cmd
        if W.onTravel then W.onTravel(cmd) end
        return nil
    end
    if W.onCommand then return W.onCommand(cmd, ...) end
    return nil
end
W.seeds = {}
function W.issueSeed()
    local s = cfg.seedMode == "constant" and 31337 or math.random(1, 99999)
    W.seeds[s] = M.t
    W.seedCalls = (W.seedCalls or 0) + 1
    return s
end
function W.keyOf(id, seed) return bit32.bxor(id + 909090, seed * 2) end
function W.codedName(t)
    local key = math.floor((M.epoch + t) / 10 % 10) + 1
    return (string.gsub("RE/RegisterHit", ".", function(c) return string.char(bit32.bxor(string.byte(c), key)) end))
end
M.onInvoke = function(remote, entry, ...)
    if remote == W.commf then return commf(entry, ...) end
    if remote == W.seedRF then return W.issueSeed() end
    if remote == W.redeem then
        local code = ...
        W.codes = W.codes or {}
        W.codes[#W.codes + 1] = code
        return (W.codeAnswer and W.codeAnswer(code)) or "Successfully redeemed!"
    end
    return nil
end

-- ---------------------------------------------------------------------------
-- server: hits
-- ---------------------------------------------------------------------------
W.lastAttack = -1e9
W.callTimes = {}
W.tokens = {}
W.dmgLog = {} -- { t, dmg, dist }
local function hiccupNow() return cfg.hiccup and (M.t % 25) < 5 end
local function hurtMob(mob, dmg)
    if mob.dead or not W.alive() then return false end
    if cfg.shield > 0 and M.t - mob.born < cfg.shield then return false end
    local d = W.dist(W.root.Position, mob.srv)
    if d > cfg.sreach then return false end
    -- per-target rate: a bucket that refills `rate` per second; calls on an empty bucket drain it further
    local now = M.t
    mob.bucket = math.min((mob.bucket or 1) + (now - (mob.bucketT or now)) * cfg.rate, math.max(1, cfg.rate * 0.25))
    mob.bucketT = now
    if mob.bucket < 1 then
        mob.bucket = mob.bucket - cfg.spamPenalty
        return false
    end
    mob.bucket = mob.bucket - 1
    mob.byPlayer = true
    mob.hum.Health = mob.hum.Health - dmg
    W.dmg = W.dmg + dmg
    W.dmgLog[#W.dmgLog + 1] = { t = now, dmg = dmg, dist = d }
    if #W.dmgLog > 20000 then table.remove(W.dmgLog, 1) end
    return true
end
local function hurtGift(gift, dmg)
    if gift.opened and W.alive() and W.dist(W.root.Position, gift.pos) <= cfg.giftReach then gift.wasted = (gift.wasted or 0) + 1 end
    if gift.opened or not W.alive() then return false end
    if getfenv(0).GIFTDEBUG then print(string.format("t=%.2f gift %s hit, dist %.1f", M.t, tostring(gift.pos), W.dist(W.root.Position, gift.pos))) end
    if W.dist(W.root.Position, gift.pos) > cfg.giftReach then return false end
    gift.hp = gift.hp - dmg
    gift.hits = (gift.hits or 0) + 1
    if gift.hp <= 0 then W.openGift(gift) end
    return true
end
function W.processHit(entry, part, list, token)
    if cfg.mode == "only_m1" and not entry.byGame then return end
    if cfg.mode == "key" and not entry.keyed then return end
    if cfg.mode == "token" then
        local issued = type(token) == "string" and W.tokens[token]
        if not issued or M.t - issued > 1.5 then return end
    end
    if hiccupNow() then return end
    if getfenv(0).GIFTDEBUG then print(string.format("t=%.2f hit call, since attack %.2f, byGame %s", M.t, M.t - W.lastAttack, tostring(entry.byGame))) end
    if M.t < (W.slowUntil or 0) then return end
    if cfg.slowLimit then
        local keep = {}
        for _, t in ipairs(W.callTimes) do if M.t - t < 1 then keep[#keep + 1] = t end end
        keep[#keep + 1] = M.t
        W.callTimes = keep
        if #keep > cfg.slowLimit then
            W.slowUntil = M.t + 1
            return
        end
    end
    if M.t - W.lastAttack > 0.6 then return end
    if type(list) ~= "table" then return end
    local n = 0
    for _, pair in ipairs(list) do
        n = n + 1
        if n > cfg.maxTargets then break end
        local model = type(pair) == "table" and pair[1] or nil
        local mob = model and W.mobOf[model]
        if mob then
            hurtMob(mob, cfg.hitDmg)
        else
            local gift = model and W.giftOf[model] or (type(pair) == "table" and pair[2] and W.giftOf[pair[2]])
            if gift then hurtGift(gift, cfg.hitDmg) end
        end
    end
end
M.onFire = function(remote, entry, ...)
    if remote == W.regAttack then
        W.lastAttack = M.t
        W.attackCalls = (W.attackCalls or 0) + 1
        return
    end
    if remote == W.regHit then
        W.hitCalls = (W.hitCalls or 0) + 1
        if entry.byGame then W.gameHitCalls = (W.gameHitCalls or 0) + 1 end
        local part, list, token = ...
        W.processHit(entry, part, list, token)
        return
    end
    if W.keyRemote and remote == W.keyRemote then
        W.keyCalls = (W.keyCalls or 0) + 1
        local coded, k, head, list = ...
        local okName = coded == W.codedName(M.t) or coded == W.codedName(M.t - 10)
        local okKey = false
        for s, t in pairs(W.seeds) do
            if M.t - t > 3 then W.seeds[s] = nil elseif k == W.keyOf(4821, s) then okKey = true end
        end
        if cfg.seedMode == "constant" and k == W.keyOf(4821, 31337) then okKey = true end
        if okName and okKey then
            W.keyGood = (W.keyGood or 0) + 1
            W.processHit({ keyed = true, byGame = entry.byGame }, head, list)
        else
            W.keyBad = (W.keyBad or 0) + 1
        end
        return
    end
    if W.clickRemote and remote == W.clickRemote then
        local dir = ...
        W.clickCalls = (W.clickCalls or 0) + 1
        if not (W.alive() and W.clickRemote.Parent and W.clickRemote.Parent.Parent == W.char) or typeof(dir) ~= "Vector3" then return end
        if hiccupNow() then return end
        local me, best, bestD = W.root.Position, nil, 15
        for _, mob in ipairs(W.mobs) do
            if not mob.dead then
                local d = W.dist(me, mob.srv)
                if d < bestD and d > 0 and dir:Dot((mob.srv - me).Unit) > 0.9 then best, bestD = mob, d end
            end
        end
        if best then hurtMob(best, cfg.hitDmg) end
        return
    end
    if W.onOtherFire then W.onOtherFire(remote, entry, ...) end
end
-- the normal swing: the game's own client script sends the hit for what is in front of you
W.swingT = -1e9
M.onActivate = function(tool)
    if not (W.alive() and tool.Parent == W.char) then return end
    W.activates = (W.activates or 0) + 1
    if M.t - W.swingT < cfg.swingCd then return end
    W.swingT = M.t
    W.swings = (W.swings or 0) + 1
    local me = W.root.Position
    local list = {}
    for _, mob in ipairs(W.mobs) do
        if not mob.dead and mob.shown and W.dist(me, mob.srv) <= cfg.swingReach and #list < 4 then
            list[#list + 1] = { mob.model, mob.model:FindFirstChild("Head") or mob.root }
        end
    end
    for _, gift in ipairs(W.gifts) do
        if not gift.opened and gift.model.Parent and W.dist(me, gift.pos) <= cfg.swingReach and #list < 4 then
            list[#list + 1] = { gift.model, gift.box }
        end
    end
    W.tokenN = (W.tokenN or 0) + 1
    local token = "tk" .. W.tokenN
    W.tokens[token] = M.t
    M.asGame(function()
        W.regAttack:FireServer(0)
        if #list > 0 then
            if cfg.mode == "token" then W.regHit:FireServer(list[1][2], list, token) else W.regHit:FireServer(list[1][2], list) end
            if W.keyRemote then W.keyRemote:FireServer(W.codedName(M.t), W.keyOf(4821, W.issueSeed()), list[1][2], list) end
            W.r712:FireServer(list[1][1], math.random(1, 9999))
        end
    end)
end

-- ---------------------------------------------------------------------------
-- gifts
-- ---------------------------------------------------------------------------
W.giftEnemyNames = { "Present Goon", "Boxed Snowman", "Runaway Elf" }
function W.addGift(pos, opts)
    opts = opts or {}
    local m = M.inst("Model", opts.name or "Present")
    local sz = opts.size or 2.5 -- big gifts on the ground are about as tall as a player (seen in the user's video)
    local box = M.part("Box", m, pos, V(sz, sz, sz))
    M.part("Lid", m, pos + V(0, sz / 2 + 0.15, 0), V(sz + 0.2, 0.4, sz + 0.2))
    M.part("Ribbon", m, pos + V(0, sz / 2 + 0.45, 0), V(0.6, 0.6, 0.6))
    P[m].props.PrimaryPart = box
    m.Parent = opts.parent or W.giftFolder or W.map
    local gift = { model = m, box = box, pos = pos, hp = opts.hp or 12, enemies = opts.enemies or 1, opened = false, size = sz }
    W.gifts[#W.gifts + 1] = gift
    W.giftOf[m] = gift
    for _, d in ipairs(m:GetDescendants()) do W.giftOf[d] = gift end
    return gift
end
function W.openGift(gift)
    gift.opened = true
    gift.openedT = M.t
    W.giftsOpened = (W.giftsOpened or 0) + 1
    W.candy = W.candy + 10
    W.candyValue.Value = W.candy
    local kind = cfg.giftKind
    if kind == "clean" then
        gift.model:Destroy()
    elseif kind == "messy" then
        gift.model.Lid.Transparency = 0.2 -- looks a little different, box stays
    end
    if kind == "silent" then return end
    local delay = kind == "messy" and 2.5 or 0.4
    task.delay(delay, function()
        for k = 1, gift.enemies do
            local c = W.giftCamp
            local pos = gift.pos + (kind == "messy" and V(-6 - k * 2, 0, -8) or V(3 * k, 0, 3))
            local name = W.giftEnemyNames[(#W.mobs + k) % #W.giftEnemyNames + 1]
            local m = M.rig(name, nil, pos + V(0, 3, 0), 80)
            local mob = { model = m, camp = c, srv = pos + V(0, 3, 0), home = pos, born = M.t, bucket = 1, root = m.HumanoidRootPart, hum = m.Humanoid, fromGift = gift, shown = true }
            W.mobs[#W.mobs + 1] = mob
            W.mobOf[m] = mob
            c.alive = c.alive + 1
            m.Parent = kind == "messy" and W.eventFolder or W.enemies
            W.giftEnemies = (W.giftEnemies or 0) + 1
            mob.hum.Died:Connect(function() W.mobDied(mob) end)
        end
    end)
end
function W.giftSetup()
    W.giftFolder = folder("Presents", W.map)
    W.eventFolder = folder("EventEnemies", ws)
    W.giftCamp = { mob = "Gift Enemy", count = 0, alive = 0, respawn = false, hp = 80, xp = 0 }
    W.camps[#W.camps + 1] = W.giftCamp
end

-- ---------------------------------------------------------------------------
-- per frame: mob AI, damage to the player, streaming, deaths, snap-backs
-- ---------------------------------------------------------------------------
M.postFrame[#M.postFrame + 1] = function(dt)
    if W.stopped then return end
    local alive = W.alive()
    if alive then
        local hum = W.hum
        local pos = W.root.Position
        -- server pulls back a player who moves too fast
        if cfg.maxSpeed > 0 and W.lastRootPos then
            local moved = (pos - W.lastRootPos).Magnitude
            if moved > cfg.maxSpeed * dt * 1.5 + 2 and moved < 2000 then
                W.snapbacks = W.snapbacks + 1
                W.root.CFrame = CFrame.new(W.lastRootPos + (pos - W.lastRootPos).Unit * 30)
                pos = W.root.Position
            end
        end
        W.lastRootPos = pos
        local nearGiver = false
        for _, q in ipairs(W.quests) do
            if q.giver and W.dist(pos, q.giver) <= cfg.questReach then nearGiver = true break end
        end
        if nearGiver then W.nearGiverT = W.nearGiverT or M.t else W.nearGiverT = nil end
        W.minY = math.min(W.minY or 1e9, pos.Y)
        -- the server owns the mobs: a pull that it ignores is overwritten by its next position update
        if cfg.pull == "ignored" and M.t - (W.replT or 0) > 0.2 then
            W.replT = M.t
            for _, mob in ipairs(W.mobs) do
                if not mob.dead and mob.root.Parent and (mob.root.Position - mob.srv).Magnitude > 1 then serverPlace(mob, mob.srv) end
            end
        end
        local hurt = 0
        for _, mob in ipairs(W.mobs) do
            if not mob.dead then
                local d = W.dist(mob.srv, pos)
                if cfg.mreach > 0 and d <= cfg.mreach then hurt = hurt + cfg.mdps * dt end
                -- chase a close player along the ground, inside the camp
                if cfg.chase and d < 45 and W.dist(mob.srv, mob.home) < 40 then
                    local flat = V(pos.X, mob.srv.Y, pos.Z) - mob.srv
                    if flat.Magnitude > 3 then serverPlace(mob, mob.srv + flat.Unit * math.min(14 * dt, flat.Magnitude - 3)) end
                end
            end
        end
        if hurt > 0 then hum.Health = hum.Health - hurt end
        if hum.Health > 0 and hum.Health < hum.MaxHealth then hum.Health = math.min(hum.MaxHealth, hum.Health + hum.MaxHealth * cfg.regen * dt) end
        if cfg.deathEvery > 0 and M.t - (W.lastForcedDeath or 0) > cfg.deathEvery then
            W.lastForcedDeath = M.t
            hum.Health = 0
        end
        if hum.Health <= 0 then W.dieSoon() end
        W.timeAlive = (W.timeAlive or 0) + dt
        -- streaming: far mobs are not on the client
        if cfg.stream > 0 then
            for _, mob in ipairs(W.mobs) do
                if not mob.dead then
                    local near = W.dist(mob.srv, pos) <= cfg.stream
                    if near and not mob.shown then
                        mob.shown = true
                        mob.model.Parent = mob.camp.folder or W.enemies
                    elseif not near and mob.shown then
                        mob.shown = false
                        mob.model.Parent = nil
                    end
                end
            end
        end
    elseif W.hum and W.hum.Health <= 0 then
        W.dieSoon()
    end
end

-- a new server: everything in the place is replaced, files on the phone stay (MOCK.files)
function W.reset(place)
    W.stopped = true
    for _, c in ipairs(M.workspace:GetChildren()) do if c ~= M.camera then c:Destroy() end end
    for _, c in ipairs(RS:GetChildren()) do c:Destroy() end
    for _, c in ipairs(M.Players:GetChildren()) do c:Destroy() end
    for _, c in ipairs(M.services.Teams:GetChildren()) do c:Destroy() end
    P[M.Players].props.LocalPlayer = nil
    W.mobs, W.mobOf, W.camps, W.quests, W.givers, W.gifts, W.giftOf = {}, {}, {}, {}, {}, {}, {}
    W.active, W.char, W.root, W.hum, W.dying = nil, nil, nil, nil, false
    if place then cfg.place = place end
    W.stopped = false
end

-- ---------------------------------------------------------------------------
-- prebuilt worlds
-- ---------------------------------------------------------------------------
function W.build(kind)
    W.buildMap()
    W.makePlayer()
    kind = kind or "plain"
    if kind == "plain" then
        W.island("Jungle", V(600, 0, 0))
        W.camp1 = W.addCamp({ mob = "Bandit", pos = V(600, 5, 0), count = 6, hp = cfg.mobHp or 100 })
    elseif kind == "quests" or kind == "real" or kind == "real_pull" or kind == "quests_boss" then
        W.island("Jungle", V(600, 0, 0))
        W.island("Desert", V(-900, 0, 400))
        W.island("Snow", V(300, 0, -1200))
        W.addCamp({ mob = "Bandit", pos = V(600, 5, 0), count = 6, hp = 100, level = 5 })
        W.addCamp({ mob = "Desert Bandit", pos = V(-900, 5, 400), count = 6, hp = 150, level = 60 })
        W.addCamp({ mob = "Snow Bandit", pos = V(300, 5, -1200), count = 6, hp = 200, level = 90 })
        W.addQuest({ quest = "BanditQuest1", index = 1, mob = "Bandit", req = 0, count = 5, giver = V(560, 5, 40), gain = 6 })
        W.addQuest({ quest = "DesertQuest", index = 1, mob = "Desert Bandit", req = 60, count = 6, giver = V(-860, 5, 360), gain = 4 })
        W.addQuest({ quest = "SnowQuest", index = 1, mob = "Snow Bandit", req = 90, count = 7, giver = V(340, 5, -1160), gain = 3 })
        if kind == "quests_boss" then
            W.addCamp({ mob = "Bandit Boss", pos = V(640, 5, 60), count = 1, hp = 400, level = 30, respawnTime = 20 })
            W.addQuest({ quest = "BanditQuest1", index = 2, mob = "Bandit Boss", req = 30, count = 1, giver = V(560, 5, 40), gain = 6 })
        end
        W.publishQuests(kind ~= "quests")
    elseif kind == "teams" then
        W.island("Marine Start", V(-500, 0, 0))
        W.island("Pirate Start", V(500, 0, 0))
        W.addCamp({ mob = "Trainee", pos = V(-500, 5, 0), count = 5, hp = 80 })
        W.addCamp({ mob = "Bandit", pos = V(500, 5, 0), count = 5, hp = 80 })
        W.addQuest({ quest = "MarineQuest", index = 1, mob = "Trainee", req = 0, count = 5, giver = V(-540, 5, 30), gain = 2 })
        W.addQuest({ quest = "BanditQuest1", index = 1, mob = "Bandit", req = 0, count = 5, giver = V(540, 5, 30), gain = 2 })
        W.publishQuests(true)
    end
    return W
end
