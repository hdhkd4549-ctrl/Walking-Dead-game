--!nocheck
-- rbxsim world: a made-up Blox Fruits-like place and a "server" with rules you set per test (SIM.rules).
-- Names follow what the hub looks for (Modules.Net RE/RegisterHit, Remotes.CommF_, workspace.Enemies, ...), because the
-- hub was written from public scripts. The rules (what counts as a hit, how much it does, limits) are invented knobs,
-- so a test here shows how the hub behaves under a rule, never which rule the real game uses.
local SIM = SIM
local D, methods = SIM.D, SIM.methods
local new = SIM.newInstance
local V3, CF = Vector3.new, CFrame.new

SIM.rules = {
    dmg = 25,               -- damage per counted hit
    countParts = false,     -- true: every {model, part} pair counts; false: one hit per mob per call
    needAttack = true,      -- RegisterHit counts only within 1 s after a RegisterAttack
    range = 65,             -- server-side reach, measured from the server's mob position
    maxHitsPerSec = nil,    -- per-player budget of counted hits per second (nil = no limit)
    keyed = true,           -- the keyed twin remote exists and counts as a hit
    keyedOnly = false,      -- only the keyed remote deals damage (RegisterHit ignored)
    swingDmg = 40, swingCd = 0.35, swingRange = 10,
    mobsAttack = true, mobDps = 30,
    clientOwnable = true,   -- mobs near you are simulated by your client
    seedChange = 2,         -- seconds between seed changes
}
SIM.stats = { hitCalls = 0, attackCalls = 0, keyedCalls = 0, keyedBad = 0, counted = 0, ignoredRate = 0, ignoredRange = 0, ignoredNoAttack = 0,
    dmg = 0, kills = 0, swings = 0, seeds = 0, giftsOpened = 0, commF = {} }
function SIM.resetStats()
    for k, v in pairs(SIM.stats) do if type(v) == "number" then SIM.stats[k] = 0 end end
    SIM.stats.commF = {}
end

game.PlaceId = 2753915549 -- the Sea 1 id the public scripts use; only an id here
game.JobId = "sim-job-0001"

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local WS = workspace
local cam = new("Camera", "Camera", WS)
D(WS)._props.CurrentCamera = cam
D(WS)._props.Terrain = new("Terrain", "Terrain", WS)
local Lighting = game:GetService("Lighting")
new("Sky", "Sky", Lighting)
game:GetService("CoreGui")
game:GetService("StarterGui")

-- ============================================================================ player
local lp = new("Player", "SimPlayer", Players)
D(lp)._props.UserId = 123456789
D(lp)._props.DisplayName = "SimPlayer"
D(lp)._props.SimulationRadius = 200
D(Players)._props.LocalPlayer = lp
D(Players)._props.MaxPlayers = 12
local data = new("Folder", "Data", lp)
local function val(class, name, v) local x = new(class, name, data) x.Value = v return x end
SIM.level = val("IntValue", "Level", 1200)
val("IntValue", "Points", 0)
val("IntValue", "Beli", 500000)
val("IntValue", "Fragments", 1000)
val("StringValue", "DevilFruit", "")
val("StringValue", "Race", "Human")
SIM.candy = val("IntValue", "Candy", 0)
local pg = new("PlayerGui", "PlayerGui", lp)
local main = new("ScreenGui", "Main", pg)
local quest = new("Frame", "Quest", main)
quest.Visible = false
new("Backpack", "Backpack", lp)
new("PlayerScripts", "PlayerScripts", lp)
SIM.backpackOf = function() return lp.Backpack end
SIM.mouse = setmetatable({ Hit = CF(0, 0, 0), X = 640, Y = 360, Target = nil, Button1Down = SIM.signal(), Button1Up = SIM.signal(),
    Button2Down = SIM.signal(), Move = SIM.signal(), KeyDown = SIM.signal(), Icon = "" }, { __index = function() return nil end })

local chars = new("Folder", "Characters", WS)
local enemies = new("Folder", "Enemies", WS)
local npcs = new("Folder", "NPCs", WS)
local map = new("Folder", "Map", WS)
SIM.enemies = enemies

local function limb(model, name, size, offset)
    local p = new("Part", name, model)
    p.Size = size
    D(p).offset = offset
    return p
end
local function rig(model, at, hp)
    local hrp = limb(model, "HumanoidRootPart", V3(2, 2, 1), V3(0, 0, 0))
    hrp.Transparency = 1
    limb(model, "Head", V3(2, 1, 1), V3(0, 2.5, 0))
    limb(model, "UpperTorso", V3(2, 1.6, 1), V3(0, 0.6, 0))
    limb(model, "LowerTorso", V3(2, 0.4, 1), V3(0, -0.6, 0))
    limb(model, "LeftUpperArm", V3(1, 1, 1), V3(-1.5, 0.6, 0))
    limb(model, "RightUpperArm", V3(1, 1, 1), V3(1.5, 0.6, 0))
    limb(model, "LeftLowerArm", V3(1, 1, 1), V3(-1.5, -0.4, 0))
    limb(model, "RightLowerArm", V3(1, 1, 1), V3(1.5, -0.4, 0))
    limb(model, "LeftUpperLeg", V3(1, 1, 1), V3(-0.5, -1.4, 0))
    limb(model, "RightUpperLeg", V3(1, 1, 1), V3(0.5, -1.4, 0))
    limb(model, "LeftLowerLeg", V3(1, 1, 1), V3(-0.5, -2.4, 0))
    limb(model, "RightLowerLeg", V3(1, 1, 1), V3(0.5, -2.4, 0))
    local h = new("Humanoid", "Humanoid", model)
    D(h)._props.MaxHealth = hp
    D(h)._props.Health = hp
    new("Animator", "Animator", h)
    D(model)._props.PrimaryPart = hrp
    methods.PivotTo(model, CF(at.X, at.Y, at.Z))
    return hrp, h
