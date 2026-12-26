--!nocheck
-- A fake Blox Fruits-like server and world for testing the hub. Every name and number here is TEST DATA chosen
-- to exercise code paths; none of it is a claim about the real game.
local Sim = ...
local T = Sim.types
local D = Sim.D
local E = Sim.Enum
local fmt = string.format
local typeof = Sim.typeof
local V3, CF = T.v3, T.CFrame

local W = Sim.world or {}
Sim.world = W
W.cfg = W.cfg or {}
local cfg = W.cfg
local function default(k, v) if cfg[k] == nil then cfg[k] = v end end
default("placeId", 2753915549)
default("level", 1)
default("beli", 25000)
default("fragments", 0)
default("points", 0)
default("questNear", 15)          -- StartQuest only works this close to the giver
default("questAnywhere", false)
default("hakiOwned", true)
default("pullWorks", false)       -- false: the server keeps putting client-moved mobs back
default("snapBackSpeed", 500)     -- studs/s averaged over 0.5 s; faster and the server pulls you back
default("mobDamage", 9)
default("mobAttackRange", 11)
default("mobAggroRange", 45)
default("netHitRange", 65)
default("meleeRange", 14)
default("respawnTime", 5)
default("mobRespawn", 6)
default("otherPlayers", 3)
default("netHits", true)          -- Modules.Net RE/RegisterHit deals damage
default("keyedHits", false)       -- the keyed hit remote exists and is the only one that counts
default("team", "Pirates")
default("ownerName", "SimPlayer")
default("userId", 123456789)

local Workspace = Sim.services.Workspace
local RS = Sim.services.ReplicatedStorage
local Players = Sim.services.Players
local Lighting = Sim.services.Lighting
local Teams = Sim.services.Teams
local CollectionService = Sim.services.CollectionService

-- validated construction (catches mistakes in this file the same way a script would)
local function new(class, props, parent)
    local o = Sim.create(class)
    for k, v in pairs(props or {}) do Sim.set(o, k, v) end
    if parent then Sim.setParent(o, parent) end
    return o
end
W.new = new

local function part(name, size, cf, parent, props)
    local p = new("Part", { Name = name, Size = size, CFrame = cf, Anchored = true }, nil)
    for k, v in pairs(props or {}) do Sim.set(p, k, v) end
    if parent then Sim.setParent(p, parent) end
    return p
end

-- ---------------------------------------------------------------------------
-- map
-- ---------------------------------------------------------------------------
local map = new("Folder", { Name = "Map" }, Workspace)
local enemies = new("Folder", { Name = "Enemies" }, Workspace)
local npcs = new("Folder", { Name = "NPCs" }, Workspace)
local wo = new("Folder", { Name = "_WorldOrigin" }, Workspace)
local spawnsF = new("Folder", { Name = "EnemySpawns" }, wo)
local locations = new("Folder", { Name = "Locations" }, wo)
local chestF = new("Folder", { Name = "ChestModels" }, Workspace)
local boats = new("Folder", { Name = "Boats" }, Workspace)
local seaBeasts = new("Folder", { Name = "SeaBeasts" }, Workspace)
W.folders = { map = map, enemies = enemies, npcs = npcs, spawns = spawnsF, locations = locations, chests = chestF, boats = boats }
part("WaterBase-Plane", V3(8000, 1, 8000), CF.new(0, -2, 0), map, { CanCollide = false, Transparency = 0.3 })
part("SeaFloor", V3(8000, 2, 8000), CF.new(0, -80, 0), map)

-- islands: name, center, size, quest line, mobs
W.islands = {
    { name = "Starter Island", pos = V3(0, 8, 0), size = V3(500, 16, 500), giver = "Bandit Quest Giver", givePos = V3(40, 18, 30),
        quest = "BanditQuest1", mobs = { { name = "Bandit", tag = true, lvl = 5, hp = 150, count = 5, idx = 1, req = 0, at = V3(150, 18, -60) } } },
    { name = "Jungle", pos = V3(-1300, 10, 500), size = V3(600, 20, 600), giver = "Adventurer", givePos = V3(-1240, 22, 560),
        quest = "JungleQuest", mobs = {
            { name = "Monkey", tag = true, lvl = 14, hp = 360, count = 6, idx = 1, req = 10, at = V3(-1450, 22, 400) },
            { name = "Gorilla", tag = true, lvl = 20, hp = 600, count = 8, idx = 2, req = 15, at = V3(-1180, 22, 300) },
            { name = "The Gorilla King", tag = true, lvl = 25, hp = 4000, count = 1, idx = 3, req = 20, at = V3(-1300, 22, 250), boss = true } } },
    { name = "Pirate Village", pos = V3(-1100, 10, 3900), size = V3(500, 20, 500), giver = "Pirate Village Quest Giver", givePos = V3(-1150, 22, 3950),
        quest = "BuggyQuest1", mobs = {
            { name = "Pirate", tag = false, lvl = 35, hp = 900, count = 8, idx = 1, req = 30, at = V3(-1000, 22, 3800) },
            { name = "Brute", tag = false, lvl = 45, hp = 1300, count = 8, idx = 2, req = 40, at = V3(-1200, 22, 3750) } } },
    { name = "Desert", pos = V3(1000, 10, 4300), size = V3(600, 20, 600), giver = "Desert Quest Giver", givePos = V3(950, 22, 4350),
        quest = "DesertQuest", mobs = {
            { name = "Desert Bandit", tag = true, lvl = 60, hp = 1800, count = 8, idx = 1, req = 60, at = V3(1100, 22, 4200) },
            { name = "Desert Officer", tag = true, lvl = 70, hp = 2400, count = 6, idx = 2, req = 75, at = V3(900, 22, 4150) } } },
    { name = "Frozen Village", pos = V3(1300, 30, -1300), size = V3(500, 20, 500), giver = "Villager", givePos = V3(1250, 42, -1250),
        quest = "SnowQuest", mobs = {
            { name = "Snow Bandit", tag = true, lvl = 90, hp = 3000, count = 7, idx = 1, req = 90, at = V3(1350, 42, -1400) },
            { name = "Snowman", tag = true, lvl = 100, hp = 3600, count = 7, idx = 2, req = 100, at = V3(1200, 42, -1450) } } },
}
for _, isl in ipairs(W.islands) do
    local model = new("Model", { Name = isl.name }, map)
    local ground = part("Ground", isl.size, CF.new(isl.pos), model, { Material = E.Material.Grass })
    Sim.set(model, "PrimaryPart", ground)
    isl.model, isl.ground = model, ground
    part(isl.name, V3(10, 1, 10), CF.new(isl.pos + V3(0, isl.size.Y / 2 + 1, 0)), locations, { Transparency = 1, CanCollide = false })
    for _, m in ipairs(isl.mobs) do
        part(m.name, V3(4, 1, 4), CF.new(m.at), spawnsF, { Transparency = 1, CanCollide = false })
    end
end
-- "Sea" and "Island N" style locations the farm should skip
part("Sea of Treats", V3(10, 1, 10), CF.new(3000, 5, 3000), locations, { Transparency = 1, CanCollide = false })

-- ---------------------------------------------------------------------------
-- teams, remotes, modules
-- ---------------------------------------------------------------------------
local pirates = new("Team", { Name = "Pirates", TeamColor = T.BrickColor.new("Bright red") }, Teams)
local marines = new("Team", { Name = "Marines", TeamColor = T.BrickColor.new("Bright blue") }, Teams)
W.teams = { Pirates = pirates, Marines = marines }

local remotes = new("Folder", { Name = "Remotes" }, RS)
local commF = new("RemoteFunction", { Name = "CommF_" }, remotes)
local commE = new("RemoteEvent", { Name = "CommE" }, remotes)
local redeem = new("RemoteFunction", { Name = "Redeem" }, remotes)
local modules = new("Folder", { Name = "Modules" }, RS)
local net = new("Folder", { Name = "Net" }, modules)
local regAttack = new("RemoteEvent", { Name = "RE/RegisterAttack" }, net)
local regHit = new("RemoteEvent", { Name = "RE/RegisterHit" }, net)
W.remotes = { commF = commF, commE = commE, redeem = redeem, regAttack = regAttack, regHit = regHit }
if cfg.keyedHits then
    local util = new("Folder", { Name = "Util" }, RS)
    local keyed = new("RemoteEvent", { Name = "Remote" }, util)
    Sim.methods.Instance.SetAttribute(keyed, "Id", 4417)
    W.remotes.keyed = keyed
    W.remotes.seed = new("RemoteFunction", { Name = "seed" }, net)
end

-- Quests module (TEST DATA in the layout the hub reads)
local questsModule = new("ModuleScript", { Name = "Quests" }, RS)
local questData = {}
for _, isl in ipairs(W.islands) do
    local tiers = {}
    for _, m in ipairs(isl.mobs) do
        tiers[m.idx] = { LevelReq = m.req, Name = m.name, Task = { [m.name] = m.count }, Reward = { Exp = m.req * 60 + 400, Beli = m.req * 30 + 300 } }
    end
    questData[isl.quest] = tiers
end
D[questsModule].module = questData
W.questData = questData