end
-- every limb follows the root (the sim has no joints)
local function follow(model)
    local hrp = model:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    local cf = D(hrp)._props.CFrame
    for _, c in ipairs(D(model)._children) do
        local off = D(c).offset
        if off and c ~= hrp then D(c)._props.CFrame = cf * CF(off.X, off.Y, off.Z) end
    end
end
SIM.follow = follow

local function makeCharacter()
    local ch = new("Model", "SimPlayer")
    local hrp, h = rig(ch, V3(0, 10, 0), 5000)
    h.WalkSpeed = 16
    ch.Parent = chars
    D(lp)._props.Character = ch
    D(cam)._props.CameraSubject = h
    SIM.char = ch
    SIM.fire(lp, "CharacterAdded", ch)
    return ch
end
local function makeTool(name, wtype, tip)
    local t = new("Tool", name, lp.Backpack)
    t.ToolTip = tip or wtype
    t:SetAttribute("WeaponType", wtype)
    local hd = new("Part", "Handle", t)
    hd.Size = V3(1, 1, 1)
    return t
end
makeCharacter()
SIM.tools = { combat = makeTool("Combat", "Melee"), katana = makeTool("Katana", "Sword"), gun = makeTool("Musket", "Gun", "Gun") }
SIM.respawn = function()
    -- the game hands your tools back after a respawn; the sim keeps the same tool objects
    if SIM.char then
        for _, c in ipairs(SIM.char:GetChildren()) do if c:IsA("Tool") then c.Parent = lp.Backpack end end
        SIM.char:Destroy()
    end
    makeCharacter()
end
function SIM.equip(tool) SIM.char.Humanoid:EquipTool(tool) end
function SIM.placePlayer(pos)
    local hrp = SIM.char.HumanoidRootPart
    hrp.CFrame = CF(pos.X, pos.Y, pos.Z)
    follow(SIM.char)
end

-- ============================================================================ mobs
SIM.mobs = {}
local spawnPoints = {}
function SIM.spawnMob(name, pos, hp, opts)
    opts = opts or {}
    local m = new("Model", name)
    local hrp, h = rig(m, pos, hp or 1000)
    local st = { model = m, hrp = hrp, hum = h, spawn = pos, serverCF = D(hrp)._props.CFrame, serverWalk = opts.walk or 16, wanderT = 0,
        target = pos, ownable = opts.ownable, respawn = opts.respawn ~= false, name = name, hp = hp or 1000, folder = opts.folder or enemies, born = SIM.now,
        moves = opts.moves ~= false }
    D(m).mob = st
    SIM.mobs[#SIM.mobs + 1] = st
    m.Parent = st.folder
    return m, st
end
function SIM.mobState(m) return D(m).mob end
function SIM.clearMobs()
    for _, st in ipairs(SIM.mobs) do st.respawn = false if st.model.Parent then st.model:Destroy() end end
    SIM.mobs = {}
end
-- who simulates a mob's assembly: your client when the mob allows it and is inside your SimulationRadius
SIM.ownerOf = function(part)
    local m = part and D(part).Parent
    local st = m and D(m).mob
    if not st then
        if SIM.char and part:IsDescendantOf(SIM.char) then return "client" end
        -- a boat you sit in is yours to simulate, unless a check says the server owns boats (the user's 9.2k log)
        local boats = WS:FindFirstChild("Boats")
        local seat = SIM.seatOf and SIM.seatOf()
        if boats and seat and not SIM.rules.boatServerOwned and part:IsDescendantOf(boats) then
            local bm = seat
            while bm and D(bm).Parent and D(bm).Parent ~= boats do bm = D(bm).Parent end
            if bm and D(bm).Parent == boats and part:IsDescendantOf(bm) then return "client" end
        end
        return "server"
    end
    local ownable = st.ownable
    if ownable == nil then ownable = SIM.rules.clientOwnable end
    if not ownable then return "server" end
    local me = SIM.char and SIM.char:FindFirstChild("HumanoidRootPart")
    if not me then return "server" end
    local r = D(lp)._props.SimulationRadius or 0
    if r ~= r then r = math.huge end
    return (D(st.hrp)._props.CFrame.Position - D(me)._props.CFrame.Position).Magnitude <= math.min(r, 1000) and "client" or "server"
end

local function playerPos()
    local hrp = SIM.char and SIM.char:FindFirstChild("HumanoidRootPart")
    return hrp and D(hrp)._props.CFrame.Position
end

-- physics: runs between Stepped and Heartbeat
SIM.physics = function(dt)
    local me = playerPos()
    for _, st in ipairs(SIM.mobs) do
        local m, hrp, hum = st.model, st.hrp, st.hum
        if m.Parent and D(hum)._props.Health > 0 then
            local owner = SIM.ownerOf(hrp)
            local cur = D(hrp)._props.CFrame
            if owner == "server" then cur = st.serverCF end -- client edits of a server-simulated mob do not stick
            -- the server's AI picks where to walk
            local goal = st.target
            if me and (me - st.serverCF.Position).Magnitude < 35 then goal = me end
            if SIM.now > st.wanderT then
                st.wanderT = SIM.now + 2
                st.target = st.spawn + V3(math.random(-20, 20), 0, math.random(-20, 20))
            end
            local speed = owner == "client" and D(hum)._props.WalkSpeed or st.serverWalk
            if not st.moves then speed = 0 end
            local vel = D(hrp)._props.AssemblyLinearVelocity
            local pos = cur.Position
            if owner == "client" and D(hrp)._props.Anchored then speed, vel = 0, V3(0, 0, 0) end
            local flat = V3(goal.X - pos.X, 0, goal.Z - pos.Z)
            if flat.Magnitude > 4 and speed > 0 then pos = pos + flat.Unit * math.min(speed * dt, flat.Magnitude) end
            if owner == "client" then pos = pos + vel * dt end
            local ncf = CF(pos.X, pos.Y, pos.Z) * cur.Rotation
            D(hrp)._props.CFrame = ncf
            st.serverCF = ncf
            st.moved = (st.moved or 0) + (ncf.Position - cur.Position).Magnitude
            follow(m)
            -- mobs hurt you when close
            if SIM.rules.mobsAttack and me and (me - pos).Magnitude < 8 then
                local mh = SIM.char and SIM.char:FindFirstChildOfClass("Humanoid")
                if mh then mh.Health = mh.Health - SIM.rules.mobDps * dt end
            end
        end
    end
    if SIM.char then follow(SIM.char) end
end

-- ============================================================================ server combat
local budget = { t = 0, used = 0 }
local lastAttack = -1e9
local lastSwing = -1e9
local function spend()
    local lim = SIM.rules.maxHitsPerSec
    if not lim then return true end
    if SIM.now - budget.t >= 1 then budget.t, budget.used = SIM.now, 0 end
    if budget.used >= lim then SIM.stats.ignoredRate = SIM.stats.ignoredRate + 1 return false end
    budget.used = budget.used + 1
    return true
end
local function damage(m, amount)
    local st = D(m).mob
    if not st then return end
    local h = st.hum
    if D(h)._props.Health <= 0 then return end
    h.Health = D(h)._props.Health - amount
    SIM.stats.dmg = SIM.stats.dmg + amount
    SIM.stats.counted = SIM.stats.counted + 1
    if D(h)._props.Health <= 0 then
        SIM.stats.kills = SIM.stats.kills + 1
        if st.onKill then st.onKill(st) end
        task.delay(0.3, function() if m.Parent then m:Destroy() end end)
        if st.respawn then
            task.delay(2, function()
                if st.respawn then SIM.spawnMob(st.name, st.spawn, st.hp, { ownable = st.ownable, walk = st.serverWalk, folder = st.folder, moves = st.moves }) end
            end)
        end
    end
end
SIM.damage = damage
-- 9.2i invented knobs (off by default): SIM.rules.weaponDmg = { [WeaponType] = damage } gives each held weapon its own
-- damage per counted hit; SIM.rules.enemiesOnly = true counts hit calls only on models in workspace.Enemies (the
-- game's own swing still hurts anything)
SIM.rules.weaponDmg = nil
SIM.rules.enemiesOnly = false
local function hitDamage()
    local w = SIM.rules.weaponDmg
    if not w then return SIM.rules.dmg end
    local tool = SIM.char and SIM.char:FindFirstChildOfClass("Tool")
    local wt = tool and tool:GetAttribute("WeaponType")
    return w[wt] or SIM.rules.dmg
end
local function applyHit(pairsIn)
    local me = playerPos()
    if type(pairsIn) ~= "table" or not me then return end
    local seen = {}
    local dmg = hitDamage()
    for _, pr in ipairs(pairsIn) do
        local m, part = type(pr) == "table" and pr[1], type(pr) == "table" and pr[2]
        local st = SIM.isInstance(m) and D(m).mob
        if st and m.Parent and SIM.isInstance(part) and part:IsDescendantOf(m) then
            if SIM.rules.enemiesOnly and D(m).Parent ~= enemies then
                SIM.stats.ignoredFolder = (SIM.stats.ignoredFolder or 0) + 1
            elseif (st.serverCF.Position - me).Magnitude > SIM.rules.range then
                SIM.stats.ignoredRange = SIM.stats.ignoredRange + 1
            elseif SIM.rules.countParts or not seen[m] then
                seen[m] = true
                if spend() then damage(m, dmg) end
            end
        end
    end
end

local remotes = new("Folder", "Remotes", RS)
local commF = new("RemoteFunction", "CommF_", remotes)
new("RemoteEvent", "CommE", remotes)
new("RemoteEvent", "Validator", remotes)
D(commF).server = function(cmd, ...)
    SIM.stats.commF[#SIM.stats.commF + 1] = tostring(cmd)
    if SIM.commF then return SIM.commF(cmd, ...) end
    return nil
end
local modules = new("Folder", "Modules", RS)
local netMod = new("ModuleScript", "Net", modules)
local regAttack = new("RemoteEvent", "RE/RegisterAttack", netMod)
local regHit = new("RemoteEvent", "RE/RegisterHit", netMod)
local seedRF = new("RemoteFunction", "seed", netMod)
SIM.netRemotes = { attack = regAttack, hit = regHit, seed = seedRF }
D(netMod).moduleFn = function()
    return { RemoteEvent = function(self, name) SIM.stats.ensureCalls = (SIM.stats.ensureCalls or 0) + 1 return netMod:FindFirstChild("RE/" .. name) end }
end
local cu = new("ModuleScript", "CombatUtil", modules)
D(cu).moduleFn = function() return { GetWeaponName = function(_, t) return t and t.Name end, ApplyDamageHighlight = function() end } end
for _, n in ipairs({ "Util", "Common", "Assets", "FX" }) do new("Folder", n, RS) end
local keyed = new("RemoteEvent", "Hitter", RS.Util)
keyed:SetAttribute("Id", 4242)
SIM.keyedRemote = keyed

D(regAttack).server = function()
    SIM.stats.attackCalls = SIM.stats.attackCalls + 1
    lastAttack = SIM.now
end
D(regHit).server = function(head, pairsIn)
    SIM.stats.hitCalls = SIM.stats.hitCalls + 1
    if SIM.rules.keyedOnly then return end
    if SIM.rules.needAttack and SIM.now - lastAttack > 1 then SIM.stats.ignoredNoAttack = SIM.stats.ignoredNoAttack + 1 return end
    applyHit(pairsIn)
end
local seed = { v = 77, t = 0 }
local function currentSeed()
    if SIM.now - seed.t >= SIM.rules.seedChange then seed.t, seed.v = SIM.now, math.random(10, 99999) end
    return seed.v
end
SIM.rules.seedAsString = false -- the live game answered a string of digits (user's log, Dec 2026)
D(seedRF).server = function()
    SIM.stats.seeds = SIM.stats.seeds + 1
    local v = currentSeed()
    if SIM.rules.seedAsString then return tostring(v) end
    return v
end
local function code(name, key)
    return (string.gsub(name, ".", function(c) return string.char(bit32.bxor(string.byte(c), key)) end))
end
D(keyed).server = function(coded, check, head, pairsIn)
    SIM.stats.keyedCalls = SIM.stats.keyedCalls + 1
    if not SIM.rules.keyed then return end
    local key = math.floor(SIM.unix() / 10 % 10) + 1
    -- the seed may have changed while the answer travelled: the previous one is still accepted
    local okSeed = check == bit32.bxor(4242 + 909090, seed.v * 2) or (seed.prev and check == bit32.bxor(4242 + 909090, seed.prev * 2))
    if coded ~= code("RE/RegisterHit", key) or not okSeed then
        SIM.stats.keyedBad = SIM.stats.keyedBad + 1
        return
    end
    applyHit(pairsIn)
end
local oldSeed = currentSeed
currentSeed = function()
    local before = seed.v
    local v = oldSeed()
    if v ~= before then seed.prev = before end
    return v
end

-- normal swing (Tool:Activate): the game's own M1, limited by a cooldown
SIM.onToolActivate = function(tool)
    if not (SIM.char and tool.Parent == SIM.char) then return end
    if SIM.now - lastSwing < SIM.rules.swingCd then return end
    lastSwing = SIM.now
    SIM.stats.swings = SIM.stats.swings + 1
    local me = playerPos()
    if tool:GetAttribute("WeaponType") == "Gun" then return end
    local best, bd
    for _, st in ipairs(SIM.mobs) do
        if st.model.Parent and D(st.hum)._props.Health > 0 then
            local d = (st.serverCF.Position - me).Magnitude
            if d <= SIM.rules.swingRange and (not bd or d < bd) then best, bd = st, d end
        end
    end
    if best then damage(best.model, SIM.rules.swingDmg) end
    if SIM.onSwing then SIM.onSwing(me) end
end

-- ============================================================================ Christmas (made up: gifts that break when swung at, elves inside)
SIM.gifts = {}
local northPole = new("Model", "North Pole", map)
local npBase = new("Part", "Base", northPole)
npBase.CFrame = CF(-2000, 5, 3000)
npBase.Size = V3(200, 2, 200)
D(northPole)._props.PrimaryPart = npBase
function SIM.spawnGift(pos, opts)
    opts = opts or {}
    local g = new("Model", opts.name or "Present")
    local box = new("Part", "Box", g)
    box.Size = V3(3, 3, 3)
    box.CFrame = CF(pos.X, pos.Y, pos.Z)
    local lid = new("Part", "Lid", g)
    lid.Size = V3(3.2, 0.5, 3.2)
    lid.CFrame = CF(pos.X, pos.Y + 1.75, pos.Z)
    D(g)._props.PrimaryPart = box
    g:SetAttribute("Gift", true)
    g.Parent = opts.parent or map
    local st = { model = g, pos = pos, hits = opts.hits or 1, elves = opts.elves or 1, candy = opts.candy or 10, opened = false,
        elfHp = opts.elfHp or 600, elfFolder = opts.elfFolder }
    SIM.gifts[#SIM.gifts + 1] = st
    return g, st
end
SIM.onSwing = function(me)
    for _, st in ipairs(SIM.gifts) do
        if not st.opened and st.model.Parent and (st.pos - me).Magnitude <= 9 then
            st.hits = st.hits - 1
            if st.hits <= 0 then
                st.opened = true
                SIM.stats.giftsOpened = SIM.stats.giftsOpened + 1
                SIM.candy.Value = SIM.candy.Value + st.candy
                st.model:Destroy()
                local pos = st.pos
                task.delay(0.4, function()
                    for i = 1, st.elves do
                        SIM.spawnMob("Runaway Elf", pos + V3(i * 3, 0, 0), st.elfHp, { respawn = false, folder = st.elfFolder })
                    end
                end)
            end
            return
        end
    end
end

-- ============================================================================ helpers for tests
function SIM.callsTo(remote, since)
    local n = 0
    for _, c in ipairs(SIM.calls) do if c.remote == remote and c.t >= (since or 0) then n = n + 1 end end
    return n
end
function SIM.lastCall(remote)
    for i = #SIM.calls, 1, -1 do if SIM.calls[i].remote == remote then return SIM.calls[i] end end
    return nil
end
function SIM.trimCalls() if #SIM.calls > 20000 then SIM.calls = {} end end

-- ============================================================================ server movement check (invented)
-- The server keeps your last accepted position. A move that is longer than maxStep in one update, or faster than
-- maxSpeed averaged over the last 0.5 s, is refused: you are put back on the last accepted position (a "pull-back").
SIM.rules.moveCheck = false
SIM.rules.maxStep = 40
SIM.rules.maxSpeed = 420
SIM.move = { pulls = 0, hist = {} }
local function moveCheck()
    if not SIM.rules.moveCheck then SIM.move.hist = {} SIM.move.good = nil return end
    local hrp = SIM.char and SIM.char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    local mv = SIM.move
    local pos = D(hrp)._props.CFrame.Position
    if not mv.good then mv.good, mv.hist = pos, { { t = SIM.now, p = pos } } return end
    local step = (pos - mv.good).Magnitude
    local old = mv.hist[1]
    for i = #mv.hist, 1, -1 do if SIM.now - mv.hist[i].t > 0.5 then old = mv.hist[i] break end end
    local span = SIM.now - old.t
    local fast = span > 0.2 and (pos - old.p).Magnitude / span > SIM.rules.maxSpeed
    if step > SIM.rules.maxStep or fast then
        mv.pulls = mv.pulls + 1
        D(hrp)._props.CFrame = CFrame.new(mv.good) * D(hrp)._props.CFrame.Rotation
        SIM.follow(SIM.char)
        mv.hist = { { t = SIM.now, p = mv.good } }
        return
    end
    mv.good = pos
    mv.hist[#mv.hist + 1] = { t = SIM.now, p = pos }
    while #mv.hist > 120 do table.remove(mv.hist, 1) end
end
local prevServer = SIM.server
SIM.server = function(dt)
    if prevServer then prevServer(dt) end
    moveCheck()
end


-- ============================================================================ flood rule, respawn, islands, boat (invented)
-- floodLimit: more hit calls than this within 1 s and the server ignores every hit from you for floodBan seconds.
SIM.rules.floodLimit = nil
SIM.rules.floodBan = 3
local flood = { calls = {}, banUntil = -1e9 }
SIM.flood = flood
local function floodHit()
    if not SIM.rules.floodLimit then return true end
    local keep = {}
    for _, t in ipairs(flood.calls) do if SIM.now - t < 1 then keep[#keep + 1] = t end end
    keep[#keep + 1] = SIM.now
    flood.calls = keep
    if #keep > SIM.rules.floodLimit then flood.banUntil = SIM.now + SIM.rules.floodBan end
    return SIM.now >= flood.banUntil
end
for _, r in ipairs({ SIM.netRemotes.hit, SIM.keyedRemote }) do
    local inner = D(r).server
    D(r).server = function(...)
        if not floodHit() then SIM.stats.ignoredFlood = (SIM.stats.ignoredFlood or 0) + 1 return end
        return inner(...)
    end
end

-- islands with spawn points; after a death you come back at the spawn point nearest to where you died (the user's
-- description of Blox Fruits; set SIM.rules.respawnNear = false for "always the home spawn")
SIM.rules.respawnNear = true
SIM.rules.respawnTime = 1
SIM.islands = {}
local spawns = new("Folder", "SpawnPoints", WS)
function SIM.addIsland(name, pos)
    local sp = new("SpawnLocation", name, spawns)
    sp.CFrame = CFrame.new(pos)
    SIM.islands[#SIM.islands + 1] = { name = name, pos = pos }
end
-- ground: 400 studs around each island (its height), sea water (Y 0) everywhere else
SIM.raycast = function(origin, dir)
    for _, isl in ipairs(SIM.islands) do
        if (Vector3.new(origin.X, 0, origin.Z) - Vector3.new(isl.pos.X, 0, isl.pos.Z)).Magnitude < 400 then
            return { Position = Vector3.new(origin.X, isl.pos.Y, origin.Z), Material = Enum.Material.Grass, Normal = Vector3.yAxis, Distance = origin.Y - isl.pos.Y }
        end
    end
    if origin.Y > 0 and origin.Y + dir.Y < 0 then
        return { Position = Vector3.new(origin.X, 0, origin.Z), Material = Enum.Material.Water, Normal = Vector3.yAxis, Distance = origin.Y }
    end
    return nil
end
SIM.addIsland("Home", Vector3.new(0, 10, 0))
SIM.addIsland("Sky Island", Vector3.new(-4800, 900, -2900))
SIM.addIsland("Desert", Vector3.new(1000, 10, 4400))
SIM.deaths = 0
local watching
local function watchChar(ch)
    local h = ch:FindFirstChildOfClass("Humanoid")
    if not h or watching == h then return end
    watching = h
    h.Died:Connect(function()
        SIM.deaths = SIM.deaths + 1
        local hrp = ch:FindFirstChild("HumanoidRootPart")
        task.delay(SIM.rules.respawnTime, function()
            -- where the body is when the respawn happens
            local at = hrp and D(hrp)._props.CFrame.Position or Vector3.new(0, 10, 0)
            local best, bd = SIM.islands[1].pos, nil
            if SIM.rules.respawnAtSpawnPoint then
                -- "set spawn" servers: you come back where you last set your spawn (home until then)
                best = SIM.spawnPointSet or best
            elseif SIM.rules.respawnNear then
                for _, isl in ipairs(SIM.islands) do
                    local d = (isl.pos - at).Magnitude
                    if not bd or d < bd then best, bd = isl.pos, d end
                end
            end
            SIM.respawn()
            SIM.placePlayer(best + Vector3.new(0, 3, 0))
            if SIM.move then SIM.move.good = nil end
            watchChar(SIM.char)
        end)
    end)
end
watchChar(SIM.char)

-- 9.2i seat Parts, as in the real game (the user's Sea diagnose: every boat's driver seat is a Part named "VehicleSeat",
-- not a VehicleSeat object). How the game seats you on it is not known; the sim does what vihieufarm relies on: a root
-- that touches the seat Part gets Humanoid.Sit = true and a Weld "SeatWeld" in the seat (Part0 seat, Part1 root).
-- Humanoid.SeatPart stays nil. Sit = false (or the weld going away) stands you up; the jump lifts you 3 studs and the
-- seat takes you again only after 1 s. SIM.rules.touchSeats = false turns the touch off.
SIM.rules.touchSeats = true
function SIM.seatOf(h)
    h = h or (SIM.char and SIM.char:FindFirstChildOfClass("Humanoid"))
    if not h then return nil end
    local d = D(h)
    if d.seatPart and D(d.seatPart).Parent then return d.seatPart end
    local w = d.touchWeld
    if w and D(w).Parent and d.touchSeat and D(d.touchSeat).Parent then return d.touchSeat end
    return nil
end
function SIM.standUp(h)
    local d = D(h)
    local w, seat = d.touchWeld, d.touchSeat
    if not w then return end
    d.touchWeld, d.touchSeat = nil, nil
    d.sitAgain = SIM.now + 1
    if D(w).Parent then w:Destroy() end
    local ch = d.Parent
    local hrp = ch and methods.FindFirstChild(ch, "HumanoidRootPart")
    if hrp and seat then
        D(hrp)._props.CFrame = D(hrp)._props.CFrame + V3(0, 3, 0)
        follow(ch)
    end
end
function SIM.touchSit(h, seat)
    local ch = D(h).Parent
    local hrp = ch and methods.FindFirstChild(ch, "HumanoidRootPart")
    if not hrp then return end
    local w = new("Weld", "SeatWeld", seat)
    w.Part0 = seat
    w.Part1 = hrp
    D(h).touchWeld, D(h).touchSeat = w, seat
    D(h)._props.Sit = true
    D(hrp)._props.CFrame = D(seat)._props.CFrame * CF(0, 2, 0)
    D(hrp)._props.AssemblyLinearVelocity = V3(0, 0, 0)
    follow(ch)
    SIM.touchSits = (SIM.touchSits or 0) + 1
end
-- 9.2j: the game's own seat call (recorded by the hub's Learn Christmas calls in the user's game, 9.2i report):
-- Modules.Net["RE/ServerSeat"]:FireServer("Sit", <seat Part>) and ("Stand", nil). The sim seats you on the named Part when
-- your root is within 12 studs of it (SIM.rules.serverSeat = false turns that off), the same Sit + weld as a touch.
SIM.rules.serverSeat = true
do
    local re = new("RemoteEvent", "RE/ServerSeat", netMod)
    SIM.netRemotes.serverSeat = re
    D(re).server = function(action, part)
        SIM.stats.serverSeat = (SIM.stats.serverSeat or 0) + 1
        local ch = SIM.char
        local h = ch and ch:FindFirstChildOfClass("Humanoid")
        local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
        if not (h and hrp) then return end
        if action == "Stand" then
            SIM.standUp(h)
            return
        end
        if action ~= "Sit" or not SIM.rules.serverSeat or not SIM.isInstance(part) or SIM.seatOf(h) then return end
        if (D(hrp)._props.CFrame.Position - D(part)._props.CFrame.Position).Magnitude > 12 then return end
        SIM.touchSit(h, part)
    end
end
-- stand up from every kind of seat (tests)
function SIM.stand()
    local h = SIM.char and SIM.char:FindFirstChildOfClass("Humanoid")
    if not h then return end
    local d = D(h)
    if d.seatPart and D(d.seatPart).occupant == h then D(d.seatPart).occupant = nil end
    d.seatPart = nil
    SIM.standUp(h) -- off a seat Part: 3 studs up, 1 s before a seat takes you again
    d._props.Sit = false
end
local function seatParts()
    local boats = WS:FindFirstChild("Boats")
    local out = {}
    for _, b in ipairs(boats and boats:GetChildren() or {}) do
        for _, p in ipairs(b:GetDescendants()) do
            if p.Name == "VehicleSeat" and D(p).ClassName == "Part" then out[#out + 1] = p end
        end
    end
    return out
end
SIM.postFrame = SIM.postFrame or {}
table.insert(SIM.postFrame, function()
    local ch = SIM.char
    local h = ch and ch:FindFirstChildOfClass("Humanoid")
    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
    if not (h and hrp) or D(h)._props.Health <= 0 then return end
    local d = D(h)
    if d.touchWeld and not SIM.seatOf(h) then -- the weld or the seat went away: you stand up
        d._props.Sit = false
        SIM.standUp(h)
        return
    end
    if not SIM.rules.touchSeats or SIM.seatOf(h) or SIM.now < (d.sitAgain or 0) then return end
    local at = D(hrp)._props.CFrame.Position
    for _, seat in ipairs(seatParts()) do
        local rel = D(seat)._props.CFrame:PointToObjectSpace(at)
        local size = D(seat)._props.Size or V3(2, 1, 2)
        if math.abs(rel.X) <= size.X / 2 + 1.5 and math.abs(rel.Z) <= size.Z / 2 + 1.5 and rel.Y >= -1 and rel.Y <= size.Y / 2 + 3.5 then
            SIM.touchSit(h, seat)
            return
        end
    end
end)

-- seat weld: while you sit, you and the boat are one assembly. Whichever of the two a script moved this frame drags
-- the other along.
local weld = {}
table.insert(SIM.postFrame, function()
    local ch = SIM.char
    local h = ch and ch:FindFirstChildOfClass("Humanoid")
    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
    local seat = h and SIM.seatOf(h)
    if not (seat and hrp and D(seat).Parent) then weld.seat = nil return end
    local boat = seat.Parent
    local rp, sp = D(hrp)._props.CFrame.Position, D(seat)._props.CFrame.Position
    if weld.seat == seat and weld.root and weld.seatPos then
        local dr, ds = rp - weld.root, sp - weld.seatPos
        if dr.Magnitude > 1e-3 and ds.Magnitude < 1e-3 and boat and boat:IsA("Model") then
            boat:PivotTo(boat:GetPivot() + dr)
            sp = D(seat)._props.CFrame.Position
        elseif ds.Magnitude > 1e-3 and dr.Magnitude < 1e-3 then
            D(hrp)._props.CFrame = CFrame.new(sp + Vector3.new(0, 2, 0))
            rp = sp + Vector3.new(0, 2, 0)
        end
    end
    weld.seat, weld.root, weld.seatPos = seat, rp, sp
end)
-- a boat whose driver seat is a Part named VehicleSeat, as in the real game (9.2i); opts.realSeat: a VehicleSeat object
function SIM.spawnBoat(pos, opts)
    local boats = WS:FindFirstChild("Boats") or new("Folder", "Boats", WS)
    local b = new("Model", "PirateSloop")
    local hull = new("Part", "Hull", b)
    hull.Size = Vector3.new(10, 3, 24)
    hull.CFrame = CFrame.new(pos)
    local seat = new((opts and opts.realSeat) and "VehicleSeat" or "Part", "VehicleSeat", b)
    seat.Size = Vector3.new(2, 1, 2)
    seat.CFrame = CFrame.new(pos + Vector3.new(0, 2, 0))
    D(b)._props.PrimaryPart = hull
    b.Parent = boats
    return b, seat
end
function SIM.sit(seat)
    local h = SIM.char.Humanoid
    SIM.stand()
    if seat:IsA("Seat") or seat:IsA("VehicleSeat") then
        D(h).seatPart = seat
        D(seat).occupant = h
        D(h)._props.Sit = true
        SIM.placePlayer(seat.Position + Vector3.new(0, 2, 0))
    else
        SIM.placePlayer(seat.Position + Vector3.new(0, 2, 0))
        SIM.touchSit(h, seat) -- a seat Part: Sit and a weld, no SeatPart
    end
end
-- boat dealer: CommF_ "BuyBoat" next to an NPC named "Boat Dealer" gives you a boat with Owner = your name (invented,
-- shaped after vihieufarm's CheckBoat / BuyBoat)
SIM.rules.boatPrice = 0
function SIM.addBoatDealer(pos)
    local npc = new("Model", "Boat Dealer", workspace.NPCs)
    local p = new("Part", "HumanoidRootPart", npc)
    p.CFrame = CFrame.new(pos)
    D(npc)._props.PrimaryPart = p
    SIM.boatDealerPos = pos
    return npc
end
SIM.boatsBought = {}
SIM.boatAnswers = {}
SIM.rules.respawnAtSpawnPoint = false
SIM.spawnPointSet = nil
local prevCommF = SIM.commF
SIM.commF = function(cmd, ...)
    if cmd == "SetSpawnPoint" then
        -- invented: sets your spawn to the island you stand on (within 400 studs), else answers false
        local me = SIM.char and SIM.char:FindFirstChild("HumanoidRootPart")
        local at = me and D(me)._props.CFrame.Position
        for _, isl in ipairs(SIM.islands) do
            if at and (Vector3.new(at.X, 0, at.Z) - Vector3.new(isl.pos.X, 0, isl.pos.Z)).Magnitude < 400 then
                SIM.spawnPointSet = isl.pos
                return true
            end
        end
        return false
    end
    if cmd == "BuyBoat" then
        local name0 = ...
        SIM.boatAnswers[#SIM.boatAnswers + 1] = tostring(name0)
        -- a boat for the other team is refused (invented, after the Pirate.../Marine... names)
        local team = game:GetService("Players").LocalPlayer.Team
        if SIM.rules.teamBoats and team and ((team.Name == "Marines" and tostring(name0):sub(1, 6) == "Pirate") or (team.Name == "Pirates" and tostring(name0):sub(1, 6) == "Marine")) then
            return false
        end
        local name = ...
        local me = SIM.char and SIM.char:FindFirstChild("HumanoidRootPart")
        if not (SIM.boatDealerPos and me and (D(me)._props.CFrame.Position - SIM.boatDealerPos).Magnitude < 20) then return false end
        local b, seat = SIM.spawnBoat(SIM.boatDealerPos + Vector3.new(30, -5, 0))
        b.Name = tostring(name)
        local o = new("StringValue", "Owner", b)
        o.Value = game:GetService("Players").LocalPlayer.Name
        SIM.boatsBought[#SIM.boatsBought + 1] = tostring(name)
        return true
    end
    if prevCommF then return prevCommF(cmd, ...) end
    return nil
end

-- [sim world: teleport]
-- player gravity, off unless a check turns it on (SIM.rules.playerGravity): before Heartbeat a character that is not
-- anchored, not seated and not standing on ground falls (velocity grows by Gravity * dt, as in Roblox), so a script
-- that stops holding it over the sea lets it sink. SIM.inSea counts the frames its root spends in the water (Y < 1).
SIM.rules.playerGravity = false
SIM.inSea = 0
do
    local inner = SIM.physics
    SIM.physics = function(dt)
        inner(dt)
        if not SIM.rules.playerGravity then return end
        local ch = SIM.char
        local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
        if not (hrp and hum) or D(hum)._props.Health <= 0 then return end
        local p = D(hrp)._props
        if p.Anchored or SIM.seatOf(hum) then return end
        local pos = p.CFrame.Position
        local hit = SIM.raycast(pos + V3(0, 1, 0), V3(0, -5000, 0))
        local ground = hit and hit.Material ~= Enum.Material.Water and hit.Position.Y or nil
        local v = p.AssemblyLinearVelocity
        if ground and pos.Y <= ground + 3.05 then
            p.AssemblyLinearVelocity = V3(v.X, math.max(v.Y, 0), v.Z)
            return
        end
        v = V3(v.X, v.Y - (tonumber(WS.Gravity) or 196.2) * dt, v.Z)
        local ny = pos.Y + v.Y * dt
        if ground and ny < ground + 3 then ny, v = ground + 3, V3(v.X, 0, v.Z) end
        if not ground and ny < -20 then ny, v = -20, V3(v.X, 0, v.Z) end -- sunk to the sea floor
        p.CFrame = CF(pos.X, ny, pos.Z) * p.CFrame.Rotation
        p.AssemblyLinearVelocity = v
        if not ground and ny < 1 then SIM.inSea = SIM.inSea + 1 end
        follow(ch)
    end
end

-- [sim world: sea]

-- [sim world: hitting and farm]

-- [sim world: christmas]

-- [sim world: self test]

-- [sim world: compatibility]