-- GuideModule: only the first two islands are listed, so the "learned giver" and "NPC near the camp" paths run too
local guide = new("ModuleScript", { Name = "GuideModule" }, RS)
local npcList = {}
for i = 1, 2 do
    local isl = W.islands[i]
    local levels = {}
    for _, m in ipairs(isl.mobs) do levels[#levels + 1] = m.req end
    npcList[CF.new(isl.givePos)] = { NPCName = isl.giver, Levels = levels, InternalQuestName = isl.quest }
end
D[guide].module = { Data = { NPCList = npcList } }

-- ---------------------------------------------------------------------------
-- characters
-- ---------------------------------------------------------------------------
local function buildRig(name, cf, hp)
    local model = new("Model", { Name = name })
    local hrp = part("HumanoidRootPart", V3(2, 2, 1), cf, model, { Transparency = 1, Anchored = false, CanCollide = false })
    local function limb(n, size, off)
        local p = part(n, size, cf * off, model, { Anchored = false })
        Sim.weld(hrp, p)
        return p
    end
    limb("Head", V3(2, 1, 1), CF.new(0, 2.5, 0))
    limb("UpperTorso", V3(2, 1.6, 1), CF.new(0, 0.8, 0))
    limb("LowerTorso", V3(2, 0.4, 1), CF.new(0, -0.2, 0))
    limb("LeftUpperArm", V3(1, 1.2, 1), CF.new(-1.5, 0.9, 0))
    limb("RightUpperArm", V3(1, 1.2, 1), CF.new(1.5, 0.9, 0))
    limb("LeftUpperLeg", V3(1, 1.6, 1), CF.new(-0.5, -1.4, 0))
    limb("RightUpperLeg", V3(1, 1.6, 1), CF.new(0.5, -1.4, 0))
    Sim.weld(hrp, hrp)
    local hum = new("Humanoid", { MaxHealth = hp, Health = hp, HipHeight = 2 }, model)
    new("Animator", {}, hum)
    Sim.set(model, "PrimaryPart", hrp)
    return model, hum, hrp
end
W.buildRig = buildRig

-- ---------------------------------------------------------------------------
-- local player
-- ---------------------------------------------------------------------------
local lp = Sim.create("Player", { Name = cfg.ownerName, DisplayName = "Sim", UserId = cfg.userId }, nil)
Sim.localPlayer = lp
Sim.setParent(lp, Players)
Sim.rawSet(lp, "Team", W.teams[cfg.team], true)
local backpack = new("Backpack", { Name = "Backpack" }, lp)
local playerGui = new("PlayerGui", { Name = "PlayerGui" }, lp)
local playerScripts = new("PlayerScripts", { Name = "PlayerScripts" }, lp)
new("StarterGear", { Name = "StarterGear" }, lp)
local data = new("Folder", { Name = "Data" }, lp)
local function val(class, name, v, parent) return new(class, { Name = name, Value = v }, parent or data) end
local dLevel = val("IntValue", "Level", cfg.level)
local dExp = val("IntValue", "Exp", 0)
local dPoints = val("IntValue", "Points", cfg.points)
local dBeli = val("IntValue", "Beli", cfg.beli)
local dFrag = val("IntValue", "Fragments", cfg.fragments)
val("StringValue", "DevilFruit", "")
val("StringValue", "Race", "Human")
val("IntValue", "SpawnPoint", 0)
local statsF = new("Folder", { Name = "Stats" }, data)
local statLv = {}
for _, n in ipairs({ "Melee", "Defense", "Sword", "Gun", "Demon Fruit" }) do
    local f = new("Folder", { Name = n }, statsF)
    statLv[n] = val("IntValue", "Level", 1, f)
end
W.data = { level = dLevel, exp = dExp, points = dPoints, beli = dBeli, frag = dFrag, stats = statLv }
local ls = new("Folder", { Name = "leaderstats" }, lp)
local lsBounty = val("IntValue", "Bounty/Honor", 0, ls)

-- the game's main ScreenGui with the quest window
local mainGui = new("ScreenGui", { Name = "Main", ResetOnSpawn = false }, playerGui)
local questFrame = new("Frame", { Name = "Quest", Visible = false, Size = T.udim2(0, 300, 0, 90), Position = T.udim2(0, 10, 0.3, 0) }, mainGui)
local qContainer = new("Frame", { Name = "Container", Size = T.udim2(1, 0, 1, 0), BackgroundTransparency = 1 }, questFrame)
local qTitleF = new("Frame", { Name = "QuestTitle", Size = T.udim2(1, 0, 0, 40), BackgroundTransparency = 1 }, qContainer)
local qTitle = new("TextLabel", { Name = "Title", Text = "", Size = T.udim2(1, 0, 1, 0) }, qTitleF)
local qReward = new("TextLabel", { Name = "QuestReward", Text = "", Size = T.udim2(1, 0, 0, 30), Position = T.udim2(0, 0, 0, 45) }, qContainer)
local xpBar = new("Frame", { Name = "Level", Size = T.udim2(0, 300, 0, 20), Position = T.udim2(0.5, -150, 1, -30) }, mainGui)
local xpText = new("TextLabel", { Name = "Exp", Text = "EXP 0/100", Size = T.udim2(1, 0, 1, 0) }, xpBar)
W.questGui = { frame = questFrame, title = qTitle }

local tools = {}
local function makeTool(name, tip, parent)
    local tool = new("Tool", { Name = name, ToolTip = tip, CanBeDropped = false }, nil)
    local h = part("Handle", V3(1, 1, 3), CF.identity, tool, { Anchored = false, CanCollide = false })
    if parent then Sim.setParent(tool, parent) end
    tools[name] = tool
    return tool
end
makeTool("Combat", "Melee", backpack)
makeTool("Katana", "Sword", backpack)
makeTool("Slingshot", "Gun", backpack)
local fruitTool = makeTool("Bomb-Bomb", "Blox Fruit", backpack)
new("RemoteEvent", { Name = "LeftClickRemote" }, fruitTool)
W.tools = tools

W.spawnCF = CF.new(0, 8 + 8 + 3, 0)
local character
local function spawnCharacter()
    local model, hum, hrp = buildRig(lp.Name, W.spawnCF, 100 + dLevel.Value * 20)
    character = model
    W.character = model
    D[hum].lastSafe = W.spawnCF
    Sim.setParent(model, Workspace)
    Sim.rawSet(lp, "Character", model)
    Sim.fireEvent(lp, "CharacterAdded", model)
    Sim.fireEvent(lp, "CharacterAppearanceLoaded", model)
    W.snap = { t = Sim.now, pos = W.spawnCF.Position, hist = {} }
    return model
end
W.spawnCharacter = spawnCharacter
local function killCharacter(why)
    local c = character
    if not c then return end
    W.deaths = (W.deaths or 0) + 1
    Sim.note("world", "local character died (" .. tostring(why) .. ")")
    Sim.task.delay(cfg.respawnTime, function()
        if character ~= c then return end
        -- tools held at death go back to the backpack in this world
        for _, t in ipairs(Sim.methods.Instance.GetChildren(c)) do
            if D[t].info.isA.Tool then Sim.setParent(t, backpack) end
        end
        Sim.fireEvent(lp, "CharacterRemoving", c)
        Sim.methods.Instance.Destroy(c)
        character = nil
        Sim.rawSet(lp, "Character", nil)
        Sim.task.wait(0.1)
        spawnCharacter()
    end)
end
Sim.onHumanoidDied = function(hum)
    local model = D[hum].parent
    if model == character then killCharacter("health reached 0") end
    if model and W.mobs and W.mobs[model] then W.mobDied(model) end
end

-- ---------------------------------------------------------------------------
-- other players
-- ---------------------------------------------------------------------------
W.others = {}
local otherNames = { "Player_Alpha", "Player_Beta", "Player_Gamma", "Player_Delta", "Player_Echo" }
for i = 1, cfg.otherPlayers do
    local p = Sim.create("Player", { Name = otherNames[i], DisplayName = otherNames[i], UserId = 1000 + i }, nil)
    Sim.setParent(p, Players)
    Sim.rawSet(p, "Team", i % 2 == 0 and marines or pirates, true)
    new("Backpack", { Name = "Backpack" }, p)
    local pdata = new("Folder", { Name = "Data" }, p)
    new("IntValue", { Name = "Level", Value = 500 * i }, pdata)
    local pos = V3(60 + i * 40, 19, 60 - i * 30)
    local model, hum = buildRig(otherNames[i], CF.new(pos), 5000)
    Sim.setParent(model, Workspace)
    Sim.rawSet(p, "Character", model)
    W.others[#W.others + 1] = { player = p, model = model, hum = hum, home = pos }
end

-- ---------------------------------------------------------------------------
-- NPCs, chests, fruits
-- ---------------------------------------------------------------------------
W.givers = {}
for _, isl in ipairs(W.islands) do
    local model, hum = buildRig(isl.giver, CF.new(isl.givePos), 1000)
    D[hum].props.DisplayName = isl.giver
    Sim.setParent(model, npcs)
    W.givers[isl.quest] = { model = model, pos = isl.givePos }
end
local dealer = buildRig("Blox Fruit Dealer", CF.new(70, 19, -20), 1000)
Sim.setParent(dealer, npcs)
new("ProximityPrompt", { ActionText = "Shop", ObjectText = "Blox Fruit Dealer" }, dealer.HumanoidRootPart)

W.chests = {}
local function spawnChest(i, pos)
    local model = new("Model", { Name = "Chest" .. tostring((i % 3) + 1) }, nil)
    local p = part("Chest", V3(3, 2.5, 2), CF.new(pos), model, { CanCollide = false })
    new("TouchTransmitter", { Name = "TouchInterest" }, p)
    Sim.set(model, "PrimaryPart", p)
    Sim.setParent(model, chestF)
    W.chests[p] = { model = model, value = 1000 * ((i % 3) + 1), i = i, pos = pos }
    Sim.serverHandlers[p] = function(player, by)
        local c = W.chests[p]
        if not c or not D[p] or D[p].destroyed then return end
        W.chests[p] = nil
        dBeli.Value = dBeli.Value + c.value
        W.chestsCollected = (W.chestsCollected or 0) + 1
        Sim.methods.Instance.Destroy(model)
        Sim.task.delay(30, function() spawnChest(c.i, c.pos) end)
    end
end
for i = 1, 6 do
    local isl = W.islands[(i % #W.islands) + 1]
    spawnChest(i, isl.pos + V3(-120 + i * 35, isl.size.Y / 2 + 1.5, 90))
end

local function dropFruit(name, pos)
    local tool = new("Tool", { Name = name, ToolTip = "Blox Fruit" }, nil)
    local h = part("Handle", V3(2, 2, 2), CF.new(pos), tool, { Anchored = false, CanCollide = false })
    new("TouchTransmitter", { Name = "TouchInterest" }, h)
    Sim.setParent(tool, Workspace)
    Sim.serverHandlers[h] = function(player, by)
        if D[tool] and not D[tool].destroyed and D[tool].parent == Workspace then
            Sim.setParent(tool, backpack)
            W.fruitsPicked = (W.fruitsPicked or 0) + 1
        end
    end
    return tool
end
W.dropFruit = dropFruit
Sim.task.delay(40, function() dropFruit("Spin Fruit", V3(-1250, 22, 520)) end)

-- berry bushes (tagged)
for i = 1, 3 do
    local bush = new("Model", { Name = "BerryBush" }, map)
    local b = part("Bush", V3(4, 4, 4), CF.new(W.islands[1].pos + V3(-60 - i * 15, 10, -100)), bush)
    Sim.set(bush, "PrimaryPart", b)
    local berry = part("Berry", V3(1, 1, 1), CF.new(W.islands[1].pos + V3(-60 - i * 15, 13, -100)), bush, { CanCollide = false })
    new("ProximityPrompt", { ActionText = "Pick" }, berry)
    Sim.methods.Instance.AddTag(bush, "BerryBush")
end

Lighting.Name = "Lighting"
new("Sky", { Name = "Sky", MoonTextureId = "rbxassetid://1111111" }, Lighting)

-- ---------------------------------------------------------------------------
-- mobs
-- ---------------------------------------------------------------------------
W.mobs = {}
W.kills = 0
W.killsByName = {}
local function mobName(m) return m.tag and fmt("%s [Lv. %d]", m.name, m.lvl) or m.name end
local function spawnMob(spec, home)
    local model, hum, hrp = buildRig(mobName(spec), CF.new(home), spec.hp)
    Sim.set(hum, "WalkSpeed", 16)
    Sim.setParent(model, enemies)
    W.mobs[model] = { spec = spec, home = home, hum = hum, hrp = hrp, serverCF = CF.new(home), lastHit = -1, attackT = 0, alive = true }
    return model
end
W.spawnMob = spawnMob
for _, isl in ipairs(W.islands) do
    for _, spec in ipairs(isl.mobs) do
        local n = spec.boss and 1 or 5
        for k = 1, n do
            local ang = k / n * math.pi * 2
            spawnMob(spec, spec.at + V3(math.cos(ang) * 25, 0, math.sin(ang) * 25))
        end
    end
end

-- quest state
W.quest = nil
local function questText()
    local q = W.quest
    if not q then return "" end
    local plural = q.count > 1 and (q.mob .. "s") or q.mob
    return fmt("Defeat %d %s (%d/%d)", q.count, plural, q.done, q.count)
end
local function showQuest()
    local q = W.quest
    Sim.set(questFrame, "Visible", q ~= nil)
    Sim.set(qTitle, "Text", q and questText() or "")
    Sim.set(qReward, "Text", q and fmt("Reward: %d Exp, %d Beli", q.exp, q.beli) or "")
end
local function expNeeded(level) return 60 + level * 25 end
local function addExp(n)
    local lvl, exp = dLevel.Value, dExp.Value + n
    while exp >= expNeeded(lvl) and lvl < 2800 do
        exp -= expNeeded(lvl)
        lvl += 1
        dPoints.Value = dPoints.Value + 3
    end
    if lvl ~= dLevel.Value then
        dLevel.Value = lvl
        W.levelUps = (W.levelUps or 0) + 1
    end
    dExp.Value = exp
    Sim.set(xpText, "Text", fmt("EXP %d/%d", exp, expNeeded(lvl)))
end
W.addExp = addExp

function W.mobDied(model)
    local m = W.mobs[model]
    if not m or not m.alive then return end
    m.alive = false
    W.mobs[model] = nil
    if m.lastHit > 0 and Sim.now - m.lastHit < 15 then
        W.kills += 1
        local base = m.spec.name
        W.killsByName[base] = (W.killsByName[base] or 0) + 1
        addExp(m.spec.lvl * 8)
        local q = W.quest
        if q and q.mob == base then
            q.done += 1
            if q.done >= q.count then
                W.questsDone = (W.questsDone or 0) + 1
                addExp(q.exp)
                dBeli.Value = dBeli.Value + q.beli
                W.quest = nil
            end
            showQuest()
        end
    end
    Sim.task.delay(1.2, function() if D[model] and not D[model].destroyed then Sim.methods.Instance.Destroy(model) end end)
    Sim.task.delay(cfg.mobRespawn, function() spawnMob(m.spec, m.home) end)
end

local function damageMob(model, amount, how)
    local m = W.mobs[model]
    if not m or not m.alive then return false end
    m.lastHit = Sim.now
    W.hits = (W.hits or 0) + 1
    W.hitsBy = W.hitsBy or {}
    W.hitsBy[how] = (W.hitsBy[how] or 0) + 1
    Sim.methods.Humanoid.TakeDamage(m.hum, amount)
    return true
end
W.damageMob = damageMob

local function myRoot() return character and Sim.findChild(character, "HumanoidRootPart") end
local function playerDamage()
    local melee = statLv.Melee.Value
    return 25 + dLevel.Value * 2 + melee * 1.5
end

-- the game's own combat script: a Tool swing registers an attack and the hits in front of you.
-- It runs as "game code" so the hub's remote hook sees it like a LocalScript call (checkcaller false).
local function gameSwing(tool)
    local root = myRoot()
    if not root then return end
    local list, head
    for model, m in pairs(W.mobs) do
        if m.alive and (Sim.getProp(m.hrp, "Position") - Sim.getProp(root, "Position")).Magnitude <= cfg.meleeRange then
            list = list or {}
            local h = Sim.findChild(model, "Head")
            head = head or h
            list[#list + 1] = { model, h }
        end
    end
    Sim.inGameScript = true
    local ok, err = pcall(function()
        regAttack:FireServer(0)
        if list then regHit:FireServer(head, list) end
    end)
    Sim.inGameScript = false
    if not ok then Sim.reportError("game combat script failed: " .. tostring(err), "", "game") end
end
Sim.onToolActivated = function(tool)
    if character and D[tool].parent == character then
        W.swings = (W.swings or 0) + 1
        gameSwing(tool)
    end
end

-- server side of the remotes
W.lastAttack = -10
W.attacksRegistered = 0
Sim.serverHandlers[regAttack] = function(player, ...)
    W.lastAttack = Sim.now
    W.attacksRegistered += 1
end
Sim.serverHandlers[regHit] = function(player, head, list, ...)
    if not cfg.netHits then return end
    if Sim.now - W.lastAttack > 1 then W.rejectedHits = (W.rejectedHits or 0) + 1 return end
    local root = myRoot()
    if not root then return end
    local seen = {}
    local function hit(model)
        if typeof(model) ~= "Instance" or seen[model] then return end
        seen[model] = true
        local m = W.mobs[model]
        if not m then return end
        local d = (Sim.getProp(m.hrp, "Position") - Sim.getProp(root, "Position")).Magnitude
        if d > cfg.netHitRange then W.farHits = (W.farHits or 0) + 1 return end
        -- one hit per mob per 0.08 s counts
        if Sim.now - (m.netT or -1) < 0.08 then W.throttledHits = (W.throttledHits or 0) + 1 return end
        m.netT = Sim.now
        damageMob(model, playerDamage() * 0.6, "net")
    end
    if typeof(head) == "Instance" and D[head] and D[head].parent then hit(D[head].parent) end
    if type(list) == "table" then
        for i = 1, math.min(#list, 12) do
            local e = list[i]
            if type(e) == "table" then hit(e[1]) end
        end
    end
end
Sim.serverHandlers[fruitTool.LeftClickRemote] = function(player, dir, n)
    if typeof(dir) ~= "Vector3" then return end
    local root = myRoot()
    if not root then return end
    for model, m in pairs(W.mobs) do
        local rel = Sim.getProp(m.hrp, "Position") - Sim.getProp(root, "Position")
        if m.alive and rel.Magnitude < 60 and rel.Unit:Dot(dir.Unit) > 0.8 then damageMob(model, playerDamage(), "click") end
    end
end
if W.remotes.seed then
    W.seedValue = 77
    Sim.serverHandlers[W.remotes.seed] = function() return W.seedValue end
    Sim.serverHandlers[W.remotes.keyed] = function(player, coded, key, head, list)
        local k = math.floor(Sim.services.Workspace:GetServerTimeNow() / 10 % 10) + 1
        local want = string.gsub("RE/RegisterHit", ".", function(c) return string.char(bit32.bxor(string.byte(c), k)) end)
        if coded ~= want or key ~= bit32.bxor(4417 + 909090, W.seedValue * 2) then W.badKeyed = (W.badKeyed or 0) + 1 return end
        if type(list) == "table" then
            for _, e in ipairs(list) do if type(e) == "table" and W.mobs[e[1]] then damageMob(e[1], playerDamage(), "keyed") end end
        end
    end
end

-- CommF_
W.commLog = {}
local fruitsForSale = { "Bomb-Bomb", "Spike-Spike", "Chop-Chop", "Spring-Spring", "Kilo-Kilo", "Smoke-Smoke", "Spin-Spin" }
local handlers = {}
function handlers.StartQuest(player, name, idx)
    local line = questData[name]
    local tier = line and line[idx]
    if not tier then return 0 end
    if W.quest then return 0 end
    if dLevel.Value < tier.LevelReq then return 0 end
    local root = myRoot()
    local giver = W.givers[name]
    if not cfg.questAnywhere then
        if not (root and giver) then return 0 end
        if (Sim.getProp(root, "Position") - giver.pos).Magnitude > cfg.questNear then W.questFar = (W.questFar or 0) + 1 return 0 end
    end
    W.quest = { name = name, idx = idx, mob = tier.Name, count = tier.Task[tier.Name], done = 0, exp = tier.Reward.Exp, beli = tier.Reward.Beli }
    W.questsTaken = (W.questsTaken or 0) + 1
    showQuest()
    return 1
end
function handlers.AbandonQuest()
    W.quest = nil
    showQuest()
    return true
end
function handlers.Buso()
    if not cfg.hakiOwned then return 0 end
    if character and not Sim.findChild(character, "HasBuso") then
        new("Folder", { Name = "HasBuso" }, character)
    end
    return 1
end
function handlers.AddPoint(player, stat, n)
    if not statLv[stat] then return 0 end
    n = math.floor(tonumber(n) or 0)
    if n < 1 or n > dPoints.Value then return 0 end
    dPoints.Value = dPoints.Value - n
    statLv[stat].Value = statLv[stat].Value + n
    return 1
end
function handlers.SetTeam(player, team)
    if not W.teams[team] then return 0 end
    Sim.rawSet(lp, "Team", W.teams[team])
    return 1
end
function handlers.Cousin(player, what)
    if what == "Buy" then
        if dBeli.Value < 5000 then return 0 end
        dBeli.Value = dBeli.Value - 5000
        local name = fruitsForSale[(W.cousinN or 0) % #fruitsForSale + 1]
        W.cousinN = (W.cousinN or 0) + 1
        makeTool(name, "Blox Fruit", backpack)
        return name
    end
    return 0
end
function handlers.GetFruits() return fruitsForSale end
function handlers.BuyItem(player, item)
    if type(item) ~= "string" then return 0 end
    if dBeli.Value < 1000 then return 0 end
    dBeli.Value = dBeli.Value - 1000
    makeTool(item, "Sword", backpack)
    return 1
end
function handlers.BuyHaki(player, what) return 1 end
function handlers.KenTalk() return 1 end
for _, cmd in ipairs({ "TravelMain", "TravelDressrosa", "TravelZou" }) do
    handlers[cmd] = function()
        local target = ({ TravelMain = 2753915549, TravelDressrosa = 4442272183, TravelZou = 7449423635 })[cmd]
        table.insert(Sim.teleports, { kind = "server:" .. cmd, placeId = target, t = Sim.now })
        return 1
    end
end
Sim.serverHandlers[commF] = function(player, cmd, ...)
    table.insert(W.commLog, { t = Sim.now, cmd = tostring(cmd), args = { ... } })
    local h = handlers[cmd]
    if not h then return nil end
    return h(player, ...)
end
Sim.serverHandlers[redeem] = function(player, code)
    if type(code) ~= "string" then return "Invalid" end
    return "Code expired"
end

-- ---------------------------------------------------------------------------
-- physics and server tick
-- ---------------------------------------------------------------------------
local G = 196.2
local function groundBelow(root, ignore)
    local params = T.RaycastParams()
    params.FilterDescendantsInstances = { ignore }
    params.FilterType = E.RaycastFilterType.Exclude
    local r = Sim.raycast(Sim.getProp(root, "Position"), V3(0, -6, 0), params)
    return r
end

local function stepCharacter(model, hum, root, dt)
    local d = D[root]
    if Sim.getProp(root, "Anchored") then return end
    local bv = Sim.methods.Instance.FindFirstChildOfClass(root, "BodyVelocity")
    if bv then
        local v = Sim.getProp(bv, "Velocity")
        Sim.rawSet(root, "AssemblyLinearVelocity", v, true)
        Sim.moveAssembly(root, Sim.getProp(root, "CFrame") + v * dt)
        return
    end
    local v = Sim.getProp(root, "AssemblyLinearVelocity")
    local pos = Sim.getProp(root, "Position")
    local hit = groundBelow(root, model)
    local standY = hit and (hit.Position.Y + Sim.getProp(hum, "HipHeight") + 1)
    if hit and pos.Y <= standY + 0.05 and v.Y <= 0 then
        -- standing
        if pos.Y < standY then Sim.moveAssembly(root, Sim.getProp(root, "CFrame") + V3(0, standY - pos.Y, 0)) end
        Sim.rawSet(root, "AssemblyLinearVelocity", V3(v.X * 0.5, 0, v.Z * 0.5), true)
        D[hum].airborne = false
    else
        v = V3(v.X, math.max(v.Y - G * dt, -250), v.Z)
        local newPos = pos + v * dt
        if pos.Y > -1 and newPos.Y < -1 then
            -- water: swim at the surface
            newPos = V3(newPos.X, -1, newPos.Z)
            v = V3(v.X, 0, v.Z)
        end
        Sim.rawSet(root, "AssemblyLinearVelocity", v, true)
        Sim.moveAssembly(root, Sim.getProp(root, "CFrame") + (newPos - pos))
        D[hum].airborne = true
    end
    -- Humanoid:MoveTo walking
    local mt = D[hum].moveTarget
    if mt then
        local cur = Sim.getProp(root, "Position")
        local flat = V3(mt.pos.X - cur.X, 0, mt.pos.Z - cur.Z)
        local ws = Sim.getProp(hum, "WalkSpeed")
        if flat.Magnitude < 1 or Sim.now - mt.t > 8 then
            D[hum].moveTarget = nil
            Sim.fireEvent(hum, "MoveToFinished", flat.Magnitude < 1)
        else
            Sim.moveAssembly(root, Sim.getProp(root, "CFrame") + flat.Unit * math.min(ws * dt, flat.Magnitude))
        end
    end
end

local function mobTick(dt)
    local root = myRoot()
    local rootPos = root and Sim.getProp(root, "Position")
    for model, m in pairs(W.mobs) do
        if m.alive and D[model] and not D[model].destroyed then
            local hrp = m.hrp
            local cur = Sim.getProp(hrp, "CFrame")
            -- the server's copy: client writes stick only when pulling works
            if not cfg.pullWorks then
                if (cur.Position - m.serverCF.Position).Magnitude > 0.5 then
                    W.mobSnaps = (W.mobSnaps or 0) + 1
                    Sim.moveAssembly(hrp, m.serverCF)
                    cur = m.serverCF
                end
            end
            local target = rootPos
            local targetHum = character and Sim.methods.Instance.FindFirstChildOfClass(character, "Humanoid")
            local pos = cur.Position
            local nextPos = pos
            if target and (target - pos).Magnitude < cfg.mobAggroRange and targetHum and Sim.getProp(targetHum, "Health") > 0 then
                local flat = V3(target.X - pos.X, 0, target.Z - pos.Z)
                if flat.Magnitude > 4 then nextPos = pos + flat.Unit * math.min(16 * dt, flat.Magnitude - 4) end
                if (target - pos).Magnitude <= cfg.mobAttackRange and Sim.now - m.attackT > 1.4 then
                    m.attackT = Sim.now
                    W.mobHitsOnPlayer = (W.mobHitsOnPlayer or 0) + 1
                    Sim.methods.Humanoid.TakeDamage(targetHum, cfg.mobDamage + m.spec.lvl * 0.05)
                end
            else
                local back = m.home - pos
                if V3(back.X, 0, back.Z).Magnitude > 3 then nextPos = pos + V3(back.X, 0, back.Z).Unit * math.min(10 * dt, back.Magnitude) end
            end
            if nextPos ~= pos then
                local ncf = CF.new(nextPos) * cur.Rotation
                m.serverCF = ncf
                Sim.moveAssembly(hrp, ncf)
            elseif cfg.pullWorks then
                m.serverCF = cur
            end
        end
    end
end

-- anti-cheat: average speed over the last 0.5 s above the limit pulls you back to where you were
local function snapCheck()
    local root = myRoot()
    if not root or not W.snap then return end
    local s = W.snap
    local pos = Sim.getProp(root, "Position")
    table.insert(s.hist, { t = Sim.now, pos = pos })
    while #s.hist > 0 and Sim.now - s.hist[1].t > 0.5 do table.remove(s.hist, 1) end
    local first = s.hist[1]
    if first and Sim.now - first.t > 0.3 then
        local speed = (pos - first.pos).Magnitude / (Sim.now - first.t)
        if speed > cfg.snapBackSpeed then
            W.snapBacks = (W.snapBacks or 0) + 1
            Sim.moveAssembly(root, CF.new(first.pos) * Sim.getProp(root, "CFrame").Rotation)
            s.hist = {}
            return
        end
    end
end

local function othersTick(dt)
    for i, o in ipairs(W.others) do
        local hrp = Sim.findChild(o.model, "HumanoidRootPart")
        if hrp then
            local t = Sim.now * 0.3 + i
            local p = o.home + V3(math.cos(t) * 20, 0, math.sin(t) * 20)
            Sim.moveAssembly(hrp, CF.new(p))
        end
    end
end

-- real touches: the character overlapping a part that has a touch handler (chests, fruits) fires it once
local touching = setmetatable({}, { __mode = "k" })
local function touchTick()
    local root = myRoot()
    if not root then return end
    local rp = Sim.getProp(root, "Position")
    for p, h in pairs(Sim.serverHandlers) do
        local d = D[p]
        if d and not d.destroyed and d.info.isA.BasePart and Sim.methods.Instance.FindFirstChildOfClass(p, "TouchTransmitter") then
            local rel = Sim.getProp(p, "CFrame"):PointToObjectSpace(rp)
            local s = Sim.getProp(p, "Size") / 2 + V3(1.5, 2.5, 1.5)
            local inside = math.abs(rel.X) <= s.X and math.abs(rel.Y) <= s.Y and math.abs(rel.Z) <= s.Z
            if inside and not touching[p] then
                touching[p] = true
                W.physicalTouches = (W.physicalTouches or 0) + 1
                local ok, err = pcall(h, lp, root, p)
                if not ok then Sim.reportError("touch handler failed: " .. tostring(err), "", "server") end
            elseif not inside then
                touching[p] = nil
            end
        end
    end
end

function W.addPlayer(name, pos)
    local p = Sim.create("Player", { Name = name, DisplayName = name, UserId = 5000 + #W.others }, nil)
    Sim.setParent(p, Players)
    new("Backpack", { Name = "Backpack" }, p)
    local model, hum = buildRig(name, CF.new(pos or V3(30, 19, 30)), 5000)
    Sim.setParent(model, Workspace)
    Sim.rawSet(p, "Character", model)
    W.others[#W.others + 1] = { player = p, model = model, hum = hum, home = pos or V3(30, 19, 30) }
    Sim.fireEvent(Players, "PlayerAdded", p)
    return p
end
function W.removePlayer(p)
    for i, o in ipairs(W.others) do
        if o.player == p then
            table.remove(W.others, i)
            Sim.fireEvent(Players, "PlayerRemoving", p)
            Sim.methods.Instance.Destroy(o.model)
            Sim.methods.Instance.Destroy(p)
            return true
        end
    end
    return false
end

local serverAcc = 0
function W.physicsStep(dt)
    if character and D[character] and not D[character].destroyed then
        local hum = Sim.methods.Instance.FindFirstChildOfClass(character, "Humanoid")
        local root = myRoot()
        if hum and root and Sim.getProp(hum, "Health") > 0 then
            stepCharacter(character, hum, root, dt)
            local p = Sim.getProp(root, "Position")
            if p.Y < Sim.getProp(Workspace, "FallenPartsDestroyHeight") then
                Sim.methods.Humanoid.TakeDamage(hum, 1e9)
            end
        end
    end
    serverAcc += dt
    if serverAcc >= 0.1 then
        local step = serverAcc
        serverAcc = 0
        mobTick(step)
        snapCheck()
        othersTick(step)
        touchTick()
    end
end

function Sim.networkOwned(p)
    local root = myRoot()
    if not root then return false end
    return (Sim.getProp(p, "Position") - Sim.getProp(root, "Position")).Magnitude < 150 and cfg.pullWorks
end

-- ---------------------------------------------------------------------------
-- HTTP
-- ---------------------------------------------------------------------------
W.jobs = {}
for i = 1, 30 do W.jobs[i] = { id = fmt("%08x-0000-4000-8000-%012x", 0x1000 + i, i * 7919), playing = (i * 5) % 12, maxPlayers = 12, ping = 60 + i, fps = 59.9 } end
Sim.jobId = W.jobs[1].id
Sim.placeId = cfg.placeId
Sim.gameId = 994732206
function Sim.httpResponder(method, url, body, headers)
    local json = Sim.json
    if string.find(url, "games.roblox.com/v1/games/%d+/servers/Public") then
        local list = {}
        for _, j in ipairs(W.jobs) do list[#list + 1] = j end
        return json.encode({ data = list }), 200
    end
    if string.find(url, "presence.roblox.com/v1/presence/users") then
        return json.encode({ userPresences = { { userPresenceType = 2, placeId = cfg.placeId, gameId = W.jobs[3].id, userId = 1 } } }), 200
    end
    if string.find(url, "users.roblox.com") then
        return json.encode({ data = { { id = 4242, name = "SomeUser", displayName = "SomeUser" } } }), 200
    end
    if string.find(url, "discord.com/api/webhooks") or string.find(url, "discordapp.com/api/webhooks") then
        W.webhooks = W.webhooks or {}
        table.insert(W.webhooks, { url = url, body = body, t = Sim.now })
        return "", 204
    end
    if string.find(url, "raw.githubusercontent.com") and Sim.hubSource then
        return Sim.hubSource, 200
    end
    return "Not Found", 404
end

spawnCharacter()
return Sim
