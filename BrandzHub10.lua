--[[
    Brandz Hub 9  -  Blox Fruits hub for Delta (single-file Luau) | Update 31 diagnostics  (no key)
    Author : Gorilla
    Run    : paste into Delta and execute, or  loadstring(readfile("BFHub.lua"))()

    9.1: one interface for phones and PCs in the look of the new loading screen (live system check, sidebar with
    line icons, search over every control, popup dropdowns, typed slider values, collapsible sections, themes,
    resizable window, toast stack), on the same tab API as 8.0. What was fixed since 8.0 is listed in Misc > About.
    The icons are three small PNG files the hub writes to the executor's workspace folder (BFHub_*.png) and shows
    with getcustomasset; without that function they are drawn from frames.
    9.2: Farm > Hit storm (vihieufarm's hit loop: every frame, every body part of every mob in range, 1-6 calls a frame,
    keyed twin) and Farm > Freeze mobs (mobs this client simulates are held still). One Click turns both on.
    Neither was run in Roblox: the storm's remote names and arguments come from vihieufarm, not from a measured build.
    Tested only in rbxsim (rbxsim/README.md), a simulated Roblox client with a made-up Blox Fruits-like world:
    every control of every tab tapped, farm runs, phone and PC screens. That proves the script runs and the
    interface works; it proves nothing about the real game's paths, remotes or anti-cheat.
    9.2g: Sea rebuilt on vihieufarm's sea code (own boat, team-aware BuyBoat with the server's answer shown, sitting,
    sailing by moving you with the boat, fights on sea mobs / sea beasts / enemy boats with aimed skills), boat fly
    reads the seat's joystick input on phones and turns the boat's float movers off, Teleport and reset only on
    island trips (never Santa, chimneys, gifts or the sea) with two ways to die there, One Click brings and hits every
    kind of mob. Again rbxsim only: none of it ran in Roblox.
    9.2h: a Test tab (quick or full self test of every area, one report with the last 200 Console lines to send, and
    a check that you run the newest build). Re-execute after a server hop loads this file (it loaded 9.1 from old
    branches). Every trip stays above the sea, a trip that ends over the sea leaves you floating, and places behind
    a door (Cursed Ship and others) are reached through the game's own entrance call. Anti snap-back keeps the lower
    speed for the rest of the trip. Teleport and reset has three ways per place and counts a reset only after a new
    character. Turning a farm off stops its trip; farm spots stay out of the water. Sea: your boat is found by owner,
    UserId or seat, no repeat purchases, skill aim also without hookmetamethod. PvP silent aim rewrites the skill and
    gun calls (camera fallback without a hook). Raids stop when the raid ends. Christmas: real chimneys instead of
    the sky; chimney delivery and the free North Pole fruit take priority. Panic keeps settings that start on.
    Again rbxsim only: none of it ran in Roblox.

    STATUS - read before trusting any game-specific feature
    * Generic features (UI, ESP, movement, teleport spots, server tools, remote logger)
      use only public Roblox APIs and no Blox Fruits data.
    * Update 31 compatibility tools report live client observations only; they do not
      assume undocumented remotes, fruit internals, or server-side behavior.
    * Every Blox Fruits specific value lives in the Config block below, tagged:
        recalled = from memory of public scripts, NOT measured on a current build
        UNSET    = deliberately empty; the dependent feature stays gated
      Misc > "Resolver status" probes every path at runtime and prints OK / MISSING.
    * This file was never run inside Roblox or Delta by its author.
]]

if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
while not Players.LocalPlayer do task.wait() end
local LocalPlayer = Players.LocalPlayer
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local Lighting = game:GetService("Lighting")
local VirtualUser = game:GetService("VirtualUser")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")

local GENV = (type(getgenv) == "function" and getgenv()) or _G
if type(GENV.BFHub) == "table" and type(GENV.BFHub.Unload) == "function" then
    pcall(GENV.BFHub.Unload)
end
local VERSION = "9.2h"

-- Executor capabilities, each feature-detected (Delta builds differ).
local Cap = {
    hook = type(hookmetamethod) == "function" and type(getnamecallmethod) == "function",
    checkcaller = type(checkcaller) == "function",
    gethui = type(gethui) == "function",
    files = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function",
    hiddenprop = type(sethiddenproperty) == "function",
    touch = type(firetouchinterest) == "function",
    images = type(getcustomasset) == "function",
    clipboard = (type(setclipboard) == "function" and setclipboard) or (type(toclipboard) == "function" and toclipboard) or nil,
    http = (type(request) == "function" and request) or (type(http_request) == "function" and http_request) or nil,
}
Cap.queue = (type(queue_on_teleport) == "function" and queue_on_teleport)
    or (type(syn) == "table" and type(syn.queue_on_teleport) == "function" and syn.queue_on_teleport) or nil

-- Device detection: any touch-capable device uses touch-first controls.
-- Android tablets with a hardware keyboard still need touch-friendly UI.
local Platform = {}
;(function()
    local touch, kb = UserInputService.TouchEnabled, UserInputService.KeyboardEnabled
    Platform.mobile = touch
    Platform.name = touch and (kb and "Touch device (keyboard)" or "Touch device") or "PC"
    local ok, ex = pcall(function() return identifyexecutor() end)
    Platform.executor = (ok and type(ex) == "string" and ex ~= "") and ex or "unknown executor"
end)()

local X = {}  -- v1.3 extras live here to stay under Luau's 200-locals limit
-- greets the owner by that name on the loading screen and the Info tab (cosmetic, not access control)
X.isOwner = string.lower(LocalPlayer.Name) == "brand_fam666"
local UI = {} -- handles of widgets that other code needs to update

-- #region PURE (no Roblox objects except typeof; kept separate so it can be tested alone)
local function clampNum(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function roundTo(v, step)
    if step and step > 0 then
        local r = math.floor(v / step + 0.5) * step
        -- 3 * 0.05 is 0.15000000000000002 in floating point: keep only as many decimals as the step has
        local dec, s = 0, step
        while dec < 6 and math.abs(s - math.floor(s + 0.5)) > 1e-9 do
            s = s * 10
            dec = dec + 1
        end
        if dec > 0 then r = tonumber(string.format("%." .. dec .. "f", r)) or r end
        return r
    end
    return v
end

local function isFiniteNum(n)
    return type(n) == "number" and n == n and n > -1e9 and n < 1e9
end

local function formatValue(v, depth)
    depth = depth or 0
    local t = typeof(v)
    if t == "string" then
        local s = v
        if #s > 48 then s = string.sub(s, 1, 48) .. "..." end
        s = (string.gsub(s, "%c", "?"))
        return '"' .. s .. '"'
    elseif t == "table" then
        if depth >= 1 then return "{...}" end
        local parts, n = {}, 0
        for k, val in pairs(v) do
            n = n + 1
            if n > 6 then
                parts[#parts + 1] = "..."
                break
            end
            parts[#parts + 1] = "[" .. formatValue(k, depth + 1) .. "]=" .. formatValue(val, depth + 1)
        end
        return "{" .. table.concat(parts, ", ") .. "}"
    elseif t == "Instance" then
        local ok, name = pcall(function() return v:GetFullName() end)
        if ok then return "<" .. name .. ">" end
        return "<Instance>"
    end
    return tostring(v)
end

local function validateQuests(list)
    local valid, errors = {}, {}
    if type(list) ~= "table" then
        return valid, { "Config.Quests is not a table" }
    end
    for i, q in ipairs(list) do
        local problem
        if type(q) ~= "table" then
            problem = "not a table"
        elseif not isFiniteNum(q.minLevel) or not isFiniteNum(q.maxLevel) then
            problem = "minLevel/maxLevel must be numbers"
        elseif q.minLevel > q.maxLevel then
            problem = "minLevel is greater than maxLevel"
        elseif type(q.mob) ~= "string" or q.mob == "" then
            problem = "mob must be a non-empty string"
        elseif type(q.quest) ~= "string" or q.quest == "" then
            problem = "quest must be a non-empty string"
        elseif not isFiniteNum(q.index) then
            problem = "index must be a number"
        elseif q.giver ~= nil and typeof(q.giver) ~= "Vector3" then
            problem = "giver must be a Vector3 or nil"
        end
        if problem then
            errors[#errors + 1] = "Config.Quests[" .. i .. "]: " .. problem
        else
            valid[#valid + 1] = q
        end
    end
    return valid, errors
end

local function pickQuest(valid, level)
    for _, q in ipairs(valid) do
        if level >= q.minLevel and level <= q.maxLevel then
            return q
        end
    end
    return nil
end

local function makeRateLimiter(limitPerSecond)
    local second, counts = -1, {}
    return function(key, now)
        local s = math.floor(now)
        if s ~= second then
            second = s
            counts = {}
        end
        local c = (counts[key] or 0) + 1
        counts[key] = c
        return c <= limitPerSecond
    end
end

-- Reads the game's quest module table. Layout is RECALLED, not measured:
--   Quests[questName][index] = { LevelReq = number, Task = { [mobName] = count }, ... }
local function parseQuestModule(data)
    local out = {}
    if type(data) ~= "table" then return out end
    for questName, tiers in pairs(data) do
        if type(questName) == "string" and type(tiers) == "table" then
            for idx, t in pairs(tiers) do
                if isFiniteNum(idx) and type(t) == "table" and isFiniteNum(t.LevelReq) and type(t.Task) == "table" then
                    local mob, best = nil, -1
                    for k, v in pairs(t.Task) do
                        if type(k) == "string" and isFiniteNum(v) and v > best then mob, best = k, v end
                    end
                    if mob then
                        out[#out + 1] = { minLevel = t.LevelReq, mob = mob, quest = questName, index = idx, count = best }
                    end
                end
            end
        end
    end
    return out
end

-- entries must be sorted by minLevel, highest first
local function pickFromDB(entries, level, available, prefer)
    local best
    for _, q in ipairs(entries) do
        if best and q.minLevel < best.minLevel then break end
        if q.minLevel <= level and available(q.mob, q.count) then
            if not prefer or prefer(q) then return q end
            best = best or q
        end
    end
    return best
end

-- "k/N" from a quest window text: the last such pair, nil when there is none or it makes no sense
function X.questProgress(text)
    if type(text) ~= "string" then return nil end
    local done, need
    for a, b in string.gmatch(text, "(%d+)%s*/%s*(%d+)") do done, need = tonumber(a), tonumber(b) end
    if done and need and need > 0 and need <= 1000 and done <= need then return done, need end
    return nil
end

local function encodeArg(v)
    local t = typeof(v)
    if t == "string" or t == "boolean" then
        return { t = t, v = v }
    elseif t == "number" then
        if isFiniteNum(v) then return { t = t, v = v } end
        return nil
    elseif t == "nil" then
        return { t = "nil" }
    elseif t == "Vector3" then
        return { t = "v3", x = v.X, y = v.Y, z = v.Z }
    elseif t == "CFrame" then
        local c = { v:GetComponents() }
        for i = 1, 12 do
            if not isFiniteNum(c[i]) then return nil end
        end
        return { t = "cf", c = c }
    elseif t == "Instance" then
        return { t = "inst", p = v:GetFullName() }
    end
    return nil
end

local function decodeArg(d, resolve)
    if type(d) ~= "table" then return nil, false end
    local t = d.t
    if t == "string" and type(d.v) == "string" then return d.v, true end
    if t == "number" and isFiniteNum(d.v) then return d.v, true end
    if t == "boolean" and type(d.v) == "boolean" then return d.v, true end
    if t == "nil" then return nil, true end
    if t == "v3" and isFiniteNum(d.x) and isFiniteNum(d.y) and isFiniteNum(d.z) then
        return Vector3.new(d.x, d.y, d.z), true
    end
    if t == "cf" and type(d.c) == "table" and #d.c == 12 then
        for i = 1, 12 do
            if not isFiniteNum(d.c[i]) then return nil, false end
        end
        return CFrame.new(table.unpack(d.c, 1, 12)), true
    end
    if t == "inst" and type(d.p) == "string" then
        local inst = resolve(d.p)
        if inst then return inst, true end
    end
    return nil, false
end

local function validMacroStep(s)
    return type(s) == "table" and type(s.path) == "string"
        and (s.method == "FireServer" or s.method == "InvokeServer")
        and isFiniteNum(s.n) and s.n >= 0 and s.n <= 20
        and type(s.args) == "table" and isFiniteNum(s.dt)
end
-- #endregion PURE

-- ============================================================================
-- Config: every build-dependent value. Nothing here was measured on a live build.
-- ============================================================================
local Config = {
    -- recalled: Blox Fruits place ids per sea
    Places = {
        [2753915549] = "Sea 1",
        [4442272183] = "Sea 2",
        [7449423635] = "Sea 3",
        -- 9.2g: the newer place ids, from vihieufarm's world check (read Dec 2026). Without them a server on these ids
        -- was "unknown sea" for the Sea tab, the island hunter and One Click.
        [85211729168715] = "Sea 1",
        [79091703265657] = "Sea 2",
        [100117331123089] = "Sea 3",
    },
    -- recalled: first argument of ReplicatedStorage.Remotes.CommF_:InvokeServer(...)
    Commands = {
        StartQuest = "StartQuest", -- then: questName, questIndex
        Haki = "Buso",
        AbandonQuest = "AbandonQuest",
        AddPoint = "AddPoint",     -- then: statName, amount
        SetTeam = "SetTeam",       -- then: "Pirates" or "Marines"
        RandomFruit = { "Cousin", "Buy" },
        -- recalled: sea travel commands
        Travel = { ["Sea 1"] = { "TravelMain" }, ["Sea 2"] = { "TravelDressrosa" }, ["Sea 3"] = { "TravelZou" } },
    },
    -- recalled: stat names accepted by AddPoint
    Stats = { "Melee", "Defense", "Sword", "Gun", "Demon Fruit" },
    -- recalled/guess: dropped fruits are Tools or Models directly under Workspace whose name contains this
    FruitPattern = "Fruit",
    -- recalled/guess: chest objects contain this in their name (Workspace.ChestModels or Workspace)
    ChestPattern = "Chest",
    -- recalled/guess: Workspace folders that hold sea beasts / event targets
    SeaFolders = { "SeaBeasts" },
    -- recalled/guess: lowercase substrings of Workspace.Enemies children that belong to sea events
    SeaEnemyPatterns = { "terrorshark", "piranha", "fish crew", "seabeast",
        -- 9.2d, from vihieufarm's sea checks (read Dec 2026): Shark, Haunted Crew Member, FishBoat, PirateBrigade /
        -- PirateGrandBrigade in workspace.Enemies
        "shark", "haunted crew", "fishboat", "piratebrigade", "pirategrandbrigade" },
    -- 9.2d Sea event, from vihieufarm (read Dec 2026; that script's values, not checked on your build):
    --   your boat: a child of workspace.Boats whose Owner value is your name; buy: CommF_:InvokeServer("BuyBoat", <name>)
    --   next to a boat dealer; the Sea 3 dealer it flies to; the Sea 3 danger zones it sails to (Lv 1 to Lv 6).
    SeaEvent = {
        BuyCommand = "BuyBoat",
        Boats = { "Guardian", "PirateGrandBrigade", "MarineGrandBrigade", "PirateBrigade", "MarineBrigade", "PirateSloop", "MarineSloop", "Beast Hunter" },
        -- lowercase parts of an NPC name in workspace.NPCs / ReplicatedStorage.NPCs, best first (guesses; the Sea 3
        -- spot below is vihieufarm's). Sea > "Sea diagnose" lists every NPC with "boat" in its name.
        DealerNames = { "boat dealer", "boat" },
        Dealer = { ["Sea 3"] = Vector3.new(-16927.451, 9.086, 433.864) },
        DealerReach = 12,
        -- 9.2g fights, vihieufarm's numbers (read Dec 2026, not checked on your build):
        BeastHover = 200,       -- sea beasts: hover this high over workspace.Map["WaterBase-Plane"], above the beast
        SkillRange = 500,       -- skills on a sea beast within this distance
        BoatSkillRange = 150,   -- skills on an enemy boat within this distance (aimed at its Engine)
        BoatOffset = {          -- where to stand: Engine.CFrame * this
            FishBoat = Vector3.new(0, -50, -25),
            PirateBrigade = Vector3.new(0, -30, -10),
            PirateGrandBrigade = Vector3.new(0, -50, -50) },
        -- per weapon type the keys pressed, in this order; the tool is picked by its ToolTip (TipOf)
        Skills = { { "Melee", { "Z", "X", "C" } }, { "Sword", { "Z", "X" } }, { "Devil Fruit", { "Z", "X", "C", "V", "F" } }, { "Gun", { "Z", "X" } } },
        SkillGap = 0.35, EquipWait = 0.2, KeyHold = 0.1,
        -- 9.2h: the cursor aim (no hook) counts as on target within this angle, seen from the camera
        AimMaxAngle = 4,
        -- 9.2h: after this many failed purchases in a row the automatic buying waits BuyFailPause s ("Buy boat now" still works)
        BuyFailMax = 3, BuyFailPause = 300,
        -- 9.2h: a boat that shows up this close to the dealer right after a purchase is taken as yours, even when its
        -- Owner value does not match you (so a different Owner format cannot make the hub buy boat after boat)
        AdoptRadius = 400,
        -- Sea 2 has no danger-zone list: sail this far straight out from where sailing started, then wait there (my choice)
        SailOut = 4000,
        Zones = { -- Sea 3 only
            ["Lv 1"] = Vector3.new(-21998.375, 30.0006084, -682.309143),
            ["Lv 2"] = Vector3.new(-26779.5215, 30.0005474, -822.858032),
            ["Lv 3"] = Vector3.new(-31171.957, 30.0001011, -2256.93774),
            ["Lv 4"] = Vector3.new(-34054.6875, 30.2187767, -2560.12012),
            ["Lv 5"] = Vector3.new(-38887.5547, 30.0004578, -2162.99023),
            ["Lv 6"] = Vector3.new(-44541.7617, 30.0003204, -1244.8584),
        },
        ZoneOrder = { "Lv 1", "Lv 2", "Lv 3", "Lv 4", "Lv 5", "Lv 6" },
    },

    -- Optional manual overrides, checked before anything else. Empty by default: the quest list is read at runtime from the game's own Quests module (see QuestDB).
    -- How to fill it (per quest giver):
    --   1. Misc > Remote logger ON, talk to the quest NPC and accept the quest. The Console tab shows the
    --      CommF_:InvokeServer("StartQuest", <quest>, <index>) call. Copy those two arguments.
    --   2. Misc > List enemies prints the exact mob names currently spawned in workspace.Enemies.
    --   3. Stand next to the NPC and press Misc > Copy position, then paste it as giver.
    --   Entry: { minLevel = 1, maxLevel = 9, mob = "<exact name>", quest = "<arg1>", index = <arg2>, giver = Vector3.new(x, y, z) }
    Quests = {},

    RemoteLogRatePerSecond = 3,
    -- Where "Re-execute after teleport" gets the hub from: the first address that answers with a script is run, then
    -- BFHub.lua in the executor's workspace folder. Put your own address first if you change the script.
    -- 9.2h: this branch's file. Until 9.2g these were BrandzHub9.lua on main and on another branch, which serve version
    -- 9.1: every server hop with "Re-execute after teleport" on started that old hub instead of this one.
    LoaderUrls = {
        "https://raw.githubusercontent.com/hdhkd4549-ctrl/Walking-Dead-game/claude/keen-keller-t19olz/BrandzHub10.lua",
    },
    SpotsFile = "BFHub_spots.json",
    GiversFile = "BFHub_givers.json",
    MacroFile = "BFHub_macros.json",
    SettingsFile = "BFHub_settings.json",
    LogFile = "BFHub_log.txt",

    -- Special sea islands. Patterns are lowercase substrings of child names under workspace.Map,
    -- workspace._WorldOrigin.Locations and workspace itself. Recalled from public scripts, unverified:
    -- Mirage is usually "MysticIsland", Kitsune "KitsuneIsland", Prehistoric "PrehistoricIsland".
    SpecialIslands = {
        { key = "mirage", title = "Mirage Island", patterns = { "mystic", "mirage" } },
        { key = "kitsune", title = "Kitsune Island", patterns = { "kitsune" } },
        { key = "prehistoric", title = "Prehistoric Island", patterns = { "prehistoric" } },
    },

    -- Server Finder. Every name below is recalled from public scripts and UNVERIFIED on a live build.
    -- Matching is a case-insensitive substring of the model/NPC name, so if a target never matches,
    -- stand next to it, run Misc > List enemies (bosses) or ESP > Log NPC names (NPCs), or use Dex, and fix the text here.
    FinderBosses = {
        "Dough King", "Cake Prince", "rip_indra True Form", "Soul Reaper", "Darkbeard", "Cursed Captain",
        "Tyrant of the Skies", "Order", "Don Swan", "Greybeard", "Beautiful Pirate", "Island Empress",
        "Kilo Admiral", "Captain Elephant", "Diablo", "Deandre", "Urban", "Krampus",
    },
    -- NPCs that only exist in some servers. Searched under workspace.NPCs only.
    FinderNpcs = {
        { key = "swords", title = "Legendary Sword Dealer (Shisui / Wando / Saddi)", patterns = { "legendary sword" } },
        { key = "auras", title = "Master of Auras (Haki colors)", patterns = { "master of auras", "barista cousin" } },
    },
    -- 2x XP codes, minutes each. First group: named by code lists of December 2026. Second group: recalled, may be expired.
    -- No stat-reset codes in here on purpose.
    -- Max level, told by the user (Dec 2026): from level 2800 normal XP stops, the XP bar reads "Secret Levels Available!",
    -- and the last levels to 3000 come from the 40 First Sea Island Secrets (5 levels each). Text match is lower case.
    -- Keyed hit call, as the public script "vihieufarm" (github hieuhieu989/hieuhieu, read Dec 2026) sends it. NOT measured on a
    -- build: names, arguments and the key formula are taken from that script. The hub only keeps this way if it lowers enemy HP.
    --   1. Modules.Net["RE/RegisterAttack"]:FireServer()
    --   2. Modules.Net["RE/RegisterHit"]:FireServer(head, {{model, part}, ...}, {}, <UserId digits 2-4> .. <5 chars of the thread id>)
    --   3. <RemoteEvent with a number attribute "Id" in ReplicatedStorage.Util/Common/Remotes/Assets/FX>:FireServer(
    --        "RE/RegisterHit" with every byte xor (floor(ServerTimeNow / 10 % 10) + 1), bxor(Id + 909090, Modules.Net.seed:InvokeServer() * 2), head, pairs)
    --   Tools that have a RemoteEvent "LeftClickRemote" (some fruits): FireServer(direction to the enemy, 1) per enemy.
    HitKey = {
        Folders = { "Util", "Common", "Remotes", "Assets", "FX" }, Attribute = "Id", Offset = 909090,
        SeedRemote = "seed", HitName = "RE/RegisterHit", ClickRemote = "LeftClickRemote",
        -- remotes whose calls name enemies but are no hit; copying them only spams the server.
        -- "RE/EnemyPlaces": the hub learned it as a hit call on the user's build (log, Dec 2026)
        NotHitCalls = { ["RE/EnemyPlaces"] = true, ["EnemyPlaces"] = true },
        -- Hit storm (9.2). Also taken from vihieufarm, NOT measured: it hits only while the held tool's attribute
        -- "WeaponType" is one of these; a tool without that attribute counts as a weapon unless its ToolTip is "Gun".
        WeaponAttr = "WeaponType", WeaponTypes = { Melee = true, Sword = true, ["Blox Fruit"] = true, DevilFruit = true },
        -- vihieufarm puts every BasePart of every mob in range into one RegisterHit. Caps here only bound the table size.
        StormMaxParts = 20, StormMaxMobs = 40,
        -- 9.2h, my choice (not measured): {model, part} pairs in one storm call. Every mob in range keeps one part (its
        -- Head, else its root, as vihieufarm's auto melee sends one part per mob); more parts only while the call stays
        -- under this. 9.2g sent up to 40 x 20 = 800 pairs per call, several calls a frame, when One Click pulled every
        -- kind of mob together: crowds then got the biggest calls of all.
        StormPairsPerCall = 60,
        -- vihieufarm calls Net:RemoteEvent("RegisterHit", true) before hitting; the hub calls it only while RegisterHit is missing
        EnsureFn = "RemoteEvent", EnsureName = "RegisterHit",
    },
    -- 9.2h: farm points over the sea (user: "auto farm level just drags you in water, which you die")
    FarmWater = {
        Plane = "WaterBase-Plane", -- workspace.Map child that is the sea (recalled, unverified; the sea code reads the same part)
        Above = 8,                 -- my choice: studs your root stays over the water where no land or deck is under the point
    },
    MaxNormalLevel = 2800,
    -- One Click early boost, asked by the user (Dec 2026): from level 10, farm the mobs of the level 150 quest (without
    -- taking that quest, it is above your level) until you are level 150. That those kills level faster is the user's
    -- experience, not measured here. The mob is whatever QuestDB.pick(150) returns on this build.
    OneClickBoost = { FromLevel = 10, MobLevel = 150, UntilLevel = 150 },
    -- Teleport and reset, as vihieufarm's BTP() does it (read Dec 2026; vihieufarm defines it but never calls it): set
    -- Humanoid.Health = 0 and put the root on the target every 0.5 s until the new character stands within 2000 studs.
    -- The user reports that you then respawn on the island you died over (islands only). Not measured here.
    TpReset = { MinDistance = 2500, Interval = 0.5, Arrive = 2000, MaxTries = 12,
        -- 9.2f: the user saw it put them in the water. It now dies only over land: the island point (workspace._WorldOrigin
        -- .Locations children, SpawnLocations) nearest to the goal, checked by a ray down that must hit ground, not water.
        -- One death per trip. Saves at least MinSaving studs or it flies. RespawnWait: the most it waits for the new
        -- character, the default of Farm > "Respawn wait" (State.tpRespawnWait). 9.2h: 20 s (was 12, and a slower respawn
        -- was then taken for success: the dead body was still held on the island); uncalibrated, the game's respawn
        -- time is not measured here (vihieufarm waits 8 s after its own reset).
        RespawnWait = 20, MinSaving = 1500, RayHeight = 900,
        -- 9.2g: "islands only": the goal must lie within IslandRadius of an island (workspace.Map island models,
        -- _WorldOrigin.Locations, SpawnLocations); trips anywhere else fly. Only island trips use it (World > Teleport
        -- to island, the farm's flights to quests and mob spawns), never gifts, chimneys, Santa, sea or bosses.
        IslandRadius = 1500,
        -- 9.2h: three ways, tried in this order by "Auto", one per trip; the first after which you respawn on that
        -- island is kept per place id in File. What is known (Dec 2026): vihieufarm resets with Humanoid.Health = 0 (its
        -- auto reset; BTP() also keeps the body on the target), gbzyuu's Sea 1 module reads LocalPlayer.Data
        -- .LastSpawnPoint and .SpawnPoint (strings, inferred) and sends a request, whose remote is not readable, to make
        -- SpawnPoint = LastSpawnPoint (pirates only). Nothing on disk says how the game picks where you respawn.
        --   "Die there"    put the body on the island's ground, Health = 0, keep the body there until the respawn
        --   "Touch spawn"  stand on the island's spawn object (_WorldOrigin[PlayerSpawns][team] parts, recalled and
        --                  unverified, or a SpawnLocation), firetouchinterest it, wait StandTime s, then die there
        --   "Set spawn"    the same, then CommF_(SetSpawnCommand) before dying. The command name is recalled from older
        --                  public scripts (in neither vihieufarm nor gbzyuu) and unverified.
        -- Death: Health = 0; still alive after DeathFallback s: ChangeState(Dead), then BreakJoints(). The child of
        -- _WorldOrigin.Locations named "Sea" is no island (vihieufarm's island list skips it).
        Methods = { "Die there", "Touch spawn", "Set spawn" },
        SetSpawnCommand = "SetSpawnPoint", StandTime = 1.2, PulledBack = 40, DeathFallback = 1.5,
        PlayerSpawns = "PlayerSpawns", LocationsSkip = { Sea = true },
        File = "BFHub_tpreset.json" },
    -- 9.2h water safety for every trip (movement layer), asked by the user (Dec 2026: "auto farm level just drags you in
    -- water, which you die"). The sea level is workspace.Map["WaterBase-Plane"] (its top; searched in the whole map, and
    -- again every 5 s while it is not streamed in), else the last ray that hit Water, else DefaultY (assumed, logged).
    -- "Under a point" is a ray down ProbeDepth studs through collidable parts (your character, _WorldOrigin, Enemies and
    -- Characters ignored; boats count as ground): land when it hits something solid above the sea level.
    --   crossing: while there is no land under you or Lookahead studs ahead and the goal is more than NearDest studs away
    --             (flat), you fly at least Height studs above the sea (straight up first when lower)
    --   the goal: never less than MinClear studs above the sea unless the ray finds land under it (the boat seat and the
    --             Sea tab's own spots keep their height)
    --   holding:  when a trip ends over the sea (a farm switched off, One Click stopped, Panic) you float where you are
    --             until you move, a new trip starts or HoldTime s pass; pull-back pauses hold you in place too.
    -- The numbers are this hub's choice, uncalibrated.
    -- 9.2i, the user's Delta log (Sea 3, Christmas): "the trip ended over the sea at (-1506, -5729, -13937) (sea at Y
    -- -6293, from Map.WaterBase-Plane)" while the self test read the sea at Y -20: a second WaterBase-Plane far below
    -- (most likely in workspace.Map[ChimneyRooms], where a chimney delivery puts you) was taken for the sea. Planes in
    -- ChimneyRooms never count; a plane more than FarBelow studs under the highest one seen is no sea either; and you
    -- are never held over the sea while more than FarBelow studs under it or inside a chimney room. The folder name is
    -- from the coordinator's reading of that log (unverified); FarBelow and RoomMargin are this hub's choice, unverified.
    WaterSafe = { Height = 50, MinClear = 6, NearDest = 150, Lookahead = 40, ProbeDepth = 3000, HoldTime = 120, Moved = 6,
        DefaultY = 0, ChimneyRooms = "ChristmasChimneyRooms", FarBelow = 200, RoomMargin = 10 },
    -- 9.2i anti snap-back speed, kept for the session and per place id in File (the user's Delta log, Sea 3, Dec 2026:
    -- "16 pull-backs this session", every long trip stepped down 350 > 297 > 252 and the next one began at 350 again).
    -- 3 pull-backs within 10 s: Step times the speed, never under Floor. Each trip starts at the last speed that held;
    -- a clean trip (no pull-back, at least CleanTrip studs flown at that speed) raises it by Rise, never above your
    -- travel speed. Step and Floor are 9.2h's numbers; Rise (the coordinator's example, +5 %) and CleanTrip are this
    -- hub's choice; all uncalibrated and unverified.
    AntiSnap = { Step = 0.85, Floor = 150, Rise = 0.05, CleanTrip = 1000, File = "BFHub_snapback.json" },
    -- 9.2h portals: CommF_:InvokeServer(Command, Vector3) as vihieufarm calls it (read Dec 2026; untrusted third-party code:
    -- every position below and the command are from it, unverified). Its quest table asks for an entrance when the quest
    -- giver is far away (Sea 1 sky and underwater quests: more than 10000 studs, Cursed Ship quests: more than 500), waits
    -- 0.1-0.5 s and flies the last few hundred studs; it passes the entrance next to where it wants to be, so this expects
    -- the server to put you near `at`. Every quest, farm and island trip uses it (movement layer, Farm > "Use portals"):
    -- when the goal lies within `radius` of an entrance and you are outside it, it asks once, holds you still up to Wait s
    -- for the move, then flies on. Not moved: it flies, and that entrance waits FailCooldown s (doubled after each further
    -- failure, at most 1800 s). The radii, MinTrip and MinSaving are this hub's choice, uncalibrated.
    Portals = { Command = "requestEntrance", MinTrip = 3000, MinSaving = 1500, Wait = 4, Cooldown = 15, FailCooldown = 120,
        List = {
            -- vihieufarm 2029 (Shanda quest, level 475), 10191 "Sky"
            { sea = "Sea 1", name = "Upper Skylands", at = Vector3.new(-7894.6176757813, 5547.1416015625, -380.29119873047), radius = 2500 },
            -- vihieufarm 2019 (God's Guard quest, level 450, asked only from more than 10000 studs away), 2605 (Angel Wings)
            { sea = "Sea 1", name = "Skylands (God's Guard)", at = Vector3.new(-4607.82275, 872.54248, -1667.55688), radius = 800 },
            -- vihieufarm 1999 and 2009 (Fishman quests, levels 375-449), 10193 "UnderWater"
            { sea = "Sea 1", name = "Underwater City", at = Vector3.new(61163.8515625, 11.6796875, 1819.7841796875), radius = 3000 },
            -- vihieufarm 10195 "SwanRoom"
            { sea = "Sea 2", name = "Swan's room", at = Vector3.new(2285, 15, 905), radius = 300 },
            -- vihieufarm 2167-2197 (Ship Deckhand to Ship Officer quests, levels 1250-1349), 2641, 10197, 10473, 11537
            { sea = "Sea 2", name = "Cursed Ship", at = Vector3.new(923.21252441406, 126.9760055542, 32852.83203125), radius = 2000 },
            -- vihieufarm 4561, 10199, 11891 "Castle On The Sea"
            { sea = "Sea 3", name = "Castle on the Sea", at = Vector3.new(-5097.93164, 316.447021, -3142.66602), radius = 1000 },
            -- vihieufarm 5693, 6101, 10201, 11702 "Mansion Cafe"
            { sea = "Sea 3", name = "Mansion Cafe", at = Vector3.new(-12471.169921875, 374.94024658203, -7551.677734375), radius = 1500 },
            -- vihieufarm 6073, 7010, 10203 "Hydra Teleport"
            { sea = "Sea 3", name = "Hydra", at = Vector3.new(5643.4526367188, 1013.0858154297, -340.51025390625), radius = 1000 },
            -- vihieufarm 6114, 10205 "Canvendish Room"
            { sea = "Sea 3", name = "Cavendish room", at = Vector3.new(5314.5463867188, 22.562219619751, -127.06755065918), radius = 300 },
            -- vihieufarm 10207 "Temple of Time" (8085 asks for (28286, 14895, 103))
            { sea = "Sea 3", name = "Temple of Time", at = Vector3.new(28310.0234, 14895.1123, 109.456741), radius = 3000 },
        } },
    SecretLevelsText = "secret levels available",
    XpCodes = {
        { "SUB2GAMERROBOT_EXP1", 30 }, { "EASTEREXP", 20 }, { "LIGHTNINGABUSE", 20 }, { "SUB2CAPTAINMAUI", 20 }, { "Axiore", 20 }, { "Bluxxy", 20 }, { "JCWK", 20 }, { "TantaiGaming", 15 },
        { "Sub2Fer999", 20 }, { "Enyu_is_Pro", 20 }, { "Magicbus", 20 }, { "Starcodeheo", 20 }, { "StrawHatMaine", 20 }, { "THEGREATACE", 20 },
        { "SUB2NOOBMASTER123", 20 }, { "Sub2Daigrock", 15 }, { "Sub2OfficialNoobie", 20 }, { "kittgaming", 20 },
    },
    -- Lighting.Sky.MoonTextureId asset id(s) shown on a full moon. Unverified; add ids if it never triggers.
    FullMoonTextures = { "9709149431" },
    TempleOfTimePatterns = { "temple of time", "templeoftime" },
    PresentPatterns = { "present", "gift" },
    -- "[lv." and "thief": an enemy with a level tag (seen: "Present Thief [Lv. 1790]") is never a gift
    PresentExclude = { "represent", "giver", "gifter", "presenter", "sign", "shop", "npc", "spawn", "thief", "[lv." },
    FinderFile = "BFHub_finder.json",
    -- Christmas 2026 (Update 31). Event facts come from fan guides (search summaries, not official notes);
    -- object names are guesses, UNVERIFIED in-game. Fix them here after one test.
    ChristmasEvent = {
        ChimneyPatterns = { "chimney" },                          -- jump-down delivery targets
        SantaPatterns = { "santa" },                              -- hands out the gift batches at the North Pole
        BatchSeconds = 1800,                                      -- new batch every 30 min (guides)
        CandyCap = 5000,                                          -- one guide lists 5,000
        FreeFruitStart = 1798174800,                              -- 2026-12-25 05:00 UTC (guides)
        FreeFruitEnd = 1798340400,                                -- 2026-12-27 03:00 UTC (guides)
        EventEnd = 1799038800,                                    -- 2027-01-04 05:00 UTC (guides)
        -- Names of the enemies that come out of gifts, from fan guides (Dec 2026): Boxed Snowman, Present Goon, Runaway Elf.
        -- Present Thief: seen on the user's screenshot at the North Pole (Lv. 1790)
        EnemyTokens = { "boxed snowman", "present goon", "runaway elf", "present thief", "krampus", "elf", "christmas", "festive" },
        -- 9.2h, the user: "make auto chimney delivery and auto collect north pole gift prioritied" (the hub's feature for
        -- the second is "Auto grab the free North Pole fruit"). While one of these has work it pauses every farm mode and
        -- Auto open gifts (their toggles go off), and turns back on what it paused when the work is done.
        -- Order, first wins: the free fruit can be missed (it lies on the ground for anyone, and the free-fruit window
        -- ends), a chimney batch waits for you at Santa (no timer known), so the fruit goes first. A raid in progress
        -- (it has its own timer) is never interrupted: both wait for it. My choice, change the order here.
        Priority = { "free fruit", "chimney delivery" },
    },

    -- Raid data. Recalled from public scripts, unverified on a live build.
    Raid = {
        Chips = { "Flame", "Ice", "Quake", "Light", "Dark", "String", "Rumble", "Magma", "Human: Buddha", "Sand", "Bird: Phoenix", "Dough" },
        SelectCmd = { "RaidsNpc", "Select" },          -- then the chip name
        ChipTool = "microchip",                          -- substring of the chip tool name
        -- ClickDetectors whose parents contain these, best first. vihieufarm presses Map.CircleIsland.RaidSummon2 (Sea 2) and
        -- Map["Boat Castle"].RaidSummon2 (Sea 3) for chip raids, and Map.CircleIsland.RaidSummon for the Law raid only:
        -- 9.2g took the first "raidsummon" it met, which could be the Law button, so the raid never started.
        SummonPatterns = { "raidsummon2", "raidsummon" },
        -- 9.2h: "a raid is running" = the raid timer on your screen. vihieufarm reads PlayerGui.Main.TopHUDList.RaidTimer.Visible,
        -- older public scripts PlayerGui.Main.Timer.Visible. Recalled from those scripts, unverified on a live build: the
        -- Raids tab status and the Test tab say which one this build has. With neither, raid islands near you decide.
        TimerPaths = { "Main.TopHUDList.RaidTimer", "Main.Timer" },
        -- only raid islands this close to you count (vihieufarm's 4500): other players' raids have islands of their own
        IslandRange = 4500,
        -- after a press of the summon button the raid must show up within this many seconds, or the press failed
        StartTimeout = 40,
        MaxFailedStarts = 3,
        AwakenCheck = { "Awakener", "Check" },
        AwakenDo = { "Awakener", "Awaken" },
    },

    -- Shop data. EVERYTHING here is recalled from public scripts and unverified on a live build.
    -- Each entry is the argument list passed to ReplicatedStorage.Remotes.CommF_:InvokeServer(...).
    Shop = {
        -- "Open shop" first tries the command plus the GUI under PlayerGui.Main, then walks to the dealer NPC and presses its prompt.
        Normal = { cmd = { "GetFruits" }, gui = "FruitShop", npc = "blox fruit dealer" },
        Advanced = { cmd = nil, gui = nil, npc = "advanced" },
        Styles = {
            ["Black Leg"] = { "BuyBlackLeg" }, ["Electro"] = { "BuyElectro" }, ["Fishman Karate"] = { "BuyFishmanKarate" },
            ["Superhuman"] = { "BuySuperhuman" }, ["Death Step"] = { "BuyDeathStep" }, ["Sharkman Karate"] = { "BuySharkmanKarate" },
            ["Electric Claw"] = { "BuyElectricClaw" }, ["Dragon Talon"] = { "BuyDragonTalon" }, ["Godhuman"] = { "BuyGodhuman" },
            ["Sanguine Art"] = { "BuySanguineArt" },
        },
        Weapons = {
            ["Cutlass"] = { "BuyItem", "Cutlass" }, ["Katana"] = { "BuyItem", "Katana" }, ["Iron Mace"] = { "BuyItem", "Iron Mace" },
            ["Duel Katana"] = { "BuyItem", "Duel Katana" }, ["Triple Katana"] = { "BuyItem", "Triple Katana" },
            ["Pipe"] = { "BuyItem", "Pipe" }, ["Dual-Headed Blade"] = { "BuyItem", "Dual-Headed Blade" },
            ["Bisento"] = { "BuyItem", "Bisento" }, ["Soul Cane"] = { "BuyItem", "Soul Cane" },
            ["Slingshot"] = { "BuyItem", "Slingshot" }, ["Musket"] = { "BuyItem", "Musket" },
            ["Flintlock"] = { "BuyItem", "Flintlock" }, ["Cannon"] = { "BuyItem", "Cannon" },
        },
        Abilities = {
            ["Geppo"] = { "BuyHaki", "Geppo" }, ["Buso Haki"] = { "BuyHaki", "Buso" }, ["Soru"] = { "BuyHaki", "Soru" },
            ["Observation (Ken)"] = { "KenTalk", "Buy" },
        },
    },
}

-- ============================================================================
-- Core: theme, log, maid, state
-- ============================================================================
local Theme = {
    -- Frosted-glass palette: cool midnight blue with a soft cyan-violet accent.
    Bg = Color3.fromRGB(19, 27, 42),
    Panel = Color3.fromRGB(34, 48, 69),
    Element = Color3.fromRGB(48, 65, 88),
    ElementHover = Color3.fromRGB(66, 88, 116),
    Accent = Color3.fromRGB(112, 190, 255),
    Text = Color3.fromRGB(242, 248, 255),
    SubText = Color3.fromRGB(177, 198, 220),
    Good = Color3.fromRGB(100, 224, 170),
    Bad = Color3.fromRGB(255, 112, 130),
    Stroke = Color3.fromRGB(151, 190, 226),
}

local Log = { lines = {}, dirty = false }
function Log.add(kind, msg)
    Log.lines[#Log.lines + 1] = "[" .. kind .. "] " .. (Log.showTime and os.date("%H:%M:%S ") or "") .. tostring(msg)
    if #Log.lines > 150 then table.remove(Log.lines, 1) end
    Log.dirty = true
end

local Maid = {}
Maid.__index = Maid
function Maid.new() return setmetatable({ tasks = {} }, Maid) end
function Maid:Give(t)
    self.tasks[#self.tasks + 1] = t
    return t
end
function Maid:Clean()
    for i = #self.tasks, 1, -1 do
        local t = self.tasks[i]
        self.tasks[i] = nil
        local ty = typeof(t)
        if ty == "RBXScriptConnection" then
            t:Disconnect()
        elseif ty == "Instance" then
            pcall(function() t:Destroy() end)
        elseif ty == "function" then
            pcall(t)
        end
    end
end

local maid = Maid.new()

local State = {
    unloaded = false,
    -- farm
    mob = nil, weapon = nil,
    farmMob = false, levelFarm = false,
    height = 25, speed = 350,
    autoEquip = true, autoHaki = false, bring = false,
    -- movement / player
    goal = nil, noclip = false, smooth = true,
    wsOn = true, ws = 350, jpOn = false, jp = 80,
    infJump = false, fly = false, flySpeed = 80,
    fovOn = false, fov = 90, fullbright = false,
    -- esp / fruits
    playerESP = false, fruitESP = false, fruitNotify = false, fruitCollect = false,
    -- stats
    autoStats = false, stat = "Melee", statAmount = 1,
    remoteLog = false,
    -- v1.1
    farmAny = false, attackInterval = 0.01, learnQuests = Cap.hook,   -- needs the namecall hook: starts off where there is none
    mobESP = false, chestESP = false, chestCollect = false,
    autoRejoin = false, lowGfx = false, no3d = false, islandHeight = 100,
    -- v1.2 sea
    boatBoost = false, boatMult = 2, boatMode = "Adaptive", boatBase = 80,
    autoDrive = false, driveMode = "Hold heading", driveSpot = nil, driveSpeed = 120, turnRate = 2, driveArrive = 40,
    seaBeast = false, seaAuto = false, seaESP = false, seaNotify = false, seaHeight = 60,
    aura = false, auraRange = 40, auraPull = false, auraPullDist = 6,
    -- v1.3
    weaponType = "Melee", weaponRotate = false, rotateEvery = 20,
    auraFace = false, farmBoss = false, maxTargetDist = 0, hoverMode = "Above", targetPriority = "Nearest",
    safeHP = 0, pauseNearPlayers = 0, farmTimer = 0,
    skillZ = false, skillX = false, skillC = false, skillV = false, skillF = false, skillEvery = 1.5, skillHold = 0.15,
    gravityOn = false, gravityValue = 100, antiVoid = false, autoJump = false, zoomUnlimited = false,
    noFog = false, clockOn = false, clockTime = 14, clickTP = false, spectate = false, followName = nil,
    questOffset = 0, questRefire = 10, macroLoops = 1, macroSpeed = 1,
    boatNoclip = false, driveNoclip = true, antiFlip = false, boatESP = false,
    espMaxDist = 2000, fruitSniper = false, sniperDelay = 8, autoBuyFruit = false, buyEvery = 60,
    statSplit = { Melee = false, Defense = false, Sword = false, Gun = false, ["Demon Fruit"] = false }, statReserve = 0,
    npcESP = false, islandESP = false, particlesOff = false, shadowsOff = false,
    levelNotify = true, reexec = false, autoload = false, logFilter = "All",
    -- v1.4
    aimLock = false, aimFov = 150, aimSmooth = 0.35, aimPart = "HumanoidRootPart", aimTeamCheck = false, aimWallCheck = true,
    aimMaxDist = 1500, aimHoldRMB = false, aimPredict = 0.1, silentAim = false, silentChance = 100, showFov = false,
    aimNPC = false, orbit = false, orbitRadius = 15, orbitSpeed = 2,
    lsdESP = false, lsdNotify = false, baristaESP = false, berryESP = false, berryOnlyRipe = true, berryCollect = false,
    autoDodge = true, farmAutoAttack = true, lastAttackTool = nil, lastAttackAt = nil,
    -- v1.5
    ignoreMobs = {}, stopLevel = 0, stopKills = 0, bringRadius = 250,
    collectMax = 5000, fruitSound = false,
    spin = false, spinSpeed = 360, antiRagdoll = false, hipOn = false, hipHeight = 4, freeze = false,
    deathSpot = false, macroFilter = "",
    islandTour = false, tourDelay = 20,
    boatHold = false, seaRange = 0, patrolReverse = false,
    statInterval = 1, statNotify = false,
    aimSticky = false, aimPriority = "Closest to aim", aimIgnore = {}, aimHighlight = false, aimHotkey = false,
    espTeamColor = false, playerESPMax = 2000, espShowTool = false, espOutlineOnly = false, espHideLabels = false,
    confirmBuy = false, buyDelay = 0.7,
    muteToasts = false, hideOnFarm = false, fpsCap = 60, fpsCapOn = false, muteAudio = false,
    logLines = 60, logSearch = "", logPause = false,
    -- v1.6 fast attack + raids
    fastAttack = true, fastMulti = 6, hitSpeed = "Auto (fastest that counts)", noCooldown = true, fastMode = "Auto", fastHitbox = 60,
    storm = false, stormCalls = 6, stormAuto = true, stormRange = 60, godPlayers = false, godRate = 20, ocBoost = true, tpReset = false, tpResetMethod = "Auto", bringAll = false,
    boatFly = false, boatFlySpeed = 150, seaBuyBoat = true, seaBoatName = "PirateSloop", seaZone = "Lv 1",
    boatFlyAuto = false, driveMethod = "Sail", sailSpeed = 300, seaSkills = true, seaMobs = true, seaBoats = true, seaBeasts = true, seaBeastHover = 200, stormKeyed = true, stormClick = true, freezeMobs = false, freezeRadius = 150,
    raidMode = false, autoRaid = false, raidAutoStart = true, raidBuyChip = true, raidChip = "Flame",
    raidCooldown = 10, raidNotify = true,
    -- v1.7
    maxMobHP = 0, queue = {}, queueKills = 10, farmHotkey = false, fruitAvoidPlayers = 0, fruitWebhookOn = false, fruitWebhookUrl = "",
    masteryFinish = false, masteryHPPercent = 15, masteryType = "Devil Fruit",
    leash = false, leashRadius = 150, questForce = 0,
    driveRamp = 0, driveStopOnTarget = false, routeRecord = false, routeEvery = 5, autoResit = false,
    statMilestone = 0, statIdleOnly = false,
    pvpTrigger = false, triggerRange = 30, pvpKillNotify = false,
    mobESPMinHP = 0, espRate = 0.25, espTextSize = 12, espOccluded = false,
    shopHotkey = false, favorites = {},
    raidMaxMin = 0, raidIslandLabels = false, raidCollect = false,
    notifyJoins = false, autoSaveMin = 0,
    -- v1.8 islands and raid lock
    isleNotify = { mirage = false, kitsune = false, prehistoric = false },
    isleESP = { mirage = false, kitsune = false, prehistoric = false },
    isleGo = { mirage = false, kitsune = false, prehistoric = false },
    isleHunt = false, isleHuntKeys = { mirage = true, kitsune = true, prehistoric = true }, isleHuntDelay = 12,
    isleHuntGo = true, isleHeight = 200, isleSound = false,
    raidLockIdx = nil,
    -- v1.9 bosses, server, alerts, automation
    bossMinHP = 50000, bossESP = false, bossNotify = false, bossHunt = false, bossHuntDelay = 12,
    webhookUrl = "", alertName = true, alertPrefix = "",
    alerts = { level = false, raid = false, island = false, boss = false, death = false, fruit = false },
    srvMin = 1, srvMax = 20,
    autoHopMin = 0, autoRejoinMin = 0, autoMacroMin = 0, autoEquipSec = 0, autoResetMin = 0, autoStopMin = 0,
}
-- 9.2h: new settings go below the marker of their area, one field per line (several agents edit this file at once)
-- [defaults: teleport]
State.waterSafe = true
State.portals = true
State.tpRespawnWait = Config.TpReset.RespawnWait

-- [defaults: sea]

-- [defaults: hitting and farm]

-- [defaults: christmas]

-- [defaults: self test]
State.testBuy = false

-- [defaults: compatibility]

-- [defaults: pvp and raid]
State.silentMode = "Auto"
State.silentGuns = true
State.silentWide = false
State.silentLinger = 0.3


local Loops = {}
local function startLoop(name, interval, fn)
    local token = {}
    Loops[name] = token
    task.spawn(function()
        local lastErr, repeats = nil, 0
        while Loops[name] == token and not State.unloaded do
            local ok, err = pcall(fn)
            if not ok then
                err = tostring(err)
                if err ~= lastErr or repeats % 30 == 0 then
                    Log.add("err", name .. ": " .. err)
                end
                if err == lastErr then repeats = repeats + 1 else lastErr, repeats = err, 1 end
            end
            task.wait(interval)
        end
    end)
end
local function stopLoop(name) Loops[name] = nil end

local notify = function(title, text, kind) Log.add(kind or "info", title .. ": " .. text) end
local lastNotice = {}
local function notifyOnce(key, title, text, kind)
    local now = os.clock()
    if not lastNotice[key] or now - lastNotice[key] > 10 then
        lastNotice[key] = now
        notify(title, text, kind)
    end
end

local function safeCall(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then Log.add("err", err) end
    return ok
end

local function getHRP()
    local c = LocalPlayer.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end
local function getHum()
    local c = LocalPlayer.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end
local function isFiniteVec(v)
    return isFiniteNum(v.X) and isFiniteNum(v.Y) and isFiniteNum(v.Z)
end
local function copyText(s)
    if Cap.clipboard then
        local ok = pcall(Cap.clipboard, s)
        return ok
    end
    return false
end

-- ============================================================================
-- Resolvers: every game path is probed at runtime; nil means "not found, feature gated"
-- ============================================================================
local Res = {}
local function numberValue(parent, name)
    local inst = parent and parent:FindFirstChild(name)
    if not inst then return nil end
    local ok, v = pcall(function() return inst.Value end)
    if ok and type(v) == "number" then return v end
    return nil
end
function Res.Enemies() return Workspace:FindFirstChild("Enemies") end
function Res.CommF()
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local rf = remotes and remotes:FindFirstChild("CommF_")
    if rf and rf:IsA("RemoteFunction") then return rf end
    return nil
end
function Res.Level() return numberValue(LocalPlayer:FindFirstChild("Data"), "Level") end
function Res.Points() return numberValue(LocalPlayer:FindFirstChild("Data"), "Points") end
function Res.QuestActive()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local main = pg and pg:FindFirstChild("Main")
    local q = main and main:FindFirstChild("Quest")
    if q and q:IsA("GuiObject") then return q.Visible end
    return nil
end
function Res.HasHaki()
    local c = LocalPlayer.Character
    if not c then return nil end
    return c:FindFirstChild("HasBuso") ~= nil
end

-- recalled paths, probed at runtime
function Res.QuestModule()
    local m = ReplicatedStorage:FindFirstChild("Quests")
    if m and m:IsA("ModuleScript") then
        local ok, data = pcall(require, m)
        if ok and type(data) == "table" then return data end
    end
    return nil
end
function Res.EnemySpawns()
    local wo = Workspace:FindFirstChild("_WorldOrigin")
    return wo and wo:FindFirstChild("EnemySpawns")
end
function Res.Map() return Workspace:FindFirstChild("Map") end
function Res.NPCs() return Workspace:FindFirstChild("NPCs") end

local function invokeCommF(...)
    local rf = Res.CommF()
    if not rf then return false, "ReplicatedStorage.Remotes.CommF_ not found" end
    local args, res = table.pack(...), nil
    task.spawn(function()
        res = table.pack(pcall(function() return rf:InvokeServer(table.unpack(args, 1, args.n)) end))
    end)
    local t0 = os.clock()
    while not res do
        if os.clock() - t0 > 8 then return false, "no answer from the server in 8 s" end
        task.wait()
    end
    return table.unpack(res, 1, res.n)
end

-- ============================================================================
-- Movement: one goal driven from Heartbeat (stepping CFrame toward a target at a fixed speed)
-- ============================================================================
local function stepToward(hrp, goalCF, speed, dt)
    -- 9.2: after a lag spike Heartbeat reports a long frame (0.2-0.5 s). Moving speed * dt then is one 75-190 stud jump,
    -- which is what the server pulls back. The step is capped at 1/30 s, so the speed stays the same and only the frame is lost.
    dt = math.min(dt, 1 / 30)
    local pos = hrp.Position
    local delta = goalCF.Position - pos
    local dist = delta.Magnitude
    if dist <= speed * dt or dist < 1 then
        hrp.CFrame = goalCF
        hrp.AssemblyLinearVelocity = Vector3.zero
        return true
    end
    local rot = goalCF - goalCF.Position
    hrp.CFrame = CFrame.new(pos + delta.Unit * (speed * dt)) * rot
    hrp.AssemblyLinearVelocity = Vector3.zero
    return false
end

-- Water safety for every trip (Config.WaterSafe, Farm > "Stay above the sea")
X.mv = { hadGoal = false, hold = nil, holds = 0, raised = 0, rises = 0, probeCache = {}, probeN = 0, water = { t = -1e9 } }
function X.v3s(v) return v and string.format("(%.0f, %.0f, %.0f)", v.X, v.Y, v.Z) or "?" end
function X.mv.waterLevel()
    local W, now = X.mv.water, os.clock()
    if not (W.part and W.part.Parent) and now - W.t > 5 then
        W.t, W.part = now, nil
        local map = Res.Map()
        local ok, p = pcall(function() return map and (map:FindFirstChild("WaterBase-Plane") or map:FindFirstChild("WaterBase-Plane", true)) end)
        if ok and p and p:IsA("BasePart") then W.part = p end
    end
    if W.part then
        local ok, y = pcall(function() return W.part.Position.Y + W.part.Size.Y / 2 end)
        if ok and y == y then return y, "Map.WaterBase-Plane" end
    end
    if W.seenY then return W.seenY, "a ray that hit Water" end
    if not W.warned then
        W.warned = true
        Log.add("warn", string.format("water safety: no WaterBase-Plane in workspace.Map and no ray hit Water yet: the sea is assumed at Y %d (not measured)", Config.WaterSafe.DefaultY))
    end
    return Config.WaterSafe.DefaultY, "assumed"
end
-- what is under a point: "land" (solid above the sea; boats count), "water" or "none"
function X.mv.under(pos)
    local cfg, M, now = Config.WaterSafe, X.mv, os.clock()
    local key = math.floor(pos.X / 16) .. "," .. math.floor(pos.Y / 16) .. "," .. math.floor(pos.Z / 16)
    local c = M.probeCache[key]
    if c and now - c.t < 1 then return c.kind, c.y end
    local ignore = {}
    if LocalPlayer.Character then ignore[#ignore + 1] = LocalPlayer.Character end
    for _, n in ipairs({ "_WorldOrigin", "Enemies", "Characters" }) do
        local f = Workspace:FindFirstChild(n)
        if f then ignore[#ignore + 1] = f end
    end
    if X.waterPlatform then ignore[#ignore + 1] = X.waterPlatform end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = ignore
    pcall(function() params.RespectCanCollide = true end)
    local ok, r = pcall(function() return Workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -cfg.ProbeDepth, 0), params) end)
    local kind, y = "none", nil
    if ok and r then
        y = r.Position.Y
        if r.Material == Enum.Material.Water then
            M.water.seenY, kind = y, "water"
        else
            kind = y > M.waterLevel() + 0.5 and "land" or "water"
        end
    end
    M.probeN = M.probeN + 1
    if M.probeN > 400 then M.probeCache, M.probeN = {}, 0 end
    M.probeCache[key] = { t = now, kind = kind, y = y }
    return kind, y
end
-- something other than gravity moved the root more than lim studs from pos (gravity only pulls it down)
function X.mv.jumped(cur, pos, lim)
    local d = cur - pos
    return Vector3.new(d.X, 0, d.Z).Magnitude > lim or d.Y > lim
end
-- keep the root at pos; with follow, a real move (the server, a teleport) moves the hold there; returns the hold point
function X.mv.holdAt(hrp, pos, follow)
    local ok, cur = pcall(function() return hrp.Position end)
    if not ok then return pos end
    if follow and X.mv.jumped(cur, pos, follow) then pos = cur end
    pcall(function()
        if (cur - pos).Magnitude > 0.05 then hrp.CFrame = CFrame.new(pos) * hrp.CFrame.Rotation end
        hrp.AssemblyLinearVelocity = Vector3.zero
    end)
    return pos
end
-- where to fly this frame: the goal, or a point at the safe height while the way crosses the sea; true = the goal
function X.mv.safeAim(g, pos, cf)
    if not State.waterSafe then return cf, true end
    local cfg, M = Config.WaterSafe, X.mv
    local dest, rot = cf.Position, cf.Rotation
    local W = M.waterLevel()
    local destSafe = dest
    if dest.Y < W + cfg.MinClear and g.key ~= "boatseat" and string.sub(g.key, 1, 3) ~= "sea" and M.under(dest) ~= "land" then
        destSafe = Vector3.new(dest.X, W + cfg.MinClear, dest.Z)
        if g.waterRaised == nil then
            g.waterRaised = true
            M.raised = M.raised + 1
            Log.add("info", string.format("water safety: the %s goal %s is at or under the sea (Y %.0f) with no land under it: going to %.0f studs above the sea there instead", g.key, X.v3s(dest), W, cfg.MinClear))
        end
    end
    local flatV = Vector3.new(destSafe.X - pos.X, 0, destSafe.Z - pos.Z)
    local safeY = W + cfg.Height
    if flatV.Magnitude > cfg.NearDest and (pos.Y < safeY or destSafe.Y < safeY) then
        local ahead = pos + flatV.Unit * cfg.Lookahead
        if M.under(pos) ~= "land" or M.under(ahead) ~= "land" then
            if not g.waterRise then
                g.waterRise = true
                M.rises = M.rises + 1
            end
            if pos.Y < safeY - 1 then return CFrame.new(Vector3.new(pos.X, safeY, pos.Z)) * rot, false end
            return CFrame.new(Vector3.new(destSafe.X, math.max(destSafe.Y, safeY), destSafe.Z)) * rot, false
        end
    end
    return CFrame.new(destSafe) * rot, true
end
function X.mv.release(why)
    local h = X.mv.hold
    X.mv.hold = nil
    if h then X.mv.lastRelease = why end
    if h then Log.add("info", string.format("water safety: stopped holding you after %.1f s (%s)", os.clock() - h.t, why)) end
end
-- no goal this frame: when a trip just ended over the sea, keep you floating there
function X.mv.idle()
    local M, cfg = X.mv, Config.WaterSafe
    local ended = M.hadGoal
    M.hadGoal = false
    if not State.waterSafe then
        if M.hold then M.release("Stay above the sea is off") end
        return
    end
    local hrp, hum = getHRP(), getHum()
    if not (hrp and hum) or hum.Health <= 0 or X.tpr.active then M.hold = nil return end
    local free = hum.SeatPart ~= nil or State.fly or (X.waterPlatform ~= nil and X.waterPlatform.Parent ~= nil)
    local W, src = M.waterLevel()
    if ended and not M.hold and not free and M.under(hrp.Position) ~= "land" then
        local at = hrp.Position
        if at.Y < W + cfg.MinClear then at = Vector3.new(at.X, W + cfg.MinClear, at.Z) end
        M.holds = M.holds + 1
        M.hold = { pos = at, t = os.clock() }
        Log.add("info", string.format("water safety: the trip ended over the sea at %s (sea at Y %.0f, from %s): holding you there until you move, a new trip starts or %d s pass", X.v3s(at), W, src, cfg.HoldTime))
        notifyOnce("waterhold", "Stay above the sea", "Your trip ended over the sea, so you float there. Move to let go (you fall into the water), or start a trip.", "info")
    end
    local h = M.hold
    if not h then return end
    if free then return M.release("you sit or fly") end
    -- your own input: walking or jumping after at least one idle frame (a Jump left set by a script, as the Sea tab's
    -- "stand up" does, is no move of yours)
    local okM, md = pcall(function() return hum.MoveDirection end)
    local input = (okM and md and md.Magnitude > 0.1) or hum.Jump
    if not input then h.idle = true elseif h.idle then return M.release("you moved") end
    if os.clock() - h.t > cfg.HoldTime then return M.release(cfg.HoldTime .. " s passed") end
    if M.jumped(hrp.Position, h.pos, cfg.Moved) then
        -- something else moved you (the server, a teleport): float on there while it is still over the sea
        if M.under(hrp.Position) == "land" then return M.release("you were moved onto land") end
        local p = hrp.Position
        h.pos = Vector3.new(p.X, math.max(p.Y, W + cfg.MinClear), p.Z)
    end
    M.holdAt(hrp, h.pos)
end
function X.mv.status()
    local W, src = X.mv.waterLevel()
    local M = X.mv
    local s = string.format("Stay above the sea: %s | sea at Y %.0f (%s) | %d trips lifted, %d goals raised, held %d times",
        State.waterSafe and "on" or "off", W, src, M.rises, M.raised, M.holds)
    if M.hold then s = s .. string.format(" | holding you now (%d s left)", math.max(0, math.ceil(Config.WaterSafe.HoldTime - (os.clock() - M.hold.t)))) end
    return s
end

-- Portals (Config.Portals, Farm > "Use portals"): one CommF_ request instead of a long flight across the sea
X.portal = { busy = false, holdPos = nil, cool = {}, fails = {}, uses = 0, worked = 0, last = nil }
function X.portal.entries()
    local sea = Config.Places[game.PlaceId]
    local out = {}
    for _, e in ipairs(Config.Portals.List) do
        if sea == nil or e.sea == sea then out[#out + 1] = e end
    end
    return out, sea
end
-- the entrance for a trip from `from` to `dest`: the goal lies within its radius and you are outside it
function X.portal.pick(from, dest)
    local cfg = Config.Portals
    local trip = (dest - from).Magnitude
    if trip < cfg.MinTrip then return nil end
    local best, bd
    for _, e in ipairs((X.portal.entries())) do
        local dd = (dest - e.at).Magnitude
        if dd <= e.radius and (from - e.at).Magnitude > e.radius and trip - dd >= cfg.MinSaving and (not bd or dd < bd) then best, bd = e, dd end
    end
    return best, bd
end
-- quest, farm and island trips (not raids, the boat seat, the Sea tab, Christmas, follow or orbit)
function X.portal.usable(g)
    if not State.portals or State.raidMode or g.noPortal then return false end
    local k = g.key
    return k == "travel" or k == "spawn" or k == "spawnwait" or string.sub(k, 1, 5) == "quest" or string.sub(k, 1, 5) == "hover"
end
function X.portal.check(g, hrp, dest)
    local P = X.portal
    if P.busy or not P.usable(g) then return false end
    local e = P.pick(hrp.Position, dest)
    if not e or os.clock() < (P.cool[e.name] or 0) then return false end
    g.portalTried = g.portalTried or {}
    if g.portalTried[e.name] then return false end
    local hum = getHum()
    if not hum or hum.Health <= 0 or hum.SeatPart then return false end
    g.portalTried[e.name] = true
    P.busy, P.holdPos, P.uses = true, hrp.Position, P.uses + 1
    local from, n, key = hrp.Position, P.uses, g.key
    task.spawn(function()
        local cfg = Config.Portals
        local t0 = os.clock()
        Log.add("info", string.format("portal #%d: %s (%s) for a %s trip from %s to %s, %.0f studs: CommF_:InvokeServer(%q, %s)",
            n, e.name, e.sea, key, X.v3s(from), X.v3s(dest), (dest - from).Magnitude, cfg.Command, X.v3s(e.at)))
        local res = table.pack(invokeCommF(cfg.Command, e.at))
        local parts = {}
        for i = 1, math.min(res.n, 4) do parts[#parts + 1] = tostring(res[i]) end
        local answer, tAns = table.concat(parts, ", "), os.clock() - t0
        local t1, moved, at = os.clock(), false, nil
        repeat
            local r = getHRP()
            at = r and r.Position
            if at and (at - e.at).Magnitude <= e.radius then moved = true break end
            task.wait(0.1)
        until State.unloaded or os.clock() - t1 > cfg.Wait
        if moved then
            P.fails[e.name], P.cool[e.name], P.worked = 0, os.clock() + cfg.Cooldown, P.worked + 1
            P.last = string.format("%s worked: moved %.0f studs in %.1f s", e.name, (at - from).Magnitude, os.clock() - t0)
            Log.add("ok", string.format("portal #%d: %s (pcall/answer: %s after %.1f s; now %s, %.0f studs from the entrance, %.0f from the goal)",
                n, P.last, answer, tAns, X.v3s(at), (at - e.at).Magnitude, (at - dest).Magnitude))
        else
            local k = (P.fails[e.name] or 0) + 1
            local wait = math.min(cfg.FailCooldown * 2 ^ (k - 1), 1800)
            P.fails[e.name], P.cool[e.name] = k, os.clock() + wait
            P.last = string.format("%s: the server did not move you (pcall/answer: %s); flying instead, next try in %d s", e.name, answer, wait)
            Log.add("warn", string.format("portal #%d: %s (you are at %s, %s from the entrance, %.1f s after asking)",
                n, P.last, X.v3s(at), at and string.format("%.0f studs", (at - e.at).Magnitude) or "?", os.clock() - t0))
        end
        X.rb.last, X.rb.dir = nil, nil
        P.busy, P.holdPos = false, nil
    end)
    return true
end
function X.portal.status()
    local P = X.portal
    if not State.portals then return "Portals: off" end
    local list, sea = P.entries()
    return string.format("Portals (%s, %d entrances, from vihieufarm, unverified): %s", tostring(sea or "unknown sea"), #list, P.last or "not used yet")
end

-- Teleport and reset (Config.TpReset, Farm > "Teleport and reset (islands)")
X.tpr = { active = false, doneT = -1e9, uses = 0, fails = 0 }
function X.tpr.recent() return X.tpr.active or os.clock() - X.tpr.doneT < 15 end
-- ground under a point, or nil over water / nothing
function X.tpr.ground(pos)
    local cfg = Config.TpReset
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local ignore = {}
    if LocalPlayer.Character then ignore[#ignore + 1] = LocalPlayer.Character end
    local boats = Workspace:FindFirstChild("Boats")
    if boats then ignore[#ignore + 1] = boats end
    local wo = Workspace:FindFirstChild("_WorldOrigin")
    if wo then ignore[#ignore + 1] = wo end -- location markers and zones are no ground
    params.FilterDescendantsInstances = ignore
    pcall(function() params.RespectCanCollide = true end) -- big invisible zone parts are no ground either
    local from = Vector3.new(pos.X, math.max(pos.Y, 0) + cfg.RayHeight, pos.Z)
    local ok, hit = pcall(function() return Workspace:Raycast(from, Vector3.new(0, -cfg.RayHeight * 2.5, 0), params) end)
    if not (ok and hit) then return nil, "no ground under it" end
    if hit.Material == Enum.Material.Water then return nil, "water" end
    return hit.Position + Vector3.new(0, 4, 0)
end
X.tpr.cache = { t = -1e9, list = {}, probe = "" }
function X.tpr.islandPoints()
    local C, cfg = X.tpr.cache, Config.TpReset
    if os.clock() - C.t < 60 then return C.list end
    local list, nMap, nLoc, nSkip, nSpawn = {}, 0, 0, 0, 0
    local map = Res.Map()
    for _, c in ipairs(map and map:GetChildren() or {}) do
        if c:IsA("Model") then
            local ok, cf = pcall(function() return c:GetPivot() end)
            if ok and cf and isFiniteVec(cf.Position) then
                list[#list + 1] = { name = c.Name, pos = cf.Position, src = "Map" }
                nMap = nMap + 1
            end
        end
    end
    local wo = Workspace:FindFirstChild("_WorldOrigin")
    local loc = wo and wo:FindFirstChild("Locations")
    for _, c in ipairs(loc and loc:GetChildren() or {}) do
        if cfg.LocationsSkip[c.Name] then
            nSkip = nSkip + 1
        else
            local ok, cf = pcall(function() return c:IsA("BasePart") and c.CFrame or c:IsA("Model") and c:GetPivot() or nil end)
            if ok and cf and isFiniteVec(cf.Position) then
                list[#list + 1] = { name = c.Name, pos = cf.Position, src = "Locations" }
                nLoc = nLoc + 1
            end
        end
    end
    for _, sp in ipairs(X.bfs(function(i) return i:IsA("SpawnLocation") end, 5, 200)) do
        list[#list + 1] = { name = sp.Name, pos = sp.Position, src = "SpawnLocation" }
        nSpawn = nSpawn + 1
    end
    C.t, C.list = os.clock(), list
    C.probe = string.format("workspace.Map models %d, _WorldOrigin.Locations %d%s, SpawnLocations %d", nMap, nLoc,
        nSkip > 0 and (" (" .. nSkip .. " named Sea skipped)") or "", nSpawn)
    return list
end
-- where to die for a trip to dest: { pos = ground point, name = island } or nil, why
function X.tpr.landSpot(dest, from)
    local cfg = Config.TpReset
    local cands = {}
    for _, p in ipairs(X.tpr.islandPoints()) do cands[#cands + 1] = { name = p.name, pos = p.pos, d = (p.pos - dest).Magnitude, src = p.src } end
    table.sort(cands, function(a, b) return a.d < b.d end)
    if not cands[1] or cands[1].d > cfg.IslandRadius then
        return nil, string.format("the goal is not on an island (nearest island point %s)", cands[1] and string.format("%.0f studs away", cands[1].d) or "none found")
    end
    local trip = (from - dest).Magnitude
    local why = "no ground found on the island"
    -- the goal's own ground first (you asked for that spot), then the island points around it
    table.insert(cands, 1, { name = cands[1].name, pos = dest, d = 0, own = true })
    for i = 1, math.min(#cands, 6) do
        local c = cands[i]
        if c.d <= cfg.IslandRadius and trip - (c.pos - dest).Magnitude >= cfg.MinSaving then
            local g, w = X.tpr.ground(c.pos)
            if g then
                return { pos = g, name = c.name, why = c.own and "the ground under the goal" or string.format("the ground at the %s point %.0f studs from the goal", tostring(c.src), c.d) }
            end
            why = c.name .. ": " .. tostring(w)
        end
    end
    return nil, why
end
X.tpr.good, X.tpr.failed, X.tpr.places, X.tpr.history = nil, {}, {}, {}
function X.tpr.placeKey() return tostring(game.PlaceId) end
function X.tpr.known(m) return type(m) == "string" and table.find(Config.TpReset.Methods, m) ~= nil end
if Cap.files then
    pcall(function()
        local d = isfile(Config.TpReset.File) and HttpService:JSONDecode(readfile(Config.TpReset.File))
        if type(d) ~= "table" then return end
        if type(d.places) == "table" then
            for k, m in pairs(d.places) do if X.tpr.known(m) then X.tpr.places[tostring(k)] = m end end
        elseif X.tpr.known(d.good) then
            X.tpr.places[X.tpr.placeKey()] = d.good -- a 9.2g file: one way for every place
        end
    end)
end
X.tpr.good = X.tpr.places[X.tpr.placeKey()]
function X.tpr.save()
    if Cap.files then pcall(function() writefile(Config.TpReset.File, HttpService:JSONEncode({ places = X.tpr.places })) end) end
end
function X.tpr.pickMethod(skip)
    local T = X.tpr
    if State.tpResetMethod ~= "Auto" then return State.tpResetMethod end
    if T.good and not (skip and skip[T.good]) then return T.good end
    for _, m in ipairs(Config.TpReset.Methods) do
        if not T.failed[m] and not (skip and skip[m]) then return m end
    end
    return nil
end
-- spawn objects: _WorldOrigin[PlayerSpawns][your team] parts (recalled, unverified), then every SpawnLocation
X.tpr.spawnCache = { t = -1e9, list = {}, probe = "" }
function X.tpr.spawnObjects()
    local C, cfg = X.tpr.spawnCache, Config.TpReset
    if os.clock() - C.t < 60 then return C.list, C.probe end
    local list, notes = {}, {}
    local wo = Workspace:FindFirstChild("_WorldOrigin")
    local ps = wo and wo:FindFirstChild(cfg.PlayerSpawns)
    local team = LocalPlayer.Team and LocalPlayer.Team.Name
    if ps then
        local tf = team and ps:FindFirstChild(team)
        local root, n = tf or ps, 0
        for _, d in ipairs(root:GetDescendants()) do
            if d:IsA("BasePart") then
                n = n + 1
                list[#list + 1] = { name = d.Name, pos = d.Position, part = d, src = "_WorldOrigin." .. cfg.PlayerSpawns .. (tf and ("." .. team) or "") }
                if n >= 200 then break end
            end
        end
        notes[#notes + 1] = string.format("_WorldOrigin.%s found%s, %d parts", cfg.PlayerSpawns,
            tf and (" with a " .. team .. " folder") or (team and (", no " .. team .. " folder") or ", no team"), n)
    else
        notes[#notes + 1] = "_WorldOrigin." .. cfg.PlayerSpawns .. " not found"
    end
    local sl = X.bfs(function(i) return i:IsA("SpawnLocation") end, 5, 200)
    for _, sp in ipairs(sl) do list[#list + 1] = { name = sp.Name, pos = sp.Position, part = sp, src = "SpawnLocation" } end
    notes[#notes + 1] = #sl .. " SpawnLocations"
    C.t, C.list, C.probe = os.clock(), list, table.concat(notes, ", ")
    return list, C.probe
end
function X.tpr.spawnNear(pos, maxD)
    local best, bd
    for _, o in ipairs((X.tpr.spawnObjects())) do
        local d = (o.pos - pos).Magnitude
        if d <= maxD and (not bd or d < bd) then best, bd = o, d end
    end
    return best, bd
end
-- LocalPlayer.Data.SpawnPoint / LastSpawnPoint, names inferred from gbzyuu's module (unverified)
function X.tpr.spawnData()
    local d = LocalPlayer:FindFirstChild("Data")
    local function v(n)
        local o = d and d:FindFirstChild(n)
        local ok, val = pcall(function() return o and o.Value end)
        return (ok and o) and string.format("%q", tostring(val)) or "-"
    end
    return "Data.SpawnPoint " .. v("SpawnPoint") .. ", Data.LastSpawnPoint " .. v("LastSpawnPoint")
end
-- Health = 0 (vihieufarm), then ChangeState(Dead), then BreakJoints(); returns how the character died, or nil
function X.tpr.kill(char, hum, hold)
    local cfg = Config.TpReset
    local died = false
    local okC, con = pcall(function() return hum.Died:Connect(function() died = true end) end)
    local function dead()
        if died or not char.Parent or LocalPlayer.Character ~= char then return true end
        local ok, st = pcall(function() return hum:GetState() end)
        return ok and st == Enum.HumanoidStateType.Dead
    end
    local how
    for _, step in ipairs({
        { "Health = 0", function() hum.Health = 0 end },
        { "ChangeState(Dead)", function() hum:ChangeState(Enum.HumanoidStateType.Dead) end },
        { "BreakJoints()", function() char:BreakJoints() end },
    }) do
        pcall(step[2])
        local t0 = os.clock()
        while not dead() and os.clock() - t0 < cfg.DeathFallback do
            hold()
            task.wait(0.05)
        end
        if dead() then how = step[1] break end
    end
    if okC and con then pcall(function() con:Disconnect() end) end
    return how
end
function X.tpr.describe(r)
    return string.format("#%d %s%s: %s | from %s to %s, %.0f studs | died at %s | death: %s%s | new character: %s at %s%s%s | before: %s, after: %s",
        r.n, r.method, r.test and " (test)" or "", r.ok and "worked" or (r.ok == false and "did not work" or "running"),
        X.v3s(r.from), X.v3s(r.dest), (r.dest - r.from).Magnitude, r.place,
        r.deathHow or "never", r.deathT and string.format(" after %.1f s", r.deathT) or "",
        r.respawnT and string.format("after %.1f s", r.respawnT) or "did not come", X.v3s(r.respawnPos),
        r.dist and string.format(", %.0f studs from where it died", r.dist) or "",
        #r.answers > 0 and (" | " .. table.concat(r.answers, "; ")) or "",
        tostring(r.spawnBefore), tostring(r.spawnAfter))
end
function X.tpr.run(dest, opts)
    opts = opts or {}
    local T, cfg = X.tpr, Config.TpReset
    if T.active then return false end
    local hrp0 = getHRP()
    if not hrp0 then return false end
    local from = hrp0.Position
    local spot, why = X.tpr.landSpot(dest, from)
    if not spot then
        T.last = "flying: " .. tostring(why)
        T.cool = os.clock() + 20
        return false
    end
    local sp, spD = X.tpr.spawnNear(spot.pos, cfg.IslandRadius)
    local method = T.pickMethod(not sp and { ["Touch spawn"] = true } or nil)
    if not method then
        T.last = "every way failed this session: flying"
        T.cool = os.clock() + 300
        return false
    end
    if method == "Touch spawn" and not sp then
        T.last = string.format("Touch spawn: no spawn object within %d studs of %s: flying", cfg.IslandRadius, spot.name)
        T.cool = os.clock() + 20
        return false
    end
    local target, place = spot.pos, string.format("%s %s (%s)", spot.name, X.v3s(spot.pos), spot.why)
    if method ~= "Die there" and sp then
        target = sp.pos + Vector3.new(0, 4, 0)
        place = string.format("%s %s %s, %.0f studs from %s", sp.src, sp.name, X.v3s(sp.pos), spD, spot.name)
    end
    local trip = (from - dest).Magnitude
    if not opts.test and trip - (target - dest).Magnitude < cfg.MinSaving then
        T.last = string.format("flying: dying at %s saves less than %d studs", place, cfg.MinSaving)
        T.cool = os.clock() + 20
        return false
    end
    if opts.goal then opts.goal.tprTried = true end
    T.active, T.uses, T.method = true, T.uses + 1, method
    local rec = { n = T.uses, method = method, from = from, dest = dest, spot = spot.name, target = target, place = place, answers = {}, test = opts.test }
    T.history[#T.history + 1] = rec
    if #T.history > 20 then table.remove(T.history, 1) end
    T.last = method .. " over " .. spot.name
    rec.spawnBefore = X.tpr.spawnData()
    Log.add("info", string.format("teleport and reset #%d (%s%s): from %s, goal %s %.0f studs away; dying at %s, %.0f studs from the goal; %s",
        rec.n, method, opts.test and ", test" or "", X.v3s(from), X.v3s(dest), trip, place, (target - dest).Magnitude, rec.spawnBefore))
    task.spawn(function()
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local wait = math.max(3, tonumber(opts.respawnWait) or tonumber(State.tpRespawnWait) or cfg.RespawnWait)
        local function hold()
            pcall(function()
                if hrp.Parent and (hrp.Position - target).Magnitude > 1 then hrp.CFrame = CFrame.new(target) end
                hrp.AssemblyLinearVelocity = Vector3.zero
            end)
        end
        if hum and hrp then
            pcall(function() hrp.CFrame = CFrame.new(target) end)
            if method ~= "Die there" then
                -- stand on it long enough for the server to see you there; back again if it pulls you away
                if sp and sp.part then
                    if firetouchinterest then
                        local okT = pcall(function()
                            firetouchinterest(hrp, sp.part, 0)
                            task.wait(0.05)
                            firetouchinterest(hrp, sp.part, 1)
                        end)
                        rec.answers[#rec.answers + 1] = "firetouchinterest " .. (okT and "sent" or "failed")
                    else
                        rec.answers[#rec.answers + 1] = "no firetouchinterest here: stood on it only"
                    end
                end
                local t0 = os.clock()
                while os.clock() - t0 < cfg.StandTime and hrp.Parent do
                    if (hrp.Position - target).Magnitude > cfg.PulledBack then
                        rec.pulled = (rec.pulled or 0) + 1
                        pcall(function() hrp.CFrame = CFrame.new(target) end)
                    end
                    pcall(function() hrp.AssemblyLinearVelocity = Vector3.zero end)
                    task.wait(0.05)
                end
                if rec.pulled then rec.answers[#rec.answers + 1] = "pulled away " .. rec.pulled .. " times while standing" end
                if method == "Set spawn" then
                    local okS, res = invokeCommF(cfg.SetSpawnCommand)
                    rec.answers[#rec.answers + 1] = cfg.SetSpawnCommand .. " answered " .. tostring(okS) .. " " .. tostring(res)
                end
                Log.add("info", string.format("teleport and reset #%d: stood there %.1f s; %s; now %s", rec.n, cfg.StandTime,
                    #rec.answers > 0 and table.concat(rec.answers, "; ") or "nothing sent", X.tpr.spawnData()))
            end
            local tK = os.clock()
            rec.deathHow = X.tpr.kill(char, hum, hold)
            rec.deathT = os.clock() - tK
            if rec.deathHow then
                Log.add("info", string.format("teleport and reset #%d: dead after %.1f s (%s); waiting up to %d s for the new character", rec.n, rec.deathT, rec.deathHow, wait))
                -- vihieufarm BTP: the body stays on the island until the new character comes
                local t0 = os.clock()
                while not State.unloaded and os.clock() - t0 < wait and LocalPlayer.Character == char do
                    hold()
                    task.wait(cfg.Interval / 5)
                end
                if LocalPlayer.Character ~= char then rec.respawnT = os.clock() - t0 end
                local t1 = os.clock()
                while os.clock() - t1 < 3 and not getHRP() do task.wait(0.1) end
                task.wait(0.3)
            end
        end
        -- 9.2g looked at whatever root there was: after a slow respawn that was the dead body it still held on the island
        local hrpN = LocalPlayer.Character ~= char and getHRP() or nil
        local at = hrpN and hrpN.Position
        local dist = at and (at - target).Magnitude
        local ok = rec.respawnT ~= nil and dist ~= nil and dist <= cfg.Arrive
        rec.respawnPos, rec.dist, rec.ok = at, dist, ok
        rec.spawnAfter = X.tpr.spawnData()
        X.rb.last, X.rb.dir = nil, nil
        if ok then
            T.last = string.format("%s worked: respawned at %s", method, spot.name)
            if opts.goal then opts.goal.tprDone = true end
            if T.good ~= method then
                T.good, T.places[T.placeKey()] = method, method
                T.save()
            end
        elseif not rec.deathHow then
            for _, m in ipairs(cfg.Methods) do T.failed[m] = true end
            T.last = "your character did not die (Health = 0, ChangeState(Dead) and BreakJoints() did nothing): flying from now on"
            notify("Teleport and reset", T.last, "warn")
        else
            T.fails = T.fails + 1
            T.failed[method] = true
            if T.good == method then
                T.good, T.places[T.placeKey()] = nil, nil
                T.save()
            end
            T.last = string.format("%s: %s from %s", method, rec.respawnT and (dist and string.format("respawned %.0f studs", dist) or "respawned ? studs")
                or ("no new character in " .. wait .. " s"), spot.name)
            local nextM = T.pickMethod()
            notify("Teleport and reset", T.last .. (nextM and (". Next trip tries \"" .. nextM .. "\".") or ". Every way failed: flying from now on."), "warn")
        end
        Log.add(ok and "ok" or "warn", "teleport and reset " .. X.tpr.describe(rec))
        T.active, T.doneT, T.lastOk = false, os.clock(), ok
        T.cool = os.clock() + (ok and 5 or (T.pickMethod() and 15 or 300))
    end)
    return true
end
-- the trips it may shorten: island trips only (9.2g: the user was reset next to Santa and on chimneys, because every long
-- flight used it). 9.2h: not in raids or the boss farm either; with no mob named, their patrol flies the "spawn" goal too
function X.tpr.islandTrip(g)
    if g.island then return true end
    return (g.key == "spawn" or string.sub(g.key, 1, 5) == "quest") and not (State.raidMode or State.farmBoss)
end
-- the nearest island point more than MinDistance away whose ground a reset can use
function X.tpr.testTarget()
    local hrp = getHRP()
    if not hrp then return nil, "no character" end
    local cfg, from = Config.TpReset, hrp.Position
    local cands = {}
    for _, p in ipairs(X.tpr.islandPoints()) do
        local d = (p.pos - from).Magnitude
        if d > cfg.MinDistance then cands[#cands + 1] = { name = p.name, pos = p.pos, d = d } end
    end
    table.sort(cands, function(a, b) return a.d < b.d end)
    local why = "no island point more than " .. cfg.MinDistance .. " studs away"
    for i = 1, math.min(#cands, 8) do
        local c = cands[i]
        local dest = c.pos + Vector3.new(0, State.islandHeight, 0)
        local spot, w = X.tpr.landSpot(dest, from)
        if spot then return { name = c.name, dest = dest, dist = c.d, spot = spot } end
        why = c.name .. ": " .. tostring(w)
    end
    return nil, why
end
-- one island trip with a reset now, whatever the toggle says; report(kind, text) gets every step
function X.tpr.testTrip(report, maxWait)
    local T = X.tpr
    report = report or function(kind, text)
        Log.add(kind == "pass" and "ok" or (kind == "fail" and "warn" or kind), "teleport and reset test: " .. text)
    end
    if T.active then report("warn", "a reset is already running") return false end
    local hum = getHum()
    if not hum or hum.Health <= 0 then report("fail", "no living character") return false end
    if hum.SeatPart then report("fail", "you sit on a seat (a boat?): stand up first") return false end
    local tgt, why = T.testTarget()
    if not tgt then report("fail", "no island to test with: " .. tostring(why)) return false end
    report("info", string.format("test trip to %s, %.0f studs away (the nearest island point more than %d studs away with ground for a reset)",
        tgt.name, tgt.dist, Config.TpReset.MinDistance))
    X.travelIsland(CFrame.new(tgt.dest))
    local wait = maxWait or State.tpRespawnWait
    if not T.run(tgt.dest, { goal = State.goal, test = true, respawnWait = wait }) then
        report("fail", "the reset did not start: " .. tostring(T.last))
        return false
    end
    local t0 = os.clock()
    while T.active and os.clock() - t0 < math.min(wait + 10, 22) do task.wait(0.2) end
    local rec = T.history[#T.history]
    if T.active or not rec or rec.ok == nil then
        report("warn", string.format("still running after %d s: the result goes to the Console", math.floor(os.clock() - t0)))
        return false
    end
    report(rec.ok and "pass" or "fail", T.describe(rec))
    return rec.ok
end
X.selfTest = X.selfTest or {}
X.selfTest["teleport"] = function(report, opts)
    opts = opts or {}
    local T, cfg = X.tpr, Config.TpReset
    local hrp = getHRP()
    local here = hrp and hrp.Position
    report("info", string.format("place %s = %s, team %s, you at %s", tostring(game.PlaceId), tostring(Config.Places[game.PlaceId] or "unknown place"),
        tostring(LocalPlayer.Team and LocalPlayer.Team.Name or "none"), X.v3s(here)))
    local W, src = X.mv.waterLevel()
    local okS, se = pcall(function() return Workspace.StreamingEnabled end)
    report(src == "assumed" and "warn" or "pass", string.format("sea level Y %.1f (%s); workspace.StreamingEnabled %s", W, src, okS and tostring(se) or "?"))
    if here then
        local kind, y = X.mv.under(here)
        report("info", "under you: " .. kind .. (y and string.format(" at Y %.1f", y) or ""))
    end
    report("info", X.mv.status())
    report("info", "anti snap-back: " .. X.rbStatus())
    T.cache.t = -1e9
    local pts = T.islandPoints()
    report(#pts > 0 and "pass" or "fail", string.format("island points: %d (%s)", #pts, T.cache.probe))
    T.spawnCache.t = -1e9
    local so, probe = T.spawnObjects()
    report(#so > 0 and "pass" or "warn", "spawn objects: " .. probe)
    report("info", T.spawnData() .. " (value names inferred from gbzyuu's module, unverified)")
    local rf = Res.CommF()
    report(rf and "pass" or "fail", "ReplicatedStorage.Remotes.CommF_ " .. (rf and "found" or "not found: Set spawn and portals cannot work"))
    report(firetouchinterest and "pass" or "warn", "firetouchinterest " .. (firetouchinterest and "available" or "missing: Touch spawn only stands on the spawn object"))
    report(Cap.files and "pass" or "warn", Cap.files and ("the way that works is kept per place in " .. cfg.File) or "no file access: the way that works is found again each session")
    local failed = {}
    for m in pairs(T.failed) do failed[#failed + 1] = m end
    table.sort(failed)
    report("info", string.format("ways in order: %s | works here: %s | failed this session: %s | setting %s | respawn wait %d s (uncalibrated) | Teleport and reset %s",
        table.concat(cfg.Methods, ", "), tostring(T.good or "not known yet"), #failed > 0 and table.concat(failed, ", ") or "none",
        State.tpResetMethod, State.tpRespawnWait, State.tpReset and "on" or "off"))
    local tgt, why = T.testTarget()
    if tgt then
        local sp, spD = T.spawnNear(tgt.spot.pos, cfg.IslandRadius)
        local m = T.pickMethod(not sp and { ["Touch spawn"] = true } or nil)
        report("pass", string.format("test trip: %s, %.0f studs away; it would die at %s %s (%s) with %s%s", tgt.name, tgt.dist, tgt.spot.name,
            X.v3s(tgt.spot.pos), tgt.spot.why, m and ("\"" .. m .. "\"") or "nothing (every way failed this session)",
            sp and string.format("; spawn object %s (%s) %.0f studs from that spot", sp.name, sp.src, spD) or "; no spawn object near it"))
    else
        report("warn", "no test trip from here: " .. tostring(why))
    end
    for _, h in ipairs(T.history) do report("info", "earlier reset " .. T.describe(h)) end
    local list, sea = X.portal.entries()
    report(#list > 0 and "info" or "warn", string.format("%d portal entrances for %s (vihieufarm's, unverified); Use portals %s",
        #list, tostring(sea or "unknown sea, so all seas"), State.portals and "on" or "off"))
    for _, e in ipairs(list) do
        local cd = (X.portal.cool[e.name] or 0) - os.clock()
        report("info", string.format("  %s at %s, radius %d%s%s", e.name, X.v3s(e.at), e.radius,
            here and string.format(", %.0f studs from you", (e.at - here).Magnitude) or "", cd > 0 and string.format(", waits %d s", math.ceil(cd)) or ""))
    end
    report("info", X.portal.status())
    if not opts.live then
        report("info", "nothing was moved: allow moving the player to run one real island trip with a reset")
        return
    end
    T.testTrip(report, math.min(State.tpRespawnWait, 12))
end
X.rb = { snaps = {}, pauseUntil = 0, cap = nil, steps = 0, total = 0, learned = nil, trip = nil, clean = 0, places = {} }
-- Called when the server pulls us back. One pull: stand still 0.35 s where the server put you (client and server agree
-- again), then on. 3 pulls within 10 s: Config.AntiSnap.Step slower (15 %), never under Floor (150); each further 3
-- pulls within 10 s step down again. 9.2g went back up after 20 s and was pulled again ("flying at 297 for 20 s, then
-- 350 again"); 9.2h started every trip at 350 again, and the user's Sea 3 log (Dec 2026) then shows almost every long
-- trip pulled back ("16 pull-backs this session", 350 > 297 > 252 on each). 9.2i: the speed that held is kept for the
-- session and per place id (Config.AntiSnap.File): every trip starts at it, and each clean trip (no pull-back, CleanTrip
-- studs or more at that speed) adds Rise (5 %), never above your travel speed. A trip ends on arrival within 150 studs
-- of where it is going, when its goal jumps more than 3000 studs away, or after 30 s without any flight.
function X.rbPlace() return tostring(game.PlaceId) end
if Cap.files then
    pcall(function()
        local d = isfile(Config.AntiSnap.File) and HttpService:JSONDecode(readfile(Config.AntiSnap.File))
        if type(d) ~= "table" or type(d.places) ~= "table" then return end
        for k, v in pairs(d.places) do
            if isFiniteNum(v) and v >= Config.AntiSnap.Floor then X.rb.places[tostring(k)] = math.floor(v) end
        end
    end)
    X.rb.learned = X.rb.places[X.rbPlace()]
    if X.rb.learned then
        Log.add("info", string.format("anti snap-back: trips here start at %d, the speed that held last time on this place (%s)", X.rb.learned, Config.AntiSnap.File))
    end
end
function X.rbSave()
    local rb = X.rb
    rb.places[X.rbPlace()] = rb.learned
    if Cap.files then pcall(function() writefile(Config.AntiSnap.File, HttpService:JSONEncode({ places = rb.places })) end) end
end
-- your own choice of speed (Misc > Speed) drops what the pull-backs taught
function X.rbForget(why)
    local rb = X.rb
    if rb.learned then
        Log.add("info", string.format("anti snap-back: %s, so the learned %d is dropped: trips start at %d", why, rb.learned, State.speed))
    end
    rb.learned, rb.cap, rb.snaps, rb.steps = nil, nil, {}, 0
    X.rbSave()
end
function X.onSnapBack(g)
    local rb, cfg, now = X.rb, Config.AntiSnap, os.clock()
    local keep = {}
    for _, t in ipairs(rb.snaps) do if now - t < 10 then keep[#keep + 1] = t end end
    keep[#keep + 1] = now
    rb.snaps, rb.total = keep, rb.total + 1
    if rb.trip then rb.trip.pulls = rb.trip.pulls + 1 end
    rb.pauseUntil = now + 0.35
    if #keep < 3 then return end
    rb.snaps = {}
    local base = rb.cap or math.min(g.speed, State.speed, rb.learned or math.huge)
    local new = math.max(cfg.Floor, math.floor(base * cfg.Step))
    if new >= base then return end -- at the floor already: nothing slower to try
    rb.cap, rb.learned, rb.steps = new, new, rb.steps + 1
    X.rbSave()
    local msg = string.format("The server pulled you back 3 times in 10 s: flying at %d from now on (step %d; 3 more pull-backs: %d %% slower again, never under %d).",
        new, rb.steps, math.floor((1 - cfg.Step) * 100 + 0.5), cfg.Floor)
    Log.add("warn", "anti snap-back: " .. msg .. string.format(" Rule: the speed that held is kept for this session and this place: every trip starts at it, and each clean trip (no pull-back, %d+ studs) adds %d %%, up to your %d.",
        cfg.CleanTrip, math.floor(cfg.Rise * 100 + 0.5), State.speed))
    notifyOnce("snapback" .. rb.steps, "Anti snap-back", msg, "warn")
end
function X.rbStatus()
    local rb, cfg = X.rb, Config.AntiSnap
    local s
    if rb.cap then
        s = string.format("flying at %d this trip (step %d), and the next trips start there", rb.cap, rb.steps)
    elseif rb.learned and rb.learned < State.speed then
        s = string.format("trips start at %d, the last speed that held (+%d %% per clean trip of %d+ studs, up to your %d)", rb.learned,
            math.floor(cfg.Rise * 100 + 0.5), cfg.CleanTrip, State.speed)
    else
        s = "full speed"
    end
    return string.format("%s | %d pull-backs, %d clean trips this session", s, rb.total, rb.clean)
end
function X.rbEndTrip(why)
    local rb, cfg = X.rb, Config.AntiSnap
    local t = rb.trip
    if t and t.pulls == 0 and rb.learned and t.flown >= cfg.CleanTrip and t.top >= rb.learned then
        local was = rb.learned
        local up = math.floor(was * (1 + cfg.Rise))
        rb.clean = rb.clean + 1
        rb.learned = up < State.speed and up or nil
        X.rbSave()
        Log.add("info", string.format("anti snap-back: a clean trip at %d (%.0f studs, no pull-back; %s): %s", was, t.flown, why,
            rb.learned and string.format("trips start at %d now (+%d %% per clean trip, up to your %d)", rb.learned, math.floor(cfg.Rise * 100 + 0.5), State.speed)
            or string.format("back to your full %d", State.speed)))
    elseif rb.steps > 0 then
        Log.add("info", string.format("anti snap-back: trip over (%s); the next trips start at %d, the last speed that held", why, rb.learned or State.speed))
    end
    rb.trip, rb.cap, rb.steps, rb.idleT = nil, nil, 0, nil
end
function X.travelSpeed(g, at, dest)
    local rb = X.rb
    local t = rb.trip
    if t and dest then
        if (dest - t.dest).Magnitude > 3000 then
            X.rbEndTrip("a new trip elsewhere")
        elseif at and (at - dest).Magnitude < 150 then
            X.rbEndTrip("arrived")
        else
            t.dest = dest
        end
    end
    if not rb.trip and at and dest and (at - dest).Magnitude >= 150 then
        rb.trip, rb.cap, rb.steps = { dest = dest, flown = 0, pulls = 0, top = 0 }, nil, 0
    end
    local v = math.min(g.speed, rb.cap or math.huge, rb.learned or math.huge)
    if rb.trip and v > rb.trip.top then rb.trip.top = v end
    rb.speedNow = v
    return v
end
local function setGoal(key, getFn, speed, once, onArrive)
    State.goal = { key = key, get = getFn, speed = speed, once = once, onArrive = onArrive }
end
local function clearGoal(prefix)
    if State.goal and (not prefix or string.sub(State.goal.key, 1, #prefix) == prefix) then
        State.goal = nil
    end
end
local function travelTo(cf, onArrive)
    setGoal("travel", function() return cf end, State.speed, true, onArrive)
end
-- a trip to an island: the only kind Teleport and reset may shorten
function X.travelIsland(cf, onArrive)
    travelTo(cf, onArrive)
    if State.goal then State.goal.island = true end
end
local function teleportTo(cf, onArrive)
    local cur = getHRP()
    if cur then State.lastPos = cur.CFrame end
    if State.smooth then
        travelTo(cf, onArrive)
    else
        local hrp = getHRP()
        if hrp then hrp.CFrame = cf end
        if onArrive then task.spawn(onArrive) end
    end
end

maid:Give(RunService.Heartbeat:Connect(function(dt)
    local g = State.goal
    if not g then
        local rb = X.rb
        if rb.trip then
            rb.idleT = rb.idleT or os.clock()
            if os.clock() - rb.idleT > 30 then X.rbEndTrip("no flight for 30 s") end
        end
        X.mv.idle()
        return
    end
    X.rb.idleT = nil
    X.mv.hadGoal = true
    if X.mv.hold then X.mv.release("a new trip started") end
    local hrp = getHRP()
    if not hrp then return end
    -- 9.2h: a dead body is not flown on (a trip then "arrived" dead and was over before the new character came); the
    -- goal waits for the respawn
    local humNow = getHum()
    if humNow and humNow.Health <= 0 then return end
    local ok, cf = pcall(g.get)
    if not ok or typeof(cf) ~= "CFrame" or not isFiniteVec(cf.Position) then
        State.goal = nil
        return
    end
    local rb = X.rb
    if rb.hrp ~= hrp or rb.goal ~= g then rb.hrp, rb.goal, rb.last, rb.dir = hrp, g, nil, nil end
    if X.tpr.active then
        rb.last, rb.dir = nil, nil -- the reset moves you: no flying, and that jump is no pull-back
        return
    end
    if X.portal.busy then
        -- asking the server for a portal: hold still (over the sea too); when the server moves you, the hold moves along
        rb.last, rb.dir = nil, nil
        X.portal.holdPos = X.mv.holdAt(hrp, X.portal.holdPos or hrp.Position, 2)
        return
    end
    -- snap-back detection: the server teleported us backwards since our last step
    if rb.last and rb.dir then
        local moved = hrp.Position - rb.last
        if moved.Magnitude > math.max(15, g.speed * 0.2) and moved.Unit:Dot(rb.dir) < -0.3 then
            X.onSnapBack(g)
            rb.holdPos = hrp.Position
        end
    end
    if X.portal.check(g, hrp, cf.Position) then return end
    -- one reset per trip: a failed way is not followed by a second death on the same trip
    if State.tpReset and X.tpr.islandTrip(g) and not g.tprTried and os.clock() > (X.tpr.cool or 0) and (cf.Position - hrp.Position).Magnitude > Config.TpReset.MinDistance then
        local hum = getHum()
        if hum and hum.Health > 0 and not hum.SeatPart and X.tpr.run(cf.Position, { goal = g }) then return end
    end
    if os.clock() < rb.pauseUntil then
        -- resync pause: stand still where the server put us, held there (9.2h) so you do not sink toward the sea
        rb.holdPos = X.mv.holdAt(hrp, rb.holdPos or hrp.Position, 2)
        rb.last, rb.dir = hrp.Position, nil
        return
    end
    rb.holdPos = nil
    local before = hrp.Position
    local aim, final = X.mv.safeAim(g, before, cf)
    local arrived = stepToward(hrp, aim, X.travelSpeed(g, before, cf.Position), dt)
    if arrived and not final then arrived = false end
    local after = hrp.Position
    if rb.trip then rb.trip.flown = rb.trip.flown + (after - before).Magnitude end
    rb.last = after
    rb.dir = (after - before).Magnitude > 0.01 and (after - before).Unit or nil
    if arrived and g.once then
        State.goal = nil
        if g.onArrive then task.spawn(g.onArrive) end
    end
end))

maid:Give(RunService.Stepped:Connect(function()
    if not (State.noclip or State.goal or State.fly) then return end
    local c = LocalPlayer.Character
    if not c then return end
    for _, p in ipairs(c:GetChildren()) do
        if p:IsA("BasePart") then p.CanCollide = false end
    end
end))

-- ============================================================================
-- Farm
-- ============================================================================
local Farm = { target = nil, serial = 0, lastQuestFire = 0, lastHaki = 0, hakiTries = 0, valid = {}, lastAttack = 0, questKey = nil,
    blacklist = setmetatable({}, { __mode = "k" }), pulled = setmetatable({}, { __mode = "k" }), killsBy = {}, skip = {}, rotIdx = 1, rotT = 0, kills = 0, startedAt = nil,
    retreating = false }

local function enemyOk(m)
    if not m or not m.Parent then return false end
    local hum = m:FindFirstChildOfClass("Humanoid")
    local hrp = m:FindFirstChild("HumanoidRootPart")
    return hum ~= nil and hrp ~= nil and hum.Health > 0 and isFiniteVec(hrp.Position)
end

local function listEnemyNames()
    local folder = Res.Enemies()
    local seen, out = {}, {}
    if folder then
        for _, m in ipairs(folder:GetChildren()) do
            if not seen[m.Name] then
                seen[m.Name] = true
                out[#out + 1] = m.Name
            end
        end
    end
    table.sort(out)
    return out
end

local WeaponTypes = { "Melee", "Sword", "Devil Fruit", "Gun" }
-- Tool.ToolTip value per category: recalled, unverified (Misc > Resolver status prints the ToolTips you own)
local TipOf = { ["Melee"] = "Melee", ["Sword"] = "Sword", ["Devil Fruit"] = "Blox Fruit", ["Gun"] = "Gun" }

local function toolsOfType(wtype)
    local want = TipOf[wtype]
    local out = {}
    local function scan(c)
        if not c then return end
        for _, t in ipairs(c:GetChildren()) do
            if t:IsA("Tool") and t.ToolTip == want then out[#out + 1] = t end
        end
    end
    scan(LocalPlayer.Character)
    scan(LocalPlayer:FindFirstChildOfClass("Backpack"))
    return out
end

local function activeWeaponType()
    if not State.weaponRotate then return State.weaponType end
    local now = os.clock()
    if now - Farm.rotT > State.rotateEvery then
        Farm.rotT = now
        for _ = 1, #WeaponTypes do
            Farm.rotIdx = Farm.rotIdx % #WeaponTypes + 1
            if #toolsOfType(WeaponTypes[Farm.rotIdx]) > 0 then break end
        end
    end
    return WeaponTypes[Farm.rotIdx]
end

local function listToolTips()
    local counts, order = {}, {}
    local function scan(c)
        if not c then return end
        for _, t in ipairs(c:GetChildren()) do
            if t:IsA("Tool") then
                local tip = (t.ToolTip ~= "") and t.ToolTip or "(none)"
                if not counts[tip] then
                    counts[tip] = 0
                    order[#order + 1] = tip
                end
                counts[tip] = counts[tip] + 1
            end
        end
    end
    scan(LocalPlayer:FindFirstChildOfClass("Backpack"))
    scan(LocalPlayer.Character)
    local parts = {}
    for _, tip in ipairs(order) do parts[#parts + 1] = tip .. " x" .. counts[tip] end
    return table.concat(parts, ", ")
end

local function findNearestEnemy(name, strongest)
    local folder, hrp = Res.Enemies(), getHRP()
    if not folder or not hrp then return nil end
    local now = os.clock()
    local raidPts = State.raidMode and { X.raidPick() } or nil -- in a raid only enemies near the focus island count
    local best, bestScore
    for _, m in ipairs(folder:GetChildren()) do
        local banned = Farm.blacklist[m]
        if (name == nil or m.Name == name or X.baseName(m.Name) == name) and enemyOk(m) and not (banned and banned > now) and not State.ignoreMobs[string.lower(m.Name)] and (State.maxMobHP <= 0 or m:FindFirstChildOfClass("Humanoid").MaxHealth <= State.maxMobHP) then
            local d = (m.HumanoidRootPart.Position - hrp.Position).Magnitude
            if (State.maxTargetDist <= 0 or d <= State.maxTargetDist) and (not raidPts or X.nearAny(m.HumanoidRootPart.Position, raidPts, 700)) then
                local h = m:FindFirstChildOfClass("Humanoid")
                local hp, maxhp = h.Health, h.MaxHealth
                local score
                if strongest then
                    score = -maxhp
                elseif State.targetPriority == "Lowest HP" then
                    score = hp
                elseif State.targetPriority == "Highest HP" then
                    score = -hp
                else
                    score = d
                end
                if not bestScore or score < bestScore then best, bestScore = m, score end
            end
        end
    end
    return best
end

local function equipSelected()
    local hum = getHum()
    if not hum then return nil end
    local wtype = activeWeaponType()
    local list = toolsOfType(wtype)
    if #list == 0 then
        if not Farm.toldWeapon then Farm.toldWeapon = {} end
        if not Farm.toldWeapon[wtype] then notify("Weapon", "No " .. wtype .. " tool matched (ToolTip '" .. tostring(TipOf[wtype]) .. "'), so the tool you hold or your first tool is used. You own: " .. listToolTips(), "warn") end
        Farm.toldWeapon[wtype] = true
        local held = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Tool")
        if held then return held end
        local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
        local first = bp and bp:FindFirstChildOfClass("Tool")
        if first then
            hum:EquipTool(first)
            return first
        end
        return nil
    end
    local t = list[1]
    if t.Parent ~= LocalPlayer.Character then hum:EquipTool(t) end
    return t
end

-- The normal swing of the held weapon. No screen taps at all since 8.0: the hit calls do the work, and fake taps
-- stole real touches on phones.
local function attackOnce()
    local char = LocalPlayer.Character
    local tool = char and char:FindFirstChildOfClass("Tool")
    State.lastAttackTool = tool and tool.Name or "(no tool held)"
    State.lastAttackAt = os.clock()
    if tool then pcall(function() tool:Activate() end) end
end

-- Pulls the other mobs of this kind onto the target, so every hit reaches all of them.
-- Only a mob this client controls really moves on the server. If the executor cannot tell (isnetworkowner), the pull has
-- to prove itself: a mob whose real place is out of reach must lose HP. If that does not happen for 8 seconds of
-- landing hits, pulling is switched off for this session.
local function bringMobs(mobName, target)
    local folder, now = Res.Enemies(), os.clock()
    if not folder or Farm.pullBad then return end
    if Cap.hiddenprop and now - (Farm.simT or 0) > 1 then
        Farm.simT = now
        pcall(function() sethiddenproperty(LocalPlayer, "SimulationRadius", math.huge) end)
    end
    local canTell = type(isnetworkowner) == "function"
    local center, far, n = target.HumanoidRootPart.CFrame, false, 0
    Farm.pulled[target] = nil
    for _, m in ipairs(folder:GetChildren()) do
        if m ~= target and (State.bringAll or m.Name == mobName or X.baseName(m.Name) == mobName) and enemyOk(m) and (not canTell or isnetworkowner(m.HumanoidRootPart)) then
            local r = m.HumanoidRootPart
            local d = (r.Position - center.Position).Magnitude
            if d < State.bringRadius and (n < X.guard.pullMax or d < 5) then
                n = n + 1
                local pull = Farm.pulled[m]
                -- not where it was put: the server moved it back, so this is its real place
                if not pull or (r.Position - pull.set).Magnitude > 8 then
                    pull = { origin = r.Position }
                    Farm.pulled[m] = pull
                end
                pull.set = center.Position
                if (pull.origin - center.Position).Magnitude > 75 then far = true end
                r.CFrame = center
                r.CanCollide = false
                local h = m:FindFirstChildOfClass("Humanoid")
                if h then h.WalkSpeed = 0 end
            end
        end
    end
    Farm.pullN = n
    local dt = math.min(now - (Farm.pullLast or now), 0.1)
    Farm.pullLast = now
    if canTell or Farm.pullProof or not far or now - X.fast.hurtT > 1 then return end
    Farm.pullFor = (Farm.pullFor or 0) + dt
    if Farm.pullFor > 8 then X.unpull("pulled mobs out of reach took no damage for 8 s") end
end

-- Pulling does not reach the server: switch it off for this session and put every pulled mob back where it really is,
-- otherwise the farm keeps flying to copies that exist only on this screen (seen in the test kit: 4 kills in 5 minutes).
function X.unpull(why)
    if not Farm.pullBad then
        Farm.pullBad = true
        Log.add("farm", "pulling mobs does not move them on the server here (" .. tostring(why) .. "), switched off; mobs put back")
    end
    for m, pull in pairs(Farm.pulled) do
        local r = m.Parent and m:FindFirstChild("HumanoidRootPart")
        if r and pull.origin and isFiniteVec(pull.origin) then pcall(function() r.CFrame = CFrame.new(pull.origin) end) end
        Farm.pulled[m] = nil
    end
end

local function ensureHaki()
    local has = Res.HasHaki()
    if has ~= false then return end
    if Farm.hakiTries >= 3 then
        if not Farm.toldHaki then
            Farm.toldHaki = true
            notify("Auto Haki", "Haki did not turn on. You probably have not bought it yet, so I leave it off.", "err")
        end
        return
    end
    if os.clock() - Farm.lastHaki > 5 then
        Farm.lastHaki = os.clock()
        Farm.hakiTries = Farm.hakiTries + 1
        task.spawn(function()
            local ok, res = invokeCommF(Config.Commands.Haki)
            Log.add("cmd", Config.Commands.Haki .. " -> " .. tostring(ok) .. " / " .. tostring(res))
        end)
    end
end

-- ============================================================================
-- Quest database. Priority: Config.Quests (manual) > the game's own Quests module (recalled path, probed).
-- Giver positions: Config.Quests.giver > learned from your own quest accepts (file) > unknown.
-- ============================================================================
local QuestDB = { entries = {}, givers = {}, source = "none", avail = {}, missing = {} }
X.questDB = QuestDB -- for the self-test and rbxsim

local function mobAvailable(mob, count)
    -- looked everywhere this server knows and never saw one: another sea's quest (seen: Sweet Thief taken in Sea 2)
    if QuestDB.missing[mob] then return false end
    if count == 1 then
        -- a boss quest: only while the boss is alive, otherwise the farm would wait for him for half an hour
        local folder = Res.Enemies()
        for _, m in ipairs(folder and folder:GetChildren() or {}) do
            if (m.Name == mob or X.baseName(m.Name) == mob) and enemyOk(m) then return true end
        end
        return false
    end
    local cached = QuestDB.avail[mob]
    local now = os.clock()
    if cached and now - cached.t < 5 then return cached.v end
    local enemies, spawns = Res.Enemies(), Res.EnemySpawns()
    local v = true
    if enemies or spawns then
        -- a spot where it was seen before counts too: dead or unloaded mobs must not make the farm jump to another quest
        v = Farm.spots[mob] ~= nil
        if not v and enemies then
            for _, m in ipairs(enemies:GetChildren()) do
                if m.Name == mob or X.baseName(m.Name) == mob then
                    v = true
                    Farm.seen[mob] = true
                    break
                end
            end
        end
        if not v and spawns then
            for _, sp in ipairs(spawns:GetChildren()) do
                if string.find(sp.Name, mob, 1, true) then v = true break end
            end
        end
    end
    QuestDB.avail[mob] = { t = now, v = v }
    return v
end

function QuestDB.rebuild()
    local list, seen = {}, {}
    for _, q in ipairs(parseQuestModule(Res.QuestModule())) do
        local key = q.quest .. ":" .. tostring(q.index)
        if not seen[key] then
            seen[key] = true
            list[#list + 1] = q
        end
    end
    table.sort(list, function(a, b) return a.minLevel > b.minLevel end)
    QuestDB.entries = list
    QuestDB.avail = {}
    QuestDB.source = (#list > 0) and "game Quests module" or "none"
end
function QuestDB.count() return #Farm.valid + #QuestDB.entries end
QuestDB.pauseUntil = {}
function QuestDB.usable()
    local out, now = {}, os.clock()
    for _, q in ipairs(QuestDB.entries) do
        local key = q.quest .. ":" .. tostring(q.index)
        if not Farm.skip[key] and now > (QuestDB.pauseUntil[key] or 0) then out[#out + 1] = q end
    end
    return out
end
function QuestDB.pick(level)
    level = level + State.questOffset
    local manual = pickQuest(Farm.valid, level)
    if manual then return manual end
    -- the starter quests exist twice with the same level: one line per team
    local team = LocalPlayer.Team
    local marine = team ~= nil and string.find(string.lower(team.Name), "marine", 1, true) ~= nil
    return pickFromDB(QuestDB.usable(), level, mobAvailable, function(q)
        return team == nil or (string.find(string.lower(q.quest), "marine", 1, true) ~= nil) == marine
    end)
end
function QuestDB.describe(level)
    if not level then return "level unknown (Data.Level missing)" end
    local q = QuestDB.pick(level)
    if not q then return string.format("Lv %.0f: no quest data", level) end
    return string.format("Lv %.0f: %s #%s -> %s%s", level, q.quest, tostring(q.index), q.mob,
        QuestDB.giverFor(q) and "" or " (giver unknown)")
end

function QuestDB.saveGivers()
    if not Cap.files then return end
    local obj, n = {}, 0
    for k, p in pairs(QuestDB.givers) do
        n = n + 1
        if n > 500 then break end
        obj[k] = { x = p.X, y = p.Y, z = p.Z }
    end
    local ok, err = pcall(function() writefile(Config.GiversFile, HttpService:JSONEncode(obj)) end)
    if not ok then Log.add("err", "saving givers: " .. tostring(err)) end
end
function QuestDB.loadGivers()
    if not Cap.files then return end
    local ok, raw = pcall(function()
        if isfile(Config.GiversFile) then return readfile(Config.GiversFile) end
        return nil
    end)
    if not ok or type(raw) ~= "string" then return end
    local ok2, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if not ok2 or type(data) ~= "table" then
        Log.add("warn", "givers file unreadable, ignored")
        return
    end
    local n = 0
    for k, p in pairs(data) do
        n = n + 1
        if n > 500 then break end
        if type(k) == "string" and type(p) == "table" and isFiniteNum(p.x) and isFiniteNum(p.y) and isFiniteNum(p.z) then
            QuestDB.givers[k] = Vector3.new(p.x, p.y, p.z)
        end
    end
end
function QuestDB.learn(questName, index)
    local hrp = getHRP()
    if not hrp or type(questName) ~= "string" or not isFiniteNum(index) then return end
    QuestDB.givers[questName .. ":" .. tostring(index)] = hrp.Position
    QuestDB.saveGivers()
    Log.add("learn", "giver for " .. questName .. " #" .. tostring(index) .. " at your position")
    notify("Quest giver learned", questName .. " #" .. tostring(index), "ok")
end

-- ============================================================================
-- Farm tick
-- ============================================================================
local function farmActive() return State.farmMob or State.levelFarm or State.farmAny or State.farmBoss or State.raidMode end

-- Places where a mob can appear: the map's spawn points, plus every spot where one was really seen (saved per place).
-- Far mobs are not loaded on the client, so without this the farm had nowhere to go once a camp was empty.
Farm.spots, Farm.spotsN = {}, 0
Farm.seen = {} -- mob names really seen in this server (not only a spawn point or an old spot)
function Farm.remember(m)
    Farm.seen[X.baseName(m.Name)] = true
    local pos, list = m.HumanoidRootPart.Position, Farm.spots[m.Name]
    if not list then
        list = {}
        Farm.spots[m.Name] = list
    end
    for _, p in ipairs(list) do if (p - pos).Magnitude < 60 then return end end
    if #list >= 12 then table.remove(list, 1) end
    list[#list + 1] = pos
    Farm.spotsDirty = true
end
function Farm.saveSpots()
    if not (Cap.files and Farm.spotsDirty) then return end
    Farm.spotsDirty = false
    local out = {}
    for name, list in pairs(Farm.spots) do
        out[name] = {}
        for i, p in ipairs(list) do out[name][i] = { p.X, p.Y, p.Z } end
    end
    pcall(function() writefile("BFHub_mobspots_" .. game.PlaceId .. ".json", HttpService:JSONEncode(out)) end)
end
function Farm.loadSpots()
    if not Cap.files then return end
    local ok, data = pcall(function()
        local file = "BFHub_mobspots_" .. game.PlaceId .. ".json"
        return isfile(file) and HttpService:JSONDecode(readfile(file)) or nil
    end)
    if not ok or type(data) ~= "table" then return end
    for name, list in pairs(data) do
        if type(name) == "string" and type(list) == "table" then
            local out = {}
            for i = 1, math.min(#list, 12) do
                local p = list[i]
                if type(p) == "table" and isFiniteNum(p[1]) and isFiniteNum(p[2]) and isFiniteNum(p[3]) then out[#out + 1] = Vector3.new(p[1], p[2], p[3]) end
            end
            Farm.spots[name] = out
        end
    end
end
function Farm.placesFor(mobName)
    local out = {}
    local function add(p)
        for _, o in ipairs(out) do if (o - p).Magnitude < 60 then return end end
        out[#out + 1] = p
    end
    local spawns = Res.EnemySpawns()
    for _, sp in ipairs(spawns and spawns:GetChildren() or {}) do
        if sp:IsA("PVInstance") and (mobName == nil or string.find(sp.Name, mobName, 1, true)) then
            local ok, cf = pcall(function() return sp:GetPivot() end)
            if ok and isFiniteVec(cf.Position) then add(cf.Position) end
        end
    end
    for name, list in pairs(Farm.spots) do
        if mobName == nil or name == mobName then for _, p in ipairs(list) do add(p) end end
    end
    if #out > 0 then return out, false end
    -- nothing known yet: look on every island of this sea
    local wo = Workspace:FindFirstChild("_WorldOrigin")
    local loc = wo and wo:FindFirstChild("Locations")
    for _, c in ipairs(loc and loc:GetChildren() or {}) do
        if c:IsA("PVInstance") and not string.find(string.lower(c.Name), "^sea") and not string.find(c.Name, "^Island %d") then
            local ok, cf = pcall(function() return c:GetPivot() end)
            if ok and isFiniteVec(cf.Position) then add(cf.Position + Vector3.new(0, 30, 0)) end
        end
    end
    return out, true
end
-- 9.2h: no farm point in the sea. A point near or under the water level is checked from above: land or a deck under
-- it keeps it (also under a mob on purpose, "Below"); sea or nothing under it puts it Config.FarmWater.Above studs over
-- the water. Sea = the water plane, a hit with Material Water, or no hit at all.
Farm.wet = { t = -1e9, top = false, cells = {}, fixes = 0 }
function Farm.waterTop()
    local W = Farm.wet
    if os.clock() - W.t < 10 then return W.top or nil end
    W.t = os.clock()
    local map = Res.Map()
    local wb = map and map:FindFirstChild(Config.FarmWater.Plane)
    W.top = (wb and wb:IsA("BasePart")) and (wb.Position.Y + wb.Size.Y * 0.5) or false
    return W.top or nil
end
-- the first surface under pos from high above: its height and whether it is water; nil when nothing is under it
function Farm.surfaceAt(pos)
    local W, now = Farm.wet, os.clock()
    local key = math.floor(pos.X / 8) .. ":" .. math.floor(pos.Z / 8)
    local c = W.cells[key]
    if c and now - c.t < 3 then return c.y, c.water end
    if now - (W.sweepT or 0) > 30 then W.cells, W.sweepT = {}, now end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local ignore = {}
    for _, inst in ipairs({ LocalPlayer.Character or false, Res.Enemies() or false, Workspace:FindFirstChild("Characters") or false,
        Res.NPCs() or false, Workspace:FindFirstChild("Boats") or false, Workspace:FindFirstChild("_WorldOrigin") or false }) do
        if inst then ignore[#ignore + 1] = inst end
    end
    params.FilterDescendantsInstances = ignore
    pcall(function() params.RespectCanCollide = true end) -- big invisible zones are no ground
    local top = Farm.waterTop() or 0
    local fromY = math.max(pos.Y, top) + 80
    local ok, hit = pcall(function() return Workspace:Raycast(Vector3.new(pos.X, fromY, pos.Z), Vector3.new(0, top - fromY - 400, 0), params) end)
    local y, water
    if ok and hit then
        y = hit.Position.Y
        water = hit.Material == Enum.Material.Water or (hit.Instance ~= nil and hit.Instance.Name == Config.FarmWater.Plane)
    end
    W.cells[key] = { t = now, y = y, water = water }
    return y, water
end
function Farm.dry(cf)
    if typeof(cf) ~= "CFrame" or not isFiniteVec(cf.Position) then return cf end
    local p, top, above = cf.Position, Farm.waterTop(), Config.FarmWater.Above
    if top and p.Y >= top + above then return cf end -- well over any water: nothing to check
    local y, water = Farm.surfaceAt(p)
    if y and not water then return cf end
    local level = (water and y) or top or 0
    if p.Y >= level + above then return cf end
    local W = Farm.wet
    W.fixes = W.fixes + 1
    if W.fixes == 1 or W.fixes % 200 == 0 then
        Log.add("info", string.format("farm: a point at %.0f, %.0f, %.0f was in the sea (%s under it); kept %d studs over the water (%d times)",
            p.X, p.Y, p.Z, water and "water" or "nothing", above, W.fixes))
    end
    return cf + Vector3.new(0, level + above - p.Y, 0)
end
-- no mob alive in view: go round the known places, nearest unvisited first
function Farm.patrol(mobName)
    local hrp, now = getHRP(), os.clock()
    local pt = Farm.pt
    if not pt or pt.mob ~= mobName then
        pt = { mob = mobName, seen = {} }
        Farm.pt = pt
    end
    if pt.pos then
        if (hrp.Position - pt.pos).Magnitude > 40 + State.height then return end -- still flying there
        pt.arrived = pt.arrived or now
        if now - pt.arrived < 3 then return end
        pt.seen[#pt.seen + 1] = pt.pos
        pt.pos = nil
    end
    local places, exploring = Farm.placesFor(mobName)
    if #places == 0 then
        Farm.status = "No known place for " .. (mobName or "any enemy") .. ". Go near one once and I will remember it"
        if now - (Farm.noSpotT or -1e9) > 60 then
            Farm.noSpotT = now
            notify("Auto farm", Farm.status .. ".", "err")
        end
        if not State.goal then
            local stay = Farm.dry(hrp.CFrame) -- standing still in the sea is no wait
            setGoal("spawnwait", function() return stay end, State.speed, false)
        end
        return
    end
    local best, bestD
    for round = 1, 2 do
        for _, p in ipairs(places) do
            local visited = false
            for _, v in ipairs(pt.seen) do if (v - p).Magnitude < 1 then visited = true break end end
            local d = (p - hrp.Position).Magnitude
            if not visited and (not bestD or d < bestD) then best, bestD = p, d end
        end
        if best then break end
        -- every known place visited once and not one seen: the quest is for another sea, or the mob is gone here
        if round == 1 and mobName and not Farm.seen[mobName] and X.questMobMissing and X.questMobMissing(mobName) then return end
        pt.seen = {}
    end
    pt.pos, pt.arrived = best, nil
    Farm.status = exploring and ("Searching the islands for " .. (mobName or "enemies"))
        or ("No " .. (mobName or "enemy") .. " alive here, checking the next spawn")
    setGoal("spawn", function() return Farm.dry(CFrame.new(best + Vector3.new(0, State.height + 5, 0))) end, State.speed, false)
end

local function hoverCF(mobHRP)
    local p = mobHRP.Position
    local height, side = X.standoff()
    if X.guard.flee then return CFrame.new(p + Vector3.new(0, 160, 0)) end
    if side then
        local at = p + Vector3.new(0, 1, height)
        return CFrame.lookAt(at, Vector3.new(p.X, at.Y, p.Z))
    elseif State.hoverMode == "Behind" and not X.guard.dodge then
        local pos = (mobHRP.CFrame * CFrame.new(0, 3, height)).Position
        return CFrame.lookAt(pos, p)
    elseif State.hoverMode == "Below" then
        return CFrame.new(p - Vector3.new(0, height, 0)) * CFrame.Angles(math.pi / 2, 0, 0)
    end
    return CFrame.new(p + Vector3.new(0, height, 0)) * CFrame.Angles(-math.pi / 2, 0, 0)
end

-- ============================================================================
-- Taking quests. One background worker per attempt: go to the giver, stand still, ask, and CHECK that the quest really
-- opened. Whatever works is remembered (file), so every giver has to be found only once.
-- Where a giver can be, in this order: accepted before > the game's GuideModule (recalled, probed) > quest NPCs near the mob.
-- ============================================================================
QuestDB.asked, QuestDB.accepted, QuestDB.last = 0, 0, "nothing asked yet"
function X.baseName(n) return (string.gsub(n, "%s*%[.-%]", "")) end
function QuestDB.giverFor(q)
    local own = q.giver or QuestDB.givers[q.quest .. ":" .. tostring(q.index)]
    if own then return own end
    -- all steps of one quest line are given by the same person
    for key, pos in pairs(QuestDB.givers) do
        if string.sub(key, 1, #q.quest + 1) == q.quest .. ":" then return pos end
    end
    return nil
end
-- GuideModule.Data.NPCList: recalled layout (key or .Position = place, .Levels = required levels). Only used when it matches.
function QuestDB.guideFor(q)
    if QuestDB.guide == nil then
        QuestDB.guide = false
        local m = ReplicatedStorage:FindFirstChild("GuideModule")
        local ok, data = pcall(function() return m and m:IsA("ModuleScript") and require(m) or nil end)
        local list = ok and type(data) == "table" and type(data.Data) == "table" and data.Data.NPCList
        if type(list) == "table" then
            QuestDB.guide = {}
            for k, v in pairs(list) do
                if type(v) == "table" and type(v.Levels) == "table" then
                    local pos
                    for _, c in ipairs({ k, v.Position or false, v.CFrame or false }) do
                        local t = typeof(c)
                        if t == "Vector3" then pos = c
                        elseif t == "CFrame" then pos = c.Position
                        elseif t == "Instance" and c:IsA("PVInstance") then pos = c:GetPivot().Position end
                        if pos then break end
                    end
                    if pos and isFiniteVec(pos) then QuestDB.guide[#QuestDB.guide + 1] = { pos = pos, levels = v.Levels, quest = v.InternalQuestName } end
                end
            end
            Log.add("info", "GuideModule: " .. #QuestDB.guide .. " quest giver place(s)")
        end
    end
    if not QuestDB.guide then return nil end
    for _, g in ipairs(QuestDB.guide) do if g.quest == q.quest then return g.pos end end
    for _, g in ipairs(QuestDB.guide) do
        for _, lv in pairs(g.levels) do if lv == q.minLevel then return g.pos end end
    end
    return nil
end
-- NPCs near the mob's camp that could give the quest: names with "quest" first
function QuestDB.npcsNear(pos)
    local out = {}
    for _, folder in ipairs({ Res.NPCs() or false, ReplicatedStorage:FindFirstChild("NPCs") or false }) do
        for _, n in ipairs(folder and folder:GetChildren() or {}) do
            if n:IsA("Model") then
                local ok, cf = pcall(function() return n:GetPivot() end)
                local d = ok and isFiniteVec(cf.Position) and (cf.Position - pos).Magnitude
                local isQuest = string.find(string.lower(n.Name), "quest", 1, true) ~= nil
                if d and d < (isQuest and 1800 or 350) then out[#out + 1] = { pos = cf.Position, name = n.Name, score = d + (isQuest and 0 or 5000) } end
            end
        end
    end
    table.sort(out, function(a, b) return a.score < b.score end)
    while #out > 6 do out[#out] = nil end
    return out
end
-- The quest window. PlayerGui.Main.Quest is missing on some builds, so it is also searched by content: a visible text
-- that names the quest's mob, next to a progress count like 0/5. The labels are kept, the game reuses them.
function QuestDB.shown(gui)
    local cur = gui
    while cur and not cur:IsA("PlayerGui") do
        if cur:IsA("GuiObject") and not cur.Visible then return false end
        if cur:IsA("ScreenGui") and not cur.Enabled then return false end
        cur = cur.Parent
    end
    return cur ~= nil
end
function QuestDB.findWindow(mob)
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return nil end
    local want, n = string.lower(X.baseName(mob)), 0
    local function progressIn(root)
        for _, d in ipairs(root and not root:IsA("PlayerGui") and root:GetDescendants() or {}) do
            if d:IsA("TextLabel") and string.find(d.Text, "%d+%s*/%s*%d+") and QuestDB.shown(d) then return d end
        end
        return nil
    end
    for _, d in ipairs(pg:GetDescendants()) do
        n = n + 1
        if n % 1500 == 0 then task.wait() end
        if d:IsA("TextLabel") and string.find(string.lower(d.Text), want, 1, true) and QuestDB.shown(d) and not (X.hubGui and d:IsDescendantOf(X.hubGui)) then
            local progress = string.find(d.Text, "%d+%s*/%s*%d+") and d or progressIn(d.Parent) or (d.Parent and d.Parent.Parent and not d.Parent.Parent:IsA("ScreenGui") and progressIn(d.Parent.Parent))
            if progress then
                QuestDB.win = { title = d, progress = progress }
                Log.add("quest", "quest window found: " .. d:GetFullName())
                return QuestDB.win
            end
        end
    end
    return nil
end
-- 9.2h: what the quest UI looks like on this build, for the log: every PlayerGui object (not the hub's) whose name
-- holds "quest", at most 8. PlayerGui.Main.Quest is the recalled path; the user's Delta log (9.2g, Sea 2) did not have it.
function QuestDB.probeGui()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local out, n = {}, 0
    for _, d in ipairs(pg and pg:GetDescendants() or {}) do
        n = n + 1
        if n > 20000 or #out >= 8 then break end
        if string.find(string.lower(d.Name), "quest", 1, true) and not (X.hubGui and d:IsDescendantOf(X.hubGui)) then
            local shown = d:IsA("GuiObject") and (d.Visible and " shown" or " hidden") or (d:IsA("ScreenGui") and (d.Enabled and " on" or " off") or "")
            out[#out + 1] = d:GetFullName() .. " (" .. d.ClassName .. shown .. ")"
        end
    end
    return out
end
function QuestDB.windowNote()
    if Res.QuestActive() ~= nil then return "PlayerGui.Main.Quest" end
    if QuestDB.win and QuestDB.win.title.Parent then return "found by its text: " .. QuestDB.win.title:GetFullName() end
    return nil
end
-- true / false = a quest is open / not open, nil = there is no window that could tell
function QuestDB.open()
    local w = QuestDB.win
    if w and w.title.Parent and w.title:IsDescendantOf(LocalPlayer) then return QuestDB.shown(w.title) and w.title.Text ~= "" end
    return Res.QuestActive()
end
function QuestDB.text()
    local w = QuestDB.win
    if w and w.title.Parent then
        if not QuestDB.shown(w.title) then return "" end
        return w.title.Text .. (w.progress ~= w.title and w.progress.Parent and (" " .. w.progress.Text) or "")
    end
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local main = pg and pg:FindFirstChild("Main")
    local q = main and main:FindFirstChild("Quest")
    if not (q and q:IsA("GuiObject") and q.Visible) then return "" end
    local out = {}
    for _, d in ipairs(q:GetDescendants()) do
        if d:IsA("TextLabel") and d.Text ~= "" then out[#out + 1] = d.Text end
    end
    return table.concat(out, " ")
end
-- "yes" = this quest is open, "wrong" = another known quest is open, "no" = none, nil = no quest window was found
function QuestDB.check(q)
    local active = QuestDB.open()
    if active == nil then return nil end
    if not active then return "no" end
    local text = string.lower(QuestDB.text())
    if string.find(text, string.lower(X.baseName(q.mob)), 1, true) then
        -- "Pirate" is also inside "Pirate King": the longest known name in the text decides
        for _, o in ipairs(QuestDB.entries) do
            if #o.mob > #q.mob and string.find(o.mob, q.mob, 1, true) and string.find(text, string.lower(X.baseName(o.mob)), 1, true) then return "wrong", o end
        end
        return "yes"
    end
    local other
    for _, o in ipairs(QuestDB.entries) do
        if string.find(text, string.lower(X.baseName(o.mob)), 1, true) and (not other or #o.mob > #other.mob) then other = o end
    end
    if other then return "wrong", other end
    return "yes" -- text not readable: do not touch a quest that may be right
end
-- A boss quest only pays while the boss lives, and a regular quest that is half done or more is worth more than that:
-- finish it first (8.0 dropped JungleQuest at 5/8 the moment the boss spawned). Returns the quest to keep, or nil.
function QuestDB.holdOpen(q)
    if q.count ~= 1 then return nil end
    local st, other = QuestDB.check(q)
    if st ~= "wrong" or not other or other == q or other.count == 1 then return nil end
    local done, need = X.questProgress(QuestDB.text())
    if not (done and need) or done >= need or done < need / 2 then return nil end
    if not mobAvailable(other.mob, other.count) then return nil end
    if QuestDB.holdKey ~= other.quest .. ":" .. tostring(other.index) then
        QuestDB.holdKey = other.quest .. ":" .. tostring(other.index)
        Log.add("quest", string.format("%s is %d/%d done: finishing it before the boss quest %s", other.mob, done, need, q.quest))
    end
    return other
end
-- Runs inside its own thread. Returns true once the quest is open.
function QuestDB.take(q, run)
    local function alive()
        local hum = getHum()
        return Farm.qRun == run and State.levelFarm and not State.raidMode and not State.unloaded and hum and hum.Health > 0
    end
    local function waitFor(seconds, fn)
        local t0 = os.clock()
        while os.clock() - t0 < seconds do
            if not alive() then return false end
            if fn and fn() then return true end
            task.wait()
        end
        return false
    end
    -- returns true, false, or nil when nothing on screen can tell (the answer itself proves nothing: seen "3" both ways)
    local function ask()
        QuestDB.asked = QuestDB.asked + 1
        local ok, res = invokeCommF(Config.Commands.StartQuest, q.quest, q.index)
        local open
        if QuestDB.open() ~= nil then
            open = waitFor(1.2, function() return QuestDB.check(q) == "yes" end)
        else
            for _ = 1, 3 do
                waitFor(0.4)
                if not alive() then break end
                if QuestDB.findWindow(q.mob) then open = true break end
            end
        end
        QuestDB.last = string.format("%s #%s -> %s (answer %s)", q.quest, tostring(q.index), open and "accepted" or (open == nil and "no window seen" or "refused"), ok and tostring(res) or "error " .. tostring(res))
        Log.add("quest", QuestDB.last)
        return open
    end
    local function flyTo(pos, near)
        local hrp = getHRP()
        -- 9.2h: a farm switched off during the last wait must not start a new flight (the tester's "keeps going when you
        -- turn it off": the camp flight below had no check, and its goal outlived the worker)
        if not hrp or not alive() then return false end
        local at = Farm.dry(CFrame.new(pos + Vector3.new(0, 2, 3))).Position -- a giver spot in the sea is asked from over the water
        setGoal("quest" .. q.quest, function() return CFrame.new(at) end, State.speed, false)
        run.goal = State.goal
        return waitFor((hrp.Position - at).Magnitude / math.max(State.speed, 50) * 1.5 + 6, function()
            local r = getHRP()
            return r and (r.Position - at).Magnitude < near
        end)
    end
    local function askAt(pos)
        if not flyTo(pos, 4) then return false end
        waitFor(0.5) -- the server sees your position a moment later than you do
        for _ = 1, 2 do
            if not alive() then return false end
            local open = ask()
            if open == nil then QuestDB.blind = true end
            if open then
                QuestDB.blind = false
                local hrp = getHRP()
                local key = q.quest .. ":" .. tostring(q.index)
                if hrp and not (QuestDB.givers[key] and (QuestDB.givers[key] - hrp.Position).Magnitude < 10) then
                    QuestDB.givers[key] = pos
                    QuestDB.saveGivers()
                end
                return true
            end
            waitFor(0.4)
        end
        return false
    end

    -- a different quest is open: drop it first
    if QuestDB.check(q) == "wrong" then
        Farm.status = "Dropping the wrong quest"
        invokeCommF(Config.Commands.AbandonQuest)
        waitFor(1.5, function() return QuestDB.check(q) ~= "wrong" end)
    end
    if not alive() then return false end
    -- some builds accept the quest from anywhere: test that at most twice per session
    if QuestDB.open() ~= nil and ((QuestDB.remoteTries or 0) < 2 or QuestDB.remoteOk) then
        Farm.status = "Asking for the quest"
        QuestDB.remoteTries = (QuestDB.remoteTries or 0) + 1
        if ask() then
            QuestDB.remoteOk = true
            return true
        end
        QuestDB.remoteOk = false
    end
    local tried = {}
    local function try(pos, what)
        if not (pos and alive()) then return false end
        for _, p in ipairs(tried) do if (p - pos).Magnitude < 12 then return false end end
        tried[#tried + 1] = pos
        Farm.status = "Getting the quest: " .. what
        return askAt(pos)
    end
    if try(QuestDB.giverFor(q), "known giver") then return true end
    if try(QuestDB.guideFor(q), "giver from the game's guide") then return true end
    -- asked at a known giver, but no window can confirm it: assume it worked and ask again after the kills
    if QuestDB.blind and #tried > 0 then return true end
    -- unknown giver: go to the camp so the NPCs load, then try the ones around it
    local camp = Farm.placesFor(q.mob)
    local hrp = getHRP()
    if not hrp or #camp == 0 then return false end
    table.sort(camp, function(a, b) return (a - hrp.Position).Magnitude < (b - hrp.Position).Magnitude end)
    if (camp[1] - hrp.Position).Magnitude > 300 then
        Farm.status = "Looking for the quest giver"
        flyTo(camp[1] + Vector3.new(0, 20, 0), 30)
        waitFor(1)
    end
    for _, n in ipairs(QuestDB.npcsNear(camp[1])) do
        if try(n.pos, n.name) then return true end
    end
    return false
end
-- The picked quest's mob is nowhere in this server: pause the quest for this server, drop it when it is open, and say
-- which sea the level fits. The farm then takes the best quest whose mob exists here.
function X.questMobMissing(mob)
    if not State.levelFarm or QuestDB.missing[mob] then return false end
    QuestDB.missing[mob] = true
    QuestDB.avail[mob] = nil
    Farm.pt, Farm.target = nil, nil
    Log.add("quest", mob .. ": not found at any known place in this server, its quest is paused for this server")
    if QuestDB.open() then
        local text = string.lower(QuestDB.text())
        if text == "" or string.find(text, string.lower(mob), 1, true) then
            task.spawn(function()
                local ok, res = invokeCommF(Config.Commands.AbandonQuest)
                Log.add("cmd", "dropped the quest for " .. mob .. " -> " .. tostring(ok) .. " / " .. tostring(res))
            end)
        end
    end
    if QuestDB.gotKey and string.find(QuestDB.gotKey, ":", 1, true) then QuestDB.gotKey = nil end
    if X.seaHint then pcall(X.seaHint, mob) end
    return true
end
-- Called every farm tick. true = the worker is moving you right now, so the farm has to wait.
function QuestDB.keep(q)
    if Farm.qRun then
        if os.clock() - Farm.qRunT < 120 then return true end
        Farm.qRun = nil -- never let a stuck attempt hold the farm
        clearGoal("quest")
    end
    local now = os.clock()
    local st, other = QuestDB.check(q)
    local key = q.quest .. ":" .. tostring(q.index)
    local due
    if st == nil then
        if QuestDB.gotKey == key and now - (QuestDB.lookT or -1e9) > 8 and not QuestDB.looking then
            QuestDB.lookT, QuestDB.looking = now, true
            task.spawn(function()
                pcall(QuestDB.findWindow, q.mob)
                QuestDB.looking = false
            end)
        end
        -- no quest window on this build: ask again after the number of kills the quest needs
        due = QuestDB.gotKey ~= key or (Farm.killsBy[X.baseName(q.mob)] or 0) - (QuestDB.gotKills or 0) >= (q.count or 8)
    else
        due = st ~= "yes" or (State.questForce > 0 and now - (QuestDB.gotT or now) > State.questForce * 60)
    end
    if not due or now < (Farm.qRetry or 0) then return false, other end
    local run = {}
    Farm.qRun, Farm.qRunT = run, now
    Farm.target = nil
    task.spawn(function()
        local ok, got = pcall(QuestDB.take, q, run)
        -- the worker's own flight ends with it, also when the farm was switched off meanwhile (Farm.qRun cleared)
        if run.goal and State.goal == run.goal then State.goal = nil end
        if Farm.qRun ~= run then return end
        Farm.qRun = nil
        clearGoal("quest")
        if not ok then Log.add("err", "quest: " .. tostring(got)) end
        if ok and got then
            QuestDB.accepted = QuestDB.accepted + 1
            QuestDB.gotKey, QuestDB.gotKills, QuestDB.gotT = key, Farm.killsBy[X.baseName(q.mob)] or 0, os.clock()
            Farm.qRetry, Farm.qFails = 0, 0
            X.questHistory[#X.questHistory + 1] = os.date("%H:%M:%S") .. " " .. key .. " accepted"
        else
            Farm.qRetry = os.clock() + math.max(State.questRefire, 5)
            Farm.qFails = (Farm.qFails or 0) + 1
            -- this quest line refuses: use the next lower one for 10 minutes, but never fall through the whole list
            local twin = false
            for _, o in ipairs(QuestDB.usable()) do if o.minLevel == q.minLevel and o.quest ~= q.quest then twin = true break end end
            if Farm.qFails >= 2 and (QuestDB.accepted > 0 or twin) then
                QuestDB.pauseUntil[key] = os.clock() + 600
                Farm.qFails, Farm.qRetry = 0, 0
                Log.add("quest", key .. " refused twice, trying another quest for 10 minutes")
            elseif Farm.qFails >= 2 then
                Farm.qRetry = os.clock() + 60
                notify("Quest", "Could not get the quest for " .. q.mob .. ". Farming without it and trying again in a minute. Accept it once by hand and I remember where.", "err")
            end
        end
    end)
    return true
end

local function farmTick()
    Farm.beat = os.clock()
    local hum, hrp = getHum(), getHRP()
    if not (hum and hrp and hum.Health > 0) then
        clearGoal()
        Farm.target = nil
        Farm.status = "Waiting for respawn"
        return
    end

    if State.farmTimer > 0 and Farm.startedAt and os.clock() - Farm.startedAt > State.farmTimer * 60 then
        Farm.stopAll("Timer of " .. State.farmTimer .. " min reached.")
        return
    end
    if State.stopLevel > 0 then
        local lv = Res.Level()
        if lv and lv >= State.stopLevel then
            Farm.stopAll("Reached level " .. string.format("%.0f", lv))
            return
        end
    end
    if State.stopKills > 0 and Farm.kills >= State.stopKills then
        Farm.stopAll("Kill goal of " .. State.stopKills .. " reached.")
        return
    end

    -- low HP: climb to a safe height until HP recovers
    if State.safeHP > 0 then
        local hpPct = hum.Health / math.max(hum.MaxHealth, 1) * 100
        if hpPct < State.safeHP and not Farm.retreating then
            Farm.retreating = true
            local up = Farm.dry(CFrame.new(hrp.Position + Vector3.new(0, 200, 0)))
            setGoal("retreat", function() return up end, State.speed, false)
            notifyOnce("retreat", "Auto farm", "HP low, retreating until it recovers.", "warn")
        end
        if Farm.retreating then
            if hpPct >= 90 then
                Farm.retreating = false
                clearGoal("retreat")
            else
                Farm.status = "Low HP, waiting until it recovers"
                return
            end
        end
    end

    if State.pauseNearPlayers > 0 then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer then
                local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
                if r and (r.Position - hrp.Position).Magnitude < State.pauseNearPlayers then
                    clearGoal("hover")
                    Farm.status = "Paused, a player is near"
                    notifyOnce("nearplayer", "Auto farm", "Paused: " .. p.DisplayName .. " is nearby.", "warn")
                    return
                end
            end
        end
    end

    local mobName = State.mob
    if State.farmMob and #State.queue > 0 then mobName = X.queueMob() end
    local strongest = false
    if State.levelFarm and not State.raidMode then
        local level = Res.Level()
        if not level then
            notifyOnce("level", "Auto farm by level", "Data.Level not found, paused.", "err")
            clearGoal()
            return
        end
        local boostQ = X.ocBoostQuest and X.ocBoostQuest(level)
        local quest = not boostQ and QuestDB.pick(level) or nil
        if not quest and not boostQ then
            if os.clock() - (Farm.noQuestT or -1e9) > 120 then
                Farm.noQuestT = os.clock()
                notify("Auto farm by level", "No quest fits level " .. string.format("%.0f", level) .. " here, so I farm the nearest enemies until one does.", "err")
            end
        end
        mobName = boostQ and boostQ.mob or nil
        Farm.boost = boostQ
        if quest then
            quest = QuestDB.holdOpen(quest) or quest
            mobName = quest.mob
            local busy, other = QuestDB.keep(quest)
            if busy then return end
            -- the wrong quest could not be dropped: finish it instead of getting nothing for the kills
            if other and mobAvailable(other.mob, other.count) then mobName = other.mob end
        end
    elseif not State.farmMob or State.raidMode then
        mobName = nil
        strongest = State.farmBoss and not State.raidMode
    end

    if State.raidMode then mobName = nil end
    if mobName == nil and not (State.farmAny or State.farmBoss or State.raidMode or State.levelFarm) then
        notifyOnce("nomob", "Auto farm", "Pick a mob first (Farm > Mob).", "warn")
        return
    end

    local t = Farm.target
    if t and not enemyOk(t) then
        local h = t:FindFirstChildOfClass("Humanoid")
        if h and h.Health <= 0 then Farm.kills = Farm.kills + 1 end
    end
    if not (t and enemyOk(t) and (mobName == nil or t.Name == mobName or X.baseName(t.Name) == mobName)) then
        t = findNearestEnemy(mobName, strongest)
        if not t and next(Farm.blacklist) then
            -- everything alive was skipped before: better to try again than to stand still
            for m in pairs(Farm.blacklist) do Farm.blacklist[m] = nil end
            t = findNearestEnemy(mobName, strongest)
        end
        if t ~= Farm.target then
            Farm.target = t
            Farm.serial = Farm.serial + 1
            -- pulled here before: if it never takes damage, the pull only moved it on this screen
            Farm.targetPulled = t and Farm.pulled[t] or nil
        end
    end
    if not t then
        if State.raidMode and X.raidTarget then
            local rp = X.raidTarget()
            if rp then
                -- no enemy alive: wait on the focus island; X.raidPick moves on only after it was cleared
                if not State.goal or string.sub(State.goal.key, 1, 4) ~= "raid" then
                    setGoal("raidisland", function()
                        local p = X.raidTarget()
                        if not p then return nil end
                        return Farm.dry(CFrame.new(p + Vector3.new(0, State.height + 20, 0)))
                    end, State.speed, false)
                end
                return
            end
        end
        Farm.patrol(mobName)
        return
    end
    Farm.pt = nil
    Farm.status = "Fighting " .. t.Name

    local key = "hover" .. Farm.serial
    if not State.goal or State.goal.key ~= key then
        setGoal(key, function()
            local cur = Farm.target
            if not enemyOk(cur) then return nil end
            -- a mob in or at the water (knocked into the sea, on a low deck) with a low stand, or "Below": not into the sea
            return Farm.dry(hoverCF(cur.HumanoidRootPart))
        end, State.speed, false)
    end

    local near = (hrp.Position - t.HumanoidRootPart.Position).Magnitude < State.height + 25
    if near then
        -- skip a mob that takes no damage for 10 seconds, but only while other mobs do take damage or are there to try
        local th = t:FindFirstChildOfClass("Humanoid")
        if th then
            if Farm.stuckTarget ~= t or th.Health < Farm.stuckHP then
                if Farm.stuckTarget == t and Farm.targetPulled then Farm.pullFails = 0 end
                Farm.stuckTarget, Farm.stuckHP, Farm.stuckT = t, th.Health, os.clock()
            elseif Farm.targetPulled and not Farm.pullBad and not Farm.pullProof and X.fast.phase == "use" and os.clock() - Farm.stuckT > 3 then
                -- a mob that was pulled takes no damage while hits land elsewhere: it is a ghost on this screen only
                X.unpull("a pulled mob took no damage")
                Farm.stuckTarget, Farm.target, Farm.targetPulled = nil, nil, nil
                return
            elseif os.clock() - Farm.stuckT > 10 then
                Farm.stuckTarget = nil
                Farm.blacklist[t] = os.clock() + 20
                Farm.target = nil
                Farm.noBring = os.clock() + 60 -- a pulled mob that cannot be hurt means pulling does not reach the server
                Log.add("farm", "switched away from " .. t.Name .. ": no damage for 10 s")
                -- the copies already pulled stay on this screen: two pulled mobs in a row that never took damage means
                -- every target left is a ghost (6.0 kept switching between them: 1 kill in 5 minutes in the test kit)
                if Farm.targetPulled and not Farm.pullProof and not Farm.pullBad then
                    Farm.pullFails = (Farm.pullFails or 0) + 1
                    if Farm.pullFails >= 2 then X.unpull("two pulled mobs in a row took no damage for 10 s") end
                end
                Farm.targetPulled = nil
                return
            end
        end
    end

    if State.autoEquip then equipSelected() end
    if State.autoHaki then ensureHaki() end
    if State.bring and (mobName or State.bringAll) and os.clock() > (Farm.noBring or 0) then bringMobs(mobName or t.Name, t) end
end

local function refreshFarmLoop()
    if farmActive() then
        if not Loops.farm then
            Farm.startedAt = os.clock()
            Farm.kills = 0
            if State.hideOnFarm and X.hideMenu then X.hideMenu() end
            -- one mover at a time: gifts and chimneys stop when a farm starts (6.0 let both run)
            for _, stop in pairs(X.steer or {}) do pcall(stop) end
        end
        startLoop("farm", 0.02, farmTick)
        startLoop("aura", 0.02, function() X.auraTick() end) -- kill aura is built into auto farm
    else
        stopLoop("farm")
        if not State.aura then
            stopLoop("aura")
            if X.clearAura then X.clearAura() end
        end
        clearGoal("hover")
        clearGoal("quest")
        clearGoal("spawn")
        Farm.pt = nil
        clearGoal("raid")
        clearGoal("retreat")
        Farm.retreating = false
        Farm.target = nil
        Farm.qRun = nil
    end
end

Farm.loadSpots()
startLoop("mobspots", 0.5, function()
    local folder = Res.Enemies()
    for _, m in ipairs(folder and folder:GetChildren() or {}) do if enemyOk(m) then Farm.remember(m) end end
    if os.clock() - (Farm.spotsT or 0) > 60 then
        Farm.spotsT = os.clock()
        Farm.saveSpots()
    end
end)
-- the farm may never hang: restart its loop if it has not ticked for 5 seconds
startLoop("farmwatch", 1, function()
    if farmActive() and (not Loops.farm or os.clock() - (Farm.beat or 0) > 5) then
        Log.add("warn", "farm loop was stuck, restarted")
        Farm.beat = os.clock()
        startLoop("farm", 0.02, farmTick)
        startLoop("aura", 0.02, function() X.auraTick() end)
    end
end)

function Farm.stopAll(reason)
    State.farmMob, State.levelFarm, State.farmAny, State.farmBoss = false, false, false, false
    refreshFarmLoop()
    if Farm.syncToggles then Farm.syncToggles() end
    notify("Auto farm stopped", reason or "", "err")
end

maid:Give(LocalPlayer.CharacterAdded:Connect(function()
    Farm.hakiTries = 0
    Farm.target = nil
    Farm.qRun = nil
end))

-- ============================================================================
-- ESP (players + fruits). Instances are parented to a folder inside our ScreenGui.
-- ============================================================================
local espFolder -- assigned once the UI exists

local function new(class, props, children)
    local inst = Instance.new(class)
    local parent
    for k, v in pairs(props or {}) do
        if k == "Parent" then parent = v else inst[k] = v end
    end
    for _, c in ipairs(children or {}) do c.Parent = inst end
    if parent then inst.Parent = parent end
    return inst
end
local function corner(inst, r)
    new("UICorner", { CornerRadius = UDim.new(0, r), Parent = inst })
    return inst
end
local function stroke(inst, color, thickness)
    new("UIStroke", { Color = color, Thickness = thickness or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = inst })
end
local function tween(inst, t, props)
    local tw = TweenService:Create(inst, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end

local function newESPEntry(highlightTarget, adornee, color)
    local hl = new("Highlight", {
        Adornee = highlightTarget, FillColor = color, OutlineColor = color,
        FillTransparency = 0.75, OutlineTransparency = 0.1,
        DepthMode = State.espOccluded and Enum.HighlightDepthMode.Occluded or Enum.HighlightDepthMode.AlwaysOnTop, Parent = espFolder,
    })
    local bb = new("BillboardGui", {
        Adornee = adornee, AlwaysOnTop = true, Size = UDim2.fromOffset(150, 34),
        StudsOffset = Vector3.new(0, 3, 0), LightInfluence = 0, ResetOnSpawn = false, Parent = espFolder,
    })
    local lbl = new("TextLabel", {
        Parent = bb, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "",
        Font = Enum.Font.GothamBold, TextSize = State.espTextSize, TextColor3 = color, TextStrokeTransparency = 0.5,
    })
    return { hl = hl, bb = bb, lbl = lbl }
end
local function destroyESPEntry(e)
    pcall(function() e.hl:Destroy() end)
    pcall(function() e.bb:Destroy() end)
end

local PlayerESP = {}
local function playerESPTick()
    local myHrp = getHRP()
    local seen = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then
            local char = p.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hrp and hum then
                seen[p] = true
                local e = PlayerESP[p]
                if not e or e.char ~= char then
                    if e then destroyESPEntry(e) end
                    e = newESPEntry(char, hrp, Theme.Accent)
                    e.char = char
                    PlayerESP[p] = e
                end
                local d = myHrp and (hrp.Position - myHrp.Position).Magnitude or 0
                local far = d > State.playerESPMax
                e.hl.Enabled = not far
                e.bb.Enabled = not far and not State.espHideLabels
                e.hl.FillTransparency = State.espOutlineOnly and 1 or 0.75
                local color = Theme.Accent
                if State.espTeamColor and p.Team then color = p.TeamColor.Color end
                e.hl.FillColor, e.hl.OutlineColor, e.lbl.TextColor3 = color, color, color
                local held = State.espShowTool and char:FindFirstChildOfClass("Tool")
                e.lbl.Text = string.format("%s\nHP %.0f/%.0f  %.0fm%s", p.DisplayName, hum.Health, hum.MaxHealth, d, held and ("\n" .. held.Name) or "")
            end
        end
    end
    for p, e in pairs(PlayerESP) do
        if not seen[p] then
            destroyESPEntry(e)
            PlayerESP[p] = nil
        end
    end
end
local function clearPlayerESP()
    for p, e in pairs(PlayerESP) do
        destroyESPEntry(e)
        PlayerESP[p] = nil
    end
end

local Fruits = { known = {}, esp = {}, primed = false }
local function fruitPart(inst)
    if inst:IsA("BasePart") then return inst end
    local h = inst:FindFirstChild("Handle")
    if h and h:IsA("BasePart") then return h end
    if inst:IsA("Model") and inst.PrimaryPart then return inst.PrimaryPart end
    return inst:FindFirstChildWhichIsA("BasePart", true)
end
local function scanFruits()
    local out = {}
    local pat = string.lower(Config.FruitPattern)
    for _, c in ipairs(Workspace:GetChildren()) do
        if (c:IsA("Tool") or c:IsA("Model")) and string.find(string.lower(c.Name), pat, 1, true)
            and not Players:GetPlayerFromCharacter(c) then
            local part = fruitPart(c)
            if part and isFiniteVec(part.Position) then out[#out + 1] = { inst = c, part = part } end
        end
    end
    return out
end
local function clearFruitESP()
    for inst, e in pairs(Fruits.esp) do
        destroyESPEntry(e)
        Fruits.esp[inst] = nil
    end
end
local function nearestFruit(list)
    local hrp = getHRP()
    if not hrp then return nil end
    local best, bestD
    for _, f in ipairs(list) do
        local d = (f.part.Position - hrp.Position).Magnitude
        if not bestD or d < bestD then best, bestD = f, d end
    end
    return best
end
local function goToFruit(f)
    setGoal("fruit", function()
        if f.inst.Parent and f.part.Parent then return CFrame.new(f.part.Position) end
        return nil
    end, State.speed, true, function()
        local hrp = getHRP()
        if Cap.touch and hrp and f.part.Parent then
            pcall(function()
                firetouchinterest(hrp, f.part, 0)
                firetouchinterest(hrp, f.part, 1)
            end)
        end
    end)
end

local function fruitTick()
    local list = scanFruits()
    local present = {}
    local myHrp = getHRP()
    for _, f in ipairs(list) do
        present[f.inst] = true
        if not Fruits.known[f.inst] then
            Fruits.known[f.inst] = true
            if Fruits.primed then X.fruitSeen(f.inst.Name) end
            if Fruits.primed and State.fruitNotify then
                notify("Fruit spawned", f.inst.Name, "ok")
                if State.fruitSound then X.ping() end
            end
        end
        if State.fruitESP then
            local d = myHrp and (f.part.Position - myHrp.Position).Magnitude or 0
            local e = Fruits.esp[f.inst]
            if d <= State.espMaxDist then
                if not e then
                    e = newESPEntry(f.part, f.part, Theme.Good)
                    Fruits.esp[f.inst] = e
                end
                e.lbl.Text = string.format("%s\n%.0fm", f.inst.Name, d)
            elseif e then
                destroyESPEntry(e)
                Fruits.esp[f.inst] = nil
            end
        end
    end
    for inst, e in pairs(Fruits.esp) do
        if not present[inst] or not State.fruitESP then
            destroyESPEntry(e)
            Fruits.esp[inst] = nil
        end
    end
    for inst in pairs(Fruits.known) do
        if not present[inst] then Fruits.known[inst] = nil end
    end
    Fruits.primed = true
    if (State.fruitCollect or os.clock() < (X.raidCollectUntil or 0)) and not farmActive() and not State.goal then
        local f = nearestFruit(list)
        local me = getHRP()
        if f and me and (f.part.Position - me.Position).Magnitude <= State.collectMax and not X.playerNear(f.part.Position, State.fruitAvoidPlayers) then goToFruit(f) end
    end
end

local function refreshFruitLoop()
    if State.fruitESP or State.fruitNotify or State.fruitCollect or State.alerts.fruit then
        Fruits.primed = false
        startLoop("fruits", 1, fruitTick)
    else
        stopLoop("fruits")
        clearFruitESP()
    end
end

-- ============================================================================
-- Player features
-- ============================================================================
local Orig = { ws = nil, jp = nil, fov = nil, light = nil }
local flyBV, flyBG

local function stopFly()
    if flyBV then pcall(function() flyBV:Destroy() end) flyBV = nil end
    if flyBG then pcall(function() flyBG:Destroy() end) flyBG = nil end
    local hum = getHum()
    if hum then hum.PlatformStand = false end
end

maid:Give(RunService.Heartbeat:Connect(function()
    local hum, hrp = getHum(), getHRP()
    if not (hum and hrp) then return end
    if State.wsOn then
        -- the game's own walk speed of this character, put back when the toggle goes off or the hub unloads
        -- (8.0 only noted it when the toggle was switched on by hand, so the default-on 350 stayed after unloading)
        if Orig.wsHum ~= hum then Orig.wsHum, Orig.ws = hum, hum.WalkSpeed end
        hum.WalkSpeed = State.ws
    end
    if State.jpOn then
        hum.UseJumpPower = true
        hum.JumpPower = State.jp
    end
    if State.fly then
        if not (flyBV and flyBV.Parent == hrp) then
            if flyBV then flyBV:Destroy() end
            if flyBG then flyBG:Destroy() end
            flyBV = new("BodyVelocity", { MaxForce = Vector3.new(1e9, 1e9, 1e9), Velocity = Vector3.zero, Parent = hrp })
            flyBG = new("BodyGyro", { MaxTorque = Vector3.new(1e9, 1e9, 1e9), P = 9e4, Parent = hrp })
        end
        local cam = Workspace.CurrentCamera
        if not cam then return end
        local cf = cam.CFrame
        local move = hum.MoveDirection
        local vel = Vector3.zero
        if move.Magnitude > 0.01 then
            local look = cf.LookVector
            local flat = Vector3.new(look.X, 0, look.Z)
            local fwd = 0
            if flat.Magnitude > 0.01 then fwd = move:Dot(flat.Unit) end
            vel = move * State.flySpeed + Vector3.new(0, look.Y * fwd * State.flySpeed, 0)
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) or X.flyUp then vel = vel + Vector3.new(0, State.flySpeed, 0) end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or X.flyDown then vel = vel - Vector3.new(0, State.flySpeed, 0) end
        flyBV.Velocity = vel
        flyBG.CFrame = cf
        hum.PlatformStand = true
    end
end))

maid:Give(RunService.RenderStepped:Connect(function()
    if State.fovOn then
        local cam = Workspace.CurrentCamera
        if cam then cam.FieldOfView = State.fov end
    end
end))

maid:Give(UserInputService.JumpRequest:Connect(function()
    if State.infJump then
        local hum = getHum()
        if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end))

local function setFullbright(on)
    if on then
        if not Orig.light then
            Orig.light = {
                Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime, FogEnd = Lighting.FogEnd,
                GlobalShadows = Lighting.GlobalShadows, Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
            }
        end
        Lighting.Brightness = 2
        Lighting.ClockTime = 14
        Lighting.FogEnd = 1e6
        Lighting.GlobalShadows = false
        Lighting.Ambient = Color3.fromRGB(178, 178, 178)
        Lighting.OutdoorAmbient = Color3.fromRGB(178, 178, 178)
    elseif Orig.light then
        for k, v in pairs(Orig.light) do Lighting[k] = v end
        Orig.light = nil
    end
end

maid:Give(LocalPlayer.Idled:Connect(function()
    if State.antiAfk then
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new(0, 0))
        end)
    end
end))
State.antiAfk = true

-- ============================================================================
-- Teleport spots, server tools
-- ============================================================================
local Spots = { list = {} }
local function saveSpots()
    if not Cap.files then return end
    local arr = {}
    for _, s in ipairs(Spots.list) do
        arr[#arr + 1] = { n = s.name, x = s.pos.X, y = s.pos.Y, z = s.pos.Z }
    end
    local ok, err = pcall(function() writefile(Config.SpotsFile, HttpService:JSONEncode(arr)) end)
    if not ok then Log.add("err", "saving spots: " .. tostring(err)) end
end
local function loadSpots()
    if not Cap.files then return end
    local ok, raw = pcall(function()
        if isfile(Config.SpotsFile) then return readfile(Config.SpotsFile) end
        return nil
    end)
    if not ok or type(raw) ~= "string" then return end
    local ok2, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if not ok2 or type(data) ~= "table" then
        Log.add("warn", "spots file unreadable, ignored")
        return
    end
    for i, s in ipairs(data) do
        if i > 100 then break end
        if type(s) == "table" and type(s.n) == "string" and isFiniteNum(s.x) and isFiniteNum(s.y) and isFiniteNum(s.z) then
            Spots.list[#Spots.list + 1] = { name = string.sub(s.n, 1, 40), pos = Vector3.new(s.x, s.y, s.z) }
        end
    end
end
local function spotNames()
    local out = {}
    for _, s in ipairs(Spots.list) do out[#out + 1] = s.name end
    return out
end
local function findSpot(name)
    for i, s in ipairs(Spots.list) do
        if s.name == name then return s, i end
    end
    return nil
end

local function playerNames()
    local out = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then out[#out + 1] = p.Name end
    end
    table.sort(out)
    return out
end

local function httpGet(url)
    local ok, res = pcall(function() return game:HttpGet(url) end)
    if ok and type(res) == "string" and #res > 0 then return res end
    if Cap.http then
        local ok2, r = pcall(Cap.http, { Url = url, Method = "GET" })
        if ok2 and type(r) == "table" and type(r.Body) == "string" and (r.StatusCode == 200 or r.Success) then
            return r.Body
        end
    end
    return nil, ok and "empty response" or tostring(res)
end

local function queueReexec()
    if not Cap.queue then
        notify("Re-execute", "queue_on_teleport is not available in this executor.", "err")
        return
    end
    local urls = {}
    for i, u in ipairs(Config.LoaderUrls) do urls[i] = string.format("%q", u) end
    local ok, err = pcall(Cap.queue, "local urls = { " .. table.concat(urls, ", ") .. " }\n" .. [[
local G = type(getgenv) == "function" and getgenv() or _G
if os.clock() - (G.BFHubQueued or -60) < 30 then return end -- queued more than once: a hop that failed at first
G.BFHubQueued = os.clock()
local function run(src)
    -- an error page ("404: Not Found") does not compile, so the next source gets its turn
    local fn = type(src) == "string" and #src > 50 and loadstring(src)
    if fn then fn() end
    return fn and true or false
end
for _, url in ipairs(urls) do
    -- a fresh query each time, so GitHub's cache cannot hand out an older copy
    local fresh = url .. (string.find(url, "?", 1, true) and "&" or "?") .. "v=" .. tostring(os.time())
    local ok, src = pcall(function() return game:HttpGet(fresh) end)
    if ok and run(src) then return end
end
local ok, src = pcall(function() return readfile("BFHub.lua") end)
if ok and run(src) then return end
warn("[Brandz Hub] not started after the server hop: no address in Config.LoaderUrls answered with a script and there is no BFHub.lua in the workspace folder")
]])
    if not ok then notify("Re-execute", "The executor refused to queue the script: " .. tostring(err), "err") end
end

local function serverHop(mode)
    if State.reexec then queueReexec() end
    local url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100", game.PlaceId)
    local body, err = httpGet(url)
    if not body then
        notify("Server hop", "HTTP failed: " .. tostring(err), "err")
        return
    end
    local ok, data = pcall(function() return HttpService:JSONDecode(body) end)
    if not ok or type(data) ~= "table" or type(data.data) ~= "table" then
        notify("Server hop", "Unexpected server list response", "err")
        return
    end
    local candidates = {}
    for _, s in ipairs(data.data) do
        if type(s) == "table" and type(s.id) == "string" and s.id ~= game.JobId
            and isFiniteNum(s.playing) and isFiniteNum(s.maxPlayers) and s.playing < s.maxPlayers - 1 then
            candidates[#candidates + 1] = { id = s.id, playing = s.playing }
        end
    end
    if #candidates == 0 then
        notify("Server hop", "No joinable server in the first 100 results", "err")
        return
    end
    local pick
    if mode == "lowest" then
        table.sort(candidates, function(a, b) return a.playing < b.playing end)
        pick = candidates[1].id
    else
        pick = candidates[math.random(1, #candidates)].id
    end
    notify("Server hop", "Joining " .. string.sub(pick, 1, 8) .. "...")
    local okT, errT = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, pick, LocalPlayer) end)
    if not okT then notify("Server hop", tostring(errT), "err") end
end

local function rejoin()
    if State.reexec then queueReexec() end
    local ok, err
    if #Players:GetPlayers() <= 1 then
        ok, err = pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end)
    else
        ok, err = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer) end)
    end
    if not ok then notify("Rejoin", tostring(err), "err") end
end

-- ============================================================================
-- Auto stats
-- ============================================================================
local Stats = { lastPts = nil, stuck = 0 }
local statsToggle
local function statsTick()
    if State.statIdleOnly and Farm.target then return end
    local pts = Res.Points()
    if pts == nil then
        notifyOnce("points", "Auto stats", "Data.Points not found, paused.", "err")
        return
    end
    local usable = pts - State.statReserve
    if usable <= 0 then
        Stats.lastPts, Stats.stuck = nil, 0
        return
    end
    if Stats.lastPts and pts >= Stats.lastPts then
        Stats.stuck = Stats.stuck + 1
    else
        Stats.stuck = 0
    end
    if Stats.stuck >= 2 and State.statAmount > 1 then
        State.statAmount, Stats.stuck = 1, 0
        Log.add("stats", "the game refuses several points at once, giving them one by one")
    end
    if Stats.stuck >= 4 then
        State.autoStats = false
        stopLoop("stats")
        if statsToggle then statsToggle.Set(false, true) end
        notify("Auto stats", "Points did not decrease after 4 tries; AddPoint arguments are unverified. Use Remote logger and compare.", "err")
        return
    end
    Stats.lastPts = pts
    local chosen = {}
    for _, name in ipairs(Config.Stats) do
        if State.statSplit[name] then chosen[#chosen + 1] = name end
    end
    if #chosen == 0 then chosen[1] = State.stat end
    local per = math.max(1, math.floor(math.min(usable, State.statAmount * #chosen) / #chosen))
    local left = usable
    for _, name in ipairs(chosen) do
        local give = math.min(per, left)
        if give <= 0 then break end
        local ok, res = invokeCommF(Config.Commands.AddPoint, name, give)
        if not ok then Log.add("err", "AddPoint " .. name .. ": " .. tostring(res)) end
        left = left - give
    end
end

-- ============================================================================
-- Remote logger (hook is installed once per executor session and stays inert when disabled)
-- ============================================================================
local HookState = GENV.BFHub_HookState
if type(HookState) ~= "table" then
    HookState = { installed = false, enabled = false, sink = nil }
    GENV.BFHub_HookState = HookState
end
HookState.enabled = false
HookState.silent = false
HookState.silentPart, HookState.silentPos = nil, nil
HookState.mouse = LocalPlayer:GetMouse()
local remoteLimiter = makeRateLimiter(Config.RemoteLogRatePerSecond)
local macroLimiter = makeRateLimiter(4)

-- Macros: record the remote calls the game itself makes while you do a quest by hand, then replay them.
local Macro = { recording = false, steps = {}, lastT = 0, playing = nil, saved = {} }

-- GetFullName joins names with dots and names can hold dots themselves ("Monkey [Lv. 14]"): each level tries the
-- single name first, then that name joined with the next pieces (8.0 split on every dot and lost such objects)
local function resolvePath(path)
    if type(path) ~= "string" or path == "" then return nil end
    local parts = string.split(path, ".")
    local function walk(cur, i)
        if i > #parts then return cur end
        local name = parts[i]
        for j = i, math.min(#parts, i + 6) do
            if j > i then name = name .. "." .. parts[j] end
            local child = cur:FindFirstChild(name)
            if child then
                local found = walk(child, j + 1)
                if found then return found end
            end
        end
        return nil
    end
    return walk(game, 1)
end

local function recordMacroStep(remote, method, args)
    if State.macroFilter ~= "" and not string.find(string.lower(remote.Name), State.macroFilter, 1, true) then return end
    local now = os.clock()
    if not macroLimiter(remote.Name, now) then return end
    local encoded = {}
    for i = 1, args.n do
        local e = encodeArg(args[i])
        if not e then
            Log.add("macro", "skipped " .. remote.Name .. " (unsupported argument #" .. i .. ")")
            return
        end
        encoded[i] = e
    end
    local dt = (Macro.lastT > 0) and (now - Macro.lastT) or 0
    Macro.lastT = now
    Macro.steps[#Macro.steps + 1] = { path = remote:GetFullName(), method = method, n = args.n, args = encoded, dt = math.min(dt, 5) }
    if #Macro.steps > 500 then table.remove(Macro.steps, 1) end
end

function Macro.names()
    local out = {}
    for k in pairs(Macro.saved) do out[#out + 1] = k end
    table.sort(out)
    return out
end
function Macro.saveFile()
    if not Cap.files then return end
    local ok, err = pcall(function() writefile(Config.MacroFile, HttpService:JSONEncode(Macro.saved)) end)
    if not ok then Log.add("err", "saving macros: " .. tostring(err)) end
end
function Macro.loadFile()
    if not Cap.files then return end
    local ok, raw = pcall(function()
        if isfile(Config.MacroFile) then return readfile(Config.MacroFile) end
        return nil
    end)
    if not ok or type(raw) ~= "string" then return end
    local ok2, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if not ok2 or type(data) ~= "table" then
        Log.add("warn", "macro file unreadable, ignored")
        return
    end
    for name, steps in pairs(data) do
        if type(name) == "string" and type(steps) == "table" then
            local good = {}
            for _, st in ipairs(steps) do
                if validMacroStep(st) then good[#good + 1] = st end
            end
            if #good == #steps and #good > 0 then Macro.saved[name] = good end
        end
    end
end
function Macro.stop() Macro.playing = nil end
function Macro.play(name)
    local steps = Macro.saved[name]
    if not steps then return end
    local token = {}
    Macro.playing = token
    task.spawn(function()
        local loops = State.macroLoops
        Log.add("macro", "playing " .. name .. " (" .. #steps .. " steps x" .. loops .. ")")
        local aborted = false
        for _ = 1, loops do
            for i, st in ipairs(steps) do
                if Macro.playing ~= token or State.unloaded then
                    aborted = true
                    break
                end
                if st.dt > 0 then task.wait(math.min(st.dt, 5) / State.macroSpeed) end
                local remote = resolvePath(st.path)
                if not remote or not (remote:IsA("RemoteEvent") or remote:IsA("RemoteFunction")) then
                    Log.add("macro", "step " .. i .. ": remote not found at " .. st.path .. ", stopped")
                    aborted = true
                    break
                end
                local args, ok = {}, true
                for j = 1, st.n do
                    local v, good = decodeArg(st.args[j], resolvePath)
                    if not good then
                        ok = false
                        break
                    end
                    args[j] = v
                end
                if not ok then
                    Log.add("macro", "step " .. i .. ": an argument could not be rebuilt, stopped")
                    aborted = true
                    break
                end
                local okc, res = pcall(function()
                    if st.method == "InvokeServer" then return remote:InvokeServer(table.unpack(args, 1, st.n)) end
                    return remote:FireServer(table.unpack(args, 1, st.n))
                end)
                Log.add("macro", "step " .. i .. " " .. remote.Name .. ":" .. st.method .. " -> " .. tostring(okc) .. (okc and "" or (" / " .. tostring(res))))
            end
            if aborted then break end
        end
        if Macro.playing == token then Macro.playing = nil end
        Log.add("macro", "finished " .. name)
    end)
end

local function updateHookEnabled()
    HookState.enabled = State.remoteLog or State.learnQuests or Macro.recording or State.fastAttack
end

HookState.sink = function(remote, method, args)
    pcall(function()
        local name = remote.Name
        if State.learnQuests and name == "CommF_" and method == "InvokeServer" and args[1] == Config.Commands.StartQuest then
            QuestDB.learn(args[2], args[3])
        end
        if Macro.recording then recordMacroStep(remote, method, args) end
        if State.fastAttack then X.fastCapture(remote, method, args) end
        if X.giftCapture then X.giftCapture(remote, method, args) end
        if State.remoteLog and remoteLimiter(name, os.clock()) then
            local parts = {}
            for i = 1, args.n do parts[i] = formatValue(args[i], 0) end
            Log.add("remote", name .. ":" .. method .. "(" .. table.concat(parts, ", ") .. ")")
        end
    end)
end

-- Skill aim (9.2g): a RemoteEvent in the tool you hold (vihieufarm: a remote named "RemoteEvent") whose first argument
-- is a position, or the second after "TAP" (vihieufarm calls tool.RemoteEvent:FireServer("TAP", pos)), gets X.aim.pos.
-- Only property reads here: a method call on an Instance inside the hook would come back through the hook.
X.aim = { pos = nil, untilT = 0, n = 0 }
function X.aimArgs(self, args)
    if typeof(self) ~= "Instance" or self.ClassName ~= "RemoteEvent" then return false end
    local tool, char = self.Parent, LocalPlayer.Character
    if not ((tool and char and tool.ClassName == "Tool" and tool.Parent == char) or self.Name == "RemoteEvent") then return false end
    local pos, i = X.aim.pos, (args[1] == "TAP") and 2 or 1
    local v = args[i]
    if typeof(v) == "Vector3" then
        args[i] = pos
    elseif typeof(v) == "CFrame" then
        args[i] = CFrame.new(pos)
    else
        return false
    end
    X.aim.n = X.aim.n + 1
    return true
end
HookState.aim, HookState.aimArgs = X.aim, X.aimArgs
local function installRemoteHook()
    if HookState.installed then return true end
    if not Cap.hook then return false end
    local wrap = (type(newcclosure) == "function") and newcclosure or function(f) return f end
    local old
    local ok, err = pcall(function()
        old = hookmetamethod(game, "__namecall", wrap(function(self, ...)
            local method = getnamecallmethod()
            -- 9.2g sea skills: the game's own skill call gets the sea target's position (vihieufarm's MousePos hook).
            -- Read through HookState, so a hub run again without rejoining still steers the hook installed first.
            local A = HookState.aim
            if method == "FireServer" and A and A.pos and os.clock() < A.untilT and HookState.aimArgs and not (Cap.checkcaller and checkcaller()) then
                local args = table.pack(...)
                local okA, changed = pcall(HookState.aimArgs, self, args)
                if okA and changed then
                    if HookState.enabled and not X.own and HookState.sink then task.defer(HookState.sink, self, method, args) end
                    return old(self, table.unpack(args, 1, args.n))
                end
            end
            if HookState.enabled and (method == "FireServer" or method == "InvokeServer") then
                if not (Cap.checkcaller and checkcaller()) and not X.own then
                    local sink = HookState.sink
                    if sink then task.defer(sink, self, method, table.pack(...)) end
                end
            end
            return old(self, ...)
        end))
    end)
    if not ok or type(old) ~= "function" then
        Log.add("err", "namecall hook: " .. tostring(err or "hookmetamethod returned no original"))
        return false
    end
    HookState.installed = true
    return true
end

-- ============================================================================
-- World features: mob ESP, chests, islands, NPCs, account actions, quality-of-life
-- ============================================================================
local MobESP = {}
local function clearMobESP()
    for m, e in pairs(MobESP) do
        destroyESPEntry(e)
        MobESP[m] = nil
    end
end
local function mobESPTick()
    local folder, hrp = Res.Enemies(), getHRP()
    if not folder or not hrp then
        clearMobESP()
        return
    end
    local list = {}
    for _, m in ipairs(folder:GetChildren()) do
        if enemyOk(m) and (State.mobESPMinHP <= 0 or m:FindFirstChildOfClass("Humanoid").MaxHealth >= State.mobESPMinHP) then
            list[#list + 1] = { m = m, d = (m.HumanoidRootPart.Position - hrp.Position).Magnitude }
        end
    end
    table.sort(list, function(a, b) return a.d < b.d end)
    local seen = {}
    for i = 1, math.min(#list, 20) do
        local m = list[i].m
        seen[m] = true
        local e = MobESP[m]
        if not e then
            e = newESPEntry(m, m.HumanoidRootPart, Theme.Bad)
            MobESP[m] = e
        end
        local hum = m:FindFirstChildOfClass("Humanoid")
        e.lbl.Text = string.format("%s\nHP %.0f  %.0fm", m.Name, hum and hum.Health or 0, list[i].d)
    end
    for m, e in pairs(MobESP) do
        if not seen[m] then
            destroyESPEntry(e)
            MobESP[m] = nil
        end
    end
end

local Chests = { esp = {} }
local function scanChests()
    local out = {}
    local pat = string.lower(Config.ChestPattern)
    local function consider(c)
        if (c:IsA("Model") or c:IsA("BasePart")) and string.find(string.lower(c.Name), pat, 1, true) then
            local part = c:IsA("BasePart") and c or c.PrimaryPart or c:FindFirstChildWhichIsA("BasePart", true)
            if part and isFiniteVec(part.Position) then out[#out + 1] = { inst = c, part = part } end
        end
    end
    local folder = Workspace:FindFirstChild("ChestModels")
    if folder then
        for _, c in ipairs(folder:GetChildren()) do consider(c) end
    end
    for _, c in ipairs(Workspace:GetChildren()) do consider(c) end
    return out
end
local function clearChestESP()
    for inst, e in pairs(Chests.esp) do
        destroyESPEntry(e)
        Chests.esp[inst] = nil
    end
end
local function chestTick()
    local list = scanChests()
    local present = {}
    local myHrp = getHRP()
    for _, f in ipairs(list) do
        present[f.inst] = true
        if State.chestESP then
            local e = Chests.esp[f.inst]
            if not e then
                e = newESPEntry(f.part, f.part, Theme.Accent)
                Chests.esp[f.inst] = e
            end
            local d = myHrp and (f.part.Position - myHrp.Position).Magnitude or 0
            e.lbl.Text = string.format("%s\n%.0fm", f.inst.Name, d)
        end
    end
    for inst, e in pairs(Chests.esp) do
        if not present[inst] or not State.chestESP then
            destroyESPEntry(e)
            Chests.esp[inst] = nil
        end
    end
    if State.chestCollect and not farmActive() and not State.goal then
        local f = nearestFruit(list) -- works for any { inst, part } list
        if f then goToFruit(f) end
    end
end
local function refreshChestLoop()
    if State.chestESP or State.chestCollect then
        startLoop("chests", 1, chestTick)
    else
        stopLoop("chests")
        clearChestESP()
    end
end

local function listChildrenNames(parent, wantPV)
    local seen, out = {}, {}
    if parent then
        for _, c in ipairs(parent:GetChildren()) do
            if (not wantPV or c:IsA("PVInstance")) and not seen[c.Name] then
                seen[c.Name] = true
                out[#out + 1] = c.Name
            end
        end
    end
    table.sort(out)
    return out
end
local function listIslands() return listChildrenNames(Res.Map(), true) end
local function listNPCs() return listChildrenNames(Res.NPCs(), true) end
local function pivotOf(folder, name)
    local inst = folder and name and folder:FindFirstChild(name)
    if inst and inst:IsA("PVInstance") then
        local ok, cf = pcall(function() return inst:GetPivot() end)
        if ok and isFiniteVec(cf.Position) then return cf end
    end
    return nil
end

local rejoinHooked = false
local function hookAutoRejoin()
    if rejoinHooked then return end
    rejoinHooked = true
    task.spawn(function()
        local ok, overlay = pcall(function()
            return CoreGui:WaitForChild("RobloxPromptGui", 10):WaitForChild("promptOverlay", 10)
        end)
        if not ok or not overlay then
            Log.add("warn", "auto rejoin: promptOverlay not reachable in this executor")
            rejoinHooked = false
            return
        end
        maid:Give(overlay.ChildAdded:Connect(function(c)
            if State.autoRejoin and c.Name == "ErrorPrompt" then
                task.wait(2)
                rejoin()
            end
        end))
    end)
end

local function setLowGfx(on)
    if on then
        if not Orig.gfx then
            Orig.gfx = { effects = {} }
            pcall(function() Orig.gfx.quality = settings().Rendering.QualityLevel end)
            for _, e in ipairs(Lighting:GetChildren()) do
                if e:IsA("PostEffect") and e.Enabled then
                    Orig.gfx.effects[#Orig.gfx.effects + 1] = e
                    e.Enabled = false
                end
            end
        end
        pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
    elseif Orig.gfx then
        pcall(function()
            if Orig.gfx.quality then settings().Rendering.QualityLevel = Orig.gfx.quality end
        end)
        for _, e in ipairs(Orig.gfx.effects) do pcall(function() e.Enabled = true end) end
        Orig.gfx = nil
    end
end

-- ============================================================================
-- Sea: boat boost, auto drive, sea event targets, auto sea beast, kill aura
-- All sea object names are recalled/guessed (Config.SeaFolders / SeaEnemyPatterns) and unverified.
-- ============================================================================
local Sea = { seatOrig = {}, esp = {}, known = {}, primed = false, cache = { t = 0, list = {} },
    target = nil, serial = 0, boatSeat = nil, patrolIdx = 1, lastReturn = 0 }
local driveToggle -- assigned when the tab is built

local function seaPart(inst)
    if inst:IsA("BasePart") then return inst end
    if inst:IsA("Model") and inst.PrimaryPart then return inst.PrimaryPart end
    return inst:FindFirstChildWhichIsA("BasePart", true)
end

local function scanSeaTargets()
    local now = os.clock()
    if now - Sea.cache.t < 0.4 then return Sea.cache.list end
    local out = {}
    local function consider(c)
        if c:IsA("Model") or c:IsA("BasePart") then
            local part = seaPart(c)
            if part and isFiniteVec(part.Position) then
                local hum = c:FindFirstChildOfClass("Humanoid")
                -- sea beasts and enemy boats have a Health value instead of a Humanoid (vihieufarm checks Health.Value > 0)
                local hv = not hum and c:FindFirstChild("Health")
                local hvNum = hv and hv:IsA("ValueBase") and tonumber(hv.Value)
                if (not hum or hum.Health > 0) and not (hvNum and hvNum <= 0) then out[#out + 1] = { inst = c, part = part } end
            end
        end
    end
    for _, folderName in ipairs(Config.SeaFolders) do
        local f = Workspace:FindFirstChild(folderName)
        if f then
            for _, c in ipairs(f:GetChildren()) do consider(c) end
        end
    end
    local enemies = Res.Enemies()
    if enemies then
        for _, c in ipairs(enemies:GetChildren()) do
            local lname = string.lower(c.Name)
            for _, pat in ipairs(Config.SeaEnemyPatterns) do
                if string.find(lname, pat, 1, true) then
                    consider(c)
                    break
                end
            end
        end
    end
    Sea.cache = { t = now, list = out }
    return out
end

local function nearestSeaTarget()
    local hrp = getHRP()
    if not hrp then return nil end
    local best, bestD
    for _, t in ipairs(scanSeaTargets()) do
        local d = (t.part.Position - hrp.Position).Magnitude
        if not bestD or d < bestD then best, bestD = t, d end
    end
    return best
end

local function clearSeaESP()
    for inst, e in pairs(Sea.esp) do
        destroyESPEntry(e)
        Sea.esp[inst] = nil
    end
end
local function seaWatchTick()
    local list = scanSeaTargets()
    local present = {}
    local hrp = getHRP()
    for _, t in ipairs(list) do
        present[t.inst] = true
        if not Sea.known[t.inst] then
            Sea.known[t.inst] = true
            if Sea.primed and State.seaNotify then notify("Sea event target", t.inst.Name, "ok") end
        end
        if State.seaESP then
            local e = Sea.esp[t.inst]
            if not e then
                e = newESPEntry(t.part, t.part, Theme.Bad)
                Sea.esp[t.inst] = e
            end
            local d = hrp and (t.part.Position - hrp.Position).Magnitude or 0
            e.lbl.Text = string.format("%s\n%.0fm", t.inst.Name, d)
        end
    end
    for inst, e in pairs(Sea.esp) do
        if not present[inst] or not State.seaESP then
            destroyESPEntry(e)
            Sea.esp[inst] = nil
        end
    end
    for inst in pairs(Sea.known) do
        if not present[inst] then Sea.known[inst] = nil end
    end
    Sea.primed = true
end
local function refreshSeaWatch()
    if State.seaESP or State.seaNotify then
        Sea.primed = false
        startLoop("seaWatch", 1, seaWatchTick)
    else
        stopLoop("seaWatch")
        clearSeaESP()
    end
end

local function boatNoclipActive()
    return State.boatNoclip or ((State.autoDrive or State.seaAuto) and State.driveNoclip)
end

Sea.ncOrig, Sea.ncT, Sea.ncParts = {}, 0, {}
local function restoreBoatCollision()
    for part, v in pairs(Sea.ncOrig) do
        if part.Parent then pcall(function() part.CanCollide = v end) end
        Sea.ncOrig[part] = nil
    end
end
-- Boat noclip: every part welded to your seat stops colliding, so rocks cannot catch the boat.
maid:Give(RunService.Stepped:Connect(function()
    if not boatNoclipActive() then
        if next(Sea.ncOrig) then restoreBoatCollision() end
        return
    end
    local hum = getHum()
    local seat = hum and hum.SeatPart
    if not seat then
        if next(Sea.ncOrig) then restoreBoatCollision() end
        return
    end
    local now = os.clock()
    if now - Sea.ncT > 1 then
        Sea.ncT = now
        Sea.ncParts = seat:GetConnectedParts(true)
    end
    for _, p in ipairs(Sea.ncParts) do
        if p.Parent then
            if Sea.ncOrig[p] == nil then Sea.ncOrig[p] = p.CanCollide end
            p.CanCollide = false
        end
    end
end))

-- ============================================================================
-- 9.2g Sea, rebuilt on vihieufarm's sea code (read Dec 2026), because the user found every sea feature broken:
--   your boat   = a child of workspace.Boats whose Owner value is you (vihieufarm CheckBoat)
--   buying      = fly to the boat dealer, open him (prompts / click detectors), CommF_("BuyBoat", name); the name is
--                 matched to your team (Pirate... / Marine...), the server's answer is shown to you
--   sitting     = your root onto the VehicleSeat (vihieufarm: VehicleSeat.CFrame * (0, 1, 0)), then Seat:Sit
--   sailing     = while seated your root is moved toward the goal and the boat comes along on the seat weld
--                 (vihieufarm moves the character the same way), boat parts without collision on the way
-- ============================================================================
function X.seaName() return Config.Places[game.PlaceId] end
function X.ownBoat()
    local folder = Workspace:FindFirstChild("Boats")
    if not folder then return nil end
    for _, b in ipairs(folder:GetChildren()) do
        local o = b:FindFirstChild("Owner")
        local v = o and o:IsA("ValueBase") and o.Value
        if v == nil or v == false then v = b:GetAttribute("Owner") end
        -- ObjectValue (the Player), StringValue (the name, vihieufarm: tostring(Owner.Value) == plr.Name) or a UserId
        if v == LocalPlayer or (v ~= nil and (tostring(v) == LocalPlayer.Name or tonumber(v) == LocalPlayer.UserId)) then return b end
    end
    return nil
end
-- 9.2h: yours by the Owner value, else the boat in workspace.Boats you sit in, else the one that came out of your last
-- purchase. Without the fallbacks an Owner value in another format made the hub buy a boat again and again.
function X.myBoat()
    local own = X.ownBoat()
    if own then return own, "owner" end
    local folder = Workspace:FindFirstChild("Boats")
    local hum = getHum()
    local seat = hum and hum.SeatPart
    if folder and seat and seat:IsDescendantOf(folder) then
        local b = seat
        while b.Parent and b.Parent ~= folder do b = b.Parent end
        if b.Parent == folder then return b, "seated" end
    end
    local ad = X.boatBuy and X.boatBuy.adopted
    if ad and folder and ad:IsDescendantOf(folder) then return ad, "bought" end
    return nil, nil
end
function X.boatSeatOf(boat)
    if not boat then return nil end
    -- the driver's seat first: vihieufarm uses the boat's own child "VehicleSeat"; passenger Seats only as a last resort
    local direct = boat:FindFirstChild("VehicleSeat")
    if direct and direct:IsA("BasePart") then return direct end
    return boat:FindFirstChildWhichIsA("VehicleSeat", true) or boat:FindFirstChildWhichIsA("Seat", true)
end
function X.beli()
    local d = LocalPlayer:FindFirstChild("Data")
    local b = d and d:FindFirstChild("Beli")
    return b and b:IsA("ValueBase") and tonumber(b.Value) or nil
end
-- boat names: the game's own boat models when it keeps them in ReplicatedStorage (folder "Boats", guessed path, checked
-- at run time), then vihieufarm's list
function X.boatNames()
    local out, seen = {}, {}
    local function add(n) if type(n) == "string" and n ~= "" and not seen[n] then seen[n] = true out[#out + 1] = n end end
    for _, path in ipairs({ { "Boats" }, { "Assets", "Boats" }, { "Models", "Boats" } }) do
        local f = ReplicatedStorage
        for _, part in ipairs(path) do f = f and f:FindFirstChild(part) end
        for _, c in ipairs(f and f:GetChildren() or {}) do if c:IsA("Model") then add(c.Name) end end
    end
    for _, n in ipairs(Config.SeaEvent.Boats) do add(n) end
    return out
end
-- Pirate... boats for pirates, Marine... boats for marines (vihieufarm's list has both)
function X.teamBoatName(name)
    local team = LocalPlayer.Team and LocalPlayer.Team.Name or ""
    if team == "Marines" and string.sub(name, 1, 6) == "Pirate" then return "Marine" .. string.sub(name, 7) end
    if team == "Pirates" and string.sub(name, 1, 6) == "Marine" then return "Pirate" .. string.sub(name, 7) end
    return name
end
function X.boatDealer()
    local cfg = Config.SeaEvent
    local hrp = getHRP()
    for _, pat in ipairs(cfg.DealerNames) do -- the first pattern that finds anything wins, nearest of those
        local best, bestD, bestName, bestModel
        for _, folder in ipairs({ Res.NPCs() or false, ReplicatedStorage:FindFirstChild("NPCs") or false }) do
            for _, n in ipairs(folder and folder:GetChildren() or {}) do
                if string.find(string.lower(n.Name), pat, 1, true) then
                    local ok, cf = pcall(function() return n:GetPivot() end)
                    if ok and isFiniteVec(cf.Position) and cf.Position.Magnitude > 1 then
                        local d = hrp and (cf.Position - hrp.Position).Magnitude or 0
                        if not bestD or d < bestD then best, bestD, bestName, bestModel = cf.Position, d, n.Name, n end
                    end
                end
            end
        end
        if best then return best, bestName, bestModel end
    end
    local fixed = cfg.Dealer[X.seaName() or ""]
    return fixed, fixed and "vihieufarm's Sea 3 dealer spot" or nil, nil
end
-- every way the game may take an interaction, at once and without the hold time
function X.interact(inst)
    local hrp = getHRP()
    local n = 0
    -- 9.2h: the object itself and everything inside it (a prompt inside a part was missed before)
    local list = inst:GetDescendants()
    table.insert(list, 1, inst)
    for _, d in ipairs(list) do
        if d:IsA("ProximityPrompt") and type(fireproximityprompt) == "function" then
            pcall(function() d.HoldDuration = 0 d.RequiresLineOfSight = false end)
            pcall(fireproximityprompt, d)
            n = n + 1
        elseif d:IsA("ProximityPrompt") then
            -- no fireproximityprompt: the prompt's own InputHoldBegin / InputHoldEnd (works only within its reach)
            pcall(function() d.HoldDuration = 0 d:InputHoldBegin() end)
            task.delay(0.05, function() pcall(function() d:InputHoldEnd() end) end)
            n = n + 1
        elseif d:IsA("ClickDetector") and type(fireclickdetector) == "function" then
            pcall(fireclickdetector, d)
            n = n + 1
        elseif hrp and Cap.touch and d:IsA("BasePart") and d:FindFirstChildOfClass("TouchTransmitter") then
            pcall(firetouchinterest, hrp, d, 0)
            pcall(firetouchinterest, hrp, d, 1)
            n = n + 1
        end
    end
    return n
end
X.boatBuy = { busy = false, t = -1e9, tries = 0, last = "not tried" }
function X.getBoat(force)
    local B = X.boatBuy
    if B.busy or (not force and os.clock() - B.t < 30) then return end
    if not force and os.clock() < (B.pauseUntil or 0) then return end
    if X.myBoat() then return end
    local dealer, dealerName, dealerModel = X.boatDealer()
    B.dealer = dealerName
    B.t = os.clock()
    if not dealer then
        B.last = "no boat dealer found"
        B.t = os.clock() - 20 -- look again in 10 s (NPCs may not be loaded yet)
        notifyOnce("nodealer", "Boats", "No boat dealer found in workspace.NPCs here. Stand next to one and press Sea > Buy boat now, then send me Sea diagnose.", "warn")
        return
    end
    B.busy = true
    task.spawn(function()
        local ok, err = pcall(function()
            -- 1. get there. Polled, not a callback: in 9.2f another task could take the movement and the purchase
            -- never came ("it just goes to the guy ... but doesn't buy a boat from him")
            local cfg = Config.SeaEvent
            local at = dealer + Vector3.new(0, 3, 0)
            local t0, sets = os.clock(), 0
            B.last = "flying to " .. tostring(dealerName)
            local h0 = getHum()
            if h0 and h0.SeatPart then -- off the seat first, or the flight drags that boat along
                h0.Sit = false
                h0.Jump = true
                task.wait(0.3)
            end
            while true do
                if State.unloaded then error("unloaded") end
                -- 9.2h: switching Auto sea event off stops the flight (9.2g flew on and bought anyway)
                if not force and not State.seaAuto then B.cancel = true error("stopped") end
                local hrp = getHRP()
                if hrp and (hrp.Position - dealer).Magnitude <= cfg.DealerReach then break end
                if hrp and not (State.goal and State.goal.key == "boatdealer") then
                    if sets >= 5 then error("could not reach the boat dealer: something else keeps moving you") end
                    sets = sets + 1
                    setGoal("boatdealer", function() return CFrame.new(at) end, State.speed, false)
                end
                if os.clock() - t0 > 120 then error("the flight to the boat dealer took over 2 minutes") end
                task.wait(0.1)
            end
            clearGoal("boatdealer")
            local hrp = getHRP()
            if hrp then hrp.AssemblyLinearVelocity = Vector3.zero end
            -- 2. open him: his shop may have to be open before the server sells
            if dealerModel then
                local used = X.interact(dealerModel)
                Log.add("info", string.format("boats: at %s, %d interaction(s) used", tostring(dealerName), used))
                task.wait(0.5)
            end
            -- 3. buy: your team's version of the chosen boat first, then the name as chosen
            local names = {}
            local function add(n) for _, x in ipairs(names) do if x == n then return end end names[#names + 1] = n end
            add(X.teamBoatName(State.seaBoatName))
            add(State.seaBoatName)
            local answers = {}
            local folder = Workspace:FindFirstChild("Boats")
            local before = {}
            for _, b in ipairs(folder and folder:GetChildren() or {}) do before[b] = true end
            local beli0 = X.beli()
            for _, name in ipairs(names) do
                local okI, res = invokeCommF(cfg.BuyCommand, name)
                B.tries = B.tries + 1
                local said = formatValue(res, 0)
                answers[#answers + 1] = name .. ": " .. tostring(okI) .. " " .. said
                Log.add("info", string.format("boats: %s(%s) answered %s %s", cfg.BuyCommand, name, tostring(okI), said))
                local t1, newBoat = os.clock(), nil
                while os.clock() - t1 < 6 and not X.ownBoat() do
                    task.wait(0.25)
                    folder = folder or Workspace:FindFirstChild("Boats")
                    for _, b in ipairs(folder and folder:GetChildren() or {}) do
                        if not before[b] then
                            local okP, cf = pcall(function() return b:GetPivot() end)
                            if okP and (cf.Position - dealer).Magnitude <= cfg.AdoptRadius then newBoat = b end
                        end
                    end
                    if newBoat then break end
                end
                local beli1 = X.beli()
                local paid = (beli0 and beli1) and string.format(" (Beli %.0f -> %.0f)", beli0, beli1) or ""
                if X.ownBoat() then
                    B.last, B.fails = "bought " .. name .. paid, 0
                    notify("Boats", name .. " bought. Boarding it.", "ok")
                    return
                end
                if newBoat then
                    -- a new boat by the dealer, but its Owner value is not you in any form the hub knows: use it anyway
                    local o = newBoat:FindFirstChild("Owner")
                    B.adopted, B.fails = newBoat, 0
                    B.last = "bought " .. name .. paid .. "; its Owner value (" .. (o and (o.ClassName .. " " .. tostring(o.Value)) or "none") .. ") does not name you, using it as yours"
                    Log.add("warn", "boats: " .. B.last)
                    notify("Boats", name .. " bought. Boarding it.", "ok")
                    return
                end
            end
            error("the dealer sold nothing (" .. table.concat(answers, "; ") .. ")" .. (beli0 and (", Beli " .. beli0) or ""))
        end)
        B.busy = false
        if not ok then clearGoal("boatdealer") end -- a failed flight left the goal set: you kept flying to the dealer
        if not ok and B.cancel then
            B.cancel = nil
            B.last = "stopped: Auto sea event was switched off on the way to the dealer"
        elseif not ok then
            B.last = tostring(err)
            B.t = os.clock()
            B.fails = (B.fails or 0) + 1
            local cfg = Config.SeaEvent
            local paused = B.fails >= cfg.BuyFailMax
            if paused then B.pauseUntil, B.fails = os.clock() + cfg.BuyFailPause, 0 end
            notify("Boats", "No boat: " .. B.last .. ". Enough money? Right boat for your team (Sea > Boat to buy)?"
                .. (paused and string.format(" Automatic buying waits %d min; Sea > Buy boat now still tries.", cfg.BuyFailPause / 60) or ""), "err")
        end
    end)
end
-- onto your boat's seat, vihieufarm's way; true when seated
X.sit = { t = -1e9 }
function X.sitOnBoat(boat)
    local hum, hrp = getHum(), getHRP()
    local seat = X.boatSeatOf(boat)
    if not (hum and hrp and seat) then return false end
    local cur = hum.SeatPart
    if cur and (cur == seat or cur:IsDescendantOf(boat)) then return true end
    if os.clock() - X.sit.t < 1.5 then return false end
    X.sit.t = os.clock()
    if cur then
        -- in another boat's seat: moving now would carry that boat along, so stand up first
        hum.Sit = false
        hum.Jump = true
        return false
    end
    if seat:IsA("Seat") or seat:IsA("VehicleSeat") then
        local okD, dis = pcall(function() return seat.Disabled end)
        if okD and dis then notifyOnce("seatoff", "Boats", "Your boat's seat is disabled (Seat.Disabled), so nobody can sit on it.", "warn") end
    end
    if (hrp.Position - seat.Position).Magnitude > 150 then
        -- far: fly there first (a goal of our own, so Teleport and reset leaves it alone)
        if not (State.goal and State.goal.key == "boatseat") then
            setGoal("boatseat", function()
                local s2 = X.boatSeatOf((X.myBoat()))
                return s2 and CFrame.new(s2.Position + Vector3.new(0, 4, 0)) or nil
            end, State.speed, true)
        end
        return false
    end
    clearGoal("boatseat")
    if seat.Occupant and seat.Occupant ~= hum then
        notifyOnce("seattaken", "Boats", "Someone else sits in your boat's seat.", "warn")
        return false
    end
    pcall(function() hrp.CFrame = seat.CFrame * CFrame.new(0, 1, 0) end)
    task.delay(0.2, function()
        local h = getHum()
        if h and not h.SeatPart and seat.Parent then pcall(function() seat:Sit(h) end) end
    end)
    return false
end
-- sailing (vihieufarm): seated, the root goes toward the goal at speed; the boat follows on the seat weld
X.sail = { moved = 0, noclip = {} }
function X.sailMove(target, speed, dt)
    local hum, hrp = getHum(), getHRP()
    local seat = hum and hum.SeatPart
    if not (seat and hrp) then return false end
    dt = math.min(dt, 1 / 30)
    local pos = hrp.Position
    local flat = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)
    if flat.Magnitude < 1 then return true end
    local step = math.min(flat.Magnitude, speed * dt)
    local newPos = pos + flat.Unit * step
    if not isFiniteVec(newPos) then return false end
    hrp.CFrame = CFrame.lookAt(newPos, newPos + flat.Unit)
    hrp.AssemblyLinearVelocity = Vector3.zero
    X.sail.moved = X.sail.moved + step
    -- through rocks and other boats (vihieufarm turns the boat's collisions off while sailing)
    local boat = X.boatModel(seat)
    if boat and (X.sail.ncBoat ~= boat or os.clock() - (X.sail.ncT or 0) > 0.5) then
        X.sail.ncBoat, X.sail.ncT = boat, os.clock()
        for _, p in ipairs(boat:GetDescendants()) do
            if p:IsA("BasePart") and p.CanCollide then
                X.sail.noclip[p] = true
                p.CanCollide = false
            end
        end
    end
    return flat.Magnitude - step < 1
end
function X.sailRestore()
    for p in pairs(X.sail.noclip) do if p.Parent then pcall(function() p.CanCollide = true end) end end
    X.sail.noclip = {}
    X.sail.ncBoat = nil -- the next sailMove takes the collisions off again at once
end

-- Boat boost + auto drive run from one Heartbeat while you are seated.
local function restoreSeats()
    for seat, o in pairs(Sea.seatOrig) do
        if seat.Parent then
            pcall(function()
                seat.MaxSpeed = o.MaxSpeed
                seat.Torque = o.Torque
                seat.TurnSpeed = o.TurnSpeed
            end)
        end
        Sea.seatOrig[seat] = nil
    end
end

local function driveTarget()
    local mode = State.seaAuto and "Patrol spots" or State.driveMode
    local sea = Config.Places[game.PlaceId]
    -- 9.2d: Auto sea event without saved spots sails to the danger zone (Sea 3), as vihieufarm does
    if State.seaAuto and #Spots.list == 0 and sea == "Sea 3" then mode = "Danger zone" end
    if mode == "Danger zone" then
        if sea ~= "Sea 3" then return nil, mode, "Danger zones are Sea 3 places; this server is " .. (sea or "unknown") .. "." end
        local z = Config.SeaEvent.Zones[State.seaZone]
        if not z then return nil, mode, "Pick a danger zone." end
        return z, mode
    end
    if mode == "Spot" then
        local sp = State.driveSpot and findSpot(State.driveSpot)
        if not sp then return nil, mode, "Pick a spot for Spot mode (Teleport tab saves spots)." end
        return sp.pos, mode
    elseif mode == "Patrol spots" then
        local n = #Spots.list
        if n == 0 then return nil, mode, "Save patrol spots first (Teleport tab > Save current position)." end
        Sea.patrolIdx = ((Sea.patrolIdx - 1) % n) + 1
        return Spots.list[Sea.patrolIdx].pos, mode
    end
    return nil, mode
end

maid:Give(RunService.Heartbeat:Connect(function(dt)
    -- 9.2g: Auto sea event sails on its own (seaTick); this loop is Auto drive and the speed tools only, and Auto drive
    -- waits while Auto sea event has the wheel
    local drive = State.autoDrive and not State.seaAuto
    if not drive then
        Sea.lockY = nil
        Sea.driveT0 = nil
    end
    if not (State.boatBoost or drive) then
        if next(Sea.seatOrig) then restoreSeats() end
        return
    end
    local hum = getHum()
    local seat = hum and hum.SeatPart
    if not (seat and (seat:IsA("VehicleSeat") or seat:IsA("Seat"))) then
        if next(Sea.seatOrig) then restoreSeats() end
        -- Auto drive: onto your own boat, or buy one (9.2g; other players' boats do not take you)
        if drive and os.clock() - (Sea.autoSeatT or 0) > 1 then
            Sea.autoSeatT = os.clock()
            local own = X.myBoat()
            if own then
                X.sitOnBoat(own)
            elseif State.seaBuyBoat then
                X.getBoat()
            else
                notifyOnce("noseat", "Auto drive", "You have no boat in workspace.Boats: Sea > Buy boat now.", "err")
            end
        end
        return
    end
    Sea.boatSeat = seat
    local root = seat.AssemblyRootPart or seat
    local mult = State.boatBoost and clampNum(State.boatMult, 1, 5) or 1
    local look = seat.CFrame.LookVector
    local flatLook = Vector3.new(look.X, 0, look.Z)
    if flatLook.Magnitude < 0.01 then return end
    flatLook = flatLook.Unit

    -- The current boat is identified from the Humanoid.SeatPart, not a hard-coded
    -- workspace folder. This keeps speed control working when the game reparents boats.
    local seatOriginal = Sea.seatOrig[seat]
    if State.boatBoost and seat:IsA("VehicleSeat") and State.boatMode ~= "Velocity push" then
        if not seatOriginal then
            local ok, maxSpeed, torque, turnSpeed = pcall(function()
                return seat.MaxSpeed, seat.Torque, seat.TurnSpeed
            end)
            if ok then
                seatOriginal = { MaxSpeed = maxSpeed, Torque = torque, TurnSpeed = turnSpeed }
                Sea.seatOrig[seat] = seatOriginal
            end
        end
        if seatOriginal then
            pcall(function()
                seat.MaxSpeed = seatOriginal.MaxSpeed * mult
                seat.Torque = seatOriginal.Torque * mult
                seat.TurnSpeed = seatOriginal.TurnSpeed * math.min(mult, 2)
            end)
        end
    elseif next(Sea.seatOrig) and (not State.boatBoost or State.boatMode == "Velocity push") then
        restoreSeats()
    end

    if State.antiFlip and not drive then
        local upright = CFrame.lookAt(seat.Position, seat.Position + flatLook)
        root.CFrame = upright * seat.CFrame:ToObjectSpace(root.CFrame)
        root.AssemblyAngularVelocity = Vector3.zero
    end

    if drive and State.driveStopOnTarget and nearestSeaTarget() then
        root.AssemblyLinearVelocity = Vector3.zero
        return
    end

    if drive then
        local target, mode, problem = driveTarget()
        if problem then
            notifyOnce("drive", "Auto drive", problem, "err")
            return
        end
        local desired = flatLook
        if target then
            local d = Vector3.new(target.X - seat.Position.X, 0, target.Z - seat.Position.Z)
            if d.Magnitude < State.driveArrive then
                if mode == "Patrol spots" then
                    Sea.patrolIdx = Sea.patrolIdx + (State.patrolReverse and -1 or 1)
                elseif mode == "Danger zone" and State.seaAuto then
                    -- in the zone: wait there for the event to come (vihieufarm sits in the zone the same way)
                    root.AssemblyLinearVelocity = Vector3.zero
                    Sea.inZone = true
                else
                    State.autoDrive = false
                    if driveToggle then driveToggle.Set(false, true) end
                    root.AssemblyLinearVelocity = Vector3.zero
                    notify("Auto drive", "Arrived.", "ok")
                end
                return
            end
            desired = d.Unit
        end
        if State.driveMethod == "Sail" then
            -- vihieufarm's way: move with the boat (root on the seat weld), straight at the target
            X.sailMove(target or (seat.Position + flatLook * 200), State.driveSpeed * mult, dt)
            return
        end
        local newDir = flatLook:Lerp(desired, clampNum(State.turnRate * dt, 0, 1))
        if newDir.Magnitude < 0.01 then newDir = desired end
        newDir = newDir.Unit
        local desiredSeat = CFrame.lookAt(seat.Position, seat.Position + newDir)
        -- the seat as its own root: no offset to carry (carrying seat:Inverse() * seat frame after frame let rounding grow)
        local newRoot = root == seat and desiredSeat or desiredSeat * seat.CFrame:ToObjectSpace(root.CFrame)
        if not isFiniteVec(newRoot.Position) or not isFiniteVec(newRoot.LookVector) then return end
        local vy = root.AssemblyLinearVelocity.Y
        if boatNoclipActive() then
            -- without collisions the boat could sink, so hold the height it had when driving started
            Sea.lockY = Sea.lockY or seat.Position.Y
            newRoot = newRoot + Vector3.new(0, Sea.lockY - seat.Position.Y, 0)
            vy = 0
        end
        root.CFrame = newRoot
        Sea.driveT0 = Sea.driveT0 or os.clock()
        local ramp = State.driveRamp > 0 and clampNum((os.clock() - Sea.driveT0) / State.driveRamp, 0.05, 1) or 1
        local speed = State.driveSpeed * mult * ramp
        root.AssemblyLinearVelocity = Vector3.new(newDir.X * speed, vy, newDir.Z * speed)
    elseif State.boatBoost then
        -- Adaptive mode boosts VehicleSeat properties and supplies a velocity
        -- assist if the updated boat controller ignores those properties. For
        -- legacy/manual push mode, use the user-calibrated base speed.
        local throttle = 0
        if seat:IsA("VehicleSeat") then
            local ok, value = pcall(function() return seat.ThrottleFloat end)
            if ok then throttle = value end
        else
            local move = hum.MoveDirection
            if move.Magnitude > 0.1 then throttle = move.Unit:Dot(flatLook) end
        end
        if math.abs(throttle) > 0.05 then
            local current = root.AssemblyLinearVelocity
            local currentFlat = Vector3.new(current.X, 0, current.Z)
            local baseSpeed = State.boatBase
            if State.boatMode == "Adaptive" and seatOriginal and seatOriginal.MaxSpeed > 0 then
                baseSpeed = seatOriginal.MaxSpeed
            end
            local targetSpeed = baseSpeed * mult * (throttle < 0 and 0.5 or 1)
            targetSpeed = clampNum(targetSpeed, 0, 500)
            local direction = flatLook * (throttle < 0 and -1 or 1)
            local forwardSpeed = currentFlat:Dot(direction)
            if forwardSpeed < targetSpeed then
                local vy = current.Y
                root.AssemblyLinearVelocity = Vector3.new(direction.X * targetSpeed, vy, direction.Z * targetSpeed)
            end
        end
    end
end))

-- Auto sea beast / auto sea event: engage the nearest target, otherwise (sea event only) get back on the boat and let auto drive patrol.
-- ============================================================================
-- 9.2g Sea fights and sailing, vihieufarm's way (read Dec 2026; their numbers in Config.SeaEvent, none checked here):
--   sea mobs with a Humanoid (Shark, Piranha, Fish Crew Member, ...): hover like the farm, hit them (storm / fast attack)
--   sea beasts (workspace.SeaBeasts, a Health value): hover BeastHover over the water above them, skills aimed at them
--   enemy boats (FishBoat, PirateBrigade, PirateGrandBrigade in workspace.Enemies): stand at Engine * BoatOffset,
--     skills aimed at the Engine
--   no target: no boat > buy one; not seated > sit on yours; seated > sail (spots, Sea 3 danger zone, Sea 2 straight out)
-- ============================================================================
Sea.phase, Sea.sailTo, Sea.sailStart = "off", nil, nil
function X.seaKind(inst)
    if inst:FindFirstChildOfClass("Humanoid") and inst:FindFirstChild("HumanoidRootPart") then return "mob" end
    local sb = Workspace:FindFirstChild("SeaBeasts")
    if sb and inst:IsDescendantOf(sb) then return "beast" end
    if inst:FindFirstChild("Engine") or inst:FindFirstChildWhichIsA("VehicleSeat", true) then return "boat" end
    return "beast"
end
function X.seaAimPart(inst, kind)
    if not (inst and inst.Parent) then return nil end
    if kind == "boat" then
        local e = inst:FindFirstChild("Engine")
        if e and e:IsA("BasePart") then return e end
    end
    local r = inst:FindFirstChild("HumanoidRootPart")
    if r and r:IsA("BasePart") then return r end
    local seg = inst:FindFirstChild("Leviathan Segment", true) -- vihieufarm aims the Leviathan at a segment
    if seg and seg:IsA("BasePart") then return seg end
    return seaPart(inst)
end
function X.waterY()
    local map = Res.Map()
    local wb = map and map:FindFirstChild("WaterBase-Plane")
    return (wb and wb:IsA("BasePart")) and wb.Position.Y or 0
end
function X.seaStand(inst, kind)
    local part = X.seaAimPart(inst, kind)
    if not part then return nil end
    local cfg, p = Config.SeaEvent, part.Position
    if kind == "mob" then return hoverCF(part) end
    if kind == "boat" then
        local off, len = cfg.BoatOffset.PirateBrigade, 0
        for name, o in pairs(cfg.BoatOffset) do
            if #name > len and string.find(inst.Name, name, 1, true) then off, len = o, #name end
        end
        return part.CFrame * CFrame.new(off)
    end
    return CFrame.new(p.X, X.waterY() + State.seaBeastHover, p.Z)
end
function X.seaAllowed(kind)
    if kind == "mob" then return State.seaMobs end
    if kind == "boat" then return State.seaBoats end
    return State.seaBeasts
end
function X.seaPick(hrp)
    local best, bestD
    for _, t in ipairs(scanSeaTargets()) do
        local kind = X.seaKind(t.inst)
        if X.seaAllowed(kind) then
            local d = (t.part.Position - hrp.Position).Magnitude
            if (State.seaRange <= 0 or d <= State.seaRange) and (not bestD or d < bestD) then best, bestD = t, d end
        end
    end
    return best
end
-- ============================================================================
-- 9.2h skill aim without hookmetamethod. Solara has none ("Executor features missing: hook"), so the 9.2g aim (the
-- namecall hook puts the target into the skill call, vihieufarm's MousePos) could not run there. Ways, best first:
--   "hook"            hookmetamethod (Cap.hook): the hub's namecall hook rewrites the skill call (HookState.aimArgs)
--   "metatable hook"  getrawmetatable + setreadonly + getnamecallmethod, vihieufarm's own way, same rewrite
--   "cursor"          the camera turns to the target and the cursor goes onto it (VirtualInputManager mouse move,
--                     else mousemoveabs), so skill code that reads the mouse gets the target; checked with
--                     Mouse.UnitRay; camera and Mouse.TargetFilter are put back when the target is gone
--   "camera"          nothing can move the cursor: only the camera turns
-- Without a hook the cursor goes along too. Whether the game's skills read the mouse is not verified here; Sea
-- diagnose and the self test print what was used and how far off the mouse ray was.
-- ============================================================================
X.seaAim = { rawHook = false, rawTried = false, rawWhy = nil, saved = nil, mouse = nil, filter = nil, dx = 0, dy = 0,
    moves = 0, good = 0, miss = 0, last = "not used" }
function X.seaRawHook()
    local A = X.seaAim
    if A.rawHook or A.rawTried or Cap.hook then return A.rawHook end
    A.rawTried = true
    if HookState.rawNamecall then -- installed by an earlier run of the hub in this server: it reads HookState, reuse it
        A.rawHook = true
        return true
    end
    if not (type(getrawmetatable) == "function" and type(setreadonly) == "function" and type(getnamecallmethod) == "function") then
        A.rawWhy = "getrawmetatable / setreadonly / getnamecallmethod missing"
        return false
    end
    local ok, err = pcall(function()
        local mt = getrawmetatable(game)
        local old = mt and mt.__namecall
        if type(old) ~= "function" then error("game has no __namecall to wrap") end
        local wrap = (type(newcclosure) == "function") and newcclosure or function(f) return f end
        setreadonly(mt, false)
        mt.__namecall = wrap(function(self, ...)
            local method = getnamecallmethod()
            local Aim = HookState.aim
            if method == "FireServer" and Aim and Aim.pos and os.clock() < Aim.untilT and HookState.aimArgs
                and not (Cap.checkcaller and checkcaller()) then
                local args = table.pack(...)
                local okA, changed = pcall(HookState.aimArgs, self, args)
                if okA and changed then return old(self, table.unpack(args, 1, args.n)) end
            end
            return old(self, ...)
        end)
        setreadonly(mt, true)
        HookState.rawNamecall = true
    end)
    A.rawHook, A.rawWhy = ok, ok and nil or tostring(err)
    Log.add(ok and "info" or "warn", "sea aim: metatable hook " .. (ok and "installed" or ("not possible: " .. tostring(err))))
    return ok
end
-- what X.seaAimWay would pick, without installing anything (labels, diagnose, self test)
function X.seaAimPreview()
    local cursor = X.vim ~= nil or type(mousemoveabs) == "function"
    if Cap.hook then return "hook" end
    local A = X.seaAim
    local raw = A.rawHook or (not A.rawTried and type(getrawmetatable) == "function" and type(setreadonly) == "function" and type(getnamecallmethod) == "function")
    if raw then return (A.rawHook and "metatable hook" or "metatable hook (if it installs)") .. (cursor and " + cursor" or "") end
    return cursor and "cursor" or "camera"
end
function X.seaAimWay()
    local cursor = X.vim ~= nil or type(mousemoveabs) == "function"
    if Cap.hook then return "hook" end
    if X.seaRawHook() then return cursor and "metatable hook + cursor" or "metatable hook" end
    return cursor and "cursor" or "camera"
end
-- turn the camera to pos (and the cursor onto it); true when the mouse ray points at it (or cannot be read)
function X.seaPoint(pos, cursor)
    local A, cfg = X.seaAim, Config.SeaEvent
    local cam = Workspace.CurrentCamera
    if not cam then A.last = "no camera" return false end
    if not A.saved then
        A.saved = cam.CFrame
        local okM, mouse = pcall(function() return LocalPlayer:GetMouse() end)
        A.mouse = okM and mouse or nil
        if A.mouse then
            local okF, f = pcall(function() return A.mouse.TargetFilter end)
            A.filter = okF and f or nil
            -- your own body would block the mouse ray when the target is below you
            pcall(function() A.mouse.TargetFilter = LocalPlayer.Character end)
        end
    end
    local from = cam.CFrame.Position
    if (pos - from).Magnitude > 1 then pcall(function() cam.CFrame = CFrame.lookAt(from, pos) end) end
    if not cursor then A.last = "camera only" return true end
    task.wait() -- one frame: the camera script keeps the new look direction and re-centres on you
    local okV, v, onScreen = pcall(function() return cam:WorldToViewportPoint(pos) end)
    if not (okV and onScreen and v.Z > 0) then
        A.miss = A.miss + 1
        A.last = "target not on screen"
        return false
    end
    local x, y = v.X + A.dx, v.Y + A.dy
    local used
    if X.vim and pcall(function() X.vim:SendMouseMoveEvent(x, y, game) end) then
        used = "VirtualInputManager"
    elseif type(mousemoveabs) == "function" and pcall(mousemoveabs, x, y) then
        used = "mousemoveabs"
    end
    if not used then A.last = "no way to move the cursor" return false end
    A.moves = A.moves + 1
    task.wait()
    local okR, dir = pcall(function() return A.mouse.UnitRay.Direction end)
    if not (okR and typeof(dir) == "Vector3" and dir.Magnitude > 0.5) then
        A.last = used .. " (mouse ray unreadable: not checked)"
        return true
    end
    local want = (pos - cam.CFrame.Position).Unit
    local ang = math.deg(math.acos(math.clamp(dir.Unit:Dot(want), -1, 1)))
    if ang <= cfg.AimMaxAngle then
        A.good = A.good + 1
        A.last = string.format("%s, mouse ray %.1f deg off", used, ang)
        return true
    end
    -- off: learn a fixed screen offset (GUI inset) once from where the cursor really is
    local okL, loc = pcall(function() return UserInputService:GetMouseLocation() end)
    if okL and typeof(loc) == "Vector2" and not A.learned then
        A.learned = true
        A.dx, A.dy = A.dx + (x - loc.X), A.dy + (y - loc.Y)
        Log.add("sea", string.format("sea aim: cursor landed %.0f, %.0f px off; correcting", x - loc.X, y - loc.Y))
    end
    A.miss = A.miss + 1
    A.last = string.format("%s, mouse ray %.1f deg off", used, ang)
    return false
end
function X.seaAimRestore()
    local A = X.seaAim
    local cam = Workspace.CurrentCamera
    if A.saved and cam then
        local rot = A.saved - A.saved.Position
        pcall(function() cam.CFrame = CFrame.new(cam.CFrame.Position) * rot end)
    end
    if A.mouse then pcall(function() A.mouse.TargetFilter = A.filter end) end
    A.saved, A.filter = nil, nil
end

-- skills, vihieufarm's ExecuteSkills: per weapon type hold the tool, press its keys one after another
X.seaSk = { busy = false, presses = 0, last = "not used", told = false, way = nil }
function X.seaSkills()
    local K, cfg = X.seaSk, Config.SeaEvent
    if K.busy then return end
    if not X.vim then
        if not K.told then
            K.told = true
            notify("Sea", "VirtualInputManager is missing in this executor: no skills on sea beasts and boats.", "err")
        end
        return
    end
    if Cap.hook then installRemoteHook() end
    K.way = X.seaAimWay()
    -- the hook saw no skill call with a position in it after 6 presses: aim with the cursor as well
    local blind = K.way == "hook" and K.presses - (K.hookBase or 0) >= 6 and X.aim.n == (K.hookN or 0)
    if K.hookBase == nil then K.hookBase, K.hookN = K.presses, X.aim.n end
    if blind and not K.toldBlind then
        K.toldBlind = true
        Log.add("warn", "sea aim: the hook saw no skill call with a position after 6 presses; the cursor aims as well")
    end
    local cursor = (K.way ~= "hook" and K.way ~= "metatable hook") or blind
    local turn = K.way ~= "hook" or blind
    K.busy = true
    task.spawn(function()
        local ok, err = pcall(function()
            for _, entry in ipairs(cfg.Skills) do
                local hum = getHum()
                if not (hum and Sea.target and Sea.target.Parent and (State.seaAuto or State.seaBeast)) then return end
                local tool = toolsOfType(entry[1])[1]
                if tool then
                    if tool.Parent ~= LocalPlayer.Character then
                        hum:EquipTool(tool)
                        task.wait(cfg.EquipWait)
                    end
                    for _, k in ipairs(entry[2]) do
                        local part = X.seaAimPart(Sea.target, Sea.kind)
                        if not part then return end
                        X.aim.pos, X.aim.untilT = part.Position, os.clock() + 1.5
                        if turn then X.seaPoint(part.Position, cursor) end
                        X.vim:SendKeyEvent(true, X.skillKeys[k], false, game)
                        task.wait(cfg.KeyHold)
                        X.vim:SendKeyEvent(false, X.skillKeys[k], false, game)
                        K.presses = K.presses + 1
                        K.last = entry[1] .. " " .. k
                        task.wait(cfg.SkillGap)
                    end
                end
            end
        end)
        K.busy = false
        -- the sea was switched off (or the target died) while the keys ran: the camera goes back here, seaTick may not run again
        if not (Sea.target and Sea.target.Parent and (State.seaAuto or State.seaBeast)) then X.seaAimRestore() end
        if not ok then
            K.last = "error: " .. tostring(err)
            Log.add("err", "sea skills: " .. tostring(err))
        end
    end)
end
-- where to sail with no target in sight
function X.seaSailGoal(hrp)
    local sea = X.seaName()
    local n = #Spots.list
    if n > 0 then
        Sea.patrolIdx = ((Sea.patrolIdx - 1) % n) + 1
        local sp = Spots.list[Sea.patrolIdx]
        if (Vector3.new(sp.pos.X, 0, sp.pos.Z) - Vector3.new(hrp.Position.X, 0, hrp.Position.Z)).Magnitude < State.driveArrive then
            Sea.patrolIdx = Sea.patrolIdx + (State.patrolReverse and -1 or 1)
            Sea.patrolIdx = ((Sea.patrolIdx - 1) % n) + 1
            sp = Spots.list[Sea.patrolIdx]
        end
        return sp.pos, "patrol spot " .. Sea.patrolIdx .. "/" .. n
    end
    if sea == "Sea 3" then
        local z = Config.SeaEvent.Zones[State.seaZone]
        if z then return z, "danger zone " .. State.seaZone end
    end
    if not Sea.sailStart then
        local look = hrp.CFrame.LookVector
        local flat = Vector3.new(look.X, 0, look.Z)
        flat = flat.Magnitude > 0.01 and flat.Unit or Vector3.new(0, 0, -1)
        Sea.sailStart = hrp.Position + flat * Config.SeaEvent.SailOut
    end
    return Sea.sailStart, string.format("%.0f studs out to sea (save spots to patrol)", Config.SeaEvent.SailOut)
end
local function seaTick()
    if farmActive() then return end
    local sea = X.seaName()
    if sea == "Sea 1" then
        notifyOnce("sea1", "Sea", "This is the First Sea: sea beasts and sea events are in the Second and Third Sea. Nothing to fight here.", "warn")
        Sea.phase = "First Sea: no sea events here"
        return
    end
    local hum, hrp = getHum(), getHRP()
    if not (hum and hrp and hum.Health > 0) then return end
    if X.boatBuy and X.boatBuy.busy then
        Sea.phase = "buying a boat: " .. tostring(X.boatBuy.last)
        return
    end
    local best = X.seaPick(hrp)
    if best then
        local kind = X.seaKind(best.inst)
        if hum.SeatPart then
            -- stand up to fight (vihieufarm sets Sit = false when a target shows up)
            Sea.boatSeat = hum.SeatPart
            hum.Sit = false
            hum.Jump = true
            X.sailRestore()
        end
        if Sea.target ~= best.inst then
            Sea.target, Sea.kind = best.inst, kind
            Sea.serial = Sea.serial + 1
            Log.add("sea", string.format("fighting %s (%s)", best.inst.Name, kind))
        end
        Sea.phase = "fighting " .. best.inst.Name
        local key = "sea" .. Sea.serial
        if not State.goal or State.goal.key ~= key then
            setGoal(key, function() return X.seaStand(Sea.target, Sea.kind) end, State.speed, false)
        end
        local part = X.seaAimPart(best.inst, kind)
        if part then X.aim.pos = part.Position end
        local d = part and (hrp.Position - part.Position).Magnitude or math.huge
        if kind == "mob" then
            if State.autoEquip then equipSelected() end
            if not (State.storm and X.storm.conn) then X.attackStep(best.inst) end
            if d < 120 and os.clock() - Farm.lastAttack >= State.attackInterval then
                Farm.lastAttack = os.clock()
                attackOnce()
            end
        else
            local range = kind == "boat" and Config.SeaEvent.BoatSkillRange or Config.SeaEvent.SkillRange
            if d <= range and State.seaSkills then X.seaSkills() end
        end
        return
    end
    if Sea.target then Log.add("sea", "target gone") end
    if X.seaAim.saved and not X.seaSk.busy then X.seaAimRestore() end
    Sea.target = nil
    clearGoal("sea")
    if not State.seaAuto then
        Sea.phase = "waiting for a target"
        return
    end
    local own = X.myBoat()
    if not own then
        Sea.sailTo = nil
        if State.seaBuyBoat then
            Sea.phase = "getting a boat: " .. tostring(X.boatBuy.last)
            X.getBoat()
        else
            Sea.phase = "no boat"
            notifyOnce("noboat", "Auto sea event", "You have no boat: Sea > Buy boat now (or turn on buying).", "warn")
        end
        return
    end
    if not hum.SeatPart then
        Sea.sailTo = nil
        Sea.phase = "boarding your " .. own.Name
        X.sitOnBoat(own)
        return
    end
    if State.goal then clearGoal() end -- seated: the flight goal would pull you off the seat
    local to, what = X.seaSailGoal(hrp)
    Sea.sailTo = to
    local d = (Vector3.new(to.X, 0, to.Z) - Vector3.new(hrp.Position.X, 0, hrp.Position.Z)).Magnitude
    Sea.phase = d < State.driveArrive and ("waiting at " .. what) or string.format("sailing to %s, %.0f studs", what, d)
end
maid:Give(RunService.Heartbeat:Connect(function(dt)
    if not (State.seaAuto and Sea.sailTo) or Sea.target then return end
    local hum = getHum()
    if not (hum and hum.SeatPart) then return end
    local ok, err = pcall(X.sailMove, Sea.sailTo, State.sailSpeed, dt)
    if not ok and err ~= Sea.sailErr then
        Sea.sailErr = err
        Log.add("err", "sailing: " .. tostring(err))
    end
end))
local function refreshSeaLoop()
    if State.seaBeast or State.seaAuto then
        Sea.phase = "starting"
        startLoop("sea", 0.1, seaTick)
    else
        stopLoop("sea")
        clearGoal("sea")
        Sea.target, Sea.sailTo, Sea.sailStart, Sea.phase = nil, nil, nil, "off"
        X.aim.untilT = 0
        X.sailRestore()
        X.seaAimRestore()
    end
end
function X.seaStatus()
    local A = X.seaAim
    return string.format("Sea: %s | skills %d, aim %s (hook %d, cursor %d/%d) | sailed %.0f studs", Sea.phase, X.seaSk.presses,
        tostring(X.seaSk.way or X.seaAimPreview()), X.aim.n, A.good, A.moves, X.sail.moved)
end

-- Kill aura: while enemies are in range it equips the chosen weapon type, faces the nearest one (when you stand still),
-- optionally pulls them in front of you and attacks at the attack interval. It does not call a damage remote.
local Aura = { hasTarget = false }
local function auraTick()
    local now = os.clock()
    -- nothing was in range at the last look: look again a few times a second instead of every frame
    -- (8.0 checked every enemy 50 times a second while you stood alone)
    if Aura.idleUntil and now < Aura.idleUntil then return end
    local hum, hrp = getHum(), getHRP()
    Aura.hasTarget = false
    Aura.nearest = nil
    if not (hum and hrp and hum.Health > 0) then return end
    local folder = Res.Enemies()
    if not folder then
        Aura.idleUntil = now + 0.5
        return
    end
    local inRange, nearest, nearestD = {}, nil, nil
    for _, m in ipairs(folder:GetChildren()) do
        if enemyOk(m) then
            local d = (m.HumanoidRootPart.Position - hrp.Position).Magnitude
            if d <= State.auraRange then
                inRange[#inRange + 1] = m
                if not nearestD or d < nearestD then nearest, nearestD = m, d end
            end
        end
    end
    if #inRange == 0 then
        Aura.idleUntil = now + (farmActive() and 0.05 or 0.15)
        return
    end
    Aura.idleUntil = nil
    Aura.hasTarget = true
    Aura.nearest = nearest
    local char = LocalPlayer.Character
    if State.autoEquip and not (char and char:FindFirstChildOfClass("Tool")) then equipSelected() end
    if State.auraPull then
        local front = hrp.CFrame * CFrame.new(0, 0, -State.auraPullDist)
        for i = 1, math.min(#inRange, 15) do
            local r = inRange[i].HumanoidRootPart
            r.CFrame = front
            r.CanCollide = false
        end
    end
    if State.auraFace and nearest and not State.goal and hum.MoveDirection.Magnitude < 0.1 then
        local p = nearest.HumanoidRootPart.Position
        local flat = Vector3.new(p.X, hrp.Position.Y, p.Z)
        if (flat - hrp.Position).Magnitude > 0.5 then hrp.CFrame = CFrame.lookAt(hrp.Position, flat) end
    end
end

X.auraTick = auraTick
function X.clearAura() Aura.hasTarget, Aura.nearest, Aura.idleUntil = false, nil, nil end

-- ============================================================================
-- Extras (v1.3). Everything lives in table X to stay under the 200-locals limit.
-- ============================================================================
;(function()
    local ok, svc = pcall(function() return game:GetService("VirtualInputManager") end)
    if ok then X.vim = svc end
end)()
X.skillKeys = { Z = Enum.KeyCode.Z, X = Enum.KeyCode.X, C = Enum.KeyCode.C, V = Enum.KeyCode.V, F = Enum.KeyCode.F }
X.skillOrder = { "Z", "X", "C", "V", "F" }
X.lastSkill = 0
function X.skillsTick()
    if not X.vim then return end
    if not (Farm.target or Aura.hasTarget or X.pvp.target) then return end
    local now = os.clock()
    if now - X.lastSkill < State.skillEvery then return end
    X.lastSkill = now
    for _, k in ipairs(X.skillOrder) do
        if State["skill" .. k] then
            pcall(function() X.vim:SendKeyEvent(true, X.skillKeys[k], false, game) end)
            task.wait(State.skillHold)
            pcall(function() X.vim:SendKeyEvent(false, X.skillKeys[k], false, game) end)
            task.wait(0.1)
        end
    end
end
function X.refreshSkillLoop()
    local any = false
    for _, k in ipairs(X.skillOrder) do
        if State["skill" .. k] then any = true end
    end
    if any then
        if not X.vim then notify("Auto skills", "VirtualInputManager is not available in this executor.", "err") end
        startLoop("skills", 0.2, X.skillsTick)
    else
        stopLoop("skills")
    end
end

-- Player quality of life
X.orig = { gravity = Workspace.Gravity, zoom = LocalPlayer.CameraMaxZoomDistance }
function X.applyGravity() Workspace.Gravity = State.gravityOn and State.gravityValue or X.orig.gravity end
function X.setZoom(on) LocalPlayer.CameraMaxZoomDistance = on and 10000 or X.orig.zoom end
function X.refreshClock()
    if State.clockOn then
        if X.orig.clock == nil then X.orig.clock = Lighting.ClockTime end
        startLoop("clock", 0.5, function() Lighting.ClockTime = State.clockTime end)
    else
        stopLoop("clock")
        if X.orig.clock ~= nil then
            Lighting.ClockTime = X.orig.clock
            X.orig.clock = nil
        end
    end
end
function X.setNoFog(on)
    if on then
        if not X.orig.fog then
            X.orig.fog = { FogEnd = Lighting.FogEnd, FogStart = Lighting.FogStart, atm = {} }
            for _, a in ipairs(Lighting:GetChildren()) do
                if a:IsA("Atmosphere") then X.orig.fog.atm[a] = a.Density end
            end
        end
        Lighting.FogStart = 1e6
        Lighting.FogEnd = 1e6
        for a in pairs(X.orig.fog.atm) do a.Density = 0 end
    elseif X.orig.fog then
        Lighting.FogEnd = X.orig.fog.FogEnd
        Lighting.FogStart = X.orig.fog.FogStart
        for a, d in pairs(X.orig.fog.atm) do pcall(function() a.Density = d end) end
        X.orig.fog = nil
    end
end
function X.autoJumpTick()
    local h = getHum()
    if h and h.FloorMaterial ~= Enum.Material.Air then h.Jump = true end
end
function X.antiVoidTick()
    local hum, hrp = getHum(), getHRP()
    if not (hum and hrp and hum.Health > 0) then return end
    if hum.FloorMaterial ~= Enum.Material.Air and not hum.SeatPart then X.lastSafe = hrp.Position end
    if X.lastSafe and hrp.Position.Y < X.lastSafe.Y - 400 and not State.goal then
        hrp.CFrame = CFrame.new(X.lastSafe + Vector3.new(0, 5, 0))
        hrp.AssemblyLinearVelocity = Vector3.zero
        notifyOnce("void", "Anti-void", "Recovered from a fall.", "ok")
    end
end
;(function()
    local mouse = LocalPlayer:GetMouse()
    maid:Give(UserInputService.InputBegan:Connect(function(input, processed)
        if processed or not State.clickTP or Platform.mobile then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 and UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
            local hit = mouse.Hit
            if hit and isFiniteVec(hit.Position) then teleportTo(CFrame.new(hit.Position + Vector3.new(0, 4, 0))) end
        end
    end))
end)()
function X.followTick()
    if farmActive() then return end
    local p = State.followName and Players:FindFirstChild(State.followName)
    local r = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
    if not r then
        clearGoal("follow")
        return
    end
    if not State.goal or State.goal.key ~= "follow" then
        setGoal("follow", function()
            local pl = State.followName and Players:FindFirstChild(State.followName)
            local rr = pl and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
            if not rr then return nil end
            return rr.CFrame * CFrame.new(0, 2, 5)
        end, State.speed, false)
    end
end
function X.setFollow(on)
    if on then
        startLoop("follow", 0.1, X.followTick)
    else
        stopLoop("follow")
        clearGoal("follow")
    end
end
function X.spectateTick()
    local cam = Workspace.CurrentCamera
    local p = State.followName and Players:FindFirstChild(State.followName)
    local hum = p and p.Character and p.Character:FindFirstChildOfClass("Humanoid")
    if cam and hum then cam.CameraSubject = hum end
end
function X.setSpectate(on)
    State.spectate = on
    if on then
        startLoop("spectate", 0.5, X.spectateTick)
    else
        stopLoop("spectate")
        local cam, hum = Workspace.CurrentCamera, getHum()
        if cam and hum then cam.CameraSubject = hum end
    end
end

-- Spots
function X.addSpot(name, pos, silent)
    if #Spots.list >= 100 then
        notify("Spots", "Limit of 100 spots reached.", "err")
        return nil
    end
    local base = (name and name ~= "") and string.sub(name, 1, 40) or "Spot"
    local final, n = base, 1
    while findSpot(final) do
        n = n + 1
        final = base .. " " .. n
    end
    local spot = { name = final, pos = pos }
    Spots.list[#Spots.list + 1] = spot
    saveSpots()
    if Spots.onChange then Spots.onChange(final) end
    if not silent then notify("Spots", "Saved " .. final .. (Cap.files and "" or " (memory only, no file API)"), "ok") end
    return spot
end
function X.spotsJson()
    local arr = {}
    for _, sp in ipairs(Spots.list) do arr[#arr + 1] = { n = sp.name, x = sp.pos.X, y = sp.pos.Y, z = sp.pos.Z } end
    return HttpService:JSONEncode(arr)
end

-- Fruit tools
X.fruitMap = {}
function X.fruitOptions()
    local out = {}
    X.fruitMap = {}
    local hrp = getHRP()
    for i, f in ipairs(scanFruits()) do
        local d = hrp and (f.part.Position - hrp.Position).Magnitude or 0
        local label = string.format("%s (%.0fm) #%d", f.inst.Name, d, i)
        out[#out + 1] = label
        X.fruitMap[label] = f
    end
    return out
end
function X.logMyFruits()
    local n = 0
    local function scan(c)
        if not c then return end
        for _, t in ipairs(c:GetChildren()) do
            if t:IsA("Tool") and t.ToolTip == TipOf["Devil Fruit"] then
                n = n + 1
                Log.add("fruit", "owned: " .. t.Name)
            end
        end
    end
    scan(LocalPlayer:FindFirstChildOfClass("Backpack"))
    scan(LocalPlayer.Character)
    notify("My fruits", n .. " fruit tool(s), details in Console.")
end
X.sniper = { emptySince = nil, lastHop = 0 }
function X.sniperTick()
    local list = scanFruits()
    if #list > 0 then
        notify("Fruit sniper", list[1].inst.Name .. " found, stopping.", "ok")
        State.fruitSniper = false
        stopLoop("sniper")
        if UI.sniperToggle then UI.sniperToggle.Set(false, true) end
        X.sniper.emptySince = nil
        return
    end
    local now = os.clock()
    X.sniper.emptySince = X.sniper.emptySince or now
    if now - X.sniper.emptySince >= State.sniperDelay and now - X.sniper.lastHop > 20 then
        X.sniper.lastHop = now
        task.spawn(serverHop)
    end
end
function X.buyTick()
    local ok, res = invokeCommF(table.unpack(Config.Commands.RandomFruit))
    Log.add("cmd", "RandomFruit -> " .. tostring(ok) .. " / " .. tostring(res))
end
function X.refreshBuyLoop()
    if State.autoBuyFruit then startLoop("buy", State.buyEvery, X.buyTick) else stopLoop("buy") end
end

-- World tools
function X.nearestPivot(folder)
    local hrp = getHRP()
    if not (folder and hrp) then return nil end
    local best, bestD
    for _, c in ipairs(folder:GetChildren()) do
        if c:IsA("PVInstance") then
            local ok, cf = pcall(function() return c:GetPivot() end)
            if ok and isFiniteVec(cf.Position) then
                local d = (cf.Position - hrp.Position).Magnitude
                if not bestD or d < bestD then best, bestD = cf, d end
            end
        end
    end
    return best
end
X.labels = { npc = {}, island = {}, raid = {} }
function X.newLabel(adornee, color, text)
    local bb = new("BillboardGui", {
        Adornee = adornee, AlwaysOnTop = true, Size = UDim2.fromOffset(150, 20), StudsOffset = Vector3.new(0, 6, 0),
        LightInfluence = 0, ResetOnSpawn = false, MaxDistance = 5000, Parent = espFolder,
    })
    new("TextLabel", {
        Parent = bb, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = text,
        Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = color, TextStrokeTransparency = 0.5,
    })
    return { bb = bb }
end
function X.labelsPass(store, folder, color, enabled)
    local seen = {}
    if folder and enabled then
        for _, c in ipairs(folder:GetChildren()) do
            if c:IsA("PVInstance") then
                local part = seaPart(c)
                if part then
                    seen[c] = true
                    if not store[c] then store[c] = X.newLabel(part, color, c.Name) end
                end
            end
        end
    end
    for c, e in pairs(store) do
        if not seen[c] then
            destroyESPEntry(e)
            store[c] = nil
        end
    end
end
function X.labelsTick()
    X.labelsPass(X.labels.npc, Res.NPCs(), Theme.Good, State.npcESP)
    X.labelsPass(X.labels.island, Res.Map(), Theme.Accent, State.islandESP)
    local wo = Workspace:FindFirstChild("_WorldOrigin")
    X.labelsPass(X.labels.raid, wo and wo:FindFirstChild("Locations"), Theme.Bad, State.raidIslandLabels)
end
function X.refreshLabelLoop()
    if State.npcESP or State.islandESP or State.raidIslandLabels then
        startLoop("labels", 3, X.labelsTick)
    else
        stopLoop("labels")
        X.labelsPass(X.labels.npc, nil, Theme.Good, false)
        X.labelsPass(X.labels.island, nil, Theme.Accent, false)
        X.labelsPass(X.labels.raid, nil, Theme.Bad, false)
    end
end
function X.redeem(code)
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local r = remotes and remotes:FindFirstChild("Redeem")
    if not r then return false, "ReplicatedStorage.Remotes.Redeem not found" end
    if r:IsA("RemoteFunction") then return pcall(function() return r:InvokeServer(code) end) end
    if r:IsA("RemoteEvent") then return pcall(function() r:FireServer(code) return "sent" end) end
    return false, "Redeem is neither a RemoteEvent nor a RemoteFunction"
end

-- Boat tools
function X.freeSeats()
    local folder = Workspace:FindFirstChild("Boats")
    local out = {}
    if not folder then return out, false end
    for _, d in ipairs(folder:GetDescendants()) do
        if d:IsA("VehicleSeat") and not d.Occupant then out[#out + 1] = d end
    end
    return out, true
end
function X.sitNearestBoat()
    local hrp = getHRP()
    if not hrp then return end
    local seats, found = X.freeSeats()
    if not found then
        notify("Boats", "workspace.Boats not found (recalled path).", "err")
        return
    end
    local best, bestD
    for _, st in ipairs(seats) do
        local d = (st.Position - hrp.Position).Magnitude
        if not bestD or d < bestD then best, bestD = st, d end
    end
    if not best then
        notify("Boats", "No free boat seat found.", "err")
        return
    end
    teleportTo(CFrame.new(best.Position + Vector3.new(0, 3, 0)))
end
X.boatEsp = {}
function X.boatESPTick()
    local folder = Workspace:FindFirstChild("Boats")
    local seen = {}
    if folder and State.boatESP then
        for _, c in ipairs(folder:GetChildren()) do
            local part = (c:IsA("Model") or c:IsA("BasePart")) and seaPart(c)
            if part then
                seen[c] = true
                if not X.boatEsp[c] then
                    X.boatEsp[c] = newESPEntry(part, part, Theme.Accent)
                    X.boatEsp[c].lbl.Text = c.Name
                end
            end
        end
    end
    for c, e in pairs(X.boatEsp) do
        if not seen[c] then
            destroyESPEntry(e)
            X.boatEsp[c] = nil
        end
    end
end
function X.refreshBoatESP()
    if State.boatESP then startLoop("boatESP", 1, X.boatESPTick) else
        stopLoop("boatESP")
        X.boatESPTick()
    end
end

-- Graphics / session
X.particles = { list = {}, conn = nil }
function X.setParticles(off)
    if off then
        task.spawn(function()
            local n = 0
            for _, d in ipairs(Workspace:GetDescendants()) do
                if d:IsA("ParticleEmitter") and d.Enabled then
                    X.particles.list[d] = true
                    d.Enabled = false
                end
                n = n + 1
                if n % 3000 == 0 then task.wait() end
            end
        end)
        if not X.particles.conn then
            X.particles.conn = Workspace.DescendantAdded:Connect(function(d)
                if State.particlesOff and d:IsA("ParticleEmitter") then
                    X.particles.list[d] = true
                    d.Enabled = false
                end
            end)
        end
    else
        if X.particles.conn then
            X.particles.conn:Disconnect()
            X.particles.conn = nil
        end
        for d in pairs(X.particles.list) do
            pcall(function() d.Enabled = true end)
            X.particles.list[d] = nil
        end
    end
end
function X.setShadows(off)
    if off then
        if X.orig.shadows == nil then X.orig.shadows = Lighting.GlobalShadows end
        Lighting.GlobalShadows = false
    elseif X.orig.shadows ~= nil then
        Lighting.GlobalShadows = X.orig.shadows
        X.orig.shadows = nil
    end
end
function X.joinJob(jobId)
    if type(jobId) ~= "string" or #jobId < 8 then
        notify("Join server", "Paste a full JobId first.", "warn")
        return
    end
    if State.reexec then queueReexec() end
    local ok, err = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, jobId, LocalPlayer) end)
    if not ok then notify("Join server", tostring(err), "err") end
end
X.fps, X.frames, X.frameT = 0, 0, os.clock()
maid:Give(RunService.RenderStepped:Connect(function()
    X.frames = X.frames + 1
    local now = os.clock()
    if now - X.frameT >= 0.5 then
        X.fps = X.frames / (now - X.frameT)
        X.frames, X.frameT = 0, now
    end
end))
function X.pingMs()
    local ok, v = pcall(function() return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue() end)
    if ok and type(v) == "number" then return v end
    return nil
end

function X.cleanup()
    State.spin, State.freeze = false, false
    local hrp0 = getHRP()
    if hrp0 then hrp0.Anchored = false end
    X.setHip(false)
    if X.audioOrig then
        pcall(function() UserSettings():GetService("UserGameSettings").MasterVolume = X.audioOrig end)
        X.audioOrig = nil
    end
    X.setWalkOnWater(false)
    Workspace.Gravity = X.orig.gravity
    LocalPlayer.CameraMaxZoomDistance = X.orig.zoom
    if X.orig.clock ~= nil then Lighting.ClockTime = X.orig.clock end
    X.setNoFog(false)
    X.setShadows(false)
    X.setParticles(false)
    X.setSpectate(false)
    X.labelsPass(X.labels.npc, nil, Theme.Good, false)
    X.labelsPass(X.labels.island, nil, Theme.Accent, false)
    X.labelsPass(X.labels.raid, nil, Theme.Bad, false)
    State.boatESP = false
    X.boatESPTick()
end

-- ============================================================================
-- v1.4 modules: PvP aim, silent aim hook, shop, dealer/berry finders, info helpers
-- ============================================================================
X.pvp = { target = nil, part = nil, aimPos = nil, params = RaycastParams.new(), hit = true, rollT = 0 }

function X.pvpVisible(cam, part, model)
    local params = X.pvp.params
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { LocalPlayer.Character, cam }
    local origin = cam.CFrame.Position
    local result = Workspace:Raycast(origin, part.Position - origin, params)
    return result == nil or result.Instance:IsDescendantOf(model)
end

-- Picks the player (or NPC when enabled) closest to the aim point (mouse on PC, screen centre on mobile) inside the FOV circle.
function X.pvpPickTarget()
    local cam = Workspace.CurrentCamera
    local myHrp = getHRP()
    if not (cam and myHrp) then return nil end
    if State.aimSticky then
        local cur = X.pvp.target
        if cur and cur.Parent then
            local h = cur:FindFirstChildOfClass("Humanoid")
            local p = cur:FindFirstChild(State.aimPart) or cur:FindFirstChild("HumanoidRootPart")
            if h and h.Health > 0 and p and (p.Position - myHrp.Position).Magnitude <= State.aimMaxDist then return cur, p end
        end
    end
    local center = Platform.mobile and (cam.ViewportSize / 2) or UserInputService:GetMouseLocation()
    local best, bestPart, bestD
    local function consider(model)
        local hum = model:FindFirstChildOfClass("Humanoid")
        local part = model:FindFirstChild(State.aimPart) or model:FindFirstChild("HumanoidRootPart")
        if not (hum and part and hum.Health > 0 and isFiniteVec(part.Position)) then return end
        if (part.Position - myHrp.Position).Magnitude > State.aimMaxDist then return end
        local sp, onScreen = cam:WorldToViewportPoint(part.Position)
        if not onScreen then return end
        local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
        if d > State.aimFov then return end
        if State.aimWallCheck and not X.pvpVisible(cam, part, model) then return end
        local score = d
        if State.aimPriority == "Lowest HP" then
            score = hum.Health
        elseif State.aimPriority == "Nearest player" then
            score = (part.Position - myHrp.Position).Magnitude
        end
        if not bestD or score < bestD then best, bestPart, bestD = model, part, score end
    end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character then
            local sameTeam = State.aimTeamCheck and p.Team ~= nil and p.Team == LocalPlayer.Team
            if not sameTeam and not State.aimIgnore[string.lower(p.Name)] then consider(p.Character) end
        end
    end
    if State.aimNPC then
        local folder = Res.Enemies()
        if folder then
            for _, m in ipairs(folder:GetChildren()) do consider(m) end
        end
    end
    return best, bestPart
end

function X.pvpFrame(dt)
    local pvp = X.pvp
    if UI.fovCircle then
        UI.fovCircle.Visible = State.showFov
        if State.showFov then
            if Platform.mobile then
                UI.fovCircle.Position = UDim2.fromScale(0.5, 0.5)
            else
                local m = UserInputService:GetMouseLocation()
                UI.fovCircle.Position = UDim2.fromOffset(m.X, m.Y)
            end
        end
    end
    if not (State.aimLock or State.silentAim) then
        pvp.target, pvp.part, pvp.aimPos = nil, nil, nil
        HookState.silent = false
        if X.pvpHL then X.pvpHL.Enabled = false end
        return
    end
    local model, part = X.pvpPickTarget()
    pvp.target, pvp.part = model, part
    if State.aimHighlight and model then
        if not (X.pvpHL and X.pvpHL.Parent) then
            X.pvpHL = new("Highlight", {
                FillColor = Theme.Bad, OutlineColor = Theme.Bad, FillTransparency = 0.6,
                DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, Parent = espFolder,
            })
        end
        X.pvpHL.Adornee = model
        X.pvpHL.Enabled = true
    elseif X.pvpHL then
        X.pvpHL.Enabled = false
    end
    if part then
        pvp.aimPos = part.Position + part.AssemblyLinearVelocity * State.aimPredict
    else
        pvp.aimPos = nil
    end
    local now = os.clock()
    if now - pvp.rollT > 0.25 then
        pvp.rollT = now
        pvp.hit = math.random(1, 100) <= State.silentChance
    end
    HookState.silentPart, HookState.silentPos = part, pvp.aimPos
    HookState.silent = State.silentAim and part ~= nil and pvp.hit and X.silentWay() == "hook"
    if State.aimLock and part and pvp.aimPos then
        local hold = true
        if State.aimHoldRMB and not Platform.mobile then
            hold = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
        end
        local cam = Workspace.CurrentCamera
        if hold and cam then
            -- the slider is tuned per 60 fps frame; scaled by the real frame time it feels the same at 30 or 120 fps
            local base = clampNum(1 - State.aimSmooth, 0.02, 1)
            local alpha = 1 - (1 - base) ^ (clampNum(dt or 1 / 60, 0, 0.1) * 60)
            cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(cam.CFrame.Position, pvp.aimPos), alpha)
        end
    end
end
maid:Give(RunService.RenderStepped:Connect(function(dt)
    local ok, err = pcall(X.pvpFrame, dt)
    if not ok and os.clock() - (X.pvpErrT or 0) > 5 then
        X.pvpErrT = os.clock()
        Log.add("err", "pvp frame: " .. tostring(err))
    end
end))

-- Silent aim: the game's own scripts read Mouse.Hit / Mouse.Target; we answer with the locked target instead.
function X.installIndexHook()
    if HookState.indexInstalled then return true end
    if not Cap.hook then return false end
    local wrap = (type(newcclosure) == "function") and newcclosure or function(f) return f end
    local old
    local ok, err = pcall(function()
        old = hookmetamethod(game, "__index", wrap(function(self, key)
            if HookState.silent and self == HookState.mouse and (key == "Hit" or key == "Target") then
                if not (Cap.checkcaller and checkcaller()) then
                    local part, pos = HookState.silentPart, HookState.silentPos
                    if part and part.Parent and pos then
                        if key == "Hit" then return CFrame.new(pos) end
                        return part
                    end
                end
            end
            return old(self, key)
        end))
    end)
    if not ok then
        Log.add("err", "index hook: " .. tostring(err))
        return false
    end
    HookState.indexInstalled = true
    return true
end

-- 9.2h silent aim, part 2. Blox Fruits skills do not take their aim from Mouse.Hit: the held tool's RemoteEvent gets
-- the aim point as its first argument (vihieufarm's skill-aim hook rewrites that argument, its PvP silent aim the first
-- Vector3 of any call) and guns send Modules.Net "RE/ShootGunEvent":FireServer(pos, {parts}) (vihieufarm's gun farm).
-- Recalled from those scripts, unverified on a live build. With a hook those calls are sent at the locked target;
-- without one (Solara) the camera and the mouse turn to the target while a skill key or the mouse button is down.
X.silent = { skills = 0, guns = 0, wide = 0, turns = 0, lastT = 0, last = "nothing yet" }
-- Called from inside the namecall hook: property reads only, a method call on an Instance would come back through it.
function X.pvpAimArgs(self, method, args)
    if typeof(self) ~= "Instance" then return false end
    local cls = self.ClassName
    if cls ~= "RemoteEvent" and cls ~= "RemoteFunction" and cls ~= "UnreliableRemoteEvent" then return false end
    local part, pos = HookState.silentPart, HookState.silentPos
    if not (part and pos and part.Parent) then return false end
    local S, name = X.silent, self.Name
    if name == "RE/ShootGunEvent" then
        if not State.silentGuns or typeof(args[1]) ~= "Vector3" then return false end
        args[1] = pos
        if type(args[2]) == "table" then args[2] = { part } end
        S.guns, S.lastT, S.last = S.guns + 1, os.clock(), "gun shot"
        return true
    end
    local char, tool = LocalPlayer.Character, nil
    local p = self.Parent
    for _ = 1, 3 do
        if not p or p == char then break end
        if p.ClassName == "Tool" then
            if p.Parent == char then tool = p end
            break
        end
        p = p.Parent
    end
    if tool or name == "RemoteEvent" then
        local i = (args[1] == "TAP") and 2 or 1
        local v = args[i]
        if typeof(v) == "Vector3" then
            args[i] = pos
        elseif typeof(v) == "CFrame" then
            args[i] = CFrame.new(pos)
        else
            return false
        end
        S.skills, S.lastT, S.last = S.skills + 1, os.clock(), (tool and (tool.Name .. " skill") or "RemoteEvent call")
        return true
    end
    if State.silentWide and typeof(args[1]) == "Vector3" then
        args[1] = pos
        S.wide, S.lastT, S.last = S.wide + 1, os.clock(), name .. " (wide)"
        return true
    end
    return false
end
-- Installed once per executor session and steered through HookState, so a hub run again uses the hook installed first.
HookState.pvpArgs = X.pvpAimArgs
function X.installPvpHook()
    if HookState.pvpInstalled then return true end
    if not Cap.hook then return false end
    local wrap = (type(newcclosure) == "function") and newcclosure or function(f) return f end
    local cc = Cap.checkcaller
    local old
    local ok, err = pcall(function()
        old = hookmetamethod(game, "__namecall", wrap(function(self, ...)
            if HookState.silent and HookState.pvpArgs then
                local method = getnamecallmethod()
                if (method == "FireServer" or method == "InvokeServer") and not (cc and checkcaller()) then
                    local args = table.pack(...)
                    local okA, changed = pcall(HookState.pvpArgs, self, method, args)
                    if okA and changed then return old(self, table.unpack(args, 1, args.n)) end
                end
            end
            return old(self, ...)
        end))
    end)
    if not ok or type(old) ~= "function" then
        Log.add("err", "silent aim hook: " .. tostring(err or "hookmetamethod returned no original"))
        return false
    end
    HookState.pvpInstalled = true
    return true
end

-- "hook": the calls are redirected. "camera": the no-hook fallback. "none": Hook picked on an executor without one.
function X.silentWay()
    if State.silentMode == "Camera on press" then return "camera" end
    if State.silentMode == "Hook" then return Cap.hook and "hook" or "none" end
    return Cap.hook and "hook" or "camera"
end
function X.silentNotice()
    local way = X.silentWay()
    if way == "hook" then
        return "Hook way: your skills' aim point and gun shots are sent at the locked target, and Mouse.Hit answers with it."
    elseif way == "camera" then
        local t = "Camera fallback" .. (Cap.hook and "" or " (this executor has no hookmetamethod)") ..
            ": while you hold Z, X, C, V, F or the mouse button with a target locked, the camera"
        if X.vim or type(mousemoveabs) == "function" then t = t .. " and the mouse turn to it" else t = t .. " turns to it (this executor cannot move the mouse)" end
        t = t .. ", then go back. Not true silent aim."
        if Platform.mobile then t = t .. " It reacts to a keyboard and a mouse only: on touch use Aim lock (camera)." end
        return t
    end
    return "This executor has no hookmetamethod, so the Hook way cannot run. Pick Auto or Camera on press."
end

-- Camera fallback. The game reads the aim when it fires, which can be on the press, during the hold or on the
-- release, so the camera stays on the target while the key is down and State.silentLinger seconds after.
X.assist = { keys = {}, untilT = 0, on = false, look = nil, mouse = nil, moved = nil, how = nil }
X.assistKeys = { [Enum.KeyCode.Z] = true, [Enum.KeyCode.X] = true, [Enum.KeyCode.C] = true, [Enum.KeyCode.V] = true, [Enum.KeyCode.F] = true }
function X.assistActive() return State.silentAim and not State.unloaded and X.silentWay() == "camera" end
function X.assistMouse(x, y)
    if X.vim and pcall(function() X.vim:SendMouseMoveEvent(x, y, game) end) then
        X.assist.how = "VirtualInputManager"
        return true
    end
    if type(mousemoveabs) == "function" and pcall(mousemoveabs, x, y) then
        X.assist.how = "mousemoveabs"
        return true
    end
    X.assist.how = "none"
    return false
end
-- Point the camera and the mouse at the locked target. False when there is no valid target right now.
function X.assistAim()
    local pv, A = X.pvp, X.assist
    local cam = Workspace.CurrentCamera
    local part, pos = pv.part, pv.aimPos
    if not (cam and part and part.Parent and pos and isFiniteVec(pos)) then return false end
    local hum = pv.target and pv.target:FindFirstChildOfClass("Humanoid")
    if not (hum and hum.Health > 0) then return false end
    if not A.on then
        A.on, A.look = true, cam.CFrame.LookVector
        local okM, m = pcall(function() return UserInputService:GetMouseLocation() end)
        A.mouse = okM and m or nil
        X.silent.turns = X.silent.turns + 1
    end
    local at = cam.CFrame.Position
    if (pos - at).Magnitude < 0.5 then return false end
    cam.CFrame = CFrame.lookAt(at, pos)
    local sp, onScreen = cam:WorldToViewportPoint(pos)
    if onScreen then A.moved = X.assistMouse(sp.X, sp.Y) or A.moved end
    X.silent.lastT, X.silent.last = os.clock(), "camera turn to " .. pv.target.Name
    return true
end
-- Hand the camera back: same position, the look direction from before the turn (aim lock keeps the camera).
function X.assistHandBack()
    local A = X.assist
    if not A.on then return end
    A.on = false
    local cam = Workspace.CurrentCamera
    if cam and A.look and not State.aimLock then
        local at = cam.CFrame.Position
        cam.CFrame = CFrame.lookAt(at, at + A.look)
    end
    if A.moved and A.mouse then X.assistMouse(A.mouse.X, A.mouse.Y) end
    A.look, A.mouse, A.moved = nil, nil, nil
end
function X.assistRelease()
    X.assist.keys, X.assist.untilT = {}, 0
    X.assistHandBack()
end
function X.assistStep()
    local A = X.assist
    if not A.on and next(A.keys) == nil then return end
    if not X.assistActive() then X.assistRelease() return end
    if next(A.keys) ~= nil or os.clock() < A.untilT then
        if not X.assistAim() then X.assistHandBack() end -- target gone: give the camera back at once
    else
        X.assistHandBack()
    end
end
function X.assistKeyOf(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then return "M1" end
    if input.UserInputType == Enum.UserInputType.Keyboard and X.assistKeys[input.KeyCode] then return input.KeyCode end
    return nil
end
function X.assistBegan(input, processed)
    if not X.assistActive() then return end
    local key = X.assistKeyOf(input)
    if not key then return end
    if key == "M1" and processed then return end -- a click on a button, the hub window included
    if key ~= "M1" and UserInputService:GetFocusedTextBox() then return end -- typing in chat
    if math.random(1, 100) > State.silentChance then return end -- hit chance, rolled per press
    X.assist.keys[key] = true
    X.assistAim()
end
function X.assistEnded(input)
    local key = X.assistKeyOf(input)
    local A = X.assist
    if key and A.keys[key] then
        A.keys[key] = nil
        A.untilT = math.max(A.untilT, os.clock() + State.silentLinger)
    end
end
maid:Give(UserInputService.InputBegan:Connect(function(input, processed)
    local ok, err = pcall(X.assistBegan, input, processed)
    if not ok then Log.add("err", "silent aim fallback: " .. tostring(err)) end
end))
maid:Give(UserInputService.InputEnded:Connect(function(input) pcall(X.assistEnded, input) end))
maid:Give(UserInputService.WindowFocusReleased:Connect(function() pcall(X.assistRelease) end))
maid:Give(RunService.RenderStepped:Connect(function()
    local ok, err = pcall(X.assistStep)
    if not ok and os.clock() - (X.assistErrT or 0) > 5 then
        X.assistErrT = os.clock()
        Log.add("err", "silent aim fallback: " .. tostring(err))
    end
end))
function X.silentStatus()
    if not State.silentAim then return "Silent aim: off | this executor gets the " .. (Cap.hook and "hook way" or "camera fallback") end
    local way, S, pv = X.silentWay(), X.silent, X.pvp
    local tgt = pv.target and pv.part and ("target " .. pv.target.Name) or "no target in the circle"
    if way == "hook" then
        return string.format("Silent aim: hook way%s | skills %d, gun shots %d%s | %s | last: %s",
            HookState.pvpInstalled and "" or " (hook NOT installed)", S.skills, S.guns, State.silentWide and (", wide " .. S.wide) or "", tgt, S.last)
    elseif way == "camera" then
        return string.format("Silent aim: camera fallback | turns %d | mouse: %s | %s | last: %s", S.turns,
            X.assist.how or ((X.vim or type(mousemoveabs) == "function") and "ready" or "cannot move"), tgt, S.last)
    end
    return "Silent aim: Hook picked, but this executor has no hook"
end

X.selfTest = X.selfTest or {}
X.selfTest["pvp"] = function(report, opts)
    local way = X.silentWay()
    report("info", "silent aim on this executor: " .. (Cap.hook and "hook way" or "camera fallback") .. " | picked: " .. tostring(State.silentMode) .. " -> " .. way)
    report("info", string.format("hooks: hookmetamethod %s, Mouse.Hit hook %s, call redirect %s | mouse: VirtualInputManager %s, mousemoveabs %s",
        Cap.hook and "yes" or "no", HookState.indexInstalled and "installed" or "not installed", HookState.pvpInstalled and "installed" or "not installed",
        X.vim and "yes" or "no", type(mousemoveabs) == "function" and "yes" or "no"))
    if way == "none" then report("fail", "Silent aim way is Hook but this executor has no hookmetamethod") end
    if State.silentAim and way == "hook" and not HookState.pvpInstalled then report("fail", "silent aim is on but the call redirect hook is not installed") end
    -- the redirect itself, on remotes that are never fired
    local hrp = getHRP()
    if hrp then
        local sPart, sPos = HookState.silentPart, HookState.silentPos
        local okT, errT = pcall(function()
            HookState.silentPart, HookState.silentPos = hrp, hrp.Position + Vector3.new(0, 0, -50)
            local want = HookState.silentPos
            local re = Instance.new("RemoteEvent")
            re.Name = "RemoteEvent"
            local a1 = table.pack(Vector3.new(1, 2, 3), "x")
            local a2 = table.pack("TAP", Vector3.new(1, 2, 3))
            local a3 = table.pack(true)
            local r1, r2, r3 = X.pvpAimArgs(re, "FireServer", a1), X.pvpAimArgs(re, "FireServer", a2), X.pvpAimArgs(re, "FireServer", a3)
            report((r1 and a1[1] == want and a1[2] == "x") and "pass" or "fail", "skill call: the aim point becomes the target's")
            report((r2 and a2[2] == want) and "pass" or "fail", "\"TAP\" call: the second argument becomes the target's")
            report((not r3 and a3[1] == true) and "pass" or "fail", "calls without a position are left alone")
            re.Name = "RE/ShootGunEvent"
            local g = table.pack(Vector3.new(1, 2, 3), {})
            local rg = X.pvpAimArgs(re, "FireServer", g)
            if State.silentGuns then
                report((rg and g[1] == want and type(g[2]) == "table" and g[2][1] == hrp) and "pass" or "fail", "gun shot: position and hit list become the target's")
            else
                report(not rg and "pass" or "fail", "gun shots are left alone (gun option off)")
            end
            re:Destroy()
        end)
        HookState.silentPart, HookState.silentPos = sPart, sPos
        if not okT then report("fail", "redirect test raised: " .. tostring(errT)) end
    else
        report("warn", "no character: redirect test skipped")
    end
    local m, part = X.pvpPickTarget()
    if m and part then
        report("info", string.format("target in the circle now: %s, %.0f studs", m.Name, hrp and (part.Position - hrp.Position).Magnitude or 0))
    else
        report("info", "no player inside the FOV circle right now (radius " .. tostring(State.aimFov) .. " px, wall check " .. (State.aimWallCheck and "on" or "off") .. ")")
    end
    if opts and opts.live then
        -- camera fallback dry run: turn to a point 60 studs to the right, then hand the camera back
        local cam = Workspace.CurrentCamera
        if cam and not X.assist.on then
            local before = cam.CFrame.LookVector
            local spot = cam.CFrame.Position + cam.CFrame.RightVector * 60 + cam.CFrame.LookVector * 20
            local sv = { X.pvp.part, X.pvp.aimPos, X.pvp.target }
            local fake = Instance.new("Part")
            local okL, errL = pcall(function()
                local mdl = Instance.new("Model")
                local hum = Instance.new("Humanoid")
                hum.Parent = mdl
                fake.Position = spot
                fake.Parent = mdl
                X.pvp.part, X.pvp.aimPos, X.pvp.target = fake, spot, mdl
                local aimed = X.assistAim()
                local look = cam.CFrame.LookVector
                local toSpot = (spot - cam.CFrame.Position).Unit
                report((aimed and look:Dot(toSpot) > 0.999) and "pass" or "fail", "camera fallback: the camera turns to the target")
                X.assistHandBack()
                report(cam.CFrame.LookVector:Dot(before) > 0.999 and "pass" or "fail", "camera fallback: the camera is handed back")
                mdl:Destroy()
            end)
            X.pvp.part, X.pvp.aimPos, X.pvp.target = sv[1], sv[2], sv[3]
            if not okL then report("fail", "camera fallback test raised: " .. tostring(errL)) end
        end
    end
end

function X.nearestPlayerRoot()
    local hrp = getHRP()
    if not hrp then return nil end
    local best, bestD
    for _, p in ipairs(Players:GetPlayers()) do
        local r = p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
        if r then
            local d = (r.Position - hrp.Position).Magnitude
            if not bestD or d < bestD then best, bestD = r, d end
        end
    end
    return best
end
function X.orbitTick()
    if farmActive() then return end
    local best = X.nearestPlayerRoot()
    X.orbitPart = best
    if not best then
        clearGoal("orbit")
        return
    end
    if not State.goal or State.goal.key ~= "orbit" then
        setGoal("orbit", function()
            local part = X.orbitPart
            if not (part and part.Parent) then return nil end
            local a = os.clock() * State.orbitSpeed
            local c = part.Position
            local pos = c + Vector3.new(math.cos(a) * State.orbitRadius, 4, math.sin(a) * State.orbitRadius)
            return CFrame.lookAt(pos, c)
        end, 1e5, false)
    end
end
function X.setOrbit(on)
    State.orbit = on
    if on then
        startLoop("orbit", 0.2, X.orbitTick)
    else
        stopLoop("orbit")
        clearGoal("orbit")
    end
end

-- Finding NPCs by name pattern (Workspace.NPCs first, then direct children of Workspace)
function X.findNPCs(pattern)
    local out, seen = {}, {}
    local function consider(c)
        if not seen[c] and (c:IsA("Model") or c:IsA("BasePart")) and string.find(string.lower(c.Name), pattern, 1, true) then
            local part = seaPart(c)
            if part and isFiniteVec(part.Position) then
                seen[c] = true
                out[#out + 1] = { inst = c, part = part, name = c.Name }
            end
        end
    end
    local npcs = Res.NPCs()
    if npcs then
        for _, c in ipairs(npcs:GetChildren()) do consider(c) end
    end
    for _, c in ipairs(Workspace:GetChildren()) do consider(c) end
    return out
end
function X.nearestItem(list)
    local hrp = getHRP()
    if not hrp then return nil end
    local best, bestD
    for _, it in ipairs(list) do
        local d = (it.part.Position - hrp.Position).Magnitude
        if not bestD or d < bestD then best, bestD = it, d end
    end
    return best
end
-- Berry bushes: CollectionService tag "BerryBush" (recalled). A bush counts as ripe when it has attributes (guess).
function X.findBerries()
    local out, seen = {}, {}
    local function add(inst, requireAttrs)
        if seen[inst] then return end
        local part = seaPart(inst)
        if not (part and isFiniteVec(part.Position)) then return end
        local names, n = {}, 0
        for k, v in pairs(inst:GetAttributes()) do
            n = n + 1
            if n <= 3 then names[#names + 1] = (type(v) == "string") and v or tostring(k) end
        end
        if requireAttrs and n == 0 then return end
        seen[inst] = true
        out[#out + 1] = { inst = inst, part = part, name = "Berry" .. (n > 0 and (": " .. table.concat(names, ", ")) or "") }
    end
    local ok, tagged = pcall(function() return game:GetService("CollectionService"):GetTagged("BerryBush") end)
    if ok then
        for _, b in ipairs(tagged) do add(b, State.berryOnlyRipe) end
    end
    for _, c in ipairs(Workspace:GetChildren()) do
        if (c:IsA("Model") or c:IsA("BasePart")) and string.find(string.lower(c.Name), "berry", 1, true) then add(c, false) end
    end
    return out
end

X.found = { lsd = { esp = {}, known = {} }, barista = { esp = {}, known = {} }, berry = { esp = {}, known = {} }, primed = false }
function X.finderPass(key, on, show, notifyOn, list, color, title)
    local store = X.found[key]
    local present = {}
    local hrp = getHRP()
    if on then
        for _, item in ipairs(list) do
            present[item.inst] = true
            if not store.known[item.inst] then
                store.known[item.inst] = true
                if X.found.primed and notifyOn then notify(title, item.name .. " is in the server.", "ok") end
            end
            if show then
                local e = store.esp[item.inst]
                if not e then
                    e = newESPEntry(item.part, item.part, color)
                    store.esp[item.inst] = e
                end
                local d = hrp and (item.part.Position - hrp.Position).Magnitude or 0
                e.lbl.Text = string.format("%s\n%.0fm", item.name, d)
            end
        end
    end
    for inst, e in pairs(store.esp) do
        if not present[inst] or not show then
            destroyESPEntry(e)
            store.esp[inst] = nil
        end
    end
    for inst in pairs(store.known) do
        if not present[inst] then store.known[inst] = nil end
    end
end
function X.finderTick()
    local lsdOn = State.lsdESP or State.lsdNotify
    X.finderPass("lsd", lsdOn, State.lsdESP, State.lsdNotify, lsdOn and X.findNPCs("legendary sword dealer") or {}, Theme.Accent, "Legendary Sword Dealer")
    X.finderPass("barista", State.baristaESP, State.baristaESP, false, State.baristaESP and X.findNPCs("barista") or {}, Theme.Good, "Barista Cousin")
    X.finderPass("berry", State.berryESP, State.berryESP, false, State.berryESP and X.findBerries() or {}, Theme.Bad, "Berry")
    X.found.primed = true
end
function X.refreshFinderLoop()
    if State.lsdESP or State.lsdNotify or State.baristaESP or State.berryESP then
        X.found.primed = false
        startLoop("finders", 1.5, X.finderTick)
    else
        stopLoop("finders")
        X.finderTick()
    end
end
function X.berryCollectTick()
    if farmActive() or State.goal then return end
    local best = X.nearestItem(X.findBerries())
    if not best then return end
    setGoal("berry", function()
        if best.inst.Parent and best.part.Parent then return CFrame.new(best.part.Position + Vector3.new(0, 3, 0)) end
        return nil
    end, State.speed, true, function()
        local prompt = best.inst:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt and type(fireproximityprompt) == "function" then pcall(fireproximityprompt, prompt) end
        local hrp = getHRP()
        if Cap.touch and hrp and best.part.Parent then
            pcall(function()
                firetouchinterest(hrp, best.part, 0)
                firetouchinterest(hrp, best.part, 1)
            end)
        end
    end)
end
function X.goToItem(item, label)
    if not item then
        notify(label, "Not found in this server (names and locations are recalled, unverified).", "err")
        return
    end
    travelTo(CFrame.new(item.part.Position + Vector3.new(0, 3, 6)))
end

-- Shop
function X.sortedKeys(t)
    local out = {}
    for k in pairs(t) do out[#out + 1] = k end
    table.sort(out)
    return out
end
function X.buy(entry, label)
    if not entry then
        notify("Shop", "Pick an item first.", "warn")
        return
    end
    if not X.confirm(label) then return end
    local ok, res = invokeCommF(table.unpack(entry))
    Log.add("cmd", "Buy " .. label .. " -> " .. tostring(ok) .. " / " .. tostring(res))
    X.buyLog[#X.buyLog + 1] = os.date("%H:%M:%S") .. " " .. label .. " -> " .. tostring(ok)
    notify("Shop", label .. (ok and ": request sent, result in Console." or (": " .. tostring(res))), (not ok) and "err" or nil)
end
function X.openShop(kind)
    local cfg = Config.Shop[kind]
    if cfg.cmd then
        local ok, res = invokeCommF(table.unpack(cfg.cmd))
        Log.add("cmd", kind .. " shop command -> " .. tostring(ok) .. " / " .. tostring(res))
    end
    if cfg.gui then
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        local main = pg and pg:FindFirstChild("Main")
        local g = main and main:FindFirstChild(cfg.gui)
        if g and g:IsA("GuiObject") then
            g.Visible = true
            notify("Shop", kind .. " shop opened.", "ok")
            return
        end
    end
    local dealer = X.nearestItem(X.findNPCs(cfg.npc))
    if not dealer then
        notify("Shop", kind .. " shop GUI and dealer NPC were not found. Open it by hand with the Remote logger on to learn the path.", "err")
        return
    end
    travelTo(CFrame.new(dealer.part.Position + Vector3.new(0, 3, 6)), function()
        local prompt = dealer.inst:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt and type(fireproximityprompt) == "function" then
            pcall(fireproximityprompt, prompt)
        else
            notify("Shop", "Walk up to " .. dealer.name .. " and use its button.")
        end
    end)
end

-- Info helpers
function X.stringValue(parent, name)
    local inst = parent and parent:FindFirstChild(name)
    if not inst then return nil end
    local ok, v = pcall(function() return inst.Value end)
    if ok and type(v) == "string" then return v end
    return nil
end
function X.toolNames(wtype)
    local names = {}
    for _, t in ipairs(toolsOfType(wtype)) do names[#names + 1] = t.Name end
    if #names == 0 then return "none" end
    return table.concat(names, ", ")
end
function X.waterPlane()
    local map = Res.Map()
    local p = map and map:FindFirstChild("WaterBase-Plane", true)
    if p and p:IsA("BasePart") then return p end
    return nil
end

-- A local, invisible moving platform gives the character a solid surface
-- at the map's water-plane height, instead of relying only on the plane's
-- collision flag (which is often disabled or the wrong map instance).
X.waterPlatform = nil
function X.setWalkOnWater(enabled)
    local plane = X.waterPlane()
    if not enabled then
        stopLoop("walkwater")
        if X.waterPlatform then X.waterPlatform:Destroy(); X.waterPlatform = nil end
        if X.waterOrig ~= nil and plane then pcall(function() plane.CanCollide = X.waterOrig end) end
        X.waterOrig = nil
        return
    end
    if not plane then
        notify("Walk on water", "Couldn't find a BasePart named WaterBase-Plane under the map.", "err")
        return false
    end
    if X.waterOrig == nil then X.waterOrig = plane.CanCollide end
    pcall(function() plane.CanCollide = true end)
    if X.waterPlatform then X.waterPlatform:Destroy() end
    local platform = Instance.new("Part")
    platform.Name = "BFHub_WaterWalkSurface"
    platform.Size = Vector3.new(18, 1, 18)
    platform.Transparency = 1
    platform.Anchored = true
    platform.CanCollide = true
    platform.CanTouch = false
    platform.CanQuery = false
    platform.CastShadow = false
    platform.Parent = Workspace
    X.waterPlatform = platform
    local waterY = plane.Position.Y + plane.Size.Y * 0.5 + 0.55
    startLoop("walkwater", 0.03, function()
        local hrp = getHRP()
        if not (platform.Parent and plane.Parent and hrp) then return end
        platform.CFrame = CFrame.new(hrp.Position.X, waterY, hrp.Position.Z)
    end)
    return true
end

-- ============================================================================
-- v1.5 modules
-- ============================================================================
X.startClock = os.clock()
function X.ping()
    pcall(function()
        local snd = Instance.new("Sound")
        snd.SoundId = "rbxasset://sounds/electronicpingshort.wav"
        snd.Volume = 1
        snd.Parent = game:GetService("SoundService")
        snd:Play()
        task.delay(3, function() snd:Destroy() end)
    end)
end
maid:Give(RunService.Heartbeat:Connect(function(dt)
    if State.spin and not State.goal then
        local hrp = getHRP()
        if hrp then hrp.CFrame = hrp.CFrame * CFrame.Angles(0, math.rad(State.spinSpeed) * dt, 0) end
    end
end))
function X.antiRagdollTick()
    local hum = getHum()
    if not hum or State.fly then return end
    local st = hum:GetState()
    if st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.FallingDown or st == Enum.HumanoidStateType.PlatformStanding then
        hum:ChangeState(Enum.HumanoidStateType.GettingUp)
    end
end
function X.setHip(on)
    local hum = getHum()
    if on then
        if hum and X.orig.hip == nil then X.orig.hip = hum.HipHeight end
        startLoop("hip", 0.5, function()
            local h = getHum()
            if h then h.HipHeight = State.hipHeight end
        end)
    else
        stopLoop("hip")
        if hum and X.orig.hip ~= nil then hum.HipHeight = X.orig.hip end
        X.orig.hip = nil
    end
end
X.lastAlive, X.deathLogged = nil, false
function X.deathTick()
    local hum, hrp = getHum(), getHRP()
    if not (hum and hrp) then return end
    if hum.Health > 0 then
        X.lastAlive = hrp.Position
        X.deathLogged = false
    elseif not X.deathLogged and X.lastAlive then
        X.deathLogged = true
        X.addSpot("Death", X.lastAlive)
    end
end
function X.tourTick()
    if farmActive() or State.goal then return end
    local names = listIslands()
    if #names == 0 then return end
    X.tourIdx = (X.tourIdx or 0) % #names + 1
    local cf = pivotOf(Res.Map(), names[X.tourIdx])
    if cf then X.travelIsland(CFrame.new(cf.Position + Vector3.new(0, State.islandHeight, 0))) end
end
function X.refreshTour()
    if State.islandTour then startLoop("tour", State.tourDelay, X.tourTick) else stopLoop("tour") end
end
function X.boatHoldTick()
    local hum = getHum()
    local seat = hum and hum.SeatPart
    if not seat or State.autoDrive or State.seaAuto then return end
    local root = seat.AssemblyRootPart or seat
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
end
function X.confirm(label)
    if not State.confirmBuy then return true end
    local now = os.clock()
    if X.pending and X.pending.label == label and now - X.pending.t < 5 then
        X.pending = nil
        return true
    end
    X.pending = { label = label, t = now }
    notify("Confirm purchase", "Press again within 5 seconds to buy: " .. label)
    return false
end
function X.buyBatch(group, label)
    if not X.confirm(label) then return end
    task.spawn(function()
        for _, name in ipairs(X.sortedKeys(group)) do
            if State.unloaded then return end
            local ok, res = invokeCommF(table.unpack(group[name]))
            Log.add("cmd", "Buy " .. name .. " -> " .. tostring(ok) .. " / " .. tostring(res))
            task.wait(State.buyDelay)
        end
        notify("Shop", label .. ": all requests sent, results in Console.", "ok")
    end)
end
function X.buyRandomFruits(n)
    if not X.confirm("random fruit x" .. n) then return end
    task.spawn(function()
        for _ = 1, n do
            if State.unloaded then return end
            X.buyTick()
            task.wait(State.buyDelay)
        end
    end)
end

-- ============================================================================
-- Fast attack. Ways to hit, tried until one of them visibly lowers enemy HP:
--   replay     : the game's own hit call, copied live from your real hits
--   net        : the RegisterAttack / RegisterHit remotes (recalled names and arguments, unverified)
--   controller : the game's own combat controller (recalled) with its cooldown cleared
--   swing      : only the normal weapon swing
-- Each way is tried for a second and its damage per second is measured. The strongest is kept and then made faster step
-- by step until the damage drops. If the game starts ignoring hits it slows down one step at once, then speeds up again.
-- ============================================================================
X.fast = { hit = nil, pre = nil, recentPre = nil, ctrl = nil, ctrlT = 0, lastReal = 0, last = 0, method = "none",
    stand = 1, speed = 5, phase = "find", plan = {}, round = {}, best = nil, goodT = 0, trialT = 0, trialTime = 0, trialDmg = 0, stepT = 0, idle = 0,
    hurtT = -1e9, seenHP = setmetatable({}, { __mode = "k" }), sentT = setmetatable({}, { __mode = "k" }), byDist = {}, sent = {}, hits = 0 }
-- where to stand: height above the mob (never more than your own setting), and how far extra targets may be
X.stands = {
    { reach = 60 },
    { reach = 60, stand = 16 },
    { reach = 60, stand = 8 },
    { reach = 25, stand = 5 },
    { reach = 12, stand = 4, side = true },
}
-- how fast to hit, slow to fast: seconds between hit calls (0 = every frame) and calls per frame
X.speeds = {
    { pace = 0.5 }, { pace = 0.35 }, { pace = 0.25 }, { pace = 0.17 }, { pace = 0.12 }, { pace = 0.08 }, { pace = 0.05 }, { pace = 0 }, { pace = 0, calls = 3 },
}
X.speeds[10] = { pace = 0, calls = 6 }
X.speedNames = { "2/s", "3/s", "4/s", "6/s", "8/s", "12/s", "20/s", "every frame", "3x every frame", "6x every frame" }
-- the names before 8.0 stay, so saved settings still mean the same speed
X.speedModes = { ["Normal"] = 5, ["Fast"] = 7, ["Super fast"] = 8, ["God mode"] = 10, ["Every frame"] = 8, ["Max (3x every frame)"] = 9 }
X.hitSpeedNames = { "Auto (fastest that counts)", "Normal", "Fast", "Super fast", "God mode" }
function X.hitSpeedHelp(v)
    local help = {
        ["Normal"] = "Normal: 8 hits a second",
        ["Fast"] = "Fast: up to 20 hits a second",
        ["Super fast"] = "Super fast: up to a hit every frame (about 60 a second)",
        ["God mode"] = "God mode: the storm hit plus vihieufarm's other two hit loops on one beat (Farm > God mode hits per second); slows down by itself when the server stops counting",
    }
    return help[v] or "Auto: tries faster until the damage stops going up, keeps the fastest that counts"
end
X.startSpeed = 5
X.spawned = setmetatable({}, { __mode = "k" }) -- enemies that came out of gifts and chimneys
-- how far above the mob stand i is (without dodging)
function X.standDist(i)
    local c = X.stands[i] or X.stands[1]
    return math.min(State.height, c.stand or State.height)
end
function X.standoff()
    local c = X.stands[X.fast.stand]
    local height = math.min(State.height, c.stand or State.height)
    if c.stand then return height, c.side end
    -- highest stand: still in hit range, so losing HP only means going up a little and hitting on
    return math.min(height + X.guard.lift + (X.guard.dodge and 10 or 0), math.max(height, 45)), false
end
-- Keeps a weak character alive while fighting. Mobs that can reach you interrupt your hits and kill you, and every
-- death costs the flight back. Dodge = a bit higher and hit on; flee = out of reach until the HP is back.
-- When even that is not enough, fewer mobs are pulled together (pullMax), and it goes up again after quiet minutes.
X.guard = { lift = 0, dodge = false, flee = false, fleeT = 0, noFlee = 0, saved = 0, pullMax = 30, pullT = 0 }
function X.tooMany()
    local g = X.guard
    g.pullMax, g.pullT = math.floor(math.min(g.pullMax, Farm.pullN or 0) / 2), os.clock()
end
function X.guardStep()
    local g, hum, now = X.guard, getHum(), os.clock()
    if not hum or hum.Health <= 0 then
        if hum and g.hum ~= hum then
            g.hum = hum -- this character died: count it once
            if not X.tpr.recent() then X.tooMany() end -- a teleport-and-reset death is not the mobs' doing
        end
        g.dodge, g.flee = false, false
        return
    end
    if g.pullMax < 30 and now - g.pullT > 60 then g.pullMax, g.pullT = math.max(g.pullMax * 2, 1), now end
    local pct = hum.Health / math.max(hum.MaxHealth, 1) * 100
    if not State.autoDodge then
        g.dodge, g.flee = false, false
        return
    end
    if not g.dodge and pct < 65 then
        g.dodge = true
        if now - (g.dodgeT or -1e9) < 90 then g.lift = math.min(g.lift + 5, 15) end -- again so soon: this height is too low
        g.dodgeT = now
    elseif g.dodge and pct > 90 then
        g.dodge = false
    end
    -- standing close (stand 2 and up) there is no higher place to hit from, so leave earlier
    if not g.flee and pct < 35 and now - g.fleeT > 5 and now > g.noFlee then
        g.flee, g.fleeT, g.fleePct, g.saved = true, now, pct, g.saved + 1
        X.tooMany()
    elseif g.flee then
        local t = now - g.fleeT
        if pct > 75 or t > 20 then
            g.flee, g.fleeT = false, now
        elseif t > 3 and (75 - pct) / math.max((pct - g.fleePct) / t, 0.01) > 10 then
            -- HP comes back too slowly: dying and coming back costs less time than waiting here
            g.flee, g.fleeT, g.noFlee = false, now, now + 60
        end
    end
end

function X.deepCopy(v, depth)
    depth = depth or 0
    if type(v) ~= "table" or depth > 4 then return v end
    local out = {}
    for k, val in pairs(v) do out[k] = X.deepCopy(val, depth + 1) end
    return out
end
-- Copies call arguments, replacing every reference to an enemy by a slot { [SLOT] = which enemy, part = part name }.
-- The original is destroyed when it dies, so a direct reference would keep hitting a dead object.
-- A list with one entry per enemy becomes { [EACH] = entry, from = first enemy }, so it can be refilled with any number.
X.SLOT, X.EACH = {}, {}
function X.template(v, slotOf, depth)
    if typeof(v) == "Instance" then
        local idx, part = slotOf(v)
        return idx and { [X.SLOT] = idx, part = part } or v
    end
    if type(v) ~= "table" or depth > 4 then return v end
    local out = {}
    for k, val in pairs(v) do out[k] = X.template(val, slotOf, depth + 1) end
    local first = out[1]
    if type(first) == "table" and not first[X.SLOT] then
        for _, inner in pairs(first) do
            if type(inner) == "table" and inner[X.SLOT] then return { [X.EACH] = first, from = inner[X.SLOT] } end
        end
    end
    return out
end
-- targets: array of { model = , part = }
function X.subst(v, depth, targets)
    if type(v) ~= "table" or depth > 5 then return v end
    if v[X.SLOT] then
        local t = targets[v[X.SLOT]] or targets[1]
        if not v.part then return t.model end
        return t.model:FindFirstChild(v.part, true) or t.part
    end
    local out = {}
    if v[X.EACH] then
        for i = v.from, #targets do out[#out + 1] = X.subst(v[X.EACH], depth + 1, { targets[i] }) end
        return out
    end
    for k, val in pairs(v) do out[k] = X.subst(val, depth + 1, targets) end
    return out
end
-- the hub's own calls must never be mistaken for the game's (matters on executors without checkcaller)
function X.fireOwn(remote, method, args)
    if method == "InvokeServer" then
        X.own = true
        task.spawn(function() pcall(function() remote:InvokeServer(table.unpack(args, 1, args.n)) end) end)
        X.own = false -- the hook has already seen the call when the thread starts waiting for the answer
        return true
    end
    X.own = true
    local ok = pcall(function() remote:FireServer(table.unpack(args, 1, args.n)) end)
    X.own = false
    return ok
end
-- called from the remote hook for every call the game's own scripts make
function X.fastCapture(remote, method, args)
    local f, now, enemies = X.fast, os.clock(), Res.Enemies()
    local idx, n = {}, 0
    local function slotOf(v)
        if not (enemies and v ~= enemies and v:IsDescendantOf(enemies)) then return nil end
        local m = v
        while m.Parent ~= enemies do m = m.Parent end
        if not idx[m] then
            n = n + 1
            idx[m] = n
        end
        return idx[m], v ~= m and v.Name or nil
    end
    -- the keyed call carries a name coded with the time and a seed: a copy is outdated within seconds, and the hub sends
    -- fresh ones itself (X.keyTwin). Calls that only report enemies are no hit either.
    if Config.HitKey.NotHitCalls[remote.Name] or remote == X.keyRemotes() then return end
    local tpl = { n = args.n }
    for i = 1, args.n do tpl[i] = X.template(args[i], slotOf, 0) end
    if n > 0 then
        -- the game also sends a second call with a changing name (seen: "712"); a copy of it is outdated at once
        local named = string.find(string.lower(remote.Name), "hit", 1, true) ~= nil
        f.shapes = f.shapes or {}
        if not f.shapes[remote.Name] then
            local parts = {}
            for i = 1, args.n do parts[i] = formatValue(args[i], 0) end
            f.shapes[remote.Name] = remote:GetFullName() .. "(" .. table.concat(parts, ", ") .. ")"
        end
        if not named and f.hit and f.hit.named then return end
        local first = f.hit == nil or (named and not f.hit.named)
        f.hit = { remote = remote, method = method, args = tpl, many = false, named = named }
        for i = 1, args.n do
            if type(tpl[i]) == "table" and tpl[i][X.EACH] then f.hit.many = true end
        end
        if f.recentPre and now - f.recentPre.t < 0.6 then f.pre = f.recentPre end
        if first then
            Log.add("ok", "learned the game's own hit call: " .. remote.Name)
            if f.phase == "find" and f.method ~= "none" then
                table.insert(f.plan, 1, { method = "replay", stand = f.stand, speed = X.speedModes[State.hitSpeed] or X.startSpeed })
            else
                f.learned = true -- compare it with the current way
            end
        end
    elseif string.find(string.lower(remote.Name), "attack", 1, true) then
        f.recentPre = { remote = remote, method = method, args = X.deepCopy(args), t = now }
    end
end

-- the main target first, then other live enemies within reach of you
function X.hitList(target, reach, max)
    local f, now, hrp = X.fast, os.clock(), getHRP()
    local out, extra = {}, {}
    local function add(m)
        local first = m:FindFirstChild("Head") or m:FindFirstChild("HumanoidRootPart")
        if first then out[#out + 1] = { model = m, part = first } end
        if not (f.parts and first) then return end
        local n = 0
        for _, part in ipairs(m:GetChildren()) do
            if n >= 7 then break end
            if part ~= first and part:IsA("BasePart") then
                n = n + 1
                extra[#extra + 1] = { model = m, part = part }
            end
        end
    end
    if target then add(target) end
    if not f.nearT or now - f.nearT > 0.2 then
        f.nearT, f.near = now, {}
        local folder = Res.Enemies()
        for _, m in ipairs(folder and folder:GetChildren() or {}) do
            if enemyOk(m) and hrp and (m.HumanoidRootPart.Position - hrp.Position).Magnitude <= State.fastHitbox then f.near[#f.near + 1] = m end
        end
        for m in pairs(X.spawned) do
            if m.Parent ~= folder and enemyOk(m) and hrp and (m.HumanoidRootPart.Position - hrp.Position).Magnitude <= State.fastHitbox then f.near[#f.near + 1] = m end
        end
    end
    for _, m in ipairs(f.near) do
        if #out >= max then break end
        if m ~= target and enemyOk(m) and hrp and (m.HumanoidRootPart.Position - hrp.Position).Magnitude <= reach then add(m) end
    end
    local mobs = #out
    for _, t in ipairs(extra) do out[#out + 1] = t end
    return out, mobs
end
function X.replayFire(list)
    local f = X.fast
    if not (f.hit and f.hit.remote.Parent and list[1]) then return false end
    local function fire(tpl, targets)
        local args = { n = tpl.args.n }
        for i = 1, tpl.args.n do args[i] = X.subst(tpl.args[i], 0, targets) end
        X.fireOwn(tpl.remote, tpl.method, args)
    end
    if f.pre and f.pre.remote.Parent then fire(f.pre, list) end
    fire(f.hit, list)
    if not f.hit.many and #list > 1 then
        -- the game's call holds a single enemy: the others take turns
        f.turn = (f.turn or 0) % (#list - 1) + 1
        fire(f.hit, { list[f.turn + 1] })
    end
    return true
end
function X.netRemotes()
    local f = X.fast
    -- 9.2h: missing or removed remotes are looked for again after 2 s (they were kept for 10 s)
    local age = f.netT and os.clock() - f.netT
    if age and (age < 2 or (f.netA and f.netA.Parent and f.netH and f.netH.Parent and age < 10)) then return f.netA, f.netH end
    f.netT = os.clock()
    local mods = ReplicatedStorage:FindFirstChild("Modules")
    local net = mods and mods:FindFirstChild("Net")
    local a = net and net:FindFirstChild("RE/RegisterAttack")
    local h = net and net:FindFirstChild("RE/RegisterHit")
    f.netA = (a and a:IsA("RemoteEvent")) and a or nil
    f.netH = (h and h:IsA("RemoteEvent")) and h or nil
    return f.netA, f.netH
end
function X.netAttack(list)
    local a, h = X.netRemotes()
    if not (a and h and list[1]) then return false end
    local pairsOut = {}
    for i, t in ipairs(list) do pairsOut[i] = { t.model, t.part } end
    local pre = X.fast.pre
    X.fireOwn(a, "FireServer", pre and pre.remote == a and pre.args or { n = 1, 0 })
    return X.fireOwn(h, "FireServer", { n = 2, list[1].part, pairsOut })
end
-- Keyed hit (see Config.HitKey). The seed call waits for the server, so it runs in its own thread and never in the farm tick.
X.key = { busy = 0, sent = 0, dropped = 0, bad = 0, asked = 0, same = 0, seedT = -1e9 }
function X.keyRemotes()
    local K, cfg = X.key, Config.HitKey
    -- 9.2h: a remote that was removed (or none found yet) is looked for again after 2 s, not after 10 s of lost hits
    local age = K.t and os.clock() - K.t
    local whole = K.remote and K.remote.Parent and K.seedRF and K.seedRF.Parent
    if age and (age < 2 or (whole and age < 10)) then return K.remote, K.seedRF end
    local before = K.remote
    K.t, K.remote, K.id, K.seedRF = os.clock(), nil, nil, nil
    for _, name in ipairs(cfg.Folders) do
        local folder = ReplicatedStorage:FindFirstChild(name)
        for _, c in ipairs(folder and folder:GetChildren() or {}) do
            if c:IsA("RemoteEvent") then
                local id = c:GetAttribute(cfg.Attribute)
                if isFiniteNum(id) and id == math.floor(id) then K.remote, K.id = c, id end
            end
        end
    end
    local mods = ReplicatedStorage:FindFirstChild("Modules")
    local net = mods and mods:FindFirstChild("Net")
    local s = net and net:FindFirstChild(cfg.SeedRemote)
    if s and s:IsA("RemoteFunction") then K.seedRF = s end
    if K.remote and K.seedRF and not K.told then
        K.told = true
        Log.add("ok", "keyed hit call found: " .. K.remote:GetFullName() .. " (Id " .. tostring(K.id) .. "), seed " .. K.seedRF:GetFullName())
    elseif K.told and K.remote and before and K.remote ~= before and (K.swaps or 0) < 5 then
        K.swaps = (K.swaps or 0) + 1
        Log.add("info", "keyed hit call replaced by the game: now " .. K.remote:GetFullName() .. " (Id " .. tostring(K.id) .. ")")
    end
    return K.remote, K.seedRF
end
-- The seed answer: a number, or (seen on the live game, user's logs Dec 2026: "1301798", "-2621682") a string of
-- digits with an optional minus sign. vihieufarm multiplies the answer by 2 and lets Luau turn the string into a number,
-- so the same string is read as that number here. Returns the integer, or nil.
function X.seedValue(s)
    if type(s) == "string" then
        local t = string.match(s, "^%s*([%+%-]?%d+)%s*$")
        s = t and tonumber(t) or nil
    end
    if isFiniteNum(s) and s == math.floor(s) and math.abs(s) < 2 ^ 52 then return s end
    return nil
end
function X.keyTwin(head, pairsOut)
    local K, cfg = X.key, Config.HitKey
    if not (K.remote and K.remote.Parent and K.seedRF and K.seedRF.Parent and K.id) then return end
    -- the Id is read at send time: the game may change it on the same remote
    local fresh = K.remote:GetAttribute(cfg.Attribute)
    if isFiniteNum(fresh) and fresh == math.floor(fresh) and fresh ~= K.id then
        Log.add("info", "keyed hit: Id changed on " .. K.remote.Name .. ": " .. tostring(K.id) .. " -> " .. tostring(fresh))
        K.id = fresh
    end
    local remote, id = K.remote, K.id
    local function send(seed)
        if not (head.Parent and remote.Parent) then return end
        local ok, err = pcall(function()
            local key = math.floor(Workspace:GetServerTimeNow() / 10 % 10) + 1
            local coded = string.gsub(cfg.HitName, ".", function(c) return string.char(bit32.bxor(string.byte(c), key)) end)
            X.fireOwn(remote, "FireServer", { n = 4, coded, bit32.bxor(id + cfg.Offset, seed * 2), head, pairsOut })
            K.sent = K.sent + 1
        end)
        if not ok and not K.errTold then
            K.errTold = true
            Log.add("err", "keyed hit: " .. tostring(err))
        end
    end
    -- a seed that came back the same 5 times in a row is reused for 5 s; any change and it is asked for every hit again
    if K.constant and os.clock() - K.seedT < 5 then send(K.seed) return end
    if K.busy >= 3 then K.dropped = K.dropped + 1 return end
    K.busy = K.busy + 1
    task.spawn(function()
        local ok, raw = pcall(function() return K.seedRF:InvokeServer() end)
        K.busy = math.max(0, K.busy - 1)
        local s = ok and X.seedValue(raw) or nil
        if not K.seedTold and s then
            -- what the server answered, once: a string of digits is normal on the live game, not a fault
            K.seedTold = true
            Log.add("info", string.format("keyed hit: the seed call answers %s %s (read as %d)", type(raw), tostring(raw), s))
        end
        if not s then
            s = raw
            K.bad = K.bad + 1
            if K.bad == 3 then Log.add("warn", "keyed hit: the seed call answers " .. (ok and (type(s) .. " " .. tostring(s)) or ("an error: " .. tostring(s)))) end
            return
        end
        K.asked = K.asked + 1
        if s == K.seed then K.same = K.same + 1 else K.same = 0 end
        K.seed, K.seedT, K.constant = s, os.clock(), K.same >= 5
        send(s)
    end)
end
function X.keyAttack(list)
    local a, h = X.netRemotes()
    if not (a and h and list[1]) then return false end
    local pairsOut = {}
    for i, t in ipairs(list) do pairsOut[i] = { t.model, t.part } end
    local head = list[1].model:FindFirstChild("Head")
    if not (head and head:IsA("BasePart")) then head = list[1].part end
    local hitId = string.sub(tostring(LocalPlayer.UserId), 2, 4) .. string.sub(tostring(coroutine.running()), 11, 15)
    X.fireOwn(a, "FireServer", { n = 0 })
    X.fireOwn(h, "FireServer", { n = 4, head, pairsOut, {}, hitId })
    X.keyTwin(head, pairsOut)
    return true
end
-- one RegisterHit per enemy with a fresh hit id (the third form the public script vihieufarm sends; Config.HitKey)
function X.netEach(list)
    local _, h = X.netRemotes()
    if not h then return false end
    for _, t in ipairs(list) do
        local root = t.model:FindFirstChild("HumanoidRootPart") or t.part
        local hitId = string.sub(tostring(LocalPlayer.UserId), 2, 4) .. tostring(math.random(10000, 99999))
        X.fireOwn(h, "FireServer", { n = 5, root, { { t.model, root } }, nil, nil, hitId })
    end
    return true
end
function X.allAttack(list)
    local f = X.fast
    if f.hit and f.hit.remote.Parent then X.replayFire(list) end
    X.netAttack(list)
    X.netEach(list)
    local kr, ks = X.keyRemotes()
    if kr and ks and type(bit32) == "table" then X.keyAttack(list) end
    if X.clickRemote() then X.clickAttack(list) end
    if f.ctrl then pcall(X.controllerAttack) end
    return true
end
-- some weapons (fruits) carry their own click remote
function X.clickRemote()
    local char = LocalPlayer.Character
    local tool = char and char:FindFirstChildOfClass("Tool")
    local r = tool and tool:FindFirstChild(Config.HitKey.ClickRemote)
    return (r and r:IsA("RemoteEvent")) and r or nil
end
function X.clickAttack(list)
    local r, char = X.clickRemote(), LocalPlayer.Character
    if not (r and char) then return false end
    -- one call per direction: pulled mobs stand in one pile, and one click per enemy of the pile all lands on the same one
    local me, used = char:GetPivot().Position, {}
    for _, t in ipairs(list) do
        local root = t.model:FindFirstChild("HumanoidRootPart") or t.part
        local d = root and root.Position - me
        if d and d.Magnitude > 0.05 and isFiniteVec(d) then
            local u, again = d.Unit, false
            for _, v in ipairs(used) do if u:Dot(v) > 0.9 then again = true break end end
            if not again then
                used[#used + 1] = u
                X.fireOwn(r, "FireServer", { n = 2, u, 1 })
            end
        end
    end
    return true
end
function X.getController()
    local f = X.fast
    if os.clock() - f.ctrlT < 5 then return f.ctrl end
    f.ctrlT = os.clock()
    f.ctrl = nil
    local ps = LocalPlayer:FindFirstChild("PlayerScripts")
    local mod = ps and ps:FindFirstChild("CombatFramework")
    local getups = (type(debug) == "table" and debug.getupvalues) or getupvalues
    if not (mod and mod:IsA("ModuleScript") and type(getups) == "function") then return nil end
    local ok, framework = pcall(require, mod)
    if not ok then return nil end
    local ok2, ups = pcall(getups, framework)
    if not ok2 or type(ups) ~= "table" then return nil end
    local holder = ups[2]
    local active = type(holder) == "table" and holder.activeController
    if type(active) == "table" and type(active.attack) == "function" then f.ctrl = active end
    return f.ctrl
end
function X.controllerAttack()
    local c = X.getController()
    if not c then return false end
    return (pcall(function()
        c.attacking = false
        c.timeToNextAttack = 0
        c.hitboxMagnitude = State.fastHitbox
        c:attack()
    end))
end

-- ways to hit that exist right now
function X.hitMethods()
    local f, mode, out = X.fast, State.fastMode, {}
    if (mode == "Auto" or mode == "Replay") and f.hit and f.hit.remote.Parent then out[#out + 1] = "replay" end
    if (mode == "Auto" or mode == "Net") and X.netRemotes() and f.netH then
        out[#out + 1] = "net"
        local kr, ks = X.keyRemotes()
        if kr and ks and type(bit32) == "table" then out[#out + 1] = "key" end
    end
    if mode == "Auto" and X.clickRemote() then out[#out + 1] = "click" end
    if (mode == "Auto" or mode == "Controller") and X.getController() then out[#out + 1] = "controller" end
    -- every way in the same hit, like public scripts that send three kinds of hit calls each frame. Measured like the
    -- others: it is only kept where it really does more damage than the best single way.
    if mode == "Auto" and #out >= 2 then out[#out + 1] = "all" end
    out[#out + 1] = "swing" -- always measured, so the others are compared with it
    return out
end
;(function()
-- a way = method + stand + speed + reach (how far extra targets may be) + parts (two body parts per enemy) + quiet (no extra swings)
local function setWay(f, w, now)
    f.method, f.stand, f.speed, f.reach, f.parts, f.quiet = w.method, w.stand, w.speed, w.reach, w.parts == true, w.quiet == true
    f.trialT, f.trialTime, f.trialDmg, f.idle = now, 0, 0, 0
end
local function vary(w, change)
    local out = { method = w.method, stand = w.stand, speed = w.speed, reach = w.reach, parts = w.parts, quiet = w.quiet }
    for k, v in pairs(change) do out[k] = v end
    return out
end
local function describe(w)
    return string.format("%s d%d %s%s%s%s", w.method, w.stand, X.speedNames[w.speed], w.reach and " reach" .. w.reach or "", w.parts and " allparts" or "", w.quiet and " quiet" or "")
end
local function useWay(f, way, now, why)
    f.best, f.phase, f.plan, f.round, f.goodT, f.usedT, f.probing, f.why, f.failPasses = way, "use", {}, {}, now, now, false, nil, 0
    setWay(f, way, now)
    Log.add("ok", string.format("hitting with %s (%.0f damage/s per enemy)%s", describe(way), way.rate, why or ""))
    X.saveWay()
end
-- the way that worked is kept in a file, so the next session starts fast instead of testing again
function X.saveWay()
    local b = X.fast.best
    if Cap.files and b then
        pcall(function() writefile("BFHub_hit.json", HttpService:JSONEncode({ v = 6, method = b.method, stand = b.stand, speed = b.speed, rate = b.rate, reach = b.reach, parts = b.parts == true, quiet = b.quiet == true })) end)
    end
end
function X.loadWay()
    if not Cap.files then return end
    local ok, d = pcall(function() return isfile("BFHub_hit.json") and HttpService:JSONDecode(readfile("BFHub_hit.json")) or nil end)
    if ok and type(d) == "table" and d.v == 6 and type(d.method) == "string" and d.method ~= "mix" and X.stands[d.stand] and X.speeds[d.speed] and isFiniteNum(d.rate) then
        X.fast.saved = { method = d.method, stand = d.stand, speed = d.speed, rate = d.rate, reach = isFiniteNum(d.reach) and d.reach or nil, parts = d.parts == true, quiet = d.quiet == true }
    end
end
-- The speed you picked is a ceiling: the hub climbs to it one step at a time (X.speedRamp). A step that stops counting
-- (the server ignores or punishes hits that fast) is paused: one step below it is used for a while, then it is tried again,
-- waiting three times as long after each new failure (20 s, 1 min, 3 min, 9 min). Below Normal, Auto picks the speed.
local function forcedSpeed()
    local want, f = X.speedModes[State.hitSpeed], X.fast
    if want and f and f.capUntil and os.clock() < f.capUntil then return f.capLevel and math.min(f.capLevel, want) or nil end
    return want
end
X.forcedSpeed = forcedSpeed
-- Ways are tested at the normal speed when you picked a faster one: a server that punishes fast hits must not hide every
-- way while they are being tested. Your speed is used as soon as a way is found.
local function trialSpeed(default)
    local forced = forcedSpeed()
    if forced then return math.min(forced, X.startSpeed) end
    return default
end
function X.capSpeed(now, why, level)
    local f = X.fast
    if f.capT and now - f.capT > 300 then f.capWait = nil end -- it held for 5 minutes since the last pause: start over
    f.capWait = f.capWait and math.min(f.capWait * 3, 600) or 20
    f.capT, f.capUntil = now, now + f.capWait
    f.capLevel = level - 1 > X.startSpeed and level - 1 or nil
    f.caps = (f.caps or 0) + 1
    local text = string.format("%s: hits at %s stopped counting (%s). Using %s for %d s, then trying faster again.", State.hitSpeed,
        X.speedNames[level], why, f.capLevel and X.speedNames[f.capLevel] or "Auto", f.capWait)
    Log.add("warn", text)
    if f.caps == 1 then notifyOnce("hitcap", "Hit speed", text, "warn") end
end
-- In use with a speed you picked: one step faster every 2.5 s while hits keep counting. Returns true when it slowed down.
function X.speedRamp(f, now, forced)
    local fw, level = f.fw, f.speed
    if level > forced then
        f.speed, f.fw = forced, nil
        return false
    end
    if level <= X.startSpeed and level < forced then
        -- back in use after a test round: straight to the fastest step that held, not the whole climb again
        f.speed, f.fw = math.min(forced, math.max(X.startSpeed + 1, f.rampOk or 0)), nil
        return false
    end
    if f.method == "swing" then return false end
    local ref = f.best and f.best.rate or 0
    local why
    if f.idle > (level >= 8 and 0.8 or 1.2) then
        why = "no damage for a second"
    elseif fw and fw.t >= (level < forced and 2.5 or 6) and ref > 0 and fw.dmg / fw.t < ref * 0.8 then
        why = string.format("%.0f damage a second per enemy, %.0f at Normal", fw.dmg / fw.t, ref)
    end
    if why then
        X.capSpeed(now, why, level)
        f.speed, f.idle, f.usedT, f.fw = level - 1, 0, now, nil
        f.rampOk = math.min(f.rampOk or (level - 1), level - 1)
        return true
    end
    if not fw then
        f.fw = { t = 0, dmg = 0 }
    elseif level < forced and fw.t >= 2.5 then
        f.rampOk = math.max(f.rampOk or 0, level)
        f.speed, f.fw = level + 1, nil
    elseif fw.t >= 6 then
        f.rampOk = math.max(f.rampOk or 0, level)
        f.fw = { t = 0, dmg = 0 }
    end
    return false
end
-- Finding a way. At each distance one short mixed test first ("does anything land from here?"): nothing = closer at once,
-- something = every way is tested at this distance. Starts at the distance that worked last time.
X.mixSpeed = 4 -- 6 calls/s in turns over the ways: a server that punishes fast calls does not hide a way that works
function X.planStand(f)
    local ms = 0
    for _, m in ipairs(X.hitMethods()) do if m ~= "swing" then ms = ms + 1 end end
    if ms == 0 then
        f.plan[#f.plan + 1] = { method = "swing", stand = f.searchStand, speed = X.startSpeed }
    elseif f.searchStand == 1 and not f.retry then
        -- the very first test: every way at the farthest place, as 6.0 did
        X.planAll(f, 1)
    else
        f.plan[#f.plan + 1] = { method = "mix", stand = f.searchStand, speed = X.mixSpeed }
    end
end
-- "all ways at once" sends about three hits per enemy each round, so it is tested at 3 rounds a second: about as many hits
-- per enemy as one way at the normal speed. Faster, it would use up the server's hit limit and spoil the next test.
X.allSpeed = 2
local function speedFor(m, speed) return m == "all" and math.min(speed, X.allSpeed) or speed end
function X.planAll(f, stand)
    for _, m in ipairs(X.hitMethods()) do f.plan[#f.plan + 1] = { method = m, stand = stand, speed = speedFor(m, trialSpeed(X.startSpeed)) } end
end
function X.startSearch(now, fromStand)
    local f = X.fast
    f.phase, f.plan, f.round = "find", {}, {}
    f.retry, f.recheck = f.best ~= nil, false
    f.dropFrom = nil
    local first = f.best or f.saved
    f.saved = nil
    f.searchStand = math.clamp(fromStand or (first and first.stand) or 1, 1, #X.stands)
    f.searches = (f.searches or 0) + 1
    local again
    for _, m in ipairs(X.hitMethods()) do
        if first and first.method == m then again = vary(first, { speed = trialSpeed(first.speed) }) end
    end
    if again then f.plan[1] = again end
    X.planStand(f)
    -- after a short pause of the server the old way is asked once more before going closer
    if again and f.retry then f.plan[#f.plan + 1] = vary(again, {}) end
    setWay(f, table.remove(f.plan, 1), now)
end
-- the way in use is measured again next to the others at the same distance, and one step farther (safer) when that
-- works as well. Nothing moves far away, so the farm keeps hitting while this runs.
X.recheckEvery = 150
function X.recheck(now)
    local f = X.fast
    local b = f.best
    if not b then
        X.startSearch(now)
        return
    end
    f.phase, f.plan, f.round, f.retry, f.recheck, f.checkT = "find", {}, {}, false, true, now
    f.searchStand = b.stand
    f.plan[1] = vary(b, {})
    for _, m in ipairs(X.hitMethods()) do
        if m ~= b.method then f.plan[#f.plan + 1] = { method = m, stand = b.stand, speed = speedFor(m, trialSpeed(X.startSpeed)) } end
    end
    if b.stand > 1 then f.plan[#f.plan + 1] = vary(b, { stand = b.stand - 1 }) end
    setWay(f, table.remove(f.plan, 1), now)
end
local function top(list)
    local best, swing
    for _, w in ipairs(list) do
        if w.method == "swing" then swing = math.max(swing or 0, w.rate) end
    end
    for _, w in ipairs(list) do
        -- the normal swing keeps running during these tests, so another way must clearly beat it to count
        if w.method ~= "mix" and w.rate > 0 and (w.method == "swing" or w.rate > (swing or 0) * 1.3) and (not best or w.rate > best.rate * 1.02) then best = w end
    end
    return best
end
X.topWay = top
-- Tuning, one change at a time, each kept only if it really does more damage:
-- faster > slower (many servers punish calls that come too fast) > no extra swings > shorter reach > two body parts
local function nextTune(f, now)
    local b, forced = f.best, forcedSpeed()
    while true do
        if f.tune == "up" then
            if not forced and b.method ~= "swing" and b.speed < #X.speeds and not f.upDone then return setWay(f, vary(b, { speed = b.speed + 1 }), now) end
            f.tune = "down"
        elseif f.tune == "down" then
            if not forced and b.method ~= "swing" and b.speed > 1 and b.speed <= X.startSpeed and not f.downDone and not f.probing then return setWay(f, vary(b, { speed = b.speed - 1 }), now) end
            f.tune = f.quietDone and "reach" or "quiet"
        elseif f.tune == "quiet" then
            f.tune, f.quietDone = "own", true
            f.quietLost = false
            if b.method ~= "swing" and not b.quiet and not f.probing then f.step = "quiet" return setWay(f, vary(b, { quiet = true }), now) end
        elseif f.tune == "own" then
            -- without the normal swing next to it the damage was gone: the game's own punches do the work, so they
            -- may be all that counts (seen: a server that only counts your own punches). Then the swing alone is tried.
            f.tune = f.earlyQuiet and "up" or "reach"
            if f.quietLost and b.method ~= "swing" and not f.probing then f.step = "own" return setWay(f, vary(b, { method = "swing", quiet = false, speed = X.startSpeed }), now) end
        elseif f.tune == "reach" then
            f.tune = "parts"
            if b.method ~= "swing" and not b.reach and #(f.near or {}) >= 3 and not f.probing then f.step = "reach" return setWay(f, vary(b, { reach = 30 }), now) end
        elseif f.tune == "parts" then
            f.tune = "end"
            if b.method ~= "swing" and not b.parts and not f.probing then f.step = "parts" return setWay(f, vary(b, { parts = true }), now) end
        else
            useWay(f, b, now)
            return
        end
    end
end
local function startTune(f, now, probing)
    f.phase, f.tune, f.step, f.upDone, f.downDone, f.probing, f.empty = "tune", "up", nil, false, false, probing, 0
    -- standing close the game's own punches can reach: first find out whether they do all the work, so no time goes
    -- into speeding up calls that the server does not count
    f.earlyQuiet = not probing and f.best and f.best.stand >= 4 and f.best.method ~= "swing"
    f.quietDone = false
    if f.earlyQuiet then f.tune = "quiet" end
    nextTune(f, now)
end
function X.probeFaster(now)
    local f = X.fast
    f.best = vary(f.best, {})
    f.best.rate = f.trialDmg / math.max(f.trialTime, 0.1)
    startTune(f, now, true)
end
function X.endTrial(now, dist)
    local f = X.fast
    local way = { method = f.method, stand = f.stand, speed = f.speed, reach = f.reach, parts = f.parts, quiet = f.quiet, rate = f.trialDmg / math.max(f.trialTime, 0.1) }
    -- "two passes in a row with nothing landing": any damage in between starts the count again
    if way.rate > 0 then f.failPasses = 0 end
    f.table = f.table or {}
    f.table[describe(way)] = way.rate
    if f.phase == "tune" then
        local b = f.best
        f.empty = way.rate > 0 and 0 or (f.empty or 0) + 1
        if f.empty >= 2 then
            -- nothing lands any more: back to the way that worked, or a new one, instead of testing on
            f.empty = 0
            X.startSearch(now)
            return
        end
        if f.step then
            -- quiet, reach, parts: needs a clear gain
            -- a shorter reach or two parts per enemy only pays off on some servers, and a lucky second can fake it
            if f.step == "quiet" and way.rate < b.rate * 0.5 then f.quietLost = true end
            if f.step == "own" then
                -- measured against the way in use again right after it: how many mobs are around changes all the time
                f.ownWay, f.step = way, "ownref"
                setWay(f, vary(b, {}), now)
                return
            elseif f.step == "ownref" then
                -- the swing alone is cheaper for the server and paced by the game: kept when it is about as strong
                -- (one punch more or less in 2.5 s is 12%, so "about" is 80%)
                if f.ownWay and f.ownWay.rate > 0 and f.ownWay.rate >= way.rate * 0.8 then f.best = f.ownWay end
                f.ownWay = nil
            elseif way.rate > b.rate * ((f.step == "parts" or f.step == "reach") and 1.25 or 1.08) then
                f.best = way
            end
            f.step = nil
        elseif f.tune == "up" then
            if way.rate > b.rate * 1.1 then -- the same damage with more calls is only spam; a lucky trial can show +5%
                f.best = way
            else
                f.upDone = true
                if f.probing then f.probeEvery = math.min((f.probeEvery or 30) * 2, 480) end -- ask again later, less and less often
            end
        elseif f.tune == "down" then
            if way.rate > b.rate * 1.03 then f.best = way else f.downDone = true end
        end
        nextTune(f, now)
        return
    end
    if way.method == "mix" then
        -- the quick check of one distance: nothing landed = closer right away, something = test each way here
        if way.rate > 0 then
            f.landedStand = f.stand
            X.planAll(f, f.stand)
        elseif f.searchStand < #X.stands then
            f.searchStand = f.searchStand + 1
            f.why = string.format("no damage from %d studs, moving closer", (X.standDist(f.stand)))
            X.planStand(f)
        end
        if #f.plan > 0 then
            setWay(f, table.remove(f.plan, 1), now)
            return
        end
    else
        f.round[#f.round + 1] = way
    end
    -- a way that worked before and works again: no need to test the rest
    if not f.recheck and ((f.retry and f.best and way.rate >= f.best.rate * 0.5 and way.rate > 0) or (f.firstTrial and way.rate > 0 and way.method ~= "swing")) then
        f.firstTrial = false
        useWay(f, way, now, ", still works")
        return
    end
    f.firstTrial = false
    if #f.plan > 0 then
        setWay(f, table.remove(f.plan, 1), now)
        return
    end
    if f.recheck then
        -- keep the way in use unless another one is clearly better; a farther place that works as well is safer
        f.recheck = false
        local cur, win = f.round[1], top(f.round)
        if cur and win and win ~= cur and win.stand == cur.stand and win.rate < cur.rate * 1.15 then win = cur end
        for i = 2, #f.round do
            local w = f.round[i]
            if cur and w.method == cur.method and w.stand < cur.stand and w.rate >= cur.rate * 0.9 and w.rate > 0 then win = w end
        end
        if win then
            if cur and win ~= cur and win.method ~= "swing" and win.method ~= cur.method then
                f.best, f.retry = win, false
                startTune(f, now, false)
            else
                useWay(f, win, now, win == cur and ", checked again" or ", from farther away")
            end
            return
        end
        X.startSearch(now)
        return
    end
    local win = top(f.round)
    if win and (win.method ~= "swing" or f.searchStand == #X.stands) then
        f.best, f.retry = win, false
        if win.method == "swing" then useWay(f, win, now) else startTune(f, now, false) end
        return
    end
    if f.searchStand < #X.stands then
        f.searchStand = f.searchStand + 1
        X.planStand(f)
        setWay(f, table.remove(f.plan, 1), now)
        return
    end
    if win then
        f.best, f.retry = win, false
        useWay(f, win, now)
        return
    end
    f.why = "no way of hitting lands, even from close"
    -- once per 5 minutes: a shielded or immune enemy fails every pass, and the state line already shows the reason
    -- and only after two full passes in a row: enemies that are immune for a while right after they spawn fail one pass
    f.failPasses = (f.failPasses or 0) + 1
    if dist < 15 and f.failPasses >= 2 and now - (f.noHitsToldT or -1e9) > 300 then
        f.noHitsToldT = now
        notify("Fast attack", "Hits are not landing yet. Hit one enemy yourself once, then I can copy that hit.", "warn")
    end
    X.startSearch(now, 1)
end
end)()
-- HP lost since the last call by everything that was hit
function X.watchDamage(now)
    local f, lost = X.fast, 0
    local hrp = getHRP()
    for m, hp in pairs(f.seenHP) do
        local hum = m.Parent and m:FindFirstChildOfClass("Humanoid")
        local dead = false
        if not hum then
            -- removed right after a hit, before the zero HP was seen: that was a kill
            dead = now - (f.sentT[m] or 0) < 0.6
            f.seenHP[m] = nil
        else
            if hum.Health < hp then
                lost = lost + hp - math.max(hum.Health, 0)
                local root = m:FindFirstChild("HumanoidRootPart")
                if hrp and root then
                    local b = math.min(math.floor((root.Position - hrp.Position).Magnitude / 10), 9)
                    f.byDist[b] = (f.byDist[b] or 0) + hp - math.max(hum.Health, 0)
                end
                local pull = Farm.pulled[m]
                if pull and hrp and (pull.origin - hrp.Position).Magnitude > 75 then Farm.pullProof = true end
            end
            dead = hum.Health <= 0
            f.seenHP[m] = not dead and hum.Health or nil
        end
        if dead then
            local name = X.baseName(m.Name)
            Farm.killsBy[name] = (Farm.killsBy[name] or 0) + 1
        end
    end
    if lost > 0 then
        f.hits = f.hits + 1
        f.hurtT = now
    end
    return lost
end
-- ----------------------------------------------------------------------------
-- No hit cooldown: clears what blocks the next hit on this client. Which objects exist is probed, never assumed:
-- values and attributes on the character or the held weapon named *stun*, *busy*, *cooldown*. "Stun" and "Busy" are recalled.
-- The server's own limit cannot be removed from here; the speed control above finds the fastest rate it still accepts.
-- ----------------------------------------------------------------------------
X.cd = { found = {}, list = {}, t = 0 }
function X.isCooldownName(n)
    n = string.lower(n)
    return n == "cd" or string.find(n, "stun", 1, true) ~= nil or string.find(n, "busy", 1, true) ~= nil or string.find(n, "cooldown", 1, true) ~= nil
end
function X.clearCooldown(now)
    local cd, char = X.cd, LocalPlayer.Character
    if not char then return end
    local tool = char:FindFirstChildOfClass("Tool")
    if now - cd.t > 1 or cd.char ~= char or cd.tool ~= tool then
        cd.t, cd.char, cd.tool, cd.list = now, char, tool, {}
        local function look(inst)
            if inst:IsA("ValueBase") and X.isCooldownName(inst.Name) then cd.list[#cd.list + 1] = inst end
        end
        for _, c in ipairs(char:GetChildren()) do look(c) end
        for _, c in ipairs(tool and tool:GetDescendants() or {}) do look(c) end
    end
    local function zero(v)
        if v == true then return false end
        if type(v) == "number" and v > 0 then return 0 end
        return nil
    end
    for _, v in ipairs(cd.list) do
        local z = v.Parent and zero(v.Value)
        if z ~= nil and v.Parent then
            v.Value = z
            cd.found[v.Name] = (cd.found[v.Name] or 0) + 1
        end
    end
    for _, inst in ipairs({ char, tool }) do
        for name, val in pairs(inst:GetAttributes()) do
            if X.isCooldownName(name) then
                local z = zero(val)
                if z ~= nil then
                    inst:SetAttribute(name, z)
                    cd.found["@" .. name] = (cd.found["@" .. name] or 0) + 1
                end
            end
        end
    end
end
-- the normal swing waits for its animation: play short attack animations faster
function X.quickSwing()
    local hum = getHum()
    local animator = hum and hum:FindFirstChildOfClass("Animator")
    if not animator then return end
    for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
        local p = tr.Priority
        if not tr.Looped and tr.Length > 0 and tr.Length < 2 and tr.Speed < 3
            and (p == Enum.AnimationPriority.Action or p == Enum.AnimationPriority.Action2 or p == Enum.AnimationPriority.Action3 or p == Enum.AnimationPriority.Action4) then
            tr:AdjustSpeed(3)
        end
    end
end
function X.sendHit(target, reach)
    local f, now, hrp = X.fast, os.clock(), getHRP()
    local list, mobs = X.hitList(target, reach, math.max(1, State.fastMulti))
    -- the same yardstick for every way: how many enemies are around, not how many this way tried to hit. "Around" is
    -- the reach of this place: standing close, a mob that respawns 40 studs away must not halve the measured damage.
    if not f.aroundT or now - f.aroundT > 0.2 or f.aroundStand ~= f.stand then
        local standReach, around = X.stands[f.stand].reach, 0
        for _, m in ipairs(f.near) do
            local r = enemyOk(m) and m:FindFirstChild("HumanoidRootPart")
            if r and hrp and (r.Position - hrp.Position).Magnitude <= standReach then around = around + 1 end
        end
        f.aroundT, f.aroundStand, f.around = now, f.stand, around
    end
    f.targets = math.clamp(math.max(f.around or #f.near, mobs), 1, math.max(1, State.fastMulti))
    for i = 1, mobs do
        local m = list[i].model
        local hum = m:FindFirstChildOfClass("Humanoid")
        if hum and f.seenHP[m] == nil then f.seenHP[m] = hum.Health end
        f.sentT[m] = now
        if hrp then
            local b = math.min(math.floor((list[i].part.Position - hrp.Position).Magnitude / 10), 9)
            f.sent[b] = (f.sent[b] or 0) + 1
        end
    end
    local method = f.method
    if method == "mix" then
        local ms = {}
        for _, m in ipairs(X.hitMethods()) do if m ~= "swing" and m ~= "all" then ms[#ms + 1] = m end end
        f.mixN = ((f.mixN or 0) % math.max(#ms, 1)) + 1
        method = ms[f.mixN]
    end
    if method == "replay" then X.replayFire(list)
    elseif method == "net" then X.netAttack(list)
    elseif method == "key" then X.keyAttack(list)
    elseif method == "click" then X.clickAttack(list)
    elseif method == "all" then X.allAttack(list)
    elseif method == "controller" then X.controllerAttack() end
end
function X.attackStep(target)
    local f, now, hrp = X.fast, os.clock(), getHRP()
    if State.noCooldown then X.clearCooldown(now) end
    -- the hit storm sends every hit on its own frame loop and counts the damage there; sending here as well would only
    -- split the server's hit budget between two senders
    if State.storm and X.storm.conn then return end
    if not (State.fastAttack or X.focus) then
        attackOnce()
        return
    end
    if not hrp then return end
    local dt = math.min(now - f.stepT, 0.1)
    f.stepT = now
    local lost = X.watchDamage(now)
    f.dpsAcc = (f.dpsAcc or 0) + lost
    if now - (f.dpsT or 0) >= 1 then
        local span = math.clamp(now - (f.dpsT or (now - 1)), 0.5, 3)
        f.dps = (f.dps or 0) * 0.5 + f.dpsAcc / span * 0.5
        f.dpsAcc, f.dpsT = 0, now
    end
    local root = target:FindFirstChild("HumanoidRootPart")
    local dist = root and (root.Position - hrp.Position).Magnitude or math.huge
    if f.method == "none" then
        f.firstTrial = f.saved ~= nil
        X.startSearch(now)
    end
    -- time only counts once you are in position, and damage only after the previous way's last hits have arrived
    local inPlace = not (farmActive() or X.focus) or dist <= X.standoff() + 4
    if inPlace and now - f.trialT > 0.3 then
        f.trialTime = f.trialTime + dt
        f.trialDmg = f.trialDmg + lost / math.max(f.targets or 1, 1) -- per enemy, so a smaller group does not look like a slower way
        f.idle = lost > 0 and 0 or f.idle + dt
    end
    local forced = X.forcedSpeed()
    -- damage per enemy at the current step toward the speed you picked (X.speedRamp)
    local fw = f.fw
    if fw and inPlace and now - f.trialT > 0.3 then
        fw.t, fw.dmg = fw.t + dt, fw.dmg + lost / math.max(f.targets or 1, 1)
    end
    if f.phase ~= "use" then
        -- a faster rate is judged for longer: games often allow a short burst and block you right after it
        if f.trialTime >= (f.phase == "tune" and 2.5 or 0.8) then X.endTrial(now, dist) end
    elseif f.learned then
        f.learned = false
        X.recheck(now)
    elseif forced and forced > X.startSpeed and X.speedRamp(f, now, forced) then
        forced = X.forcedSpeed()
    elseif f.idle > 1.2 and f.speed > 3 and not forced and f.method ~= "swing" then
        -- the game stopped counting hits: slow down at once instead of standing there
        local from = f.speed
        f.speed, f.idle, f.usedT = f.speed > X.startSpeed and X.startSpeed or 3, 0, now
        f.best.speed = f.speed
        if from <= X.startSpeed then
            -- often only the last test of a faster speed used up the server's hit limit: the normal speed comes back as soon
            -- as hits count again, after a pause that doubles when it happens again within a minute (5 s, 10 s ... 40 s)
            f.dropHold = (f.dropT and now - f.dropT < 60) and math.min((f.dropHold or 5) * 2, 40) or 5
            f.dropFrom, f.dropT = from, now
        end
    elseif f.idle > 2 then
        X.startSearch(now)
    elseif not forced and f.dropFrom and f.speed < f.dropFrom and now - f.dropT > f.dropHold and lost > 0 and f.method ~= "swing" then
        f.speed, f.usedT, f.dropFrom = f.dropFrom, now, nil
        f.best.speed = f.speed
    elseif not forced and f.method ~= "swing" and f.speed == f.best.speed and f.speed < #X.speeds and lost > 0 and now - (f.usedT or 0) > (f.probeEvery or 30) then
        X.probeFaster(now)
    elseif lost > 0 and now - math.max(f.goodT, f.checkT or 0) > X.recheckEvery and (f.stand > 1 or (f.method == "swing" and #X.hitMethods() > 1)) then
        X.recheck(now)
    end
    if forced and f.phase == "use" and forced <= X.startSpeed then f.speed = forced end
    if not (forced and forced > X.startSpeed and f.phase == "use") then f.fw = nil end
    local sp = X.speeds[f.speed]
    -- the swing is limited by the game's own cooldown, so it is asked every frame: no swing is lost waiting for the next try
    local pace = f.method == "swing" and 0 or sp.pace
    if now - f.last >= pace then
        f.last = now
        local calls = sp.calls or 1
        -- hits of several calls in one frame are spread over the mobs around you
        for _ = 1, calls do X.sendHit(target, math.min(f.reach or 60, X.stands[f.stand].reach)) end
    end
    -- the real swing runs next to it: it can deal damage by itself and gives calls to copy. The tuner switches it off
    -- (quiet) when it only uses up the server's hit limit.
    if not f.quiet and now - f.lastReal >= (f.method == "swing" and pace or 0.3) then
        f.lastReal = now
        attackOnce()
        if State.noCooldown and f.method == "swing" then X.quickSwing() end
    end
end
function X.enableFast(on)
    State.fastAttack = on
    if on and Cap.hook then installRemoteHook() end
    if on and not Cap.hook and not X.noHookTold then
        -- 9.2h (tester on Solara): say once what the missing hook turns off; no way of hitting needs it
        X.noHookTold = true
        local text = "No hookmetamethod in this executor: copying the game's own hit call and the remote logger are off. "
            .. "Hit storm, God mode, No hit cooldown and fast attack's net, keyed and click ways work without it."
        Log.add("info", text)
        notifyOnce("nohook", "Fast attack", text, "warn")
    end
    updateHookEnabled()
end
function X.fastStatus()
    local f = X.fast
    local ago = os.clock() - f.hurtT
    local cds = {}
    for n in pairs(X.cd.found) do cds[#cds + 1] = n end
    return string.format("Hits: %s | %s | way: %s, distance %d, speed: %s | copied hit: %s | net %s, controller %s | cooldowns cleared: %s",
        ago < 3 and "LANDING" or (ago < 1e6 and string.format("last %.0fs ago", ago) or "none yet"), f.phase == "use" and "ready" or "testing",
        f.method, (X.standoff()), X.speedNames[f.speed] .. ((f.dropFrom and f.speed < f.dropFrom) and string.format(
            " (slowed after a second without damage; %s again after %d s of hits)", X.speedNames[f.dropFrom], math.max(0, math.ceil((f.dropT or 0) + (f.dropHold or 0) - os.clock()))) or ""),
        f.hit and f.hit.remote.Name or (Cap.hook and "not yet" or "not possible in this executor"), f.netH and "found" or "no",
        -- "controller" is the old PlayerScripts.CombatFramework (recalled); the net, keyed and storm hits never use it
        f.ctrl and "found" or "no (old CombatFramework, not needed)",
        #cds > 0 and table.concat(cds, ", ") or "none found") .. X.keyStatus() .. X.capStatus()
end
function X.capStatus()
    local f = X.fast
    if not (f.capUntil and os.clock() < f.capUntil) then return "" end
    return string.format(" | %s held back by a server limit: %s for %d s more (%d times so far)", State.hitSpeed,
        f.capLevel and X.speedNames[f.capLevel] or "Auto", math.ceil(f.capUntil - os.clock()), f.caps or 0)
end
function X.keyStatus()
    local K = X.key
    if not (K.remote and K.seedRF) then return " | keyed hit: not in this game" end
    return string.format(" | keyed hit: %s Id %s, sent %d, seeds %d (%s), skipped %d, bad seeds %d%s", K.remote.Name, tostring(K.id), K.sent, K.asked,
        K.constant and "same every time" or "changing", K.dropped, K.bad, X.clickRemote() and " | weapon click remote: yes" or "")
end

-- ============================================================================
-- Boat fly (9.2b). The boat you sit on (Humanoid.SeatPart) is moved as one model, in the camera's direction, at
-- State.boatFlySpeed; velocities are zeroed every frame so it neither falls nor drifts. Steps are capped at 1/30 s like
-- travel, so a lag frame is not a jump. Only a boat this client simulates moves for the server (the driver normally does).
-- ============================================================================
X.bfly = { conn = nil, moved = 0, state = "off" }
function X.boatModel(seat)
    local best, cur = nil, seat
    while cur and cur ~= Workspace do
        if cur:IsA("Model") then best = cur end
        cur = cur.Parent
    end
    return best
end
-- 9.2g: what keeps a boat on the water (its body movers and constraints) is switched off while it flies, and put back
-- after. Legacy movers have no Enabled, so their force goes to zero.
X.bflyOff = { BodyPosition = "MaxForce", BodyGyro = "MaxTorque", BodyVelocity = "MaxForce", BodyAngularVelocity = "MaxTorque",
    BodyForce = "Force", BodyThrust = "Force", RocketPropulsion = "MaxThrust" }
X.bflyEnabled = { AlignPosition = true, AlignOrientation = true, LinearVelocity = true, AngularVelocity = true, VectorForce = true, Torque = true }
X.bfly.movers, X.bfly.seen = {}, {}
function X.bflyHoldMovers(boat)
    local B = X.bfly
    if B.boat ~= boat then
        X.bflyRestoreMovers()
        B.boat, B.scanT = boat, -1e9
    end
    if os.clock() - B.scanT < 1 then return end -- the game may add movers again: look once a second
    B.scanT = os.clock()
    for _, d in ipairs(boat:GetDescendants()) do
        if not B.seen[d] then
            local prop = X.bflyOff[d.ClassName]
            if prop then
                local ok, v = pcall(function() return d[prop] end)
                if ok then
                    B.seen[d] = true
                    B.movers[#B.movers + 1] = { inst = d, prop = prop, value = v }
                    pcall(function() d[prop] = typeof(v) == "Vector3" and Vector3.zero or 0 end)
                end
            elseif X.bflyEnabled[d.ClassName] then
                local ok, v = pcall(function() return d.Enabled end)
                if ok and v then
                    B.seen[d] = true
                    B.movers[#B.movers + 1] = { inst = d, prop = "Enabled", value = true }
                    pcall(function() d.Enabled = false end)
                end
            end
        end
    end
end
function X.bflyRestoreMovers()
    local B = X.bfly
    for _, m in ipairs(B.movers) do
        if m.inst.Parent then pcall(function() m.inst[m.prop] = m.value end) end
    end
    B.movers, B.seen, B.boat = {}, {}, nil
end
-- your input while seated: keys on PC; on phones the joystick drives the VehicleSeat (Throttle / Steer), while
-- Humanoid.MoveDirection stays zero in a seat (9.2f read only MoveDirection, so on a phone the boat only hovered)
function X.bflyInput(hum, seat, look, right)
    local move = Vector3.zero
    local function key(k) return UserInputService:IsKeyDown(k) end
    if key(Enum.KeyCode.W) or key(Enum.KeyCode.Up) then move = move + look end
    if key(Enum.KeyCode.S) or key(Enum.KeyCode.Down) then move = move - look end
    if key(Enum.KeyCode.D) then move = move + right end
    if key(Enum.KeyCode.A) then move = move - right end
    -- Space would throw you out of the seat, so up and down are E and Q (Shift too), or PageUp and PageDown when Q
    -- is taken (the PvP aim-lock hotkey uses Q)
    if key(Enum.KeyCode.E) or key(Enum.KeyCode.PageUp) then move = move + Vector3.yAxis end
    if key(Enum.KeyCode.Q) or key(Enum.KeyCode.LeftShift) or key(Enum.KeyCode.PageDown) then move = move - Vector3.yAxis end
    if move.Magnitude > 0.01 then return move, "keys" end
    if seat:IsA("VehicleSeat") then
        local okT, thr = pcall(function() return seat.ThrottleFloat end)
        local okS, steer = pcall(function() return seat.SteerFloat end)
        thr = okT and tonumber(thr) or 0
        steer = okS and tonumber(steer) or 0
        if math.abs(thr) < 0.05 then
            local okI, ti = pcall(function() return seat.Throttle end)
            thr = okI and tonumber(ti) or 0
        end
        if math.abs(thr) > 0.05 or math.abs(steer) > 0.05 then
            -- forward follows the camera, also up and down: look up to climb
            return look * thr + right * steer, "seat"
        end
    end
    local md = hum.MoveDirection
    if md.Magnitude > 0.01 then
        local flat = Vector3.new(look.X, 0, look.Z)
        local f = flat.Magnitude > 0.01 and md:Dot(flat.Unit) or 0
        return md + Vector3.yAxis * look.Y * math.max(f, 0), "joystick"
    end
    -- phones whose joystick reaches neither the seat nor the Humanoid: fly on where the camera looks
    if State.boatFlyAuto then return look, "forward on its own" end
    return Vector3.zero, nil
end
function X.boatFlyFrame(dt)
    local B = X.bfly
    if not State.boatFly then return end
    local hum = getHum()
    local seat = hum and hum.SeatPart
    if not seat then
        if B.boat then X.bflyRestoreMovers() end
        local own = X.myBoat and X.myBoat()
        if own and hum then
            B.state = "getting onto your boat"
            X.sitOnBoat(own)
            return
        end
        B.state = "no boat: Sea > Buy boat now, or sit on one"
        return
    end
    local boat = X.boatModel(seat)
    if not boat then B.state = "seat is not in a boat model" return end
    X.bflyHoldMovers(boat)
    dt = math.min(dt, 1 / 30)
    local cam = Workspace.CurrentCamera
    local look = cam and cam.CFrame.LookVector or seat.CFrame.LookVector
    local right = cam and cam.CFrame.RightVector or seat.CFrame.RightVector
    local move, from = X.bflyInput(hum, seat, look, right)
    local pivot = boat:GetPivot()
    local pos = pivot.Position
    if move.Magnitude > 0.01 then pos = pos + move.Unit * math.min(move.Magnitude, 1) * State.boatFlySpeed * dt end
    if not isFiniteVec(pos) then return end
    local flatLook = Vector3.new(look.X, 0, look.Z)
    local face = flatLook.Magnitude > 0.01 and CFrame.lookAt(pos, pos + flatLook.Unit) or (CFrame.new(pos) * pivot.Rotation)
    boat:PivotTo(face)
    for _, p in ipairs(boat:GetDescendants()) do
        if p:IsA("BasePart") then
            p.AssemblyLinearVelocity = Vector3.zero
            p.AssemblyAngularVelocity = Vector3.zero
        end
    end
    B.moved = B.moved + (pos - pivot.Position).Magnitude
    local owner = ""
    if type(isnetworkowner) == "function" then
        local okO, mine = pcall(isnetworkowner, seat)
        if okO and mine == false then owner = " (the server owns this boat: it may move on your screen only)" end
    end
    B.state = (from and ("flying (" .. from .. ")") or "hovering") .. owner
end
function X.setBoatFly(on)
    local B = X.bfly
    State.boatFly = on
    if on and not B.conn then
        B.conn = RunService.Heartbeat:Connect(function(dt)
            local ok, err = pcall(X.boatFlyFrame, dt)
            if not ok and err ~= B.lastErr then
                B.lastErr = err
                Log.add("err", "boat fly: " .. tostring(err))
            end
        end)
        maid:Give(B.conn)
    elseif not on and B.conn then
        B.conn:Disconnect()
        B.conn = nil
    end
    if not on then
        B.state = "off"
        X.bflyRestoreMovers()
        if State.unloaded and X.seaUnload then X.seaUnload() end
    end
end
-- 9.2h: what the hub's unload did not put back from the sea code: boat parts without collision from sailing, the
-- camera and Mouse.TargetFilter from the cursor aim, and the sea goals
function X.seaUnload()
    if X.seaUnloaded then return end
    X.seaUnloaded = true
    X.aim.untilT = 0
    pcall(X.sailRestore)
    pcall(X.seaAimRestore)
    for _, g in ipairs({ "boatseat", "boatdealer", "sea" }) do pcall(clearGoal, g) end
end
function X.boatFlyStatus()
    local B = X.bfly
    return string.format("Boat fly: %s | flown %.0f studs | speed %d | %d mover(s) off", B.state, B.moved, State.boatFlySpeed, #B.movers)
end

-- ============================================================================
-- Hit storm (9.2): the hit loop of the public script vihieufarm, on the hub's resolvers.
-- Every frame (Heartbeat), "calls" times: RegisterAttack, then ONE RegisterHit that holds every BasePart of every mob in
-- range, then the keyed twin (Config.HitKey). Differences to the Auto engine above: no measuring and no slowing down,
-- all body parts instead of at most 8 per mob, and its own frame loop instead of the farm tick.
-- Nothing here is measured on a live build. The label shows damage per second; that number decides if it works.
-- ============================================================================
X.storm = { conn = nil, sent = 0, secSent = 0, rate = 0, dps = 0, dmgAcc = 0, secT = 0, mobs = 0, parts = 0, ensureT = -1e9, state = "off",
    level = 1, rates = {}, winDmg = 0, winT = 0, holdUntil = 0, lastT = 0, hurtT = 0, standT = -1e9 }
-- Auto calls: "Storm calls per frame" is the ceiling. Every second of hitting, the damage per mob of this step is compared
-- with the step below; a step that adds less than 15 % is given up for 20 s, then tried again. A server without a limit
-- ends at the ceiling, a server with a hit budget stays at the lowest step that reaches it (fewer calls for the same damage).
-- A kept level is checked downward too: one step lower is measured, and the storm goes back up only if that cost damage.
-- The step is kept when the storm is switched off and on, and saved to BFHub_storm.json for the next session.
function X.stormLevel(now)
    local S = X.storm
    local cap = math.clamp(math.floor(State.stormCalls), 1, 6)
    if not State.stormAuto then S.level = cap return cap end
    if S.level > cap then S.level = cap end
    if S.winT >= 1 then
        local L, rate = S.level, S.winDmg / S.winT
        S.rates[L] = rate
        S.winDmg, S.winT = 0, 0
        if S.held and now >= S.holdUntil then S.rates, S.held = { [L] = rate }, false end -- old numbers expire: look again
        local below, above = S.rates[L - 1], S.rates[L + 1]
        if L > 1 and below and rate < below * 1.15 then
            S.level, S.holdUntil, S.held = L - 1, now + 20, true      -- this step adds nothing: one down
        elseif L < cap and above and above >= rate * 1.15 then
            -- the step above was worth it: back up, and keep climbing while the next step is unmeasured (9.2d: holding
            -- here for 20 s kept a level of 3 through a whole 10 s tough-elf fight)
            S.level, S.held = L + 1, true
            if S.rates[L + 2] then S.holdUntil = now + 20 end
        elseif L > 1 and not below and now >= S.holdUntil then
            S.level = L - 1                                           -- never measured below (a kept level): look once
        elseif L < cap and not above and now >= S.holdUntil and rate > 0 then
            -- the last step up paid off (no sign of a limit): go straight to the max and walk down from there if it
            -- is too much. One step a window took ~7 s to reach 6, longer than a fight with tough elves (9.2d).
            S.level = (below and rate >= below * 1.15) and cap or L + 1
        end
        if S.level ~= S.savedLevel and Cap.files then
            S.savedLevel = S.level
            pcall(function() writefile("BFHub_storm.json", HttpService:JSONEncode({ v = 1, level = S.level })) end)
        end
    end
    return S.level
end
-- 9.2c: where to stand while the storm hits. With the storm on, the Auto engine's tests (which picked the height) do not
-- run, so 9.2 hovered at your Height setting even when the server counts no hit from there ("no damage from above").
-- Now: mobs in range, the hub is moving you (farm, aura, gifts) and no damage for 1.2 s = one stand closer
-- (X.stands: your height, 16, 8, 5, then 4 beside). While hits land, after 60 s it tries one stand higher again.
function X.stormStand(now, lost)
    local S, f = X.storm, X.fast
    if lost > 0 then S.hurtT, S.goodStand = now, f.stand end
    if S.state ~= "hitting" then S.hurtT = now return end
    if State.goal == nil then return end -- you stand where you want: nothing to move
    if now - S.hurtT > 1.2 and now - (S.standT or -1e9) > 1.2 and f.stand < #X.stands then
        f.stand, S.standT, S.hurtT = f.stand + 1, now, now
        Log.add("warn", string.format("hit storm: no damage from here, moving closer (%.0f studs)", (X.standoff())))
    elseif lost > 0 and f.stand > 1 and now - (S.standT or -1e9) > 60 and S.goodStand == f.stand then
        f.stand, S.standT = f.stand - 1, now -- higher is safer: try it again
    end
end
function X.stormWeaponOk(tool)
    if not (tool and tool:IsA("Tool")) then return false end
    local cfg = Config.HitKey
    local wt = tool:GetAttribute(cfg.WeaponAttr)
    if wt ~= nil then return cfg.WeaponTypes[wt] == true end
    return tool.ToolTip ~= "Gun"
end
-- pairs = { {model, part}, ... } for RegisterHit; recs = { {model=, part=}, ... } for the hub's own senders
function X.stormTargets(hrp, range)
    local cfg, f, now, me = Config.HitKey, X.fast, os.clock(), hrp.Position
    local pairsOut, recs, seen, mobs, extra = {}, {}, {}, 0, {}
    local function add(m)
        if seen[m] or mobs >= cfg.StormMaxMobs or not enemyOk(m) then return end
        seen[m] = true
        local root = m.HumanoidRootPart
        if (root.Position - me).Magnitude > range then return end
        mobs = mobs + 1
        local main = m:FindFirstChild("Head")
        if not (main and main:IsA("BasePart")) then main = root end
        recs[#recs + 1] = { model = m, part = main }
        pairsOut[#pairsOut + 1] = { m, main }
        local more, n = {}, 1
        for _, p in ipairs(m:GetChildren()) do
            if n >= cfg.StormMaxParts then break end
            if p ~= main and p:IsA("BasePart") then
                n = n + 1
                more[#more + 1] = { m, p }
            end
        end
        extra[#extra + 1] = more
        local hum = m:FindFirstChildOfClass("Humanoid")
        if hum and f.seenHP[m] == nil then f.seenHP[m] = hum.Health end
        f.sentT[m] = now
    end
    if Farm.target then add(Farm.target) end -- the farm's target first: its head is the one the hit is aimed at
    local folder = Res.Enemies()
    for _, m in ipairs(folder and folder:GetChildren() or {}) do add(m) end
    for m in pairs(X.spawned) do add(m) end
    -- the other parts, one per mob in turn, while the call stays under Config.HitKey.StormPairsPerCall
    local budget, k, any = cfg.StormPairsPerCall or math.huge, 1, true
    while any and #pairsOut < budget do
        any = false
        for _, more in ipairs(extra) do
            local pr = more[k]
            if pr then
                any = true
                if #pairsOut >= budget then break end
                pairsOut[#pairsOut + 1] = pr
            end
        end
        k = k + 1
    end
    return pairsOut, recs, mobs
end
function X.stormEnsure(now)
    local S, cfg = X.storm, Config.HitKey
    if now - S.ensureT < 5 then return end
    S.ensureT = now
    local mods = ReplicatedStorage:FindFirstChild("Modules")
    local netMod = mods and mods:FindFirstChild("Net")
    if not (netMod and netMod:IsA("ModuleScript")) then return end
    local ok, err = pcall(function()
        local net = require(netMod)
        local fn = type(net) == "table" and net[cfg.EnsureFn]
        if type(fn) == "function" then fn(net, cfg.EnsureName, true) end
    end)
    if not ok and not S.ensureTold then
        S.ensureTold = true
        Log.add("warn", "hit storm: Net:" .. cfg.EnsureFn .. " failed: " .. tostring(err))
    end
    X.fast.netT = nil -- look for the remotes again on the next frame
end
function X.stormFrame()
    local S, now = X.storm, os.clock()
    if not State.storm or State.unloaded then return end
    if now - S.secT >= 1 then
        local span = math.max(now - S.secT, 1)
        S.rate, S.dps = S.secSent / span, S.dmgAcc / span
        S.secSent, S.dmgAcc, S.secT = 0, 0, now
    end
    local dt = math.min(now - S.lastT, 0.1)
    S.lastT = now
    local char, hrp, hum = LocalPlayer.Character, getHRP(), getHum()
    if not (char and hrp and hum and hum.Health > 0) then S.state = "no character" return end
    local lost = X.watchDamage(now)
    S.dmgAcc = S.dmgAcc + lost
    if S.state == "hitting" then
        -- 9.2d: a window in which the mobs changed (one died, new ones came, you moved to the next group) measures the
        -- change, not the call count, and walked a kept level down on tough gift elves. Such a window is thrown away.
        -- Damage shows up one round trip after the hit, so right after a level change it still belongs to the old
        -- level; without this settle time the level flipped 1-2-1-2 every second on tough elves (sim, 9.2d).
        if S.mobs ~= S.winMobs or S.level ~= S.winLevel then S.winDmg, S.winT, S.winMobs, S.winLevel, S.settleUntil = 0, 0, S.mobs, S.level, now + 0.4 end
        if now >= (S.settleUntil or 0) then
            S.winT = S.winT + dt
            S.winDmg = S.winDmg + lost / math.max(S.mobs, 1)
        end
    else
        S.winDmg, S.winT, S.winMobs, S.winLevel = 0, 0, nil, nil
    end
    local tool = char:FindFirstChildOfClass("Tool")
    if not X.stormWeaponOk(tool) then S.state = "hold a melee, sword or fruit" return end
    local a, h = X.netRemotes()
    if not h then
        S.state = "Modules.Net RE/RegisterHit not found"
        X.stormEnsure(now)
        return
    end
    local pairsOut, recs, mobs = X.stormTargets(hrp, State.stormRange)
    S.mobs, S.parts = mobs, #pairsOut
    if mobs == 0 then
        S.state = "no mob in range"
        S.hurtT = now
        if State.hitSpeed == "God mode" then X.godGate(now, lost, false) end
        return
    end
    if State.noCooldown then X.clearCooldown(now) end
    local head = recs[1].part
    local keyed = State.stormKeyed and type(bit32) == "table"
    if keyed then
        local kr, ks = X.keyRemotes()
        keyed = kr ~= nil and ks ~= nil
    end
    X.stormStand(now, lost)
    local god = State.hitSpeed == "God mode"
    local driven = State.goal ~= nil
    if god and not X.godGate(now, lost, true, not driven or X.fast.stand >= #X.stands) then S.state = "hitting" return end
    local calls = god and 1 or X.stormLevel(now)
    for _ = 1, calls do
        if a then X.fireOwn(a, "FireServer", { n = 0 }) end
        local hitId = string.sub(tostring(LocalPlayer.UserId), 2, 4) .. string.sub(tostring(coroutine.running()), 11, 15)
        X.fireOwn(h, "FireServer", { n = 4, head, pairsOut, {}, hitId })
        if keyed then X.keyTwin(head, pairsOut) end
        S.sent, S.secSent = S.sent + 1, S.secSent + 1
    end
    if State.stormClick and X.clickRemote() then X.clickAttack(recs) end
    if State.hitSpeed == "God mode" then
        X.godPart1(char, tool)
        X.godPart3(char, hrp, tool)
    end
    S.state = "hitting"
end
-- God mode extras: the two other hit loops of vihieufarm (uploaded copy, same bytes as github hieuhieu989/hieuhieu
-- "vihieufarm", read Dec 2026), each with its own way of finding targets, sent on the same frame as the storm.
-- Not combined with the storm's list: each keeps its own detection, as vihieufarm runs all three side by side.
--   part 1 (rz_FastAttack): every model in Enemies (and Characters when "God mode: also hit players" is on) with a Head
--     and HP > 0, at any distance; held tool not a Gun. A tool with LeftClickRemote fires it once per target with the
--     direction to its root and 1; otherwise RegisterAttack(0), then RegisterHit(last head, { {model, head}, ... }).
--   part 3 (auto melee): every model in Enemies with root and HP > 0 within 60 studs; RegisterAttack() once, then per mob
--     RegisterHit(root, { {mob, root} }, nil, nil, <UserId digits 2-4> .. random 10000-99999) and
--     CombatUtil:ApplyDamageHighlight(mob, character, CombatUtil:GetWeaponName(tool), root, nil) (a client effect).
X.god = { p1 = 0, p3 = 0, cu = nil, cuT = -1e9, rate = nil, nextT = 0, hurtT = 0, seenT = 0, upT = 0, holdUntil = 0, cuts = 0 }
-- 9.2b: God mode is paced. All three loops share one beat of "God mode hits per second" (the slider is the most it
-- uses). A server that stops counting hits when they come too fast is noticed (mobs in range, no damage for 0.8 s):
-- the beat is halved (never below 4 a second) and held for 10 s; while hits land it rises 20 % every 2 s back to the slider.
function X.godGate(now, lost, hasTargets, mayCut)
    local G = X.god
    local cap = math.max(4, State.godRate)
    G.rate = math.min(G.rate or math.min(10, cap), cap)
    if lost > 0 then G.hurtT = now end
    if not hasTargets then G.seenT = now return false end
    if now - G.seenT > 1.5 then G.hurtT = math.max(G.hurtT, now) end -- targets just came: give the hits time to land
    G.seenT = now
    if now - G.hurtT > 0.8 then
        -- no damage: first the storm moves you closer (X.stormStand); only from the closest spot is it the pace
        if mayCut and now - (G.cutT or -1e9) > 1 then
            G.rate, G.cutT, G.holdUntil, G.hurtT, G.cuts = math.max(4, G.rate * 0.5), now, now + 10, now, G.cuts + 1
        end
    elseif now > G.holdUntil and now - G.upT > 2 and now - G.hurtT < 0.5 then
        G.rate, G.upT = math.min(cap, G.rate * 1.2), now
    end
    if now < G.nextT then return false end
    G.nextT = math.max(G.nextT + 1 / G.rate, now - 0.05)
    return true
end
function X.godPart1(char, tool)
    local a, h = X.netRemotes()
    if not h or tool.ToolTip == "Gun" then return end
    local others, base = {}, nil
    local me = char:GetPivot().Position
    local function scan(folder)
        for _, m in ipairs(folder and folder:GetChildren() or {}) do
            if #others >= 60 then return end
            local head = m:FindFirstChild("Head")
            local hum = m:FindFirstChild("Humanoid")
            if head and head:IsA("BasePart") and hum and hum:IsA("Humanoid") and hum.Health > 0 and m ~= char then
                others[#others + 1] = { m, head }
                base = head
            end
        end
    end
    scan(Res.Enemies())
    if State.godPlayers then scan(Workspace:FindFirstChild("Characters")) end
    if #others == 0 then return end
    local click = tool:FindFirstChild(Config.HitKey.ClickRemote)
    if click and click:IsA("RemoteEvent") then
        for _, t in ipairs(others) do
            local root = t[1]:FindFirstChild("HumanoidRootPart")
            local d = root and root.Position - me
            if d and d.Magnitude > 0.05 and isFiniteVec(d) then X.fireOwn(click, "FireServer", { n = 2, d.Unit, 1 }) end
        end
    else
        if a then X.fireOwn(a, "FireServer", { n = 1, 0 }) end
        X.fireOwn(h, "FireServer", { n = 2, base, others })
    end
    X.god.p1 = X.god.p1 + 1
end
function X.godPart3(char, hrp, tool)
    local G = X.god
    local a, h = X.netRemotes()
    if not h then return end
    local mobs = {}
    for _, m in ipairs(Res.Enemies() and Res.Enemies():GetChildren() or {}) do
        local r, hum = m:FindFirstChild("HumanoidRootPart"), m:FindFirstChild("Humanoid")
        if r and hum and hum:IsA("Humanoid") and hum.Health > 0 and (r.Position - hrp.Position).Magnitude <= 60 then
            mobs[#mobs + 1] = m
            if #mobs >= 40 then break end
        end
    end
    if #mobs == 0 then return end
    if os.clock() - G.cuT > 10 then
        G.cuT, G.cu = os.clock(), nil
        local mods = ReplicatedStorage:FindFirstChild("Modules")
        local cu = mods and mods:FindFirstChild("CombatUtil")
        if cu and cu:IsA("ModuleScript") then
            local ok, mod = pcall(require, cu)
            if ok and type(mod) == "table" then G.cu = mod end
        end
    end
    if a then X.fireOwn(a, "FireServer", { n = 0 }) end
    local uid = string.sub(tostring(LocalPlayer.UserId), 2, 4)
    for _, m in ipairs(mobs) do
        local r = m.HumanoidRootPart
        X.fireOwn(h, "FireServer", { n = 5, r, { { m, r } }, nil, nil, uid .. tostring(math.random(10000, 99999)) })
        if G.cu then
            pcall(function() G.cu:ApplyDamageHighlight(m, char, G.cu:GetWeaponName(tool), r, nil) end)
        end
    end
    G.p3 = G.p3 + 1
end
function X.setStorm(on)
    local S = X.storm
    State.storm = on
    if on and not S.conn then
        S.secT, S.secSent, S.dmgAcc, S.lastT = os.clock(), 0, 0, os.clock()
        -- the step reached last time (this session or saved) is kept: only the measurements start again
        if not S.loaded then
            S.loaded = true
            local ok, d = pcall(function() return Cap.files and isfile("BFHub_storm.json") and HttpService:JSONDecode(readfile("BFHub_storm.json")) or nil end)
            if ok and type(d) == "table" and d.v == 1 and isFiniteNum(d.level) then S.level, S.savedLevel = math.clamp(math.floor(d.level), 1, 6), d.level end
        end
        S.rates, S.winDmg, S.winT, S.holdUntil, S.held = {}, 0, 0, 0, false
        S.conn = RunService.Heartbeat:Connect(function()
            local ok, err = pcall(X.stormFrame)
            if not ok and err ~= S.lastErr then
                S.lastErr = err
                Log.add("err", "hit storm: " .. tostring(err))
            end
        end)
        maid:Give(S.conn)
        X.stormEnsure(os.clock())
    elseif not on and S.conn then
        S.conn:Disconnect()
        S.conn = nil
    end
    if not on then S.state, S.rate, S.dps = "off", 0, 0 end
end
function X.stormStatus()
    local S, K = X.storm, X.key
    if not State.storm then return "Hit storm: off" end
    return string.format("Hit storm: %s | stand %.0f studs |" .. " %d mobs, %d parts per hit | %s | %.0f hit calls/s | %.0f damage/s | keyed twin: %s",
        S.state, (X.standoff()), S.mobs, S.parts, State.hitSpeed == "God mode" and "1 call per God mode beat" or State.stormAuto and string.format("%d of max %d calls a frame (auto)", S.level, math.clamp(math.floor(State.stormCalls), 1, 6))
            or string.format("%d calls a frame", math.clamp(math.floor(State.stormCalls), 1, 6)), S.rate, S.dps,
        (K.remote and K.seedRF) and string.format("sent %d, skipped %d", K.sent, K.dropped) or "not in this game")
        .. (State.hitSpeed == "God mode" and string.format(" | God mode: %.0f beats/s of max %d (%d slow-downs), part 1 x%d, part 3 x%d",
            X.god.rate or 0, State.godRate, X.god.cuts, X.god.p1, X.god.p3) or "")
end

-- 9.2h self-test of hitting and farm. report(kind, text), kind = "pass" | "fail" | "warn" | "info". Without opts.live
-- nothing moves and no hit call is sent (the seed call is asked once: it changes nothing). With opts.live: a 3 s hit storm
-- on the nearest enemy within 60 studs, with its HP before and after.
X.selfTest = X.selfTest or {}
X.selfTest["hitting"] = function(report, opts)
    opts = opts or {}
    local cfg, K = Config.HitKey, X.key
    local mods = ReplicatedStorage:FindFirstChild("Modules")
    local netMod = mods and mods:FindFirstChild("Net")
    report(netMod and "pass" or "fail", "Modules.Net: " .. (netMod and (netMod:GetFullName() .. " (" .. netMod.ClassName .. ")") or "not found"))
    X.fast.netT = nil
    local a, h = X.netRemotes()
    report(a and "pass" or "fail", "RE/RegisterAttack: " .. (a and a:GetFullName() or "not found"))
    report(h and "pass" or "fail", "RE/RegisterHit: " .. (h and h:GetFullName() or "not found"))
    K.t = nil
    local kr, ks = X.keyRemotes()
    if kr then
        report("pass", string.format("keyed hit call: %s (%s %s)", kr:GetFullName(), cfg.Attribute, tostring(K.id)))
    else
        report("warn", "keyed hit call: no RemoteEvent with attribute " .. cfg.Attribute .. " in ReplicatedStorage " .. table.concat(cfg.Folders, ", ") .. " (storm and net hits still work)")
    end
    if ks then
        local done, ok, raw
        local t0 = os.clock()
        task.spawn(function()
            ok, raw = pcall(function() return ks:InvokeServer() end)
            done = true
        end)
        while not done and os.clock() - t0 < 5 do task.wait(0.05) end
        if not done then
            report("fail", "seed " .. ks:GetFullName() .. ": no answer within 5 s")
        else
            local v = ok and X.seedValue(raw) or nil
            report(v and "pass" or "fail", string.format("seed %s answers %s %s in %.0f ms: %s", ks:GetFullName(), ok and type(raw) or "error", tostring(raw),
                (os.clock() - t0) * 1000, v and ("read as " .. string.format("%d", v)) or "not a whole number, keyed hits stay off"))
        end
    else
        report("warn", "seed: Modules.Net." .. cfg.SeedRemote .. " not found (keyed hits off)")
    end
    report("info", type(bit32) == "table" and "bit32: yes" or "bit32: missing (keyed hits off)")
    local char = LocalPlayer.Character
    local tool = char and char:FindFirstChildOfClass("Tool")
    if tool then
        local okW = X.stormWeaponOk(tool)
        report(okW and "pass" or "warn", string.format("held weapon: %s | %s = %s | ToolTip %q | hit storm takes it: %s", tool.Name, cfg.WeaponAttr,
            tostring(tool:GetAttribute(cfg.WeaponAttr)), tool.ToolTip, okW and "yes" or "no"))
    else
        report("warn", "held weapon: none (hit storm and fast attack need a melee, sword or fruit in hand)")
    end
    local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
    local tips = {}
    for _, t in ipairs(bp and bp:GetChildren() or {}) do
        if t:IsA("Tool") and #tips < 12 then tips[#tips + 1] = string.format("%s [%s / %s]", t.Name, tostring(t:GetAttribute(cfg.WeaponAttr)), t.ToolTip) end
    end
    report("info", "backpack weapons [" .. cfg.WeaponAttr .. " / ToolTip]: " .. (#tips > 0 and table.concat(tips, ", ") or "none"))
    local where = QuestDB.windowNote()
    if where then
        report("pass", "quest window: " .. where .. " | text: " .. QuestDB.text())
    else
        local seen = QuestDB.probeGui()
        report("info", "quest window: not at PlayerGui.Main.Quest; the farm finds it by its text once a quest is open (farming is not blocked). Named *quest* in PlayerGui: "
            .. (#seen > 0 and table.concat(seen, "; ") or "none"))
    end
    local lv = Res.Level()
    report(lv and "pass" or "fail", "level: " .. tostring(lv) .. ((lv and lv >= Config.MaxNormalLevel) and " (max normal level: One Click's \"When I reach level\" choice applies)" or ""))
    report("info", Cap.hook and "hookmetamethod: yes (copied hit and remote logger can work)"
        or "hookmetamethod: no (copied hit and remote logger are off; hit storm, God mode, net and keyed hits do not need it)")
    report("info", string.format("storm range %d studs, hit speed %s, storm %s, fast attack %s", State.stormRange, tostring(State.hitSpeed),
        State.storm and "on" or "off", State.fastAttack and "on" or "off"))
    if not opts.live then
        report("info", "live hit test skipped: it needs permission to send hit calls")
        return
    end
    local hrp = getHRP()
    if not (hrp and tool and X.stormWeaponOk(tool)) then
        report("warn", "live: needs your character and a melee, sword or fruit in hand")
        return
    end
    local best, bd
    local folder = Res.Enemies()
    for _, m in ipairs(folder and folder:GetChildren() or {}) do
        if enemyOk(m) then
            local d = (m.HumanoidRootPart.Position - hrp.Position).Magnitude
            if d <= 60 and (not bd or d < bd) then best, bd = m, d end
        end
    end
    if not best then
        report("warn", "live: no enemy within 60 studs; stand next to one and run it again")
        return
    end
    local hum = best:FindFirstChildOfClass("Humanoid")
    local hp0, sent0, k0, was = hum.Health, X.storm.sent, K.sent, State.storm
    if not was then X.setStorm(true) end
    task.wait(3)
    if not was then X.setStorm(false) end
    local hp1 = best.Parent and hum.Health or 0
    report(hp1 < hp0 and "pass" or "fail", string.format("live: %s at %.0f studs, HP %.0f -> %.0f in 3 s, %d storm calls, %d keyed calls (storm: %s)",
        best.Name, bd, hp0, hp1, X.storm.sent - sent0, K.sent - k0, X.storm.state))
end

-- ============================================================================
-- Freeze mobs (9.2). A mob moves on the server only through whoever simulates it. For every mob this client simulates
-- (isnetworkowner true), its root is put back on its lock spot before each physics step, its velocity is zeroed and its
-- Humanoid gets WalkSpeed 0, no jump and no turning, so the server's AI cannot walk it anywhere.
-- A mob the server simulates cannot be held from here: those are counted as "not yours" and left alone.
-- With "Bring mobs" the lock spot is the place the pull put it, so both work together.
-- ============================================================================
X.frz = { locks = setmetatable({}, { __mode = "k" }), held = 0, notMine = 0, simT = 0, conn = nil }
function X.freezeRelease()
    local Z = X.frz
    for m, L in pairs(Z.locks) do
        local h = L.hum
        if h and h.Parent then
            pcall(function()
                h.WalkSpeed, h.AutoRotate = L.ws, L.ar
                if L.jp then h.JumpPower = L.jp end
                if L.jh then h.JumpHeight = L.jh end
            end)
        end
        Z.locks[m] = nil
    end
    Z.held, Z.notMine = 0, 0
end
function X.freezeFrame()
    local Z, now = X.frz, os.clock()
    if not State.freezeMobs or State.unloaded then return end
    local hrp, folder = getHRP(), Res.Enemies()
    if not (hrp and folder) then return end
    if Cap.hiddenprop and now - Z.simT > 1 then
        Z.simT = now
        pcall(function() sethiddenproperty(LocalPlayer, "SimulationRadius", math.huge) end)
    end
    local canTell = type(isnetworkowner) == "function"
    local held, notMine, me, n = 0, 0, hrp.Position, 0
    -- workspace.Enemies, plus enemies that came out of gifts and chimneys wherever the game put them (X.spawned)
    local list = folder:GetChildren()
    for m in pairs(X.spawned) do if m.Parent and m.Parent ~= folder then list[#list + 1] = m end end
    for _, m in ipairs(list) do
        n = n + 1
        if n > 300 then break end
        local L = Z.locks[m]
        if enemyOk(m) and (m.HumanoidRootPart.Position - me).Magnitude <= State.freezeRadius then
            local r, h = m.HumanoidRootPart, m:FindFirstChildOfClass("Humanoid")
            local mine = not canTell or isnetworkowner(r)
            if not mine then
                notMine = notMine + 1
            else
                if not L then
                    L = { cf = r.CFrame, hum = h, ws = h.WalkSpeed, ar = h.AutoRotate }
                    if h.UseJumpPower then L.jp = h.JumpPower else L.jh = h.JumpHeight end
                    Z.locks[m] = L
                end
                local pull = Farm.pulled[m]
                if pull and pull.set and (pull.set - L.cf.Position).Magnitude > 1 then
                    L.cf = CFrame.new(pull.set) * L.cf.Rotation
                end
                r.CFrame = L.cf
                r.AssemblyLinearVelocity = Vector3.zero
                r.AssemblyAngularVelocity = Vector3.zero
                h.WalkSpeed, h.AutoRotate = 0, false
                if h.UseJumpPower then h.JumpPower = 0 else h.JumpHeight = 0 end
                held = held + 1
            end
        elseif L and not enemyOk(m) then
            Z.locks[m] = nil
        end
    end
    Z.held, Z.notMine = held, notMine
end
function X.setFreezeMobs(on)
    local Z = X.frz
    State.freezeMobs = on
    if on and not Z.conn then
        Z.conn = RunService.Stepped:Connect(function()
            local ok, err = pcall(X.freezeFrame)
            if not ok and err ~= Z.lastErr then
                Z.lastErr = err
                Log.add("err", "freeze mobs: " .. tostring(err))
            end
        end)
        maid:Give(Z.conn)
        if type(isnetworkowner) ~= "function" and not Z.told then
            Z.told = true
            notify("Freeze mobs", "No isnetworkowner in this executor: every mob near you is held, but only the ones you simulate really stop.", "warn")
        end
    elseif not on and Z.conn then
        Z.conn:Disconnect()
        Z.conn = nil
        X.freezeRelease()
    end
end
function X.freezeStatus()
    local Z = X.frz
    if not State.freezeMobs then return "Freeze mobs: off" end
    return string.format("Freeze mobs: holding %d | %d near you are simulated by the server (cannot be held)%s", Z.held, Z.notMine,
        type(isnetworkowner) == "function" and "" or " | isnetworkowner missing: count is not proof")
end

-- ============================================================================
-- Raids (all names recalled from public scripts, unverified)
-- ============================================================================
X.raidIdx, X.raidLastStart, X.raidWasActive = 1, 0, false
-- 9.2g counted every "Island N" under _WorldOrigin.Locations, anywhere on the map, as a running raid: islands left over
-- after your raid, or another player's raid, kept raid mode on (or turned it back on) and the farm flew you to them.
X.raidDone = setmetatable({}, { __mode = "k" }) -- island markers of a raid that already ended
function X.raidIslands(all)
    local out, inst, best = {}, {}, {}
    local wo = Workspace:FindFirstChild("_WorldOrigin")
    local loc = wo and wo:FindFirstChild("Locations")
    local hrp = getHRP()
    local me = hrp and hrp.Position
    if loc and (me or all) then
        for _, c in ipairs(loc:GetChildren()) do
            local n = tonumber(string.match(c.Name, "^Island (%d+)$"))
            if n and c:IsA("PVInstance") and (all or not X.raidDone[c]) then
                local ok, cf = pcall(function() return c:GetPivot() end)
                if ok and isFiniteVec(cf.Position) then
                    local d = me and (cf.Position - me).Magnitude or 0
                    if (all or d <= Config.Raid.IslandRange) and (not best[n] or d < best[n]) then
                        best[n], out[n], inst[n] = d, cf.Position, c
                    end
                end
            end
        end
    end
    return out, inst
end
-- The raid timer on your screen: visible (true/false) and its path, or nil when this build has none of the paths.
function X.raidTimer()
    local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if not pg then return nil end
    for _, path in ipairs(Config.Raid.TimerPaths) do
        local node = pg
        for name in string.gmatch(path, "[^%.]+") do
            node = node and node:FindFirstChild(name)
        end
        if node and node:IsA("GuiObject") then return node.Visible == true, path end
    end
    return nil
end
function X.raidIslandsCached()
    local now = os.clock()
    if X.raidCache and now - (X.raidCacheT or 0) < 0.3 then return X.raidCache, X.raidCacheInst end
    X.raidCache, X.raidCacheInst = X.raidIslands()
    X.raidCacheT = now
    return X.raidCache, X.raidCacheInst
end
-- Running = your raid timer shows and an island is near you. Builds without the timer: an island near you that is not
-- from a raid that already ended. The timer coming back means a new raid, so the ended raid's islands count again.
function X.raidActive()
    local timer, path = X.raidTimer()
    X.raidTimerPath = path
    if timer and not X.raidTimerWas then X.raidDone = setmetatable({}, { __mode = "k" }) X.raidCache = nil end
    X.raidTimerWas = timer
    if timer == false then return false end
    local isl = X.raidIslandsCached()
    return next(isl) ~= nil
end
-- Island choice is driven by live enemies, never by a timer:
--   1. the lowest-numbered island that still has live enemies near it is the focus;
--   2. with no enemies anywhere the focus stays put, and only moves to the next higher island after this one was
--      seen with enemies and then stayed empty for 6 s (or stayed empty for 30 s without ever being seen);
--   3. it never wraps around, so it can no longer jump to the last island while enemies are still spawning.
X.raidIdx, X.raidIslandSeen = 1, {}
function X.raidEnemiesNear(pos)
    local folder = Res.Enemies()
    if not folder then return 0 end
    local n = 0
    for _, m in ipairs(folder:GetChildren()) do
        if enemyOk(m) and (m.HumanoidRootPart.Position - pos).Magnitude <= 700 then n = n + 1 end
    end
    return n
end
function X.raidPick()
    local now = os.clock()
    if X.raidPickCache and now - (X.raidPickT or 0) < 0.4 then return X.raidPickCache end
    local isl = X.raidIslandsCached()
    local pos
    if State.raidLockIdx and isl[State.raidLockIdx] then
        X.raidIdx = State.raidLockIdx
        pos = isl[State.raidLockIdx]
    else
        for i = 1, 5 do
            if isl[i] and X.raidEnemiesNear(isl[i]) > 0 then
                X.raidIdx = i
                X.raidClearT = nil
                X.raidIslandSeen[i] = true
                pos = isl[i]
                break
            end
        end
        if not pos then
            local cur = isl[X.raidIdx]
            if not cur then
                for i = 1, 5 do
                    if isl[i] then
                        X.raidIdx = i
                        cur = isl[i]
                        break
                    end
                end
            end
            if cur then
                X.raidClearT = X.raidClearT or now
                local waited = now - X.raidClearT
                if (X.raidIslandSeen[X.raidIdx] and waited > 6) or waited > 30 then
                    for i = X.raidIdx + 1, 5 do
                        if isl[i] then
                            X.raidIdx = i
                            X.raidClearT = nil
                            cur = isl[i]
                            break
                        end
                    end
                end
            end
            pos = cur
        end
    end
    X.raidPickCache, X.raidPickT = pos, now
    return pos
end
function X.raidTarget() return X.raidPick() end
function X.raidPoints()
    local out = {}
    for _, p in pairs(X.raidIslandsCached()) do out[#out + 1] = p end
    return out
end
function X.nearAny(pos, points, radius)
    for _, p in ipairs(points) do
        if (pos - p).Magnitude <= radius then return true end
    end
    return false
end
-- Debounce: a raid counts as running after 3 sightings in a row and as finished after 5 misses in a row,
-- so a single missing frame can no longer start and stop the farm loop over and over.
X.raidSeen, X.raidGone, X.raidState = 0, 0, false
function X.raidStable()
    if X.raidActive() then
        X.raidSeen, X.raidGone = X.raidSeen + 1, 0
    else
        X.raidSeen, X.raidGone = 0, X.raidGone + 1
    end
    if not X.raidState and X.raidSeen >= 3 then
        X.raidState = true
    elseif X.raidState and X.raidGone >= 5 then
        X.raidState = false
    end
    return X.raidState
end
function X.resetRaidState()
    X.raidSeen, X.raidGone, X.raidState = 0, 0, false
    X.raidStarting, X.raidPending, X.raidWasActive = false, false, false
    X.raidDone, X.raidCache, X.raidEndT, X.raidFailedStarts, X.raidWait = setmetatable({}, { __mode = "k" }), nil, nil, 0, nil
    X.raidLastInst, X.raidTimerWas, X.raidLastStart = nil, nil, 0
    X.summonCD, X.summonMissT, X.chipFails = nil, nil, 0
    X.raidIdx, X.raidClearT, X.raidIslandSeen, X.raidPickCache = 1, nil, {}, nil
    X.raidAttackTarget, X.raidAttackScanT = nil, nil
    if State.raidMode then
        State.raidMode = false
        refreshFarmLoop()
    end
    clearGoal("raid")
end

function X.hasChip()
    local function scan(c)
        if not c then return false end
        for _, t in ipairs(c:GetChildren()) do
            if t:IsA("Tool") and string.find(string.lower(t.Name), Config.Raid.ChipTool, 1, true) then return true end
        end
        return false
    end
    return scan(LocalPlayer:FindFirstChildOfClass("Backpack")) or scan(LocalPlayer.Character)
end
function X.buyChip()
    local cmd = Config.Raid.SelectCmd
    local ok, res = invokeCommF(cmd[1], cmd[2], State.raidChip)
    Log.add("cmd", "Raid chip " .. State.raidChip .. " -> " .. tostring(ok) .. " / " .. tostring(res))
    return ok
end
function X.findSummon(force)
    if X.summonCD and X.summonCD.Parent then return X.summonCD end
    -- do not rescan the whole map every cooldown when the button simply is not there
    if not force and os.clock() - (X.summonMissT or -1e9) < 120 then return nil end
    local map = Res.Map()
    if not map then
        X.summonMissT = os.clock()
        return nil
    end
    local n, best, bestRank = 0, nil, nil
    for _, d in ipairs(map:GetDescendants()) do
        n = n + 1
        if n % 4000 == 0 then task.wait() end
        if d:IsA("ClickDetector") then
            local p = d.Parent
            for _ = 1, 4 do
                if not p then break end
                local lname = string.lower(p.Name)
                for rank, pat in ipairs(Config.Raid.SummonPatterns) do
                    if string.find(lname, pat, 1, true) then
                        if not bestRank or rank < bestRank then best, bestRank = d, rank end
                        break
                    end
                end
                p = p.Parent
            end
        end
    end
    if best then
        X.summonCD = best
        return best
    end
    X.summonMissT = os.clock()
    return nil
end

function X.startRaid()
    if X.raidStarting then return end
    X.raidStarting = true
    task.spawn(function()
        local ok, err = pcall(function()
            local hum = getHum()
            if not (hum and hum.Health > 0) then return end
            if State.raidBuyChip and not X.hasChip() then
                X.buyChip()
                task.wait(2)
                if X.hasChip() then
                    X.chipFails = 0
                else
                    X.chipFails = (X.chipFails or 0) + 1
                    if X.chipFails >= 2 then
                        -- never keep buying: a wrong chip tool name would otherwise spend currency forever
                        State.raidBuyChip = false
                        local e = X.regFind("Raids/Buy a chip before starting")
                        if e then e.obj.Set(false, true) end
                        notify("Raid", "No chip tool showed up after two purchases, so chip buying is switched off. Check Config.Raid.ChipTool.", "err")
                    end
                end
            end
            -- 9.2g flew to the button and pressed it without a chip, every 10 s: the "teleports you again" after a raid
            if not X.hasChip() then
                X.raidWait = "no chip in your bag, so no trip to the summon button"
                notify("Raid", "No chip in your bag, so no trip to the summon button. Buy one (Buy selected chip) or turn on Buy a chip before starting.", "warn")
                return
            end
            local cd = X.findSummon()
            if not cd then
                X.raidStartFailed("summon button not found (recalled names RaidSummon2 / RaidSummon). Stand at the raid lab and use Log summon candidates.")
                return
            end
            local part = cd.Parent
            local base = part and (part:IsA("BasePart") and part or seaPart(part))
            if not base then
                X.raidStartFailed("the summon button has no part to walk to")
                return
            end
            X.raidWait = nil
            setGoal("raidsummon", function() return CFrame.new(base.Position + Vector3.new(0, 3, 6)) end, State.speed, true, function()
                if type(fireclickdetector) ~= "function" then
                    X.raidStartFailed("fireclickdetector is missing; press the summon button by hand")
                    return
                end
                pcall(fireclickdetector, cd)
                X.raidPending, X.raidPendingT = true, os.clock()
                X.raidPresses = (X.raidPresses or 0) + 1
                X.raidDone = setmetatable({}, { __mode = "k" }) -- a new raid may reuse the island markers
                X.raidCache = nil
                Log.add("raid", "Summon pressed: " .. cd:GetFullName())
                notify("Raid", "Summon button pressed, waiting for the raid to start.", "ok")
            end)
        end)
        if not ok then Log.add("err", "startRaid: " .. tostring(err)) end
        X.raidStarting = false
    end)
end

function X.raidTick()
    local active = X.raidStable()
    if State.raidMode ~= active then
        State.raidMode = active
        refreshFarmLoop()
    end
    if active then
        X.raidPending, X.raidFailedStarts, X.raidWait = false, 0, nil
        local _, inst = X.raidIslandsCached()
        X.raidLastInst = X.raidLastInst or {}
        for _, c in pairs(inst or {}) do X.raidLastInst[c] = true end
        if not X.raidWasActive then
            X.raidStarted = os.clock()
            X.raidIdx, X.raidClearT, X.raidIslandSeen, X.raidPickCache = 1, nil, {}, nil -- every raid starts on island 1
        end
        X.raidWasActive = true
        if not Loops.farm then refreshFarmLoop() end -- watchdog: the farm loop must run for the whole raid
        local elapsed = os.clock() - (X.raidStarted or os.clock())
        if State.raidMaxMin > 0 and elapsed > State.raidMaxMin * 60 and os.clock() - (X.raidHopT or 0) > 60 then
            X.raidHopT = os.clock()
            notify("Raid", "This raid is taking too long, hopping server.", "warn")
            task.spawn(serverHop)
        end
        if elapsed > 2400 then
            notify("Raid", "A raid has looked active for 40 minutes, so detection is probably wrong. Auto raid switched off.", "err")
            local e = X.regFind("Raids/Auto raid")
            if e then e.obj.Set(false) else X.setAutoRaid(false) end
        end
        return
    end
    if X.raidWasActive then
        X.raidWasActive = false
        X.raidsDone = (X.raidsDone or 0) + 1
        X.lastRaidDur = os.clock() - (X.raidStarted or os.clock())
        X.raidLastStart = os.clock()
        X.raidEndT = os.clock()
        -- the islands of this raid no longer count, so nothing flies you back to them; a new raid clears this
        for c in pairs(X.raidLastInst or {}) do X.raidDone[c] = true end
        X.raidLastInst, X.raidCache, X.raidPickCache = nil, nil, nil
        clearGoal("raid")
        if State.raidCollect then X.afterRaidCollect() end
        X.alert("raid", string.format("raid finished in %.0f s", X.lastRaidDur or 0))
        if State.raidNotify then notify("Raid", "Raid finished.", "ok") end
    end
    if State.raidAutoStart and not X.raidStarting then
        local now = os.clock()
        if X.raidPending then
            -- the button was pressed: wait for the raid itself, never press again while it may still be starting
            if now - (X.raidPendingT or now) <= Config.Raid.StartTimeout then return end
            X.raidPending = false
            X.raidStartFailed(string.format("no raid started within %d s of the press", Config.Raid.StartTimeout))
            return
        end
        if State.goal and State.goal.key == "raidsummon" then return end -- on the way to the button
        if now - (X.raidLastStart or 0) <= math.max(State.raidCooldown, 10) then return end
        if not X.hasChip() and not State.raidBuyChip then
            X.raidWait = "no chip in your bag (turn on Buy a chip before starting, or get one)"
            return
        end
        X.raidLastStart = now
        X.startRaid()
    end
end

-- A start that did not work. After Config.Raid.MaxFailedStarts in a row automatic starts switch off.
function X.raidStartFailed(why)
    X.raidFailedStarts = (X.raidFailedStarts or 0) + 1
    X.raidWait = why
    Log.add("raid", string.format("Raid start %d failed: %s", X.raidFailedStarts, why))
    if X.raidFailedStarts >= Config.Raid.MaxFailedStarts then
        X.raidFailedStarts = 0
        State.raidAutoStart = false
        local e = X.regFind("Raids/Start raids automatically")
        if e then e.obj.Set(false, true) end
        notify("Raid", string.format("%d raid starts in a row did not work (%s), so automatic starts are off.", Config.Raid.MaxFailedStarts, why), "err")
    else
        notify("Raid", "Raid start did not work: " .. why, "warn")
    end
end

function X.raidStatus()
    local timer, path = X.raidTimer()
    local isl = X.raidIslandsCached()
    local count = 0
    for _ in pairs(isl) do count = count + 1 end
    local now = os.clock()
    local what
    if X.raidState then
        what = string.format("ACTIVE %.0f s, island %d", now - (X.raidStarted or now), X.raidIdx or 1)
    elseif X.raidPending and now - (X.raidPendingT or now) <= Config.Raid.StartTimeout then
        what = string.format("summon pressed %.0f s ago, waiting for the raid", now - (X.raidPendingT or now))
    elseif X.raidPending then
        what = string.format("summon pressed %.0f s ago, no raid started", now - (X.raidPendingT or now))
    elseif State.goal and State.goal.key == "raidsummon" then
        what = "on the way to the summon button"
    elseif X.raidStarting then
        what = "getting a chip"
    elseif X.raidEndT then
        what = string.format("raid over %.0f s ago, waiting for a new one", now - X.raidEndT)
    elseif count > 0 then
        what = "islands near you, checking"
    else
        what = "no raid"
    end
    if not X.raidState and X.raidWait then what = what .. " (" .. X.raidWait .. ")" end
    local sig = timer == nil and "no raid timer on screen in this build (islands decide)" or ("timer " .. path .. (timer and " shown" or " hidden"))
    return string.format("Raid: %s | %s | islands near you %d | chip in bag: %s", what, sig, count, X.hasChip() and "yes" or "no")
end

X.selfTest = X.selfTest or {}
X.selfTest["raid"] = function(report, opts)
    local timer, path = X.raidTimer()
    if timer == nil then
        report("warn", "no raid timer found under PlayerGui (" .. table.concat(Config.Raid.TimerPaths, ", ") .. "): islands near you decide alone")
    else
        report("pass", "raid timer found at PlayerGui." .. path .. ", " .. (timer and "shown" or "hidden"))
    end
    local all = X.raidIslands(true)
    local near = X.raidIslands()
    local nAll, nNear, nDone = 0, 0, 0
    for _ in pairs(all) do nAll = nAll + 1 end
    for _ in pairs(near) do nNear = nNear + 1 end
    for _ in pairs(X.raidDone) do nDone = nDone + 1 end
    report("info", string.format("raid islands: %d numbers on the map, %d near you (within %d), %d markers from an ended raid", nAll, nNear, Config.Raid.IslandRange, nDone))
    report("info", X.raidStatus())
    if State.goal and string.sub(State.goal.key, 1, 4) == "raid" and not X.raidState and State.goal.key ~= "raidsummon" then
        report("fail", "a raid island trip is running while no raid is (goal " .. State.goal.key .. ")")
    else
        report("pass", "no raid island trip without a raid")
    end
    if State.autoRaid and State.raidAutoStart and not X.hasChip() and not State.raidBuyChip then
        report("warn", "automatic starts wait for a chip: none in your bag and chip buying is off")
    end
    local okS, cd = pcall(X.findSummon, true)
    if okS and cd then
        report("info", "summon button: " .. cd:GetFullName())
    else
        report("warn", "no summon button under workspace.Map here (" .. table.concat(Config.Raid.SummonPatterns, ", ") .. "): normal away from the raid lab")
    end
end

function X.setAutoRaid(on)
    State.autoRaid = on
    X.resetRaidState()
    if on then
        -- Auto Raid should turn on the attack path itself, not rely on a separate Farm toggle.
        State.farmAutoAttack = true
        X.enableFast(true)
        startLoop("raid", 0.25, X.raidTick)
    else
        stopLoop("raid")
    end
end

-- ============================================================================
-- v1.7 modules
-- ============================================================================
X.questHistory, X.buyLog, X.fruitHistory = {}, {}, {}

-- Attack pump: runs every frame, independent of the 0.02 s farm tick, so attacks are as fast as the frame rate allows.
function X.pumpBody()
    local hrp = getHRP()
    if not hrp then return end
    X.guardStep()
    local target
    if farmActive() and State.farmAutoAttack then
        local t = Farm.target
        if t and enemyOk(t) then
            local targetRoot = t:FindFirstChild("HumanoidRootPart")
            if targetRoot and (hrp.Position - targetRoot.Position).Magnitude < math.max(State.height + 25, 58) then target = t end
        end
    end
    -- Raid fallback target lookup is deliberately throttled. Scanning every enemy
    -- on every Heartbeat caused CPU spikes that became noticeable during long raids.
    if not target and State.raidMode and State.farmAutoAttack then
        local now = os.clock()
        if not X.raidAttackScanT or now - X.raidAttackScanT >= 0.35
            or (X.raidAttackTarget and not enemyOk(X.raidAttackTarget)) then
            X.raidAttackScanT = now
            X.raidAttackTarget = findNearestEnemy(nil)
        end
        if X.raidAttackTarget and enemyOk(X.raidAttackTarget) then
            target = X.raidAttackTarget
        end
    elseif not State.raidMode then
        X.raidAttackTarget, X.raidAttackScanT = nil, nil
    end
    if X.focus and enemyOk(X.focus) then target = X.focus end
    if not target and Aura.hasTarget and Aura.nearest and enemyOk(Aura.nearest) then target = Aura.nearest end
    if not target and State.pvpTrigger then
        local pv = X.pvp
        if pv.part and pv.target and (pv.part.Position - hrp.Position).Magnitude <= State.triggerRange then target = pv.target end
    end
    if not target then return end
    -- Mastery finisher: weaken with the normal selected weapon, then equip the
    -- chosen category when the NPC reaches the configured remaining HP percent.
    if State.masteryFinish and target:FindFirstChildOfClass("Humanoid") then
        local hum = target:FindFirstChildOfClass("Humanoid")
        local maxHp = hum.MaxHealth
        if maxHp > 0 and (hum.Health / maxHp) * 100 <= State.masteryHPPercent then
            local masteryTools = toolsOfType(State.masteryType)
            local playerHum = getHum()
            if #masteryTools > 0 and playerHum and masteryTools[1].Parent ~= LocalPlayer.Character then
                pcall(function() playerHum:EquipTool(masteryTools[1]) end)
            end
        elseif State.autoEquip and farmActive() then
            pcall(equipSelected)
        end
    end
    local now = os.clock()
    -- one step per frame; the engine itself paces swings and hit calls
    -- enemies from gifts and chimneys always get the fast engine, also after Stop everything switched it off
    if not (State.fastAttack or X.focus) and now - Farm.lastAttack < State.attackInterval then return end
    Farm.lastAttack = now
    X.attackStep(target)
end
maid:Give(RunService.Heartbeat:Connect(function()
    local ok, err = pcall(X.pumpBody)
    if not ok and os.clock() - (X.pumpErrT or 0) > 5 then
        X.pumpErrT = os.clock()
        Log.add("err", "attack pump: " .. tostring(err))
    end
end))

function X.queueMob()
    local q = State.queue
    if #q == 0 then return nil end
    X.queueIdx = X.queueIdx or 1
    if Farm.kills - (X.queueBase or 0) >= State.queueKills then
        X.queueBase = Farm.kills
        X.queueIdx = X.queueIdx % #q + 1
    end
    return q[X.queueIdx]
end
function X.playerNear(pos, radius)
    if radius <= 0 then return false end
    for _, p in ipairs(Players:GetPlayers()) do
        local r = p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
        if r and (r.Position - pos).Magnitude <= radius then return true end
    end
    return false
end
function X.sendWebhook(text, fruit)
    -- fruit alerts use the fruit webhook when one is set (8.0 sent them to the general one first)
    local url = (fruit and State.fruitWebhookUrl ~= "" and State.fruitWebhookUrl) or (State.webhookUrl ~= "" and State.webhookUrl) or State.fruitWebhookUrl
    if not Cap.http or string.sub(url, 1, 8) ~= "https://" then return end
    task.spawn(function()
        pcall(function()
            Cap.http({ Url = url, Method = "POST", Headers = { ["Content-Type"] = "application/json" }, Body = HttpService:JSONEncode({ content = text }) })
        end)
    end)
end
function X.fruitSeen(name)
    X.fruitHistory[#X.fruitHistory + 1] = os.date("%H:%M:%S") .. " " .. name
    if #X.fruitHistory > 100 then table.remove(X.fruitHistory, 1) end
    if State.fruitWebhookOn then X.sendWebhook(name .. " spawned in server " .. string.sub(game.JobId, 1, 8), true) else X.alert("fruit", name .. " spawned") end
end
function X.bfs(pred, maxDepth, limit)
    local out, queue, head, visited = {}, { { Workspace, 0 } }, 1, 0
    while queue[head] do
        local inst, depth = queue[head][1], queue[head][2]
        head = head + 1
        visited = visited + 1
        if visited % 3000 == 0 then task.wait() end
        if visited > 40000 then break end
        if depth > 0 and pred(inst) then
            out[#out + 1] = inst
            if #out >= limit then break end
        end
        if depth < maxDepth then
            for _, c in ipairs(inst:GetChildren()) do queue[#queue + 1] = { c, depth + 1 } end
        end
    end
    return out
end
function X.afterRaidCollect()
    X.raidCollectUntil = os.clock() + 90
    startLoop("fruits", 1, fruitTick)
    task.delay(95, function()
        if not State.unloaded then refreshFruitLoop() end
    end)
end
function X.routeTick()
    local hum = getHum()
    local seat = hum and hum.SeatPart
    if seat then X.addSpot("Route", seat.Position, true) end
end
function X.resitTick()
    if farmActive() or State.goal then return end
    local hum, hrp, seat = getHum(), getHRP(), Sea.boatSeat
    if not (hum and hrp and seat and seat.Parent) or hum.SeatPart then return end
    if (hrp.Position - seat.Position).Magnitude < 80 and not seat.Occupant then
        teleportTo(CFrame.new(seat.Position + Vector3.new(0, 3, 0)))
    end
end

-- ============================================================================
-- Special islands: finder, notifier, ESP label, travel helpers and a server-hop hunter
-- ============================================================================
function X.specialContainers()
    local out = {}
    local map = Res.Map()
    if map then out[#out + 1] = map end
    local wo = Workspace:FindFirstChild("_WorldOrigin")
    local loc = wo and wo:FindFirstChild("Locations")
    if loc then out[#out + 1] = loc end
    out[#out + 1] = Workspace
    return out
end
function X.findSpecial(def)
    for _, container in ipairs(X.specialContainers()) do
        for _, c in ipairs(container:GetChildren()) do
            if c:IsA("PVInstance") then
                local lname = string.lower(c.Name)
                for _, pat in ipairs(def.patterns) do
                    if string.find(lname, pat, 1, true) then
                        local ok, cf = pcall(function() return c:GetPivot() end)
                        if ok and isFiniteVec(cf.Position) then return { inst = c, pos = cf.Position } end
                    end
                end
            end
        end
    end
    return nil
end
function X.specialDef(key)
    for _, def in ipairs(Config.SpecialIslands) do
        if def.key == key then return def end
    end
    return nil
end
function X.findInside(root, text)
    local n = 0
    for _, d in ipairs(root:GetDescendants()) do
        n = n + 1
        if n % 3000 == 0 then task.wait() end
        if d:IsA("PVInstance") and string.find(string.lower(d.Name), text, 1, true) then return d end
    end
    return nil
end
function X.highestPart(root)
    local best, bestY
    local n = 0
    for _, d in ipairs(root:GetDescendants()) do
        n = n + 1
        if n % 3000 == 0 then task.wait() end
        if d:IsA("BasePart") and d.CanCollide then
            local y = d.Position.Y + d.Size.Y / 2
            if not bestY or y > bestY then best, bestY = d, y end
        end
    end
    return best, bestY
end
function X.goToIsle(key)
    local def = X.specialDef(key)
    local f = def and X.findSpecial(def)
    if not f then
        notify(def and def.title or "Island", "Not found in this server. Use Islands > Discovery > Log island candidates to check the real names.", "err")
        return
    end
    travelTo(CFrame.new(f.pos + Vector3.new(0, State.isleHeight, 0)))
end

X.isle, X.isleLabels, X.islePrimed, X.isleView = {}, {}, false, {}
function X.huntStep()
    local wanted, foundKey = false, nil
    for _, def in ipairs(Config.SpecialIslands) do
        if State.isleHuntKeys[def.key] then
            wanted = true
            if X.isle[def.key] then
                foundKey = def.key
                break
            end
        end
    end
    if not wanted then
        notifyOnce("huntnone", "Island hunter", "Select at least one island type to hunt.", "err")
        return
    end
    if foundKey then
        local def = X.specialDef(foundKey)
        notify("Island hunter", def.title .. " found, hunting stopped.", "ok")
        X.ping()
        X.huntEmptySince = nil
        if State.isleHuntGo then X.goToIsle(foundKey) end
        local e = X.regFind("Islands/Island hunter (hop servers until found)")
        if e then e.obj.Set(false) else State.isleHunt = false end
        return
    end
    X.huntEmptySince = X.huntEmptySince or os.clock()
    local now = os.clock()
    if now - X.huntEmptySince >= State.isleHuntDelay and now - (X.huntLastHop or 0) > 20 then
        X.huntLastHop = now
        X.huntEmptySince = nil
        task.spawn(serverHop)
    end
end
function X.isleTick()
    local hrp = getHRP()
    for _, def in ipairs(Config.SpecialIslands) do
        local key = def.key
        local found = X.findSpecial(def)
        local was = X.isle[key]
        X.isle[key] = found
        if found and not was and X.islePrimed then
            X.alert("island", def.title .. " spawned")
            if State.isleNotify[key] then
                notify(def.title, "has spawned in this server.", "ok")
                if State.isleSound then X.ping() end
            end
            if State.isleGo[key] then travelTo(CFrame.new(found.pos + Vector3.new(0, State.isleHeight, 0))) end
        end
        local lbl = X.isleLabels[key]
        if found and State.isleESP[key] then
            local part = seaPart(found.inst)
            if part then
                if not (lbl and lbl.bb.Parent and lbl.adornee == part) then
                    if lbl then destroyESPEntry(lbl) end
                    lbl = X.newLabel(part, Theme.Accent, def.title)
                    lbl.adornee = part
                    X.isleLabels[key] = lbl
                end
                local t = lbl.bb:FindFirstChildOfClass("TextLabel")
                if t then t.Text = string.format("%s\n%.0fm", def.title, hrp and (found.pos - hrp.Position).Magnitude or 0) end
            end
        elseif lbl then
            destroyESPEntry(lbl)
            X.isleLabels[key] = nil
        end
    end
    X.islePrimed = true
    if State.isleHunt then X.huntStep() end
end
function X.refreshIsleLoop()
    local any = State.isleHunt or State.alerts.island
    for _, def in ipairs(Config.SpecialIslands) do
        if State.isleNotify[def.key] or State.isleESP[def.key] or State.isleGo[def.key] then any = true end
    end
    if any then
        X.islePrimed = false
        startLoop("isles", 2, X.isleTick)
    else
        stopLoop("isles")
        for key, lbl in pairs(X.isleLabels) do
            destroyESPEntry(lbl)
            X.isleLabels[key] = nil
        end
    end
end

-- ============================================================================
-- v1.9 modules: alerts, bosses, server browser, automation timers
-- ============================================================================
function X.alert(kind, text)
    if not State.alerts[kind] then return end
    local who = State.alertName and (LocalPlayer.Name .. ": ") or ""
    X.sendWebhook(State.alertPrefix .. who .. text)
end

function X.bossList()
    local folder = Res.Enemies()
    local best = {}
    if folder then
        for _, m in ipairs(folder:GetChildren()) do
            if enemyOk(m) then
                local h = m:FindFirstChildOfClass("Humanoid")
                if h.MaxHealth >= State.bossMinHP then
                    local cur = best[m.Name]
                    if not cur or h.MaxHealth > cur.maxhp then best[m.Name] = { name = m.Name, maxhp = h.MaxHealth, inst = m } end
                end
            end
        end
    end
    local out = {}
    for _, v in pairs(best) do out[#out + 1] = v end
    table.sort(out, function(a, b) return a.maxhp > b.maxhp end)
    return out
end
X.bossMap = {}
function X.bossOptions()
    local out = {}
    X.bossMap = {}
    for _, b in ipairs(X.bossList()) do
        local label = string.format("%s (%.0f HP)", b.name, b.maxhp)
        out[#out + 1] = label
        X.bossMap[label] = b
    end
    return out
end
X.bossEsp, X.bossKnown, X.bossPrimed = {}, {}, false
function X.bossTick()
    local list = X.bossList()
    local present = {}
    for _, b in ipairs(list) do
        present[b.inst] = true
        if not X.bossKnown[b.inst] then
            X.bossKnown[b.inst] = true
            if X.bossPrimed then
                if State.bossNotify then
                    notify("Boss spawned", string.format("%s (%.0f HP)", b.name, b.maxhp), "ok")
                    X.ping()
                end
                X.alert("boss", string.format("%s spawned (%.0f HP)", b.name, b.maxhp))
            end
        end
        if State.bossESP then
            local e = X.bossEsp[b.inst]
            if not e then
                e = newESPEntry(b.inst, b.inst.HumanoidRootPart, Theme.Bad)
                X.bossEsp[b.inst] = e
            end
            local hrp = getHRP()
            local h = b.inst:FindFirstChildOfClass("Humanoid")
            e.lbl.Text = string.format("%s\nHP %.0f  %.0fm", b.name, h and h.Health or 0, hrp and (b.inst.HumanoidRootPart.Position - hrp.Position).Magnitude or 0)
        end
    end
    for inst, e in pairs(X.bossEsp) do
        if not present[inst] or not State.bossESP then
            destroyESPEntry(e)
            X.bossEsp[inst] = nil
        end
    end
    for inst in pairs(X.bossKnown) do
        if not present[inst] then X.bossKnown[inst] = nil end
    end
    X.bossPrimed = true
    if State.bossHunt then
        if #list > 0 then
            notify("Boss hunter", list[1].name .. " found, hunting stopped.", "ok")
            X.ping()
            X.bossEmptySince = nil
            local e = X.regFind("Bosses/Boss hunter (hop servers until one spawns)")
            if e then e.obj.Set(false) else State.bossHunt = false end
        else
            X.bossEmptySince = X.bossEmptySince or os.clock()
            local now = os.clock()
            if now - X.bossEmptySince >= State.bossHuntDelay and now - (X.bossHopT or 0) > 20 then
                X.bossHopT = now
                X.bossEmptySince = nil
                task.spawn(serverHop)
            end
        end
    end
end
function X.refreshBossLoop()
    if State.bossESP or State.bossNotify or State.bossHunt or State.alerts.boss then
        X.bossPrimed = false
        startLoop("bosses", 1.5, X.bossTick)
    else
        stopLoop("bosses")
        for inst, e in pairs(X.bossEsp) do
            destroyESPEntry(e)
            X.bossEsp[inst] = nil
        end
    end
end

X.servers, X.serverMap = {}, {}
function X.fetchServers()
    local url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100", game.PlaceId)
    local body, err = httpGet(url)
    if not body then return nil, err end
    local ok, data = pcall(function() return HttpService:JSONDecode(body) end)
    if not ok or type(data) ~= "table" or type(data.data) ~= "table" then return nil, "unexpected response" end
    local out = {}
    for _, sv in ipairs(data.data) do
        if type(sv) == "table" and type(sv.id) == "string" and isFiniteNum(sv.playing) and isFiniteNum(sv.maxPlayers) then
            out[#out + 1] = { id = sv.id, playing = sv.playing, max = sv.maxPlayers, ping = isFiniteNum(sv.ping) and sv.ping or nil }
        end
    end
    table.sort(out, function(a, b) return a.playing > b.playing end)
    return out
end
function X.serverOptions()
    local out = {}
    X.serverMap = {}
    for _, sv in ipairs(X.servers) do
        local label = string.format("%d/%d players%s  •  %s", sv.playing, sv.max, sv.ping and string.format("  •  %.0f ms", sv.ping) or "", string.sub(sv.id, 1, 8))
        out[#out + 1] = label
        X.serverMap[label] = sv
    end
    return out
end

X.autoLast = {}
function X.automationTick()
    local now = os.clock()
    local function due(name, interval)
        if interval <= 0 then
            X.autoLast[name] = nil
            return false
        end
        X.autoLast[name] = X.autoLast[name] or now
        if now - X.autoLast[name] >= interval then
            X.autoLast[name] = now
            return true
        end
        return false
    end
    if due("hop", State.autoHopMin * 60) then task.spawn(serverHop) end
    if due("rejoin", State.autoRejoinMin * 60) then rejoin() end
    if due("macro", State.autoMacroMin * 60) then
        local e = X.regFind("Quests/Macro")
        local name = e and e.obj.Get()
        if name and Macro.saved[name] then Macro.play(name) end
    end
    if due("equip", State.autoEquipSec) and getHum() then equipSelected() end
    if due("reset", State.autoResetMin * 60) then
        local h = getHum()
        if h then h.Health = 0 end
    end
    if due("stop", State.autoStopMin * 60) then
        for _, e in ipairs(X.registry or {}) do
            if e.kind == "toggle" and e.key ~= "Misc/Anti-AFK" then pcall(e.obj.Set, false) end
        end
        local s2 = X.regFind("Automation/Stop everything after (0 = off)")
        if s2 then s2.obj.Set(0) end
        notify("Automation", "Stop timer reached: every toggle switched off.", "warn")
    end
end

-- ============================================================================
-- Interface art: 70 white line icons in one PNG (48 px each, ten per row), a soft glow and a soft shadow. The hub
-- writes them to the workspace folder and shows them through getcustomasset; "lines" holds the same icons as
-- strokes, for an executor that cannot show a workspace file.
--
-- The icons are from Lucide 1.96.0 (lucide.dev), partly derived from Feather:
-- ISC License. Copyright (c) 2026 Lucide Icons and Contributors. Permission to use, copy, modify, and/or distribute
-- this software for any purpose with or without fee is hereby granted, provided that the above copyright notice and
-- this permission notice appear in all copies. THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL
-- WARRANTIES WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS. IN NO
-- EVENT SHALL THE AUTHOR BE LIABLE FOR ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
-- WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER
-- TORTIOUS ACTION, ARISING OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
-- MIT License (Feather). Copyright (c) 2013-present Cole Bemis. Permission is hereby granted, free of charge, to any
-- person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the
-- Software without restriction, including without limitation the rights to use, copy, modify, merge, publish,
-- distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished
-- to do so, subject to the following conditions: The above copyright notice and this permission notice shall be
-- included in all copies or substantial portions of the Software. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY
-- OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A
-- PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
-- DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
-- CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
-- ============================================================================
X.art = {
    rev = "b6dcc6", cols = 10, cell = 50, pad = 1, size = 48,
    names = "dash zap swords scroll grad boxes pine key cross skull crown flame nav globe boat palm apple bag chart eye person radar server users bell timer gear term search panel minus stop x down right updown check refresh info warn plus play gift candy moon trend power coins gem trophy toggle sliders list tap type layers user pin expand clock up copy trash save file cart undo skip hop edit",
    -- strokes in a 24 x 24 box: L = polyline, O = circle, B = filled box; one character per number, in steps of 0.3
    digits = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz!#$%&()*+,-./:;<=>?", step = 0.3,
    lines = {
        dash = "LDAUAXBXbWdDeAcADBBDA LoA*B+D*Q(RmQlOlDmBoA Loe(e*f+(**o+l)lhmfoe LDrWsXuW*U+B*A(AuBsDr",
        zap = "LrDrBq8n7k7EeEiHkWlXmR)R,U.X.Z-&e&a$YmXlWrD",
        swords = "Lh##h LmwBLAIAAIALBwm LnLyB+A*KxV Lrr(( L#++# LHlUy LH+A# LPtD(",
        scroll = "LoeXe LoRXR L#v#GzCvADA LR+)+.&.x+vavYxX%V)R+N*L(K$KEGACA9B7F7O9RKR",
        grad = "L,a.Y-VeH9U7X8aeo,a L.X.r LKgKsMwT!e#p!wvysyg",
        boxes = "LAh7k7n7z9%K-O-e#ejNZAh LNt8j LNtej LNtN- Leje#r,x--#.x.k+hvZej Lvtej Lvt-j Lvtv- LRFNKNZejvZvKsFe8b8RF LeROH LeRuH LejeR",
        pine = "Lvl(x(z%#F#CzDwNlKjKgUUQTQPeAsPsToUzhykvl Le.e#",
        key = "L9w7!7-A.L.N,P$V#X!XuZserjnto$k+e.W.N+G$Au7l7dAZFVLUSVa9w OtP2",
        cross = "OeeX L.eye LKe7e LeKe7 Le.ey",
        skull = "Lgvercvgv Lo.r-r(v%y!yxxu#n&g&UzKrDhAXBOGHNEYEiHoLuKxL#N&R(S-U.o. Ooe3 OUe3",
        crown = "LdBfBpUsVuV,I.J$s!uKvHt7J9IOVRVTUdB LH+#+",
        flame = "LeAkOze#o!xu(n-e.V-O(IxHoHjKeMjQmVmZiacWRWMYGeA",
        nav = "LXrTl8e7b7Z&A*B+Fk-h.f-Xr",
        globe = "OeeX Le7YEUMSVReSnUwY&e.k&owqnreqVoMkEe7 L7e.e",
        boat = "LX7Xv LN.H-C(AyCv(v+x+#)(%,z.N. LV8X7a8*c+e*g(hDhBgAcV8",
        palm = "LhRgKcFWBPAIBCF8K7QDRHNKRXR LhOqKzL)P.X.b#byXublb LKWGcEjFqJviVdSWRQSKW Lbqb!X.l.m+nznphR",
        apple = "LeMe9f7h7 Lz+*w.h.W(M!JuHlIeMYIQHJICN7W7iCwK,N.R.a+g+s.v-z+",
        bag = "LrXqcnhjkelZkVhSdRX LAK+K LBIAMA(C,G.#.),+(+Lz9v7M7I9BI",
        chart = "LAAA$C)G+++ LyvyU LhvhH LRvRl",
        eye = "L7f7dAWJOSJdHoIyN)U.e*nzvpzf#U!KvCo7f OeeA",
        person = "LeRel Lr+lvelXvR+ LHKTPeRpP#K OeD3",
        radar = "L$GtAi7X7NB LDK L8W7e8mAtF!K(R,Z.g.o-v*#$)w,p.h.Z,S LsQmLdKWMPQLXKgMnRu Ley Lydwmru Oee7 LjZ$G",
        server = "LD7*7-9.C.T,W(XBX8V7S7D98D7 LDl*l-n.q.*,-(.B.8,7)7r9mDl LKK LKy",
        users = "Lr+rzptjpcoJoDq7x7+ OUND L#R#l L.brb",
        bell = "LY+b-e.h-k+ LBpAsDv(v*u+s!eyNvGo9f7V9NGKNIeFkBp",
        timer = "LX7l7 Lelob OelR",
        gear = "LWEXAa8g7kAnHpKtLzK%K)M+Q*V%a#e$i*o*v$yuxqyn#k,e.Y,V#TyPxJyFyCwAsBnGiHeGaBUBNGKOLSKVIWE OeeA",
        term = "Le#(# LDvXbDH",
        search = "L++uu ObbR",
        panel = "LHA#A)C+H+#))$+H+C)A$AGCCHA LUAU+",
        minus = "LHe#e",
        stop = "BKKeeA",
        x = "LyKKy LKKyy",
        down = "LKUeoyU",
        right = "LUyoeUK",
        updown = "LNoe(vo LNUeDvU",
        check = "L(KUuDe",
        refresh = "LAeCUGLOFXBhArDyH+R L+A+RrR L+e)o$xu%l*b+R(K#Ar LRrArA+",
        info = "OeeX Leree LeR",
        warn = "L-ykDhBeAbBYD7y7$9)D+(++*-(.#-y LeUeh Lev",
        plus = "LHe#e LeHe#",
        play = "LND%eN(ND",
        gift = "LeNe+ L(b(%$*y+K+G*D$Db LPNJLHFJ9P7U8YBcHeNhFm9s7x8#C#HyMtN LDN(N+Q+Y(bDbAYAQBODN",
        candy = "LXNXy LlKlv LrNrAt7v7!A*B+I.M.P+RvR LtPoLiKbLWPNXKdLmPtUxbyhxmtvlyexWtP LRvR+P.N.I+B*A!7w7tArNr",
        moon = "L+g(ry!o)c+R(IyCoAcDSJJSCdAeCbJbQdWhcmfshzh)e+g",
        trend = "LrN.N.h L.NjqSZ7v",
        power = "Le7ee LzM(T+b+k)t#!v)n-e.W-O)H#DtAlBbETJM",
        coins = "Lkxe)V.L.D)7x7mCdLY LoKrKrX LKnNmUx OrRK",
        gem = "LZARUe.rUjA LvAzC-Q.T.Wj,g.c.Z,8Y7SICLAvA L7U.U",
        trophy = "LXnXwO#N&N. Llnlwu#v&v. LyX&X*W-T.P.G-EyD LD.(. LKUNeUldonmugxZy8v7M7KAKU LKXEXBW8T7P7G8EKD",
        toggle = "OoeA LUHtH!K)P-X.g,p%wyzs#T#KzCt9n7h7b9UCPHKNIUH",
        sliders = "LXHAH Le#A# LlAlN Lrvr+ L+eee L+#r# L+HlH LRXRl LReAe",
        list = "LAH LAe LA# LRH+H LRe+e LR#+#",
        tap = "LlEeK LHR7O LKeEl LO7RH LUWUUWU*j+l*mrrm*k+UW",
        type = "Le(X&V#UyT#R&K( LhR)R-T.Y.m+q(rhr LHrBr8p7m7g8UBRHR LKDRETHUKVHXEeD LUKUy",
        layers = "Lh7c79K7M7P9Qee-Q.O-Lh7 L7e8hev,h.e L7v8ye.,y.v",
        user = "OeRH L(+%yxpojehUjLpFyD+",
        pin = "L(X%hxsm(g.e.V&LrFhDXFNLEU9e7o9xE%N(X OeXA",
        expand = "LoA+A+U L+AlX LA+Xl LU+A+Ao",
        clock = "OeeX LeKeerl",
        up = "LyoeUKo",
        copy = "LXR(R-T.X.(,-(.X.S,R(RXTSXR LDr9q7m7D99D7l7q9rD",
        trash = "LXbXv Llblv L#K#)z-v.N.I,H(HK LAK+K LRKRAU8X7l7o8rCrK",
        save = "LpAtC+R+#*((*$+H+D*B(A$AGBDGApA Lv+ujshjhQhOjN+ LNANOPQoR",
        file = "LK.G-D(EAG8J7o7$L&P&*$-z.K. Ll7lNmQoR(R LXURU LrhRh LrvRv",
        cart = "L77C7E9OxQyyy LFH+H-I.K+g&kLl Oy(7 OR(7",
        undo = "LAeCpJzT)e+p)zz)p+e)U#LuElBbARDKHAR LAAARRR",
        skip = "L+D+( LKEHDEEBGAKAzC%G(K&skvfucsZKE",
        hop = "LrA(Nrb L(NDN LR+DvRh LDv(v",
        edit = "L,N.H,A%7w9Cs7.9.P),N LoH#U",
    },
    glow = [[
iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAADqklEQVR42u2bC1PiQBCEkxCM4fX/fycgSHjkSoul+tqe2Q0q3pm1amqHIGh/Oz15bcq+74sx/5Q/AKCMvN//JgBlQm6J7x8B5bsAlCDSGmMVoMb+
XwZQkvhSbBsKgPNegPlxAJbw0oHBn+0dAF58GsRnAbDA6k4QQ4VfDBgPA1A64qtEIFb5xwRfHAj9IwBYomN5DIIn/pKQ3wVhKABLeCysavAAsNBYMIgvB1AmiJ4YeWVUgwVACTwbuQWj/0oAnvgJjBgV5QqCAqCE
nynnbXdDSAFgiWehNQGoBRCrCqzZR7En4zVDGgQhBiAmnsXWFAyCIXAFKPEnGDEUlMEQYgCwgalSr42YGjAmhg149s+G6KPYdhIg0BrhewcDKA2vq9mewshhQbAAKPFHEQpI+JzqDf0QAFz6quRZ9JMxIgj8DgWA
PY6CO2NkGJYlpBU8ADHxUxKP0UCuqoH7AJb/yRD/FgfIO4JwTIQQBVCS762ZD+IaEt1QIAi0ggJwJgAoHKOjMfxurBI+VIEFoBK7uFqUPAt+vkYDo4KAzbCg5meJf4XxVQBhS5zErvKSAqByur0Sj4JbgNDS++Ez
aAOugPBPo/ggdg/i9wTEg6CsYAJQ3sfZx7JvhPBWBFYFN0QEwI3vQII5GMRB2IEhfOgFDKAyAGAjU+JDzK7RwogQnhIBdEL8DsadgMEQVFO8cBUggND8lPex9JX4GcWcXj+TFbAPFOT/jmZ/B/FCr3cGBMsK4e/c
miEDSJ199DmKVjETVRADgLMfhKtACNwcY1VgArD2+U9CfAsiF9d8ATlDaMgGaAEs/4MhfnuNkIf39wJC5xwbSACVA4C7Ppb+nIS/xVJAaEUfwApg/++F+A1A2FIlsBVwr2DuDTwANQFg72Ppo/AlQVhQL2giAA7k
/S2J3xAIZQXuBdbe4AYAG6AHgL0fZndJAJYEY0Y2iAHYE4CNiLCdq0DZQB0TvDdCBOA1QAbgzf5KAFB9QAFQ/mcA60gVpPSBWyP0AOAxfwzAkgCsCMDiTgBbArAmAJsEAHiOkAyAj/5UA5wLACsxLqgRpgLA5rem
2V8LAC9OI1TnBhlAtkBugn8DGPVucPQHQvlQOJ8M5dPhfEFk9JfE8kXRfFk83xjJt8byzdF8ezwvkMhLZPIiqbxMLi+UzEtl82LpBAijXC6vIIzugQkPxGgemWEIRTHSh6ZSQBTFL39szrNGUYzowUmvKrxciffy
/wpADEoMwvf/M2N/fP4PZAxP28yPE5YAAAAASUVORK5CYII=]],
    shadow = [[
iVBORw0KGgoAAAANSUhEUgAAAFAAAABQCAYAAACOEfKtAAAEqElEQVR42u3ci27iMBAF0IRHgdJ2//8zt6U8SiGrSli6upqxx49AFwbJcsLSant0ZxxCSD8MQ+eP8kfvgA7ogD//j8KfGx4VsB/p9w73DNhf+W8b
7gWwH+G1w2+BHBOwv3Iih1tAjgFYAtdyEbkqZGvA3vh8C0QL3jA2YkvAPhOuz/zZFNiQCTn8FkBL6qTt3gjZGeGGTNQmkLWAvREud7YC5s7N01gDmIOXsx2DZIghc7s5YilgDK9XAKX9PgGpITIQj07Z11JZjFgC
aMWLgU0MkKnSlcbZANoUMRcwBy8FN4lgxlZhDe1sgGyOWAtowZsI80R5vk+UcQzuDEODtSKOApiLJ4HFBiPi7+b0SWixoUFWI1oBc/BScFNl1hC7BN5Jma2QVYgWwBZ4Uxi8PyVECyDi8TgL+6Mh1gJKZavBhTGj
WYLkXsi9T4L7pvlkgIyVdBPAVnizyGBMKYWDULaMpo1REXMAtdLFsuUSRaA5zHN6biYgaoAnAe0I85Ge41Rin+Ryznn7lwS0pk9aIDS4JwB8EjAxtRIgponRvoRtCVJaaIpTaAW0lK5Wsoj1BGOhQM6ojDsq328F
7nDZ/oLnEDJW0pZSzgK0pI9Ll/HmlLYFzAvaR0Qu404oX8Q7wHygfUzlMYKYWplVxBzA8By/HeOyDUkKKAi1hHlJkIyoASIewu0v4wBz+Pfw+pBcqZyxz/J75ypAa/qwbLlUEW0F2xIkljEDhgRJcGHsCJNLWypn
awpNgLH0aauu1PMWhLeKjPCaJ0hw6IMd9b+QpgC0i4y9UNrcE7VV2ZTCFGBq5dX6HuIh1DPMz7CPSZxDO0DAEwAeKHFbGDuYw0BErR9aV+RqwIkCyAvGkpL3g7WGeS0g4oIypRI+0cLBeJ+XsYV5J5T0FyGeEoc1
TQFjvW9OfW9JaVvDeFEQF1TGCPhNgBLeBrY/KZV76odHYy/MArSsvlr58qLByXuBGcdaSOFcKeGjkL4AhwMxt0Ip84IilbFpNbYC9pFDF6n3LQkP4V4vAxFDCrkPIiD3v5AuhPu4jA2lcSssKtwLpUOaoQbQ0v+k
8l0q6QtobwLiWihjKYFcvp8C3jvsb5R+qJVxdh+sAcQD57nQ+1aQPsaTEBlQSiADSniMGFK4E3rhUTiwvgpgrP8thfS9ANwbQXIZWwC5fBHuHfY3Qgr3GX2wKaC2AmMClwrgqwCIkCGpKzig1gDDAhKSxXAI+KEA
7hOHM+aVuCUgLiDPCcA/QhmXAHL5/k0AbiMLiQP+74Bewr6IjLuI+GGMH0hf90Da38pVvpXzkwkFJxP8dFbl6Sw/oTryCVU/pZ8J6B8qFXyo5B9rVn6s6R+sN/5g3S/tKAD0i4sqLy7yy9saXN7mF1g2vkLVWsp+
ie9IiA95kXkKMLYy+9ccGiM+7BdtShD9q16NEP3LhglAK6J/3bUQsev8C9dViF3nX/kvQkylsese/KYTJYg5c2dIYcncFK8FYOyP9hvvNE6jBTX2s3d766fcNFrBclKYA9cMbwxAC4Tf/m5EyJrH3dyAsQbKbwF6
xcTdFO4WgNfAvOvbII8B+rA34r6bhwM64G0f/wDpMj/K5SqsUAAAAABJRU5ErkJggg==]],
    icons = [[
iVBORw0KGgoAAAANSUhEUgAAAfQAAAFeCAYAAABzUe0CAABffElEQVR42u1dK9TquhI+srIWWVmJRSKRSCwSicQikUgsEolEYpHIytpKZK7Y6d2cnjxmksmjZbLWrHXOv6G0aTLfzDeP/COE+IeFhYWFhYVl3MKT
wMLCwsLCwoD+81ILISqeBxYWFhYWBvRxykoI0Yi/4y3/xnPD8ouyEELspCx4PrKSUgixEUKchRAv8e/Ryr/d5GdmGayjvRDiIoS4y/v7vte7/Lc9rzMGdCo5Cv048Pyw/JAsFSAh5N+WPD9JpZD6qBO4cYkM7Hsh
xEMI8RH48ZHf3fH7tgP6WgjxRC6ITn5nleC6MeQEuNdtgN9dSxZAt6CP0hIPYd0fDRvuLe8Nc82NfJcxR/vlhfDGp1kXFyA4lGJcTMN7AgbJ2gHIh/p2F+EeG8I93jjoolAyl8bUQ66nIdPwlv92kJ8NDugrggle
RbxuLmDeLyzq334DQYtyblaDhagbb+D1ZnIRpx6PDKjFMcsWCRbtSAyp+cBo/VAr20hyJtwrN+npU8/zM/D+rhPN/R6oM1WYsQ8J6BQT/ox43RRg3srFuVb8G/XvYwaFlbpG/ibkmk+Rz3gwMKOlshhkjcXjemSc
QFprjJQuITi4yNXwbg6SdSgHz72S+k3nNLwIQX0LcA6O8j5rxb/X8t+OACcnphG5ImIbGl9mSPcPHcHNdRGvmwLMq69NEfr+sGPjuTgFMaBvRX5jyyCNCpN8gEpoaVBunwy99criVbViHJUsO42u3Ap/9uVOcH8H
wxyfNXNs0zOVhZHYB57zwmBE+YwzNaC7epy274W6biowVy3URwRA/45l7ghBfa1RwruBZY99H3cFlVdLuQVQHioPLMbvYGLQB/E3k7fP4N1nGHO+GAzrvYV+7Ayx9RyebQb0rJrMwzQLjbdbORo4qjk5etzf0ZEe
h+qZ2sAeHQOunaeFkeqz8SsJ/oX87z6b/2FhomcM6HHB/B/F4t9HBPRvr/rjCeorDZgvCd5Hp6DO/tEwHG1AWjXG79iU5VmYM3o/Bo8lRXmmDpBLoOGiMwhSJ52VGtp2q2GU3iLfBL9GYYCUnnPTaChvKpp9F0Dv
7yPR7zMDq3NGAvHMwDK0WFBnQPcD87nicyEs+SEgFgjluwEq7o8CWFaazY4NMYRaF9SGUUgP6uZAvd1E2npb3T3fgQZHpWBn+nFNDOaqcruDhSKmjCdThkOG+5Yi7l8rdMJV+DMHHWJNu+zXpUJffoj30YuQEfne
K2/NmmNAjwDmqs+GonGfQBbABdRLDTW6AlrBDwZ0a4mm73iKNCU5TwuTcNAAXF8D/bFQkqnqs1/AuOVZ8y5yAvUmIMWsCudVCIDqFGBeRdivFL+NMXKfROyNztC8MqCHB/N/FLRLqIQflWJZI7xt071tEGCuirGf
GND/Axg7QGz2I+euzyU4CXtzjUZeOxagQMYwKQ6T8ZsCzB8aJgSjwB+ZgPpCsaYgwDKTINHnb1w1zGKh0HHQ5llPAi/5PfCAfdkBXyNyHYG10Rmcawb0sGC+VCzYUJu80njRGwJPvfhSwB/Dwllr6LOKAf3/SvIo
7JUcrdAnv5UCVsvayd+aRQb0l+Ge7gZ6XffdHLo8Qli1e8RkK5/Mcagnd0V4gSeE8WPSP65Jum/h1sBKF7/3od4b3xi3R4z+nSOg25QdZHQZgLkq+zd0THCJpNPXiM/32fI14loYixv73qGd8nRDpwBCAEot14LN
u34hldrGAqD9O7iIcLXSqvnaCVybzu4rASoloFce3pXOa0qduDg0NLbI/fj6eq4OCM6QxlnvSKFIlzly7WOyQzCZVOE6gX2/sQE9x8YyLmCuAqkYHeywdLpPopxL9jtVUxmXTnkCYNFSAsrS4pF+K7PlCH4Hs59n
AlZ/O6RyUwL6RrE+MHFPVVZ86pr6occ4CwDoBfK9bTIzfGpX+tqig2LkgDwUBmhWgJ5b61dXMF9FYA1yAHVM9jtls5qcAd1Wf9oPas+5FrD+6XdCGtA2X0vNu3kLmnLH0CV4b6ARpGOIVpkBuk9HORPD2A72PwaE
cug5cPVkDGaK+aoTGSOznAC931g5HM7iCuaqBXJOoJwwoL52APVC8xuu7wBzKE+ulHttiW93cl2FjG3P5G90ljh9HQHQQ30uVK92qOEHNSjrzAC9RKwhSFJcLx8goKu8+Rz64auSBzH5TrsE3rnOQNrmBug5iA+Y
qzaSzRh5BKDnQoP6hoiqymnd+P6OzkOOnX0OyaZ/MKCDqkUggK4y4s4Z6LEmAnhi+k6sFDo1F50/NICXHvt+H/G+DxjG4xcB3RfMfZL7ziI8jUgF6tDs918C9EaRz5HDkY26encGdHvPdohiXxLojBjeWwigWSJy
mE4ZGj06UD4hvntPGGpZYcIFvwboJ6KNeRLuYzUiULdlvzOgTxPQFxqa+aMBDdvv7jVs0lvE6YSna2WKeXcbDTNTZqTPQlTaHBBAiKKHI8vWI47+BoRavkOKkBAx9PNzTGLcLwH6kdjKPjt66o8IVpwLnQ5NlGPK
fRyUu3AEPkjiXTOgd3W/Oxew86HPAYFRV3J2IAC3XsGmaDKj2sO3AL/zRhhBLw9aO7ani2mp2llyFVZIBw7z+RkmjEFNKUNiLZjkKKqkuFVCymwVCbDGDOpjSYqznc7VifANX6ANbIQDQLTIPX7XJEIVAlZqN9yP
mwBgrmIufDKvVQZP7HawGw17Mg/8O53lOTvP/UnBVL0R6y1GOfbT8/OF4j2jAT1UvXiqsrVXwvjXIqIHuh4pqNvmJ6eytRK4P2xHQ7pk2D+QcwCNLZuue7MA/Qf4t++9d7PMG9XePAbyYlN2jvNt8oQxHDskq+G7
P6nZBCqDd2jEVwhDpkMaPp0wN0RqXAA9FPCmaiwjADGQWIk4zwQb3hfUN+JvC8bVjwN6zo1lsM+3MYDvML69F7gOcbb4+8LwXj8ERmUd0JPWef5VIjCnprZVTXQ6QFhkqoA+fNeLiIC+xIRsbRQuNTUeksrHLLQq
EZjHiithQV13ZrHqbOhG/C7lnnvrV8zzXQz7a2cAsrvDnr0bgHRn0As+1Lhq3ZbEoNco9svYwXwu3BMIW8/9mSvlPmSUdhEp9+HplldXQM8pKclXET8dDYczMZgfiOZx9eUxbwKDusgA0MfwOzPE/O01AFcK2OEs
/Zg5Pp+OgYMmp0GT3RpgXNeUjLckBMA3EQDqgGMt4hrolGBeCXWdPiacYPNkc2oug2FKbUdGh0yKe1iMiZ8E9LUHI3AkAvMT4Ty2wJe8MXjerqC+YUAnoRw78berXN/9DUtpuz7fzeBJQ9gr117upj1zN1wjdme4
nDrHrRFAoQvZXOX8HiSwzaQRtZB73pTTgHFCbpEMHIp5vCF1+nCUBkbbxlRDP18CjPifBPR/DNYnJTUTA8x11BYW1F089e1IgTYVoK8J80bWhID+tND4BwNFfkAaHrra9Z7Ct13Pp8zzFAjQWwLD37VyBXOWgo8j
43JmwzHCnFCtBSxb+krwbEdF2O4fBvR/UyfYOH6TGZibQJoC1LeRwXzKgP5N990clOptQFtSATp03S8Hnt7bAyCGdPdKwFso55bDEqNz3MrTM/cB86cj27CIEJ5L1SZ3qzB4QuZi1QpDd+MD6CHqxVMDuosnf80M
zHUHBthAHQLUZ0NslRvL+F+/j1N+LJ7RWaMsQgG6KfnuLsyJcG+NMeB6vRfBe6LoDJeyc5wLmLvoa1V4w7eWvYsQhvANv3REoZa3gFVN9FVCHXANlprf+scV0EOVrY0B0DukRZwCzG2gfnYA9V0Cz/zXAP17wx4G
66aVfys9ru8K6P1acqXSh6MQ+DK37ssY9XlPlJ3hUnSOcwFziL4+ScanB5aPNADOco9TeZvD3Iocjk+9EOVlrDRsRmHZ68PT6kqH9bv0AfRQ9eK5Azr2nPOUYE7tqevGPhNAp/BAXJklV2OQMst3CcjteAMtet18
uya7ma53I7xeis5wMTvH6YDZ5tWZ9HUr4h4mogpHpDzERtWPwGdfnpH6/kTweTBDGrv1a+6AjrEucwBzE6CPCdRt73cl4g0f5fdQ0GQ1kVIaUnAPoS+nstX52uZbFy/XlX1BrtcQXi92Z7gYneMWjmCu0tcfuT6O
Is3hMQ9FmCUVoD8A+8a38+gbEbvXGeO6z6MakcVOXssZ0AsFRbgcMZjbEilyAnXb+31GBHSfTn66rOSDcOvv3vdt/7hScJ77ifJzRYDfjdUZLnTnuMIz5h8zJOlqnLiE7qAGKkY/UvS7fyOMt1ZjyJJltjOgwwCu
nQCYC6HPNDXF0/eRQd32fj8RAb0T9BTst3ewkQqv/gL5Qv53Lf7WBpv6q59F+BDHGD4XszNcyM5xRw8wzxHQ/9Gs34UHcGLLDVXU/z2QvppZDM128Bxrgat5Z0AnWICnjMD821LdWuLmOwCg68rYvkMMJlDfCtre
7qHWTar1dQlocFBUHLyAXksKoEad/yxoyrRCDSgoPxGGsy2XpMsE0CvFPXbIeLrrvqw1vz0LpC+oD2FiQPeUGYCaSemZQ9ps7gbeykfKGng9lTexB/zumwFdq3gbQnBoBF1y01lx7XkGsXFVH3GoATPPENChin7I
QBWIkA5lyCgE9f5RAOsi4L5canIKKI+WVcXQKa6vyl3hGLqD7C1ebWqavUWAucv1toi5gVL6PvdTGyzWlnhuQ16/kEr46hg2+MjvrohjwWsDQ1MC9l0lYNnrNwHLXjf1csdQz4eMwHwfQL9BcklWGQG6S/tpH72v
CyNSt6veGpybtaA1/jcM6P6Htxwyi5nvCcG8X0C9B79N8Pu2LOGbBNpaARx3YjAPef0huG/kurnKEE/z9R4a+ber/MxGhE3oOhsoW109OKRVq8oo6VvJqvax6bS1syOA3BMC+d0BQKD6zUSzPzMEc5uhdbewGNB5
qQ3v/BDomV6EjGVDxbbELlsLdV1fGSqoKiMwh8S0x/7bOcU/c1WKoRIrTeehq9gYE5DdLUwO5DcEwtAca4OjmMmCuYipqsa1M2IlzPkqIdfQzADqvu+/B/OSCtBDNZYJdV3qDdVnIecC5ro6eaoYtgvlT92s45EB
mN9+CMy/laLP3A/j5b493x8iXSMSBvTwMXWTU/cSfzL+l0KdHFbLfztZ1lgr4h3dug0A6M4hgtitX0Ndl7quUDdOGWwKW7w/BqCHYAVmiUH9IeiyYMcoWySD9rGsA2zr11aEOZp3DIDuwlx2I11npXA/+RIyziJ+
M52O8P693qutSQb14SwhrxsicSM3MB9SpR8R58zhzdfv7SL81l3AMvt9Ryu98s0PA/lQ2UJK7qDnnENbyV5Emo5muQC6C3P5HPlaq4kN+IdIdxAMZeOrZyhA/zU5Gib5yPPD8kOy1MQHX8KtQx319UKJTyMTyjMk
finXoxZ/EtdeDnPwkt9NfaIbZWvqFQM67YtpBnT2iueF5UdlIRXmgSgmSX29kA2c1gl0j425DM1U5pDPsZeMzZCla+XfLvIzVYbY4Xp4FNl7ZaWlX1g1zwMLCwsLy1iEJ4GFhYWFhYUBnYWFhYWFhYUBnYWFhYWF
hYUBnYWFhYWFhYUBnYWFhYWFhQGdhSVy+RS0nGWR6TPMB7W2rwxLb1j+fd54ivI1nRxFuIZL/R468PtnQGdhCSF78af7k+uxow8RvqsdVGpNfepHcJ+D3GqJh+Od+J4KEbcl8l2EPeWPZcSAvhd/GzXsRzxRfZ/r
RuTV2SqmfLdk7cR/z7qm/J2GUEE1GXhZtrMCcmo9W8j5Ogn9Ea8n+ZmpKf5nhoCe4nyDBwHLkapBDwN6IFE14D+NFMg+A4D4lQVSSaqvNYAllVKfC9qeyMPxlL+RgiqFjEMmax1D6bZiWn3wOwWYpwSks0g3fHT1
OyODiAGdiGLUjTF1YNtpnmHqXvpKmM+2/h7HgPP8rRQgJ+JBPhfznO05UoleEr3v0tMTvIs8DlfxleFIHctXzXOIvItKs9/XE5hHBnQCMYHBWM6cXhue4TzBxVDKsAiW7vY99elgmefKENtUgfdKfuecgTdsMy4+
mv1RRDY6KBKt2kQMCEZm8h4XGmC0AVElvzsXYY/arTRsQch1USjWa+doQDCgZwboMw9LcAHY/HOPhV5G2vid4f67CS2ChYAdcdl7kAfCeNvREMOrDcDYKxqV4nsNmKJHQGbBl2pfakD9GQnUa8M6P0k6fSH3XCn/
e2MwlroMGbilZX0/JGtTKv6tlOyRib24CtrKikL89+Sxj4hTEVEp1uPLYS1SA/qYYvKldCqOct28pbHb56G08m8P+ZkVJabZMirvDpboA+BJPRwA9j64r5Av5arYUB8iOiqXxKcdkMZupOdeaubm6pFoqBo7RVx3
OBYDhW1LMttHTkarNYpfpeh0HvI7sPFaGn4XYnDPNeunzSRZbgVc3ya2BFNh8RY0FQuXxGGiLQEjSQ3oucfkC6lLfMJWD3mNghLQr55U2lJDga484tA6hRcq3lhpnuGq2MBjA/Jabs4OsMBuindUKpScixJbaLy7
hWKjtID3flUYIaq12SkUdoi69ZdiD5UGRVdpQh1NQM/spNlTBVKRXQ3sRy0NtLNUWJ0Iny1fybWbavhUf6xFvmOdENBzpfALyVh2hPPc+YQEh39oPF/oy0B/mv7NZYGHyja/KBJRdAlOY8jw7a1HSAZ5K5WxTiHt
Cd6BiibXxepUyXIV0Ajbef42ZU7ACqCYSsUe6e9vHmBNUFCrJooYA6pU2fJzi3L9SEP85aFwX/IaH4tSdnlnTcaA3jCg/webmsDzvQ4J6MJiOdi88KVB0WGTpUJ6yI3hHm8az2uMJWdDumftMDcuvQWeCC/5jWBl
oAzKQvP8Ial2qGLSNRH5CNrKio3GqNl8hcg2yLX2IVBiPtnyOjDvJBOgYn+WGqZiOPdH+dlCsZZOht/FgvonY0DvGND/b3jfAPr0OwelkmunEH8TKzfib68HG+NTuAL6BfBir0Dl+wAo8zdQOYuIlPtwU5UWhX3P
DMihJWe9oqsQ1x0qutLh3qAsRwX0zk2fnyHihBTU+8ti8EEV042A9sRUoZw1bAim0x5VzbRLtrwOzM/ANVppGKwncH+UmufHgnru49cBvTY4vW+5X1wM0pkwVxi9BTDZ1DWG8xzcuCpxaS5gdbmbwcaANhcJlZTW
WUDh6Kn4QlmNByAF9JKAVniCgEsy3BthDO0dvOgn4r3cFWs6FNXuoph0ALkLsMZ9AfhmMMLv8p5DZss3CmPThfI+D4wBCpagEeOllhnQ//1uP5q1StkFdW9gfGosoJcapdRpOP5as6FuCEXaCnNiUKuh60NR3U9D
2MDUIjJFT+6+5MxG1X0ko+FTLujr0W6QHvfDgd7HGAE1oZFoo9pdFZMuO/9ErCBDjSVQUfpky28df9fkLfnoFkjVBQP6uABdxwA9RJh+BDMNFW8FdQigbaTifWt+QGVl1wLXPUuXef3+iu1RelOYpLgrMGYY66CN
vjYW2jltT2D8HAnyFx6IkEmJXFMmYC0QcXfX8MlLsS9KIsW0McTWQjW8oRpQo6/QhPsgvQIaYmMnRAXBmwE9yn2EqFfX9WqArM2FXNf96X2d/O8zcG8cNYZuhQH0o0bxFsDYLCS2DYmRf5/6c3GYTMoOcTOEog0F
6r4lZ5QULbYutgCGZHRz2yJ+q0V43QuFUYYNRRwQnr6rotM1oHkIt8x0U4buVtgTUqHjjFwjKsOoQKwTl7yOUEa3S98KBnS/61HXqxeafbIBfO8E2B9HwP7dadjxAgroC4syPVuo3Uq4eVImK7v1pHuxMvy9A5IS
pQT1SsAaFthKzigzorEgskIC9MkDGM5I46/zoGtrheK+BlJ0OtrvRQxilcFovH3Fwwu51laGuF9rWFOqbHoV87VBOAY5Hf50dnB0Ynmi0O+PDdCpf/fsmMOCKYuEsM07aNgNquRqwA9ggWxt8BBMFH0XYTMeEQCk
89QpKJ8FID7+EGG71j08wNUVoK8ejMAWqUgvHqAApdqpFE7oBjSlho5/WUIetdCXRxYA3bEzKNE7Ym3mdGjS0iGcE8sThX7/lwG9dmSfjwI/IIyzKiRVQQF9WDaz1yiXvgPUxVGh1PK7D/H3IA6bFxzjcJcZ0lhZ
e8YQMS+xB46TCN/fGVs6BlW8NoC+ExqKd6QBAI2jY6h2SoUzE/okMt8+6rojjwtHMKcYLSJ+XmUE6LVDHB26PlpASBCq21oGdBAGQo6KXmhCx8MKjzsyBKmj/29QQN8RJQuF8BBj9TW+Ib1KVZzT97zwVuEpbUW8
XtlnBRtAkTS2RH4eYxgtkJTWSjHHLobONaKiKzVhGJ9GR3OHZ6oCg3kfxoP2jCgyAvTSgVmErg8fg3eF0O2/CuhzR/b5gpjbu4P3v7IZAlAr7pNos6haVFLEiFcSbJ8Gy2jjAGZLZEzVpW57Gynxp1CEXlyp/U6M
Z0AS8M5Iqj2EoiuEugGNa8MlVT/80uLpNZqYIOV4jxTQXd439PNHD9byjqB7fxXQXXtUPBGOyMLRWXqa3r1rC9SYXc+wtBXEcu4A16wcFD11FzJTNcAtcOx86/j8Y+yAhVUEroYOtaJTGRetoDGcFw6x/LOwJ7x+
M21bAJivR0q5zxzeC3R9qPJ2IPkDa2SY6FcBvXPU3x3CwCwd960xaR2jKFJkkJ6RtLdLgpbQeCKlh6Kk6KpmUpxD7/Ai6BOC3g6JG78A6EXmjIOL0btEeCS6bPuTiF+V8kLGIWM3I8GGcqDrsFDsz9aiA1aK9/K2
gA4DOm5dtQBc8cWX4amRYEAP4R37goovSzAT6qzxNcCavSOBWBCFCmYIGrMV8KYF2OQOn1BHOyIwh2ysS8b372I87oC0va7JxsXCLB0C6Yc7sX4IyS7eiYFQ14r0KnXXTOqhtYbp+wh7EiVT7jjdf/eg3O+OmAim
3AtipU6Rae4bI9sZlPhG/uZM/nfr6aE+CD3c3kg4CniXr6eHx3L1iNH5xpZcPu+TFIf9vK4JSg6jc9yjQyZshwBz1drYEzFUWMNqmxGgY8snKVsDQ8YuIDBDv0ddD08F6CqHBqJLjwiQvjvgw94Wzs01w1y1ISiO
uDxHVJR7x8QKKJ13Anq+F6QhVDrG5zAVA2vk533K1m7En/+ep4OI10bVxir4dAe8WJS9jma/A+c0VKvmUwZhQcp7cwGkLTIE1CH0eGhAp66Hp2QGHoqQiU2PqhojQcrWIA3ZZppr/4MB9EMkS9u1Ft7XU4QOFypv
GJdsAs3TUipk06Y+eRgiFPd9RFqjPp7XDpl3cYpED+fY2hOSq1IbwLwAxo9Drf1NBmFBaHx/E3B9VEDdhj1MJDSgp/qcq5cOyeFyaZu8d8BDJXOJTezoIm4I18QEzDU3Fi+39YjLzRLM3Uroz9KGzl8TwJBaIBX8
0WEj6cDpgHze+Q8C+klj+dvAvN8/zWCflJGetUwcFsTcV4yyxloav1f5Thr531vh1nTolwFdlysDCVVgHEcIe3UE5K2AAD0UsHql5nuIqm61lBP2kM/aSoV1FH713kVCY2ihMFSeQINgSAWVgQy0GkGDYzy8FsGu
xDZYcwV01SEnK4Bn3hj2aBcJaF084dCyVtC1Y1wfvw7oORzOokpoRB3OYrvgIcJCOgai+mPWrVaRaEfnrkKARI0L4f1cEdd2TcjEHp96CbTOxgboJdCbGNLsncEL9en256MrLhnMp2vJLwN6XoDe6/FOA8YQx+ry
5Sx24m+b8wXAKNB1g0QdnwpplBJ7UFndT2RyFqWV/kywITEHq1SQGI1nrF8gDKqHA9W1U8QMMeC/QL7fp8ijJr2T9+JTtnVBgrnKQK4NMb9QnvNSwS6k7Bin6lOwYkAfLaCbSgSxOQmYcO1Ls8+NThnUev8kVlZU
GzREo5ocfgtKpbYIT+cdwcAwlXXsEZ/VMQx7xL1gqihWIt/hCuqVYZ/rEuCGBvJSpCkpaxKwiNB1izEwGNDzBPTe2/5o8GlPvH5UTsIH4nC4LtKYg3KyYjbLyaF1rqql5woY4w6hgFWZo1uEB10hGYYa6Mljc0Oe
GQO6DxO0RYC5DdCvEWPb24BOAHa/tR4hgF8DdGjZGvXnfDx1XefOt8Qql5yjUn5Xd+0Gqp+wm+YZWTFtIwBciDOUVxnRgJA48SaiQnwgqG6McrwC2YilBrR8kitzGh1hTPpuWQdvBOW+igykKbz0nWPux68COrSx
DPXnfPNN7pY9+JB5Exup26qvdVrJv23kZx6Wa90wRkIuSTkpAa4hBi+VcjknfF5IjPER8X5VSSadxvveA730Gsjs1JrfxsbBfM6jDt1RsSVaMxCPujPMwz2C4WyjumMf1tJ47qNfA/Qxy1rYz9nwGY2LUfKLgK7q
uEOZ3XxTKJbUtbGtgf6skNR2qHhUp/DUVcbRDTDnrcJoWSoA6CPcyjBz6iHu0jM8RGZ8ZzESF4HvR5WMFjMR9Uiw7xnQxycHQZsY2/mwS78I6KpGGkLQtI08B7outbK5G+75EemeNpoFvQXEdecW73wDuIZPXNfn
PGpqcekJHaKK426Jr88TrHPqHBxMBcc5IoDmBugtMJdlKtI3WXp4APlDXsOLLf5VQNcdrnF3nFBdXOUl0pbQmLzwmSanYC3iWrdC8x5qQ6y2P/ax0PzbN9jr4l0HYmNkKdLQfiLR+7O1zB16LWWkff1WeMp14L3V
KejS8ocB/a4weKsfwZZSsmZ9s7L3l4Hzkf/9lv92lJ8l2xsYxZHiEIqQyQ0zoW772iAp1JUmltJEUmKumdl7hefaJrgvU5+Ds1QEKw3oPzTAWglzXfU2AHC0kUHd5XzrWFUctcHICi21wkg1zUspDbSzUDcAsXlN
L0IDIifPtvbQDetME0ZD4kkWAv3gO/FLCGldNwYKpLegavG3TWw9sMB0CQ25WaRbBXvwIvRafWPqpjjUC7gGbZ9rCWO5c81vfJ9HHWK96s63jgkACwWIFYYEtdjd29aaPbn8MrLXwp6tPDQg1wMvrCFmSHLxbGtF
Xgo2N+ORMagzoE/4BZSCthzvkZlnjmkQNEt8f+eA6+gc4L3sM1JUu4jvCvueUpxTfkrwDnzzZXL1bIXAJ37OMgV1BvSJUu6qGtLO417bRIqLShFfMrnHmlgRPAJ7rluRtv1rl2DdYct1UlHHl4jvgWr/5AiCPkmf
G/n9lin3fAD9V6T3Ej9IhXrK1CtXxX4bzUIvMrvXWoYAXg4b9yW/GwtIZiJN97hQvaSxsV6boZtyHe2A87iVYZQ+2XIu/wYB2B3xWsoJ1FOtMRYGdPKko6sEh1aC/EcC4kv+22qEz1VJA6SRQH4cwYatJL19kbG8
dgAYd/lv+8S5C8PzqKmH7/nWlM/5BoJ5Dh7RTBp43/f8lOtlBvz+fmC0vRHfH5tn28rf3jAOMKCzsLCw5Cq1J5tWiunXVbMwoLOwsLCwsLAwoLOwsLCwsLAwoLOwsLCwsDCgs7CwsLCwsDCgs7CwsLCwsDCg51ir
vZS1pSdZvvGWJWudLB16yjKpnYhzilRuDRq4rMVdlnJdPeVa+i6HfMp/W2b+DNBGU2Nq5LH7KonsSyF3vF5ZGNDHKTPxpybbBTA78achzSLQfeXaF1kIbjyBAQxsQ5ZcOw9iukbm3mpzbnmed0SjnYUlW0BfS4+j
k/IUeTZiWQj9YRcu403sYT1F/uMRYO0cFR7TUYyvmc9c+DWZeYv86p6nAugzAWvb27HRGnyPHMR/jxvtDdv+uNFDwr0wikY/oR5+Zbi5nBRyyMM1zsK/nepWjGdQeJOVgLV6fYpxnK+8Frg2wrrxyWzfTIVyxxjL
TwbeIKyVi7HbRAyHjKoVb4qNktPG+BgWzEGC1FKoj0/tW5E2loXnQ9epjlPMwVujOF5RZbx8kCC3zRzMdeMu19dKbs6Z/O+DMB/puWYQIPUKh2MnDcVKqHvAM/VOl0dCcdgXNRs6Fob0ERvQOwt9lauF/nJUmmuD
Z/nxsCaH85gT9VoraCEfS9115Ji4VGuME6iBt9AYih/BbUep5AgwSIee2YHnzVtCHJF8CnSvOTOkWwZ0NcV7k0Jh6a0NMZaHAwU/HLltTor7qzTgd5Xz2Xuwa02uwydD+l0Fxhfk+y+E+vjPN4MCibwA7MdGYfDH
uLeVfM9vMZ1KktJCXT8k67mQ+7k/9a6Sf9sDvl8S3zOWIQ2lr8GM6K9T7qHK3k6aZ68Y0K1rpbUYV0uF0ZTTmtpp8ikoPZotAzIo9rnQ7Lm1wigsNHv5A8gB6kGHKnGundj7Lg2hyTNy3mZCf879mxjUsQxpSH0N
YkQxFmOfbXgAeBo+SXGF+HvUYUuUDLT+snjXiGe+in9nXULrhXXx0xkxYLo8V06AvlBcA1L6t3T8XgxjrlPQ7IXnNRvFZk55fn3OWckrxXx18n6OGgPpZrjeTQH+Z3mthwLwGwKd1U7MiFN51i9PZk13hO8joX4L
7YBZr+9aptICYpcrgS9bU9XqUlCMb8T1tgJfL7wDgPkpwAt8E89TbEDfK2hp6HeHVvo+A8W1DZRIpTJ8UlCxuWclu5afmuZy43jNi8dzbEaUL+LyTm5EBmmhMLh85/4nAL0zxMMvEsQKxxeyltfoDIAZA9Arz4zG
tyG5ax3oBY4d0G9I9sbEAt0yUF6XgKGAJyGNP8Ws5EvAhKqT47V93tEWkwyVqaiY2nuA37k5MME/DegLAWvA0FPRa+mZVF/AXcm/rcXf1pe20RF5ODZqegl8PpexDvgCx065D5kQTPxrFsDwowZdyuzbU0BqcexZ
yXMNpXsyMAodcs9sDDqikb/1ImZoxg7qb8U7CREqKhS/9WZAt0/aXsTplNPK34oRJzSVJtzlpu/r0KH1wn2sba1JEFkCwWvqSXGtR46BC6CHNoAaQmPOlpcRmpEZU1byWQEcQ4fkIOPeR8mkuTKKu6/rHBS5Gy9i
42WsoK6675DVKHWAsNSkAX34st4BgPwVeaHODcoGksyzMBg4Sw0IfX++/nFAvxNS7hAqL3SI4uPBOGANmC4wmI8pK/mRQX6BLv79EOGcjpxB/ZUgREQd8voZQP8GxIvwa2/5kdeInQ1basAYk1y1RibZbJHJG8P7
m1pjmaNHHHxoDBwTb7hCsa5DGwyhGKyxZSU/PT3BhdyLwyRelwOXqkChkTGBusr4LCPpdEqj+ucAfQjuu6+N8dZY5LGOHl3LzXTWvNSTJ0WjA/O9gJdbtUjQuok8mqhQtX7dAJkNyNyvE2+4ShFXDU3phzgwZIxZ
yQ9HkCuACW9HxPPvAuY6jAXUd8Tv12f9bhnQ82o8QkGl74S9XvhqAJ3+lJ3+1JuzhmmAgNHwdxcORkOOY+Wo4FUlkUth74kwNBSLxOtxbonjhqAxqQ3isWYlqw5ZWjjMp2lA6NuFJ+M3FVC/JLw3SmOCAT0TQD9Y
ElNUnaJKBW0EPWUHCuYqC9JGFT9GAOY3TyC0tX6thLn1a53BelxFAMK7A5vxC1nJpeLddpZ1cXRY50cLa9UB9MovgPrDwbiiLLGk2ocM6JkA+t2y0M+AhI1nADBX0cy2BTfLHNQfBNSvzzG2O6HPZscOn+z3TQSa
8eoQZkiZldwnz74VHjh1VrIqfNNq1uZCw0QsJACX8r9VlSxzYU92DfF+IC2GfecwlGEYM0xYExqKDOiZAHpj2YQvC92HOWXnpFEYV6nUK6IF9039px596GFDDCgd4h46g0fiU4HhqgBOgHVBXYtO+RvUWck7wLxS
ZyVvgF71BWFU3wGG2ikRsKr0VJMBoH8S6X0VW9MxoI8f0IejtMSxS2FPRquFOlP3bvHu7wEX3NQE2q3PxgqkAPQmgkLfBFLe1FnJOyDQUGclq8Jttv1po4QXirVno5hjHbOqMoJzBPSY5w5QVpswoGcA6AXgd20W
pKlcDFKuZQPslAt+DFJLULjK+W3kf++A8fLYlHutUCIh3qkqVkxRykiZSLRDhEaos5KhBnOH2H8lYL+H7D8wRsq9SUi5U1abMKBnAOilA6BSAjpEAQwVyoxBfBSNcHy8wlD5IRTeIFVWMhbMQ5Q4QfY/puWwy34O
Dei5J8VhGBBqWRCGcRjQM6XcC8uGrgCUeyVg9dc2C3FGSAmxpF+PM4VC30ZU5h0BgFBkJbuAOXVWssq4ugGMIgzlrrq/W0TKfQxlazfkGqCUPeD9M6CPDNBtPcKHG3ot3Ou/hwl1w/Kll0VBQOuVp54UN1ZAV52X
HdJDU8Wdr57X9M1KdgVz6qxkFdip6sCPHklxRwCIhKK+x9JY5gDIO4jFDuwZ0MPEMmLGUt4W0D0BaD5IqdgNQF9eLJvSpox/oWxtrIC+AQJIaC/EV6n7ZiW3jmBOmSS60STilRrd9FGAuq1s7aPRYaVQ975f/yCY
63R/jLbVNTHmMKALcxemZ6QFZWvesgR4VTYgVQHZTKEobMaEjZ57ivyHqwW+lu/m7sg8tPK7RwHrNEZ5OIuqq9orotJUJf0tiQC98AR0DMVKkZWsayxTIbxIyNhbQKwLxNaM8XCWNyH17cqWvURcB2CygG5qFBIj
nrIFGBINcMGpWr9ugAuqUyjHN8KK34rxDIxyqQSu7SZ0PC1KnOr4VJXh1om4h+foOpO5sCW+Wckb+dsfh/1NkZXs2vr1iVxbKVq/Tun41JD7Yx5gjhjQNXQWhLailBmAelkRbz6VxX8Q+JazkHr4HMrKXA9n2Qq/
0/ls4xNB2V0IvWPKNpdCuDWEGXtW8tPRacj9cJaxgvnYWwkzoBs210ehwJ8JFtMF4FG7grrKQ1AdGDL0Sm2dvroEcSjXeFXroOxCjl3EtZVSwW4JaMaxZyW/PBmG/vjUh/h7fGp/UqPv8amvHwVzndMUoqTzFcjA
/nlA32oU6z7BwtwB6MiZxlucC3cPQ+flqD43S7xAYi54HXPzfQiLCxNjOrQlFBOUe5Lir2UlN4gwVmjZEHiKm4ThyhhsFuVxvC8ilooBXTG5rcETfyo8utAd0lqA9b9UAM3W04jZAOjzSwYLJOaCV71/Spp6aVl/
lHLOGNBd+ruPPSv5qgDRcvB8K2ksbIXfsbMLeY29vOa3IVoq2Jsrgd4am2cOMYDfnga3qg13P1YM6PS1h0MPSeWhhS7xgdalriyGhimZqhxswDVhgojtBVIleYVe8AvHpCWKmHKI39F5BqmHT4xyzFnJqvXVScOr
0cxVi9wza6E/PKiRv9URrb92QmBuKuvrHRsMOzfTeP1D7FkzoPu9sM6SEKZq6NCJ8G0Sn8D4ykLecyXw5U6V/O4CqGxuRC+Qsgwr5ILfO7ATVBRfKKNxJt95kwGQv+W9+OylsWclu7ImW8e5gQxX6nf9lXs0djD/
xoinJVS0l/qy+jKcK/m3vUOoa82ATrOZOo2nUCiA/xR4IamYAewZ5q7AqTonuUVYpFMB9FsgSgySiHObiELkrGQ89Q4dFTIcARmXhO/R9XAilaFIzfxdBP24GIyuNQO6P2DuEd6aa+2sr/eBAXUXartWeG8fZPxu
KpQ75jAM6pLFloE6u6zkO5A1c30GFWvylM7DVaGvjobrHRV7+Cqv9dSA4Cozw8wX1EOsMyqDYwVgUjYM6O4Wly3ZTZU8F8Oa1VFyx0AW8oeAUgy9QGIBeuznyH3efjkr+U5ITdso/aUUWw+KFmGM1gqHpv+duciT
ackN0L8rkVxCVo1Bl1KCuu3dx9Q7oDLhEA1cXGNSZSJl1S9aqs14JKTgGNAZ0KeelfxI9IwvADW7UXj5Y3h/OVPuOuPrINfC+wtIP/K/3/LfDsC8DipQ1526GVvvgBt5UWe2Y9o2NoAkutglRw/50rHeSGVJkHLN
E8BaiLk2lmFA/7dR+VF4vb33+kkcf42ZlfyOZMhDDO8nAPSPbOyNRnSgvkMaRrmOVQhA9+mYtYtI7QzF1u6xj5Pt5MTVX8q3FH+yLnfSODBlbnaeFi7WQsy19SsDulrJ3CXgVQqveJsBqIfMSn4kBHNd9clFru25
xghZMFCOHtSxOJNjEyltoq/vhHWI2Lktlh47eWklwpYcvQnAN2cLEWQxijTZ+Kmz/yne50rkwyhQj0smz4ZR1g8GyFHK3oNF7hmmnEDdeFw1ReyjlcC+cgTVTk5yioSSQlLllIeFPIV7VuXY2oxaLUaRJhs/dfa/
b0OaUOViuWUlp5aZ0DeLGTJtJYPjaGUn/tb1u+qD71M3Yw/bKZ9BOsWNvenB9iuG6TKugSi5mci/d/iM1xDqfb4sYD7LWDFSZyWnloXFWHkz1c4yFuFJ0IP7WVpFT4USe0nacCc3ewxvKqWF6Gwxsmg99T7G3Im/
p3vtM/PMY2Ul52Ks3OX9t/K/d7xWWRjQWVhYWFhYWBjQWVhYWFhYWBjQWVhYWFhYGNBZWFhYWFhYGNBZWFhYWFhYGNBZWFhYWFhYGNBZWFhYWMYqfcvgiywbfH+Vdb7l3y7ib8thnjMGdBYWFhaWTKTvx+DS0Osj
v8v9AhjQWVhYWCYhS/H3oKjvRj/fnu1ZAh+m0U/IFsobQXuWRiPyavP8j/jTpCxqAyneDCwsLCzjk5n4c2qkS+fIVsBaVYc45GguzKf4+Y6nSHMuyFAqYW4pHKTFM28MFhYWCm+r9+S4HXB4r+8s6A6UMh3JPBy+
976z3Mtb/DlzfimZhJn0ZAv537X8t6OwHxaU8uyAQsAOM3oxoLOwsOQk28yU6ZRlJ2hPhvwep8CAfjD89lm4HTVdye/qxiHRezoi5v3AgM7CwpIrmDOoh5GzBRjukh2ZS6DrPdtK/m0lM8Q7C109CwDoOoB7CJrD
e2qhP5HymIBqV7EgM819fiipd94oLCwsIehTwdnHZBS7LubcOSZYLS3XXBEC+jbi2thrfitmGOimyFcoBu9zaFRdGNBZhlmoITyi7df1VzzfzrKaWIwZAua/COqbAPvlYaCpS4J1+TIwLL6AvtAYDCFryJcKwPyI
OHXrCyBTpdo/cwZ0lmGG6z6gtfvm+SZ7T2Omo7cGANj+MP0+VNINwTUvGkBcEidw3YDGGZZ67hT3XkV4F6l++4VIemsU4Q4GdGLr+ibcy0BuCbwv1b3uRRjqquE1QvqethMDc8xnfiH80AS6ZihQOhID+jORl2zy
lh+R98bCwiQMx5oBncaauxNmi94jWaGmmNE+wDU5HupnLI59TjFA/UugvgsQt600nnmV6FmwgL5KHMd2BVkflqNVJMLZvndXGGwFA7qfhGhy8Ix4/5SgHsJAYBk/yLnc+y+A+i6QoXYNDER97g12QK//Vjg5vjlC
rt7rPYJuPirYiMrRcDswoIcpu/Ed25GBOoM5gzr1PU8Z1EOBea24JnXp1dtRp7myURXBfb4J55OyRWwl/tsbAPO+zgpjoGRAp7HeKMc98rP4AHJqMA+dBR4i+/gXQJ0iVBCCkp4qmKsUfCvo+367APoHeO1hVv6F
6D59knKvAXXzDfC+TEwDaRkbJyuFG22C53EB5hw885BZ4NsMk/vGAupUyXzbCSVZhgTzWBURa4E/GOUEjCUPx9zzPikOh1kojBMKIwlapmYzTMjK2H4d0EOPfzIH9Vxo9lBZ4DkDyRhAnRJcthMA9NBgvnD0inPq
t5DaqdHJ0AumKP2DlqlBcIGkjI0BfXqADgXqnGLmIbLAx0D15g7qawkqH0IDq7/emsHcmlx1G9kcnQb3f87o3i4OjANVBj0EF0jK2BjQpwnoNsDOMQGOEtzGFKf+5WYsDObmnJ6xrYFHxve/JYyjY8vUoLjgXcbG
gD5dQDeBem5gTgluv5ZJzjINMFdRuPORzdUrAK0dKhzgc3SpqkxtRgDo3mVsoesWfYdvMsSvAzoU1PcTAbcxA+MUs8FTKG3KaomYYK7KWZglnk9sUtrw/uvIv48pX3PN4XApU8PgglcZW+i6RSpQZ0APB+o51pn/
aiOTKWWDjz2JLzaY/6MAitTziS0bG95/Efn3TVISJRxCytR8AN2rjI0BnQF9PyJw0ynpqVDWW8VmZkCPXy2RAsypAcxXCgcApAZ0Sn1aEAD6wnF9YZ/DuYyNKXem3McO6lMBc6bc826EE6PvPiXFTNEBDWtYDkuv
qowA3eV5XMvUKJ7DqYyNk+I4KW7MoD4lz5yT4tLPZUowz00WDoAyPBdjkRGguzyPa5kaBfPiVMbGgD5dQB9b2ZqLop2C8mUwz2NOGczN8wGpib9hASgioK8dnsdUpnaNwLygy9gY0KcJ6GNrLEMF6gzmeWeNx+yp
j5lbBnM7mEDKp4blXMeMAP3k8DyuZWqhwh7W+2ZAnx6gj7H1q6+SZpo9/6zxFK1fIXPMYK72SIcJbpAStAXxO6bUp41LkpnwP03NV1BlbJwVG27w4SzxlDSDed5Z4ynL8UxznRuYHxXgYRqhkud2Hu+qczAEQgP6
fHCdDvFdlzI1SkGVsf06oPPxqeMFdcoe4wzm8bPGY2bvjyUHw2VQl7ep4sWYnuxXKPhEBPSLY/x7kXjdosvYfh3Q1wEBfT0SMB8rqP9aBjZ37pt+DkYOgK7SA5jys6Xn96nr8mvF/UCz013L1EKUI4LK2FjJhvHS
byMDcwZ1BvNf6Ny3zTyh0gXMKR2HuYLydzkx7UHEVlIA4fBeHh5rZZHQMAGVsbGi/WPBfQjBPFYGZCgAZlDPk7rmzn3hniOX9yASJn1WilhtJxB9xIV/R7VkVDUg7HD1uA+qDoB3W24DK9t/K92bY6JcK78bO77S
BgLefQRq79eTL8dYZz6Vzn3bTO/LNo4BwbwhDhs+CD1cKo/27rHOfZw0qg6Ate0dsbKdFlBQetF7j0xXlnDlX9y577fLaO+CNst6qfDMKYwHncdfRZjHWvPbUFC+RTKkKOrpLwzo02IV+mzvELTh7uv6a55vLwt9
rFn5v9a5LydA3xgYQV82sFRkf2PjzBDq/aMA1pCeuspA+Qjc2fIfQu+cWmaKtcCAzsLCwp37Mgf0f8SfjnqdZn5fAt9xr5Tsm+6aT8e4OTZ/JIRhq2OIsMbPENDLjAG9Y0BnYWEJnTXONDtd3XWtiXEPgfgowWsh
QaiQFPdc/t1W0XMJ9FwHQ/igJrh+bXi2g8P1bor7zMFLrxS5CUy5s7CwBAV1BnP6RiqlJtGMauwTGn9nx9h6ZQgb+KzDrRjP4KQ4FhYWcmU9pRyBHAH9Ox/jRQgIDyIvGRpT7wz38pIsw1LeU+8VF/K/a/lvJ/Hv
UjBVjoFPnL4gnuNQ4z/NZXgTsbCwsOQhmHrllYIaxoLBKsEzluK/B45QjjNRzHtmMRpSj5cqDMCbiIWFhSWfaghsvXIhP3uVSr4R/y6TbOX1npKeXmeS5FUThxBCMA19AuFT0DYfcx2dfM690JQu8iZiYWFhYUkJ
7AdHivslv1vzPDKgs7CwsLDkI5X0Pi8ys/wtvdJO/vdd/ttexGlQw4DOwsLCwsLCwoDOwsLCwsLCwoDOwsLCwsLCgM7CwsLCwsLCgM7CwsLCwsLCgM7CwsLCwsLCgP7DUoo/7RLv4k8TiU7+d99CEXqd5dd1Onmt
h/xbOdJ5uX3NyU3kdQwiS37i0thlDFKIvy1Tn+JP85m+VW8j/3ZC6gteK3/mrRP0oxOOnfz4xYxbVuLfXaFU4yo0XYW+NvvVco1WpGkT6Sq1Zl58ezyzTFswrVfHIjuAjhjuEe7Hb9e7scaKAZ0X1XC8hLoRQyVw
HZrGAupnhCUc03NfS0+ob5rxkQr0wOs5CxmOMT/LXNiPXDWNtwjTge0omb82APi1cm+F3k/PiID+ZED/DZoduyG6AahXDnRROxL6vcnouRbiT3cr21zveV0zoBMajhS9xz+EoYdChD3+dTjuFmbSR7qIz9ExoONl
Kz21y0jiSDsFIG2kpzmTnrSKRn98XUO1uS7yu6W8zlZhOOxGqJjXgE14CWB0XREb9837kAGdCMxNIHeQe/xbVxzkv+kGBajHBHOVvgsZIw+9DsExdt7Efyig4cg9geoG3HBbhaW+UxgEH2kQqK6xUcTkx6iYZ5Lu
fmg2aUNsILqwH7wfGdB9afaPZm3PgWxSo/HUfej3k0g3ThFi5LEBXRsG5axR/Zm3Xcbe6HDTFQhvXjV2Fk8zFPClVsyfgdIKZSAOjcWjgvk4M6AyoAcINV2Q1HMhv0PFIK00TEGlMEaG49upmin+vVbkBN0Jcn+e
IwL0Z0xAH0PWKGTCcjvZZwgGpWWDvj2o3nKEniR0w7XEG/OimeNGGk3ll+IZjjkDKgM6YRjO10hUJZZis99nCqbqBdw7d8Vn7sAw2UvhnGEY125EgN7FBPQxbBBocsghYJIFVu7IGNcKStkAYnL3DBICt+LfmeIf
ubAb+Z6g625o6GyIwbxfNzYK8slgyoDuuSc6hRFZaBjTb2N+bXAEGoUxj9GBKmCtNPf/AeillWJ/qZyZCmFIuKyD2IAO/nfeILjxFnnUMR8NSXEYOq6xWNcbhRd7TPTMfQzcJXtXd82Dp8IyeUeNgdl5EhoSLHqQ
O8icj2VAfdX3grgnzLvZAhmfN5KhWyg+D12rJ4TzsEfopaEe2yOcmBMDOgO60FBZscu3QnYmwo5OOHYySpRU8w/CC8EaLAtNmKZEeC7VxMF1bQn7mJgxVwPyOVivRQB9VQz24ysRi3cBMj5vB8r46UDjr5D0PxSk
seB/doynM6D/GKD33lwsQFuJfEfoOdgT3OMeMbcY+numYDAagFJ/G5J/pt6BzQXUKcIfiwD6qlZ855Zgfp9AT1RnWGGM6QdgT2DobiiNjqXnfeLpDOg/COjfG3gWecPmNELGfw+G39xJKrUkfp6HB3BAy3uGHknJ
gE6WdKQKf7wC6iuVFxi781+DzKnBPOcaQdGrdFVnYaCgiW7YBDpTPP3JgM6AbqOgQ5a4fTIG9C4ymEMW+NXjeaCZwTMkE2BSwL9AuTcRAH2mWZ9VYH2lMrjriPP7QRqImOecIfb7FsngzYCxf1W9vUCwXCtkLoCt
iigloBurjhjQ6b3VKuN5zO06LmAOtVgXDu/vjYiBnkwbC+lh7CYO6C5etcv6ujpS7b7rulQYLPeEgD4LCOgfBBDmPBoEa7DOCNCNVUcM6PQjRInbLwE6JGYOvZ8rAsgPyNBJi7D4bd337gzm3oCuimefIq7rpaO3
GYJyXxE+5woIhKUY39DpaFsVUQpAB1UdMaCHtQAXDOgo2Siu3XrGtF4BvOHaM+xQJlT+YwNz11h255Cb4LuuH4rQD2XY4qAB6ycyho95zgMw/jwlQK+QYU7KHKoZMtxZMaDHAfTvmGzJgO7kYXWav2PuZxjXewh6
FsEls/mpMACLjMF3I/62cd4EBPOd4/pqCAw333Xta+ipQHKveLbaYsxcCZ/zhmA9xkS520Jka8S1KCt9vH6XAT3e4vF56V3GG6Mjeg83g9fqA+iLAPc7jLFtHa6BrdVNKapkp60IA+YU5WMfR+OIQl8NGSHX0xsX
BoDcWeh+W7UFtCW3ylNdIN/rCrEHMO3B3x6/A12/K6CRQlnVcPDBEwb0uOPmqGimXrY2s2wSH0DHJPW4xixd6fKLBtSLzMHcB9R3AJDC6o0DUU4Chb46EhhppjySj8ZIeCvAsRDmenRb69e3A+Bi6r4LhcEASSqu
EAYcti5exZIchf6URurQys0A4nd5L1rGN3SnJ98R45S22MOF8p16Y5mdZcNRAjqFh946KCFodnT//JBr9u1wG3lP1B6+70l9LmDuAqxDJbgX6QB96Wnw7iy6Y4Ggak8e715VX78Ggu0HofNc3h0m5PVQgL9vJRKW
EYEKlhFxBvR3QsAIfUpbiuESU88R1KliR0+L5+cD6KsA62m46QpC5TBUhPuBAqrkJted7HYR8cAcA+o7xHexwPogorkpAH3msd7mhndaOepp7PGppWZtYbzaLYKWdslxsekLE329JdofGEYEIq6MCAN6BoA+S6Rw
Un8fCpALQkA/IKz5VPMAjdXF2i9bA8W+daDfMWDuMr8vohAIxXHPhSMjpDpX4CNwCYhzoc7OhlbcLDXr0MUDVVHHCwHLjre1foV8fqEJeYZMXkvBiDDlPkLKfeqALiweryugq5QkRdlaiE5vM/HfZDuX0QQEc8xn
XMHcZZ21RAYzJLZMsZ6hcfM1EdB869Oz+FtTXcn/Plv0u8t9qPaerpID6nFDPXrMb1O3NE7BiHBSXCJAv3kuql/x0GdEgK46pY0CfJ8+cS5CqrtT0M2PwGCO+awLmLt4yg0RoIdazy7gcNUo/42cv8IC6hTtoj+e
YTWol4yJiUNi7lB2wFdyYkQY0CMCekvENEwV0G2drlwAXaVMqDqyXQN4/UPFvRJ/MlqHx4D2ma5rqdSHoHmOAOaQ77iCuYunTEW5U707LOW+ABiewy5hNvq4Fn7989+CJtELEseGZq1DsuIx8fvQdeOd1BVDRuQm
zKXIzljBgB5+UJ6dPlVAv1k2IBbQa4XlS5HdqvMoUrZupcjw9gFf6uQ5ir4Aq4Tvo3bIaThZ1tNGM58r4PvB5Ge0gi5xDJNpDqkrtyW4YjPsKUE9B0aEAT0gkFO2fp06oO8s8S4soKsU2IbwfjF1sKG9wY+nd7oj
AN9dQjBX1fMfEuqTjQOg2A4DuRl0DGTdFZLePUnGp5Hr5iP/+yn/bRloTlS14MOs8KMiFm17z0dhzhLvIoZfsmBEGNDpx0cutCLD+Uz5/YVUTFBv4eYB6ILAa8XGPFOcmKYyhELT7C4NaELPzfC3nwn1yTAcc3JY
SzXQQw+1tkOIquz2JHAdHTtDXPzsyGCkOp/Ad78xoEcA9FDHp44d0Evh1r52QQDoobw11fGpMb30QmEcHRKBuemaMQwdbOlTSBmu86XDvio0c3tRePNdwmelKM1aAgHbBPhLTagzF0wZMiLBcJEBnWZ0kRTXWAH9
4jG3Vw9AD0m9quJ1Manek4di3wT0pLchPA+APBO+C12CVBdgX6mM4/NIAN1Gi5sodR0lD6HzU2NKNFxkQPcft4hxmrECOnUPg5m0yndC3+f+kABUPyJOhvXSk3ptQ9J+ieSgeBexPVdI6RlFXwNVzXptobsPIo8j
emuhT1wzJb3pkuZCtHZlQP9BQPc9Qe2XAP2DiG3tCQA/VlyxVIBj6EScSuGRYGPn7cTAPAfPdWsIGVH3NVA1TtGVsc0HYLfI4F3tNHtWV5amS0IN2drVJRnyptEHtrBMK7+7YUBPA+iUpWi/AOg3ZLzZZxwzSPZ5
B/ISSk0MDmtYricG5iZjcBnhd1VGFqbNqEsi3QpI718zNd5UXRHnQl2GqWo8M9ewpbGfY6ZgCYZ5VTYDbshWzBjQ4wD6OzFtNaWkuDMxoN8TUm1HTV7Fghg0VGB+mRAgh2hSRHUSFsbIwtK+G8dwwd1C78+Q1Hxs
RqVVME07BcA9FbkeMVq7urArEGPbdtDWgwE9LKB/JL1TZHavY/r+BpEwpGJEGvmdPlv0Lf52TVtmsI4eAdmclVBXCdwZwEFd19pAhvhM/LdLnasX3Di8275ToK4V7JUKKCK+K8h5BneP8EboMEuv254W5mwlP9Np
rrHNEdApTi9KDeihS9F8Yp91RECuFUoSm+E6NJLGbAiqPI6nId9i6wDsKw1g9OuyYAAHx2g/gvagp7kmufBIeM8+4SNVS9J1hu/qqGFCTSzpcKRqJHRXUP4uDEitCDXccwR0qtOLQsrLYGXlFl9ULaAqAqBTLbjP
hAEdWqL3lEpsI0Gh+KLU5/LvV2FuwMM0Oz4u/b1nZp6G20moW336xnCfGoYHa7gtFJ7fI+N39VQYXya2NJfn8nWwKB2mKIA+BtkE2PSx6lxTDpcM/0ZjOD2kkiwnAOhUmfo6ZbblPeucjDn0fjF7vKe3u4BG1kxz
/QYYMphpDMpW5N18ZibcGk91ifU0tZ7yvh5v+r+xkIe0hheZ3+sjAzB39USuluu2GqNljGuqtgAKdlwzCv2MSY6WeW3kvt/JXIzZF8jM5Xq0rVvKMklTwtRL3uvqC6BL+f+mtbYcwXtycVZWie+ZAZ0leJlE6OFT
VlEK3MlPvcId8/uqpdfkchrTR4JJzeveGyQ/AfbCJxBYUp3e1WUAepThqmEoIqax8RbphzV0zZt93KGCmwNAugyyxgfSGLgjKLbzhN7ZWs7jS/zN2v+e47f4e/LVitc4uSF8JgT2S2C61/f0rmemYUNbWOMJfLaU
HQBTgzoDOkvWilZ3ZvNrhEqJJf/1dnQEy56eryIC3AnJGNxGQrGbnvlmCT0VDOgM6Cz5K9pvz/0uxnOKFMs4ZS7+nhH+/jIqv/sc9PH1WQb3+VYYGA/JFuwnZvwO8wJuCVkrptxZWFhYWFhY4glPAgsLCwsLCwM6
CwsLCwsLCwM6CwsLCwsLCwM6CwsLCwsLCwM6CwsLCwsLAzoLSyBZJC5RYYFLKf6cdHWXJV+t/O89lxxGL2s7yBK27/I7If42LHrIz3DXwTg6bC/LCe9y/jspfTlkX2q4YEBnmaoM+1iz8slTKmHvuvYRcZuw/KLs
hHuDnB3PH6nspdHk2uL5QfFO+EX4NRrI+VjYMcrwII0jz0mW7Al23ES+hx6V4s/hTL0n9RH/biyzFfmdO78UNI1O3mKcXeVcG718AuiUjfBr0asyttYM6HHlPdgUPCc0sh0s7ifPSTYK9EmgrJ4ZGcAzoT/XXAUE
J5FHJ7azoB+nEetfF1CnCnM8RbjxFLAjcxnQCWQ4eE7olOxwQLyjWvzp+/522QQBPQfVoTaqQ3VyZHoKIKXbg10tBQKSPeWbyvN1PX2tS5jbUQrzKYuPr5hsJee2kP+9+KKETd8vfwDQKfT1DsB8HCX7UUu91r+P
mfzbUn7G9ixbBnQG9KmwHwIAdAvx71PLnpkqmodFob4zMqqOwn4aXmtIfivlvzUAgDxG9nz3BN7TLgGY6+byjJy/mdAfU/oeCaivPWlun98+GK7rmjNSWZiXQwxAX4s/J9+85OZ2TQZo5DWuAbwU36b6Os+JIna1
dngO2/diHyIQwrM8KTYJxtPqRuo5pAZ06LntL4E7Rncjv2PTA5cISZAbA725k15TKWUp/6ajVTcR381D8x4qz/f91hieU0gWDAHoR4OxXhPtQZ3RfwwB6CUi7uQ6OvkbpUhPzegUrQh0Xd+YfYoTgaiBaAW8/trX
ms0oWScl5b6UyV+2cfdMoIr1OyZlqTIk9kCvXqXzYlRhXBW/eyMKV+iOKr1MGMxdAX0bka3ZuxqR2InqIgJFRzBZDOjjA/RioDwbBJifM1MutUZh3kT6krwZMKmH2nOuDZTv0GumLHlTvQdMvsVc8f1rhFi/yuCh
/h3V3KwmCuYugL7Q4BO0csOlKmqpwNuP7TcpkjFCD59zsZlyHx/lPqTdVR5U40pJJQL1FJ6d7Z5aAEs2C2xQ2GL1raBJcpwRMTmq+GnImPNbQbOHSCQsFL/1ngiY7zwBvVKs0Q5pbLpWRaF/G3LBxrDpr9KSqx0X
WiG/u5LX0lH5jcirQQVlksUvNcG4StoIAhRzA/ANwWif+bPntl4uhn0WO/vclk1/CaDsXx7XekWgXHUUr00HLuR8PcXfzmRPyVwtHAzPzQTA3Hf/PbFeMvH+X2DyHFwyK/vs1lCW4l7jPTQinwxMBnT/ZKS3VDRr
h/e6+dpcY1A6ua2XRkFv51A2p6p3bwmuO7zmlhBoQyWRvRDhpEL8N5lUl1hVIAy95wTA3Gf/rYiMHN/9rzLuFlhAf2ro7xjWe6lJoMllgXFjGbpSjx6YdyM0UqD15LYN7RsqUdW7M6D/lQ9EGSJim0OmMnQ/hs5i
9L4Qa+Vp0bufiCGFGGDuA6hvovwFCoP+DnmPGAWcopuQqjZvn4ni4davuISiFqBsxlADOxP4enLbhqbMe3gAQhrnH6Pch6MgBNtPBKAyzcHRYY2Y8k2uhGxGDmDuCqgbh5BHSEBXhUTWEEBXWWlU2ZwuMZ4r0lpl
ybdntq1bVan4zlm+80aunXni57BlhqcGdAgNPBPmxhydCN/wBZIU1xDdw1CfzTIH9AsQVBcaFnUh/tbTLzRs55zAmBgDmLsC6oNwHqhCblcbYwCx3ikoZd8YzxsRT2IZB7j3lHUn9Icm6DzJl0hzaMYWAOYpKHfV
2ALeQc5lay9Cg2JovPiUZK0URkfoRjILIPDfEZTtBRhSuI8czF0AtUAYQDEBfaEwJgsToBcQt54gwQMb49nYHoQp9EmKrYFRJ+Ie0TlUitB68tBJcap6d6gizq2xzEPQ10AP58an+dBBsQZCl6tVQLZogQADHYtT
KQyrMYO5S87TijiPg3L/DxmtpQnQ1wESUqhiPB2hlc1JbuMQTL/mh1y/Ib32YR5AnWBDQ2NsrXDznFO1fr2KcPX5O4VX7Vpm2yDBhMKQLYDKvbAwMpD1UURI+qPaf9D5xzpsmPbTsff/xZTbZvuw74NQxnjOAWn3
GAqXhabtpW20AeO/rusk1vqi+B2Kw1n68lPI4SwxjiWtkYlhUEXvkyhFEfNvLTkoLoAeI0eACtBDVcY8iBMDKff/1sTE2ajxBbE14RPjWQKoeQb0aclS8W5W0piDnCdwJ2ZyfgHQodnn3wq/B+X+jHGbMZAim17l
NGD0m845icFMLYHPhKHc78A912SkDzZyvYUuc30B5z/FvlyZQiI2C8h3w1HGeEqHheaabBQ6aYlbv/7X6uyfb2VRbqev9bADPm9j8CZ/EdD74ycb4PtbAxPoIIluG+DvYe4P2kbzozBGIGWwB813Z5EAZQcMZ2Ic
Jh1DsQ/oOI1FXENrMfZ/bcJBG9XjOzGUMZ7CgQpyBbfQZUXYWP2UD2fZWgy1PSCmtxDm1sHDWO3ixwG9cXx/C6E+yAPClGC8nIZwfdlqi3vQ+j4+dSbSHp96tbCVJiMFEtL8GEIFF+Bv/1IybkG8L326rZYmHAz9
IJQxHgb06QH6RrPYbX0RNsJc694A73uH9NqnCOg9oGE84QoQ9ujPOMfEmFVMADXluydY86G7Gm4RXvLB4f73CHZgy4DujYONJQ8Fc/0CA+gNccIHZYynYsp9UpT7SnPNA8BjgfTPXgK9SSjtOiVApzqcpZTvqx0o
qSPCUIrRKQ7a3wAyYvTAUCXxVYjQpmk8LYaaIMaAKVTX+M7BQpg7ZWKAvcJQ7sOF4Ru/oozxrAPGdmIpXJa/YK7y7o5AYw8T1+qztm2tZw8/BOi/1inu28ijMHjfwj9RCssupjicJXYJrymXJmU3yAXBNU0Hj30D
+wJgHGhx0Ga5+lqjlDEeLlubjqgyjm1nBbyQn9dR/DoAef0QoPeACmn4lKpT3FPQtng+C/oR8nyLvUInzgDK/iIZrE7KQ8COT50lCC2YegWk7AdyI3ZsMcDeAdja73ETiMYyFJNKFeOhbN/IjWXSys2BVt0qFn4B
UFJrqXht4AUJ4UyxscxKmPvrfxviMTrF+f6OKixger6H1DcL6UQUUir5tz3g+2WA96nKHQlpQJwVBoTrc2Ebuewc92MoOQKZwxDAbsOfk4lZhLR+pdhcvjGelWKxcevX8Ur9tZDPiA3wASbs1EDwwG5aVevXKgNA
92n9+n0NSKVAqE5x1ExAD4qNIRaOofNnBmbhHQjUKUE2pvGAcZBc27mGlEVE42II7LbnHq7nuQnQVXGUhgA8fWI8hcKK4cNZflPOAOOvQgL5BxBb1DFY0CRBG6CHSGZ0ZbCgzWFMneJKQLwwRqz+oTFIKk/j6a3x
1GMAbYje8XfFe/ExHKAGbI5griu5rjO4p7mNntdt6NDHp2JiPDeHWBLLdD17W3LcFQDgDwkkKwfF9QCAOlbBUYM5hdLHdIrrvd2ZgHXxi9Ep7qqZl4Jobm6afAPq5zgEBjxVGd/B85oQQM8ZzDG9AGLKxYbLmJ7F
J5HeI0t1H0zZ5yNPA1tTaMDjKhUFxVnqMwuopwb0B8DgTdUp7on4PZ9OcStNbD50Lgh1bk+/pt8KI4piLc8167cIDOi5g7mu7XTKEj6VM7OAAnqhiXvdRZz+y6UmBvoS8c/A5qS6vMR0lG7MPtQbuUZbIsq98QDK
VoILNLYdu1PcTeBKf3w7xb0j6Q0V2IbY/3PNOy89dWwLYLyoAX0MYK5j4+4Z3YsyxGPzRFqNxxOyRnClUW5NoIQQLnsblxSK+NZWQ09eeX0k7RSHPaueolPcNrJnpfKcQrSFPRKzDvcAVLttvY8JzHX9L1J0zlPN
2xwL6P3GbQzUXh+HrIV7X9paXuNooDIbkXfHIgb0uHLSeEX3TBVFbuuDulNcM/AcDyJdp7iXISQTaz5DHWii0o97h+scAif1qdb72MDcNOeLiL+/xBhy0E1LET/ziQn61kNSDSil6nqdX2r96tuwSGWxfgLQhzES
+WLLVDvFzRTPEYPVU2WjhyovazwZgU0E9lMF2mME817XdIp1VUXSHarfnvkA+rfb30UEi5aA3oh1qArVdXxj9GM8bY3Kcn4pFn4OYH7TxJSrDEB9ap3idp7ePWVW9Dbgmvo4UsE7TWiEei1CxhjA/Jt6/yj0S0hP
fanAW2sypIuFCClL8RmdpFQpLEYG9OkCuq0m/Jbont6Oc5iqOmJKneIuCeOdMY2JlQNI6rzkEPlQUwJzE7MRao1tNb9lZWJ8F9VVWvmtI8h/JN3zktdaZaJgmXLPH4hUrVh9Y4spDcjU1RFT6BT3yCjWGTojWqf0
VYltx4hg9M8EwdyUe9C/65poD94R75UU0Fk4KS61HA2KY54ZoD8Evn49FRU/1k5xw/mvIhtEsd+nzuv+7tVxigzmroxlDg6CjyElBL6q4ztObwpDgd8VgwID+phlZvD4UoUBhhnfw/rwjfxbm7kiG2OnuE/CfVgm
yuHYGcDlnMhLHmMIDxtT7yws1lGyNvWXwVrI/67lv50sTgDkOFUG9MCeGTeWSV+CdeR5ITdUYnaKG+s+TPX7W8Q72Ij4Ds7UAP07nyzUOLvkkbGy4tavU2g085DeWSfjwCXPSzDPJEanuLHuw5S/vxT2Rj/LSPdy
8gDzsenPGphUCh0Pn3g8KykWFhaXmF+ITnEs/uDSaqjbmucn+NwfBKwUVEXRHyjeEb8IFhYWH9rRt1McCz2wvAZeL4N5fIN3L8OBd/kOOilv+beL/AypwcuTz8LCwsLCMgHhSWBhYWFhYWFAZ2FhYWFhYWFAZ2Fh
YWFhYWFAZ2FhYWFhYWFAZ2FhYWFhYUAfkahabVINVWvPMT53zs/xq+usr00tAtzrSlEv+xJpDrRhYWH5rxykPmnEn54O/QFm618F9Jmg7eBjGw9Bd8hEyufO5Tl4nf0ZjaDvsmY6xvTM75SFJWkfAdupjVedoT/l
iXmK+OMxkeeO8RwhmZOPnIejCN/gJNY6o2yJaetmVY5sr7u2XK3Fn4NKzuLfDUB61uot3+9ZxD2KlQXONPXvfTOR58EY+sWvAPpWpBubiTx3qOMVYzMnrdwoU1hnVKC+sxhSY+unjTkUZSk9nNZxLZ2YwcpGhu9w
9yNg3o/LrwD6kFK8iTDtD2vx38Mq7iN87pjPkYI5CWVoUa+z2J56L8PDNMZ2Wt1wqD5TCbeDZXQM0Ckwk7GVhm8n5SH058/nxnykAvSxgroOzE9SnxSSIVI5QqtfAPThiw7Zy7hWWPFjfO4Yz5GSOQkB6t3g+hUx
MK2E+gCUVeD3cp8YoJ8CradPACarssRQu4iglfux0BvNHO0mAOa6PX5TOBGTB3SIxT7Fhe/73KHnzebRUv1+KTd1aA+Xer5U11tpgIQS1Ocir9F7pJXne6gs+QKtjI+v5BxU0hsq5H/PJWjcLfdLlUhYABKi+vGS
9zclPeoaPhorqB+RYN7rtuE6YECfKDWVO6B3FgaB+veXgT3cGIAeC9RzHC0Q1HWGUKe57kPgzwYvJeWtu+aTgA4/OMZRyx8G9LGC+srD4XgPjF8G9JHJGmG5xxxYA8b2XkK8NxVtTQWGsQDdBOpLEcbYymVcHOZt
a/BqfeerlB65zlCgYvrEF0sxM3hzIWn4MenRMYG6KQFuD1h/QscIM6CPL4s3R1DPGdBDgmFMQO8NO9VzUFCv90zXVyto2IWboG3So2MALh7XHBqeM0WeyyMiDT82PToGUNflxUBBfWhMXhnQGdB/DdBNoL4YEaDr
QP1NAFY7k6KIKLMAgH4IdK+V+FMPTAUg0PW0FuayOyoa3nd958QsnkXenjkE1Ne2zzGgM+U+dco9pIebAtB1z+Gbu7FUeHsp1rrLfZjGNvD9VhpPfRZ4PRXiT/b+x0DDbxPr0Zx01idTz3wlQdkG6msNe1UyoKfr
YEbVMz22wUL1e7brdBEMDdXGaBw9XOr34PP8vqVmpeKahUhPm14FDeXuY4hijRBXhsNlPYWk4RnQw4N5/xkTqK+gjggDeroOZj4906cK6JRNZ94CV796yOA9PBMrrCF9PE+wd88O7yV0qMilOY8Q+P4XPuspBA3P
lHscMLeBumqvK5N6YxT+p+i167IQx9T7faqAvooE6KoSoUeA59EpNJ2H6Pv8vu/5FpmuhuzD9UgAvVQwLOfI+4yahh9b6DK3pDiXxlB7VzAPDejbBPEs14WYsoPZlgH9PyD49KSfIZRqSeDh2p7n7QAoPs9P3egi
hVczfG5IHfopwPqgAJQ20T6jouHHBOhTAHMbqFvLbWOCeUxQxy7EsfV+nzKgT6kRjwugp5zPNRGDRJXh/hH5e4VDD/njEbYI8T59aPixAPqUwNylHWxQQN8BLORdZop6bL3fGdDHAehYyj31fFaJATWXTHvKev5j
4v1ho+FNHe7GAOi/AuagdZQCzGNMOHYhjg0god+3taSFtqxlQM/zeUL8/seB8k6Z4Z47wNwzWU8mGv6lAfXcAX3zA2CO6moZg2bfWv6NAT3c922HxkAPlWFA/x1AfzgkpaXMcM9NFgoPOKf1pKPh9yME9HYEYL6O
BeaUgA4B7JigzoBO28iFAf13AP3sQRmnMiZyOrd7GLZoMlxPhSZvaOyA/tNgTgXoGKCOBeoM6AzoDOg0+/mWUEFDc1lyOre78MhDiLmeIIZH7oC+lvMb4lz60YE5BaC7AHQMUGdAHy+gU5St9aOT11pllhSHHTrP
M8S6nXt4mL513O+BcnSN+xcM6KMA9O8+JasMDYZRgbkvoPsAc2hQZ0AfJ6BTNpaBJKaEfg+UXbLekdZtobhuGXg/zMSfEqrvgSmZaxIm8k2Fcr9Evp9dIsNxsmDuA+gUgBwS1BnQxwnoIbv1PRnQwZJDu06MHhiu
m0VCRT/WpLhtxPtRVUONCdCXAcBcULAUqcA8NKgzoI8T0LuAANEx5e6cnBZ7YOvPh82aUp5/vfPIQQiph0xla09NmCLE/ehKmzcM5v73l0PdX4gXjE2uYUDPA9Cp30Po34u9bmL9/iUhmLcOlPnBA0RDN5Y5JH6f
kMYyRaT7ya0JzKTA3AXQoVQNhafeEG6qm0VJMKAzoDOgx8llEJrY4Vv8KZlzidfPFdfLpfVrnfB9boS99WsR6X4YzAODOQWgU2ambwkBfZ0JdcmAzoA+RkAvMwHIXHSTK2jx4SwM5tHA3AXQQ9f9bb+u79sg4p5B
chEDOgP6GAFdlTk+z1zpnj3BlMI7HxoVfHzq+MG8GguYuwD6mGSmsVIZ0BnQOSkObxBvM9/vtWI+9hF/X3XkZRVRL9hOVnMJZ/iur7PIY/h0EHyMBcynDujfcaS7XOxMuTOgc9kaTIZno59GsNfPilBBHeF35wov
7hxJL1DR6zH0VGpQ983NEAKerK0D86CtiX8B0HOkTmMB+tgOZ2FAzwfQ15EU7VPQlSyV4r+lj61k60JSsp2C2i4D6wVqep0B3W7UXkWmnjkD+m8A+tiOT2XKPR/KvYqscB9EwLvWzF8VCMwbQi8Ms6+p6XWm3O0G
+QoI5p8UYM6APn1Az21+fg3Qx7xunwkU74Po3k8aj5Wyg9xSqBsh+ZxO11li8CHpdU6KMxu0H2E/IyApmDOgM6AzoDOgYzo4xhhUyXePQN5rKfSNd3wNkqFHeJe/V2qMFEp6ncvWzEmOt9zBnAGdAT3279k6+MUE
9FoRa2VA1zdmqqXcFKAT+3pQ4H0aAHAncKeylVLJd4ZcAF+a++BgAFHR69xYxmwQbnMHcwZ0BvTYv2fr4BcL0KmAZKqAbjK8XAwh6utRtrG9iz9JefOvtVjI/56Lv1UypnEhutcCkXNBTa9z61d9YyWhMZqWhjyB
dYp7ZzCHeY4h62XbH7jf2JnTLmOV+XsI+V6mDOi6GnGqQV3rXkmwjk2vu1TJUIJ6ToezbBTsS9/bZCudgY5YlzCgB6YYq0BKmMIzHNv9QmKbKcct83UT471AnouScq8iPMdwzigT/R6BDbjDADQ+Mo5eRtSL0CoY
ClDP6fjUq4INeQHXxTrlvTOYp/ccVz9wv5AOfqmGT7lUTozDKtF+WCW4no+sPIH9mdIDm5DsMgb0xmFdtJKCT3rvvLDSeo63H7pfFa11E+Z62lCjlb+9Gem6CfleMM91S3g9ijjpWsa/n9ILbQdr5C3/7SI/W7Ke
JBXKsztChmB14y1Zk2Uu986LKp3n6NtIY2z3y+tmXO/F9lzY36W+HgtLrJK177DHXbILVY73zi8vrudI6RmO9X553YzrvXw/F8XvUl+PhSVkDsNb/MlkH0WYhV8cCwsLCwvLBIQngYWFhYWFhQGdhYWFhYWFJQf5
HxxN+TmuJtMvAAAAAElFTkSuQmCC]],
}

-- ============================================================================
-- UI library
-- ============================================================================
local function buildUI()
    local win = {}
    -- Everything the library shares sits in U: a Luau function may hold 200 locals and a closure 200 upvalues.
    local U = {
        mobile = Platform.mobile, paints = {}, index = {}, tabs = {}, cats = {}, toasts = {}, popConns = {}, resConns = {},
        prefsFile = "BFHub_ui.json", prefs = {}, toastN = 0, t0 = os.clock(),
    }

    -- ------------------------------------------------------------------------
    -- Themes. Theme (the table every feature reads) is filled from the chosen palette, and every library object
    -- painted through U.paint is recoloured when the theme changes.
    -- ------------------------------------------------------------------------
    local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
    U.themes = {
        Crimson = { Bg = rgb(22, 12, 18), Panel = rgb(36, 20, 30), Element = rgb(52, 28, 42), ElementHover = rgb(72, 38, 58),
            Accent = rgb(255, 84, 112), Accent2 = rgb(255, 154, 84), Text = rgb(255, 240, 244), SubText = rgb(206, 162, 176),
            Good = rgb(98, 220, 150), Bad = rgb(255, 96, 96), Warn = rgb(255, 196, 92), Stroke = rgb(128, 72, 92) },
        Sunset = { Bg = rgb(26, 16, 30), Panel = rgb(40, 24, 46), Element = rgb(56, 34, 62), ElementHover = rgb(76, 46, 84),
            Accent = rgb(255, 146, 82), Accent2 = rgb(236, 84, 170), Text = rgb(255, 244, 236), SubText = rgb(214, 174, 190),
            Good = rgb(110, 226, 160), Bad = rgb(255, 96, 120), Warn = rgb(255, 210, 96), Stroke = rgb(128, 84, 118) },
        Violet = { Bg = rgb(17, 13, 28), Panel = rgb(29, 22, 47), Element = rgb(42, 32, 67), ElementHover = rgb(59, 45, 92),
            Accent = rgb(170, 122, 255), Accent2 = rgb(255, 112, 196), Text = rgb(246, 241, 255), SubText = rgb(180, 166, 210),
            Good = rgb(104, 224, 158), Bad = rgb(255, 98, 116), Warn = rgb(255, 200, 98), Stroke = rgb(100, 80, 146) },
        Emerald = { Bg = rgb(10, 20, 18), Panel = rgb(16, 33, 30), Element = rgb(24, 48, 44), ElementHover = rgb(34, 66, 60),
            Accent = rgb(64, 224, 160), Accent2 = rgb(178, 236, 98), Text = rgb(236, 255, 248), SubText = rgb(150, 196, 182),
            Good = rgb(96, 232, 150), Bad = rgb(255, 104, 118), Warn = rgb(255, 206, 92), Stroke = rgb(64, 120, 106) },
        Ocean = { Bg = rgb(10, 15, 26), Panel = rgb(17, 26, 43), Element = rgb(26, 38, 61), ElementHover = rgb(38, 54, 85),
            Accent = rgb(72, 160, 255), Accent2 = rgb(84, 226, 240), Text = rgb(238, 245, 255), SubText = rgb(148, 170, 200),
            Good = rgb(84, 218, 158), Bad = rgb(255, 99, 122), Warn = rgb(255, 192, 86), Stroke = rgb(66, 92, 132) },
        Graphite = { Bg = rgb(16, 16, 18), Panel = rgb(27, 27, 31), Element = rgb(39, 39, 45), ElementHover = rgb(54, 54, 62),
            Accent = rgb(236, 238, 244), Accent2 = rgb(150, 156, 172), Text = rgb(246, 246, 250), SubText = rgb(160, 162, 172),
            Good = rgb(120, 220, 160), Bad = rgb(255, 110, 120), Warn = rgb(240, 200, 110), Stroke = rgb(88, 90, 100) },
    }
    U.themeOrder = { "Crimson", "Sunset", "Violet", "Emerald", "Ocean", "Graphite" }
    function U.paint(inst, prop, key)
        inst[prop] = Theme[key]
        U.paints[#U.paints + 1] = { inst, prop, key }
        return inst
    end
    function U.paintFn(inst, fn)
        fn()
        U.paints[#U.paints + 1] = { inst, false, fn }
    end
    function U.grad(a, b) return ColorSequence.new(Theme[a], Theme[b]) end
    function U.setTheme(name)
        local p = U.themes[name]
        if not p then return false end
        U.themeName = name
        for k, v in pairs(p) do Theme[k] = v end
        local keep = {}
        for _, e in ipairs(U.paints) do
            if e[1].Parent then
                if e[2] then
                    pcall(function() e[1][e[2]] = Theme[e[3]] end)
                else
                    pcall(e[3])
                end
                keep[#keep + 1] = e
            end
        end
        U.paints = keep
        return true
    end
    -- text on the accent gradient: dark on light accents, white on the others
    function U.onAccent()
        local a, b = Theme.Accent, Theme.Accent2
        local l = 0.2126 * (a.R + b.R) / 2 + 0.7152 * (a.G + b.G) / 2 + 0.0722 * (a.B + b.B) / 2
        return l > 0.62 and rgb(16, 18, 24) or Color3.new(1, 1, 1)
    end

    -- window size, position, theme, sidebar and last tab survive a restart (one small file, written 1 s after a change)
    if Cap.files then
        local ok, d = pcall(function() return isfile(U.prefsFile) and HttpService:JSONDecode(readfile(U.prefsFile)) or nil end)
        if ok and type(d) == "table" then U.prefs = d end
    end
    function U.savePrefs()
        if not Cap.files or U.prefsPending then return end
        U.prefsPending = true
        task.delay(1, function()
            U.prefsPending = false
            pcall(function() writefile(U.prefsFile, HttpService:JSONEncode(U.prefs)) end)
        end)
    end
    -- the look changed: a theme, size and place saved for the old window are dropped once
    if U.prefs.look ~= 2 then
        U.prefs.look, U.prefs.theme, U.prefs.size, U.prefs.pos = 2, nil, nil, nil
    end
    U.setTheme((type(U.prefs.theme) == "string" and U.themes[U.prefs.theme]) and U.prefs.theme or "Crimson")
    U.startTab = type(U.prefs.tab) == "string" and U.prefs.tab or nil

    U.S = {
        row = 46, rowD = 60, -- rowD: a row with a second line of text
        text = 17, small = 14, tiny = 13, caps = 12, title = 22, -- TextSize is the height of a line: the letters are a fifth smaller
        btn = 34, tab = 38,
    }

    local gui = new("ScreenGui", {
        Name = string.sub(HttpService:GenerateGUID(false), 1, 12),
        ResetOnSpawn = false, IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 10000,
    })
    local mounted = false
    if Cap.gethui then
        local ok, holder = pcall(gethui)
        if ok and typeof(holder) == "Instance" then
            mounted = pcall(function() gui.Parent = holder end) and gui.Parent ~= nil
        end
    end
    if not mounted then
        mounted = pcall(function() gui.Parent = CoreGui end) and gui.Parent ~= nil
    end
    if not mounted then gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
    maid:Give(gui)
    win.gui = gui
    win.Registry = {}
    local function reg(kind, tabName, name, obj)
        win.Registry[#win.Registry + 1] = { key = tabName .. "/" .. name, kind = kind, obj = obj }
    end

    -- A press only counts as a tap when the finger barely moved, the list did not scroll, and it was a short press.
    -- Touch input is judged here; the engine's own click event is ignored for 1.5 s after any touch so a scroll
    -- gesture can never press a button by accident. Mouse clicks go through the normal click event.
    local function tapSignal(btn, scroller)
        return {
            Connect = function(_, fn)
                local judged, touching = -10, false
                local function run()
                    local ok, err = pcall(fn)
                    if not ok then
                        Log.add("err", tostring(err))
                        notify("Button", "Something went wrong: " .. tostring(err), "err")
                    end
                end
                local c1 = btn.InputBegan:Connect(function(input)
                    if input.UserInputType ~= Enum.UserInputType.Touch then return end
                    touching = true
                    local startPos = input.Position
                    local startCanvas = scroller and scroller.CanvasPosition.Y or 0
                    local startT = os.clock()
                    local conn
                    conn = input.Changed:Connect(function()
                        local st = input.UserInputState
                        if st ~= Enum.UserInputState.End and st ~= Enum.UserInputState.Cancel then return end
                        conn:Disconnect()
                        touching = false
                        if os.clock() - judged < 0.3 then return end
                        judged = os.clock()
                        if st == Enum.UserInputState.Cancel then return end
                        local moved = (input.Position - startPos).Magnitude
                        local scrolled = scroller and math.abs(scroller.CanvasPosition.Y - startCanvas) or 0
                        if moved <= 28 and scrolled <= 10 and os.clock() - startT < 1.5 then run() end
                    end)
                end)
                local c2 = btn.MouseButton1Click:Connect(function()
                    if os.clock() - judged < 1 then return end
                    if not touching then run() return end
                    -- the finger's own end event normally follows; if it never comes this click still counts
                    task.delay(0.15, function()
                        if touching and os.clock() - judged > 1 then
                            touching, judged = false, os.clock()
                            run()
                        end
                    end)
                end)
                return function()
                    c1:Disconnect()
                    c2:Disconnect()
                end
            end,
        }
    end
    U.tap = tapSignal

    X.hubGui = gui
    espFolder = new("Folder", { Name = "esp", Parent = gui })

    -- text label with a themed colour
    function U.lbl(parent, text, x, y, size, textSize, colorKey, font, align)
        local l = new("TextLabel", {
            Parent = parent, BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = size,
            Text = text, Font = font or Enum.Font.GothamMedium, TextSize = textSize,
            TextXAlignment = align or Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
        })
        U.paint(l, "TextColor3", colorKey or "Text")
        return l
    end
    function U.fmtNum(v, step)
        if v == math.floor(v) and math.abs(v) < 1e15 then
            local s = string.format("%d", v)
            local neg = string.sub(s, 1, 1) == "-"
            if neg then s = string.sub(s, 2) end
            s = string.reverse((string.gsub(string.reverse(s), "(%d%d%d)", "%1,")))
            if string.sub(s, 1, 1) == "," then s = string.sub(s, 2) end
            return (neg and "-" or "") .. s
        end
        local dec = 2
        if step and step > 0 then
            dec = 0
            local x = step
            while dec < 4 and math.abs(x - math.floor(x + 0.5)) > 1e-9 do
                x = x * 10
                dec = dec + 1
            end
            dec = math.max(dec, 1)
        end
        local s = string.format("%." .. dec .. "f", v)
        s = string.gsub(s, "0+$", "")
        s = string.gsub(s, "%.$", "")
        return s
    end
    -- ------------------------------------------------------------------------
    -- Art: icons, glow and shadow are small PNG files shown through getcustomasset. Where that is not possible, or
    -- the images never load, icons are drawn from thin frames and shadows from stacked ones, so nothing goes missing.
    -- ------------------------------------------------------------------------
    U.CSK, U.NSK = ColorSequenceKeypoint.new, NumberSequenceKeypoint.new
    U.white, U.black, U.mid = Color3.new(1, 1, 1), Color3.new(0, 0, 0), Vector2.new(0.5, 0.5)
    U.textService = game:GetService("TextService")
    function U.textW(text, size, font)
        local ok, w = pcall(function() return U.textService:GetTextSize(text, size, font, Vector2.new(4000, 100)).X end)
        return ok and w or #text * size * 0.5
    end
    -- how many lines a text takes in a box of that width. Scaled text is measured at its real size as well, because
    -- rounding can make it a little wider: a line too many leaves a gap, one too few would cut the text off
    function U.lines(text, size, font, width)
        local function count(k)
            local px, w = math.ceil(size * k), math.max(width * k, 20)
            if not string.find(text, "\n", 1, true) and U.textW(text, px, font) <= w then return 1 end
            local ok, h = pcall(function() return U.textService:GetTextSize(text, px, font, Vector2.new(w, 100000)).Y end)
            return ok and math.max(1, math.floor(h / px + 0.5)) or 2
        end
        local k = U.scale and U.scale.Scale or 1
        local n = count(1)
        return math.abs(k - 1) > 0.001 and math.max(n, count(k)) or n
    end
    U.art = { mode = "lines", index = {}, ids = {}, digit = {}, shadows = {} }
    function U.b64(s)
        s = string.gsub(s, "%s", "")
        local val, abc = {}, "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
        for i = 1, 64 do val[string.byte(abc, i)] = i - 1 end
        local out, n = {}, 0
        for i = 1, #s, 4 do
            local a, b, c, d = string.byte(s, i, i + 3)
            local v = val[a] * 262144 + val[b] * 4096 + (val[c] or 0) * 64 + (val[d] or 0)
            local x, y, z = math.floor(v / 65536), math.floor(v / 256) % 256, v % 256
            n = n + 1
            out[n] = (val[d] and string.char(x, y, z)) or (val[c] and string.char(x, y)) or string.char(x)
        end
        return table.concat(out)
    end
    do
        local A, i = X.art, 0
        for name in string.gmatch(A.names, "%S+") do
            U.art.index[name] = i
            i = i + 1
        end
        for k = 1, #A.digits do U.art.digit[string.sub(A.digits, k, k)] = (k - 1) * A.step end
        if Cap.images and Cap.files then
            local ok, err = pcall(function()
                for _, key in ipairs({ "icons", "glow", "shadow" }) do
                    local file, bytes = "BFHub_" .. key .. "_" .. A.rev .. ".png", U.b64(A[key])
                    if not isfile(file) or #readfile(file) ~= #bytes then writefile(file, bytes) end
                    local id = getcustomasset(file)
                    if type(id) ~= "string" or id == "" then error("getcustomasset returned " .. tostring(id)) end
                    U.art.ids[key] = id
                end
            end)
            if ok then
                U.art.mode = "image"
            else
                U.art.ids = {}
                Log.add("warn", "Icons are drawn from lines, the image files could not be used: " .. tostring(err))
            end
        end
    end
    -- the same icon as strokes; they follow the label's ImageColor3 and ImageTransparency
    function U.drawIcon(ic, name)
        ic.Image = ""
        for _, c in ipairs(ic:GetChildren()) do
            if c.Name == "ln" then c:Destroy() end
        end
        local px = math.max(ic.Size.X.Offset, 8)
        local function part(cx, cy, w, h, rot)
            return new("Frame", { Parent = ic, Name = "ln", AnchorPoint = U.mid, Position = UDim2.fromScale(cx / 24, cy / 24), Size = UDim2.fromScale(w / 24, h / 24),
                Rotation = rot or 0, BorderSizePixel = 0, BackgroundColor3 = ic.ImageColor3, BackgroundTransparency = ic.ImageTransparency })
        end
        for shape in string.gmatch(X.art.lines[name] or "", "%S+") do
            local kind, n = string.sub(shape, 1, 1), {}
            for i = 2, #shape do n[i - 1] = U.art.digit[string.sub(shape, i, i)] end
            if kind == "O" then
                local f = part(n[1], n[2], math.max(n[3] * 2 - 2, 0.5), math.max(n[3] * 2 - 2, 0.5))
                f.BackgroundTransparency = 1
                new("UICorner", { Parent = f, CornerRadius = UDim.new(0.5, 0) })
                new("UIStroke", { Parent = f, Thickness = px / 12, Color = ic.ImageColor3, Transparency = ic.ImageTransparency })
            elseif kind == "B" then
                corner(part(n[1] + n[3] / 2, n[2] + n[4] / 2, n[3], n[4]), math.max(1, math.floor(px * n[5] / 24 + 0.5)))
            else
                for i = 1, math.max(1, #n - 3), 2 do
                    local x1, y1 = n[i], n[i + 1]
                    local x2, y2 = n[i + 2] or x1, n[i + 3] or y1
                    local dx, dy = x2 - x1, y2 - y1
                    new("UICorner", { CornerRadius = UDim.new(0.5, 0),
                        Parent = part((x1 + x2) / 2, (y1 + y2) / 2, math.sqrt(dx * dx + dy * dy) + 2, 2, math.deg(math.atan2(dy, dx))) })
                end
            end
        end
        if ic:GetAttribute("drawn") then return end
        ic:SetAttribute("drawn", true)
        local function repaint()
            for _, c in ipairs(ic:GetChildren()) do
                if c.Name == "ln" then
                    local st = c:FindFirstChildOfClass("UIStroke")
                    if st then
                        st.Color, st.Transparency = ic.ImageColor3, ic.ImageTransparency
                    else
                        c.BackgroundColor3, c.BackgroundTransparency = ic.ImageColor3, ic.ImageTransparency
                    end
                end
            end
        end
        ic:GetPropertyChangedSignal("ImageColor3"):Connect(repaint)
        ic:GetPropertyChangedSignal("ImageTransparency"):Connect(repaint)
    end
    function U.setIcon(ic, name)
        if ic.Name == "icon:" .. name then return end
        ic.Name = "icon:" .. name
        if U.art.mode ~= "image" then
            U.drawIcon(ic, name)
            return
        end
        local A, n = X.art, U.art.index[name] or 0
        ic.ImageRectSize = Vector2.new(A.size, A.size)
        ic.ImageRectOffset = Vector2.new(n % A.cols * A.cell + A.pad, math.floor(n / A.cols) * A.cell + A.pad)
        ic.Image = U.art.ids.icons
    end
    -- color: a Theme key (follows the theme) or a Color3 (for things that live only a moment)
    function U.icon(parent, name, size, color, props)
        local ic = new("ImageLabel", { Parent = parent, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromOffset(size, size) })
        for k, v in pairs(props or {}) do ic[k] = v end
        if type(color) == "string" then U.paint(ic, "ImageColor3", color) else ic.ImageColor3 = color end
        U.setIcon(ic, name)
        return ic
    end
    -- a soft round light; it simply stays away where images cannot be shown
    function U.glow(parent, size, color, t, props)
        local g = new("ImageLabel", { Parent = parent, Name = "glow", BackgroundTransparency = 1, AnchorPoint = U.mid, Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(size, size), Image = U.art.ids.glow or "", ImageTransparency = t, ZIndex = 0 })
        for k, v in pairs(props or {}) do g[k] = v end
        if type(color) == "string" then U.paint(g, "ImageColor3", color) else g.ImageColor3 = color end
        return g
    end
    -- a soft shadow the size of parent: k = blur (1 = 28 px), dy = how far it drops, t = transparency under the middle.
    -- keep = the shadow outlives the image check, so it can be rebuilt from frames when that check fails
    function U.shadow(parent, k, dy, t, keep)
        local h = new("Frame", { Parent = parent, Name = "shadow", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, dy), Size = UDim2.fromScale(1, 1), ZIndex = 0 })
        local function fill()
            h:ClearAllChildren()
            if U.art.mode == "image" then
                local e = math.floor(28 * k)
                new("ImageLabel", { Parent = h, BackgroundTransparency = 1, Position = UDim2.fromOffset(-e, -e), Size = UDim2.new(1, 2 * e, 1, 2 * e),
                    Image = U.art.ids.shadow, ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(39, 39, 41, 41), SliceScale = k,
                    ImageColor3 = U.black, ImageTransparency = t })
                return
            end
            for j = 1, 6 do
                local grow = math.floor(j * 5 * k)
                corner(new("Frame", { Parent = h, BackgroundColor3 = U.black, BackgroundTransparency = 1 - (1 - t) * 0.1, BorderSizePixel = 0, AnchorPoint = U.mid,
                    Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, grow, 1, grow) }), 18 + math.floor(grow / 2))
            end
        end
        fill()
        if keep then U.art.shadows[#U.art.shadows + 1] = fill end
        return h
    end
    -- the images load in the background; if they have not arrived after 4 s, everything is redrawn without them
    function U.artWatch()
        if U.art.mode ~= "image" then return end
        local probe = new("ImageLabel", { Parent = gui, Name = "artProbe", BackgroundTransparency = 1, Size = UDim2.fromOffset(2, 2), ImageTransparency = 0.98,
            Image = U.art.ids.icons })
        task.spawn(function()
            pcall(function() game:GetService("ContentProvider"):PreloadAsync({ probe }) end)
        end)
        task.spawn(function()
            local t0 = os.clock()
            while os.clock() - t0 < 4 and not State.unloaded and not probe.IsLoaded do task.wait(0.1) end
            if State.unloaded then return end
            local ok = probe.IsLoaded
            probe:Destroy()
            if ok then
                Log.add("info", string.format("Icons loaded after %.1f s", os.clock() - t0))
                return
            end
            U.art.mode, U.art.ids = "lines", {}
            for _, d in ipairs(gui:GetDescendants()) do
                if d:IsA("ImageLabel") then
                    local name = string.match(d.Name, "^icon:(.+)$")
                    if name then U.drawIcon(d, name) elseif d.Name == "glow" then d.Image = "" end
                end
            end
            for _, fill in ipairs(U.art.shadows) do pcall(fill) end
            Log.add("warn", "The icon image did not load in 4 s: icons are drawn from lines instead.")
        end)
    end

    -- ------------------------------------------------------------------------
    -- Shared pieces of the look: the two-colour edge, the BZ emblem, the ring around it, and row highlights
    -- ------------------------------------------------------------------------
    -- the loading screen's edge: a thin two-colour line with soft gaps. Returns its gradient, so it can turn.
    function U.edge(inst, thickness, once)
        local st = new("UIStroke", { Parent = inst, Thickness = thickness, Color = U.white, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
        local g = new("UIGradient", { Parent = st, Rotation = 30,
            Transparency = NumberSequence.new({ U.NSK(0, 0.05), U.NSK(0.25, 0.78), U.NSK(0.5, 0.05), U.NSK(0.75, 0.78), U.NSK(1, 0.05) }) })
        local function color()
            g.Color = ColorSequence.new({ U.CSK(0, Theme.Accent), U.CSK(0.5, Theme.Accent2), U.CSK(1, Theme.Accent) })
        end
        if once then color() else U.paintFn(g, color) end
        return g
    end
    -- a line of light along the top of a panel
    function U.topLight(parent, z)
        local f = new("Frame", { Parent = parent, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0.55, 0, 0, 1),
            BackgroundColor3 = U.white, BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = z or 3 })
        new("UIGradient", { Parent = f, Transparency = NumberSequence.new({ U.NSK(0, 1), U.NSK(0.5, 0), U.NSK(1, 1) }) })
        return f
    end
    -- a hairline that fades out at both ends
    function U.fadeLine(parent, vertical, t)
        local f = new("Frame", { Parent = parent, BorderSizePixel = 0, BackgroundTransparency = t or 0.5, ZIndex = 2 })
        U.paint(f, "BackgroundColor3", "Stroke")
        new("UIGradient", { Parent = f, Rotation = vertical and 90 or 0,
            Transparency = NumberSequence.new({ U.NSK(0, vertical and 0.6 or 0), U.NSK(0.15, 0), U.NSK(0.7, 0), U.NSK(1, 1) }) })
        return f
    end
    -- turns a frame or button into the loading screen's logo; the letters are their own label, because a gradient on
    -- a text object colours its text too
    function U.orb(host, textSize)
        host.BackgroundColor3, host.BorderSizePixel = U.white, 0
        new("UICorner", { Parent = host, CornerRadius = UDim.new(0.5, 0) })
        local g = new("UIGradient", { Parent = host, Rotation = 45 })
        U.paintFn(g, function() g.Color = U.grad("Accent", "Accent2") end)
        new("UIStroke", { Parent = host, Color = U.white, Thickness = 1.2, Transparency = 0.35, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
        local sheen = new("Frame", { Parent = host, BackgroundColor3 = U.white, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 1 })
        new("UICorner", { Parent = sheen, CornerRadius = UDim.new(0.5, 0) })
        new("UIGradient", { Parent = sheen, Rotation = 90, Transparency = NumberSequence.new({ U.NSK(0, 0.62), U.NSK(0.5, 0.94), U.NSK(0.55, 1), U.NSK(1, 1) }) })
        local l = new("TextLabel", { Parent = host, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "BZ", Font = Enum.Font.GothamBlack, TextSize = textSize, ZIndex = 2 })
        U.paintFn(l, function() l.TextColor3 = U.onAccent() end)
        return l
    end
    -- an arc around the emblem; it turns while a farm runs
    function U.ring(host, size, thickness)
        local f = new("Frame", { Parent = host, BackgroundTransparency = 1, AnchorPoint = U.mid, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size, size) })
        new("UICorner", { Parent = f, CornerRadius = UDim.new(0.5, 0) })
        local st = new("UIStroke", { Parent = f, Thickness = thickness, Color = U.white })
        local g = new("UIGradient", { Parent = st, Rotation = 120, Transparency = NumberSequence.new({ U.NSK(0, 0), U.NSK(0.42, 0.15), U.NSK(0.62, 1), U.NSK(1, 1) }) })
        U.paintFn(g, function() g.Color = U.grad("Accent", "Accent2") end)
        return g, f
    end
    -- the light behind a row: created the first time it is needed
    function U.hl(row)
        local h = row:FindFirstChild("hl")
        if not h then
            h = new("Frame", { Parent = row, Name = "hl", BorderSizePixel = 0, BackgroundColor3 = U.white, BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 3),
                Size = UDim2.new(1, -8, 1, -6), ZIndex = 0 })
            corner(h, 9)
        end
        return h
    end
    -- pointer hover on PC: rows light up; on touch screens a tap would leave them lit, so nothing happens there
    function U.hover(btn, row)
        if U.mobile then return end
        maid:Give(btn.MouseEnter:Connect(function()
            local h = U.hl(row)
            h.BackgroundColor3 = U.white
            tween(h, 0.12, { BackgroundTransparency = 0.95 })
        end))
        maid:Give(btn.MouseLeave:Connect(function() tween(U.hl(row), 0.16, { BackgroundTransparency = 1 }) end))
    end
    function U.press(row)
        local h = U.hl(row)
        h.BackgroundColor3 = Theme.Accent
        h.BackgroundTransparency = 0.7
        tween(h, 0.4, { BackgroundTransparency = 1 })
    end

    -- ------------------------------------------------------------------------
    -- Window: one dark panel in the loading screen's style, the same on phones and PCs. The left column holds the brand
    -- and the tabs; the right one the title of the open tab, the tools and the tab's page.
    -- ------------------------------------------------------------------------
    local cam = Workspace.CurrentCamera
    U.vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    -- the window keeps clear of the Roblox top bar (its menu and chat buttons stay usable)
    U.guiService = game:GetService("GuiService")
    function U.topInset()
        local ok, a = pcall(function() return U.guiService:GetGuiInset() end)
        if ok and typeof(a) == "Vector2" and a.Y >= 0 and a.Y < 200 then return a.Y end
        return 0
    end
    -- one layout for every device: phones and small game windows show it 1:1, bigger monitors larger (1080p 1.25, 1440p 1.65)
    function U.autoScale(v) return math.floor(clampNum(math.min(v.X / 1400, v.Y / 860), 1, 2.4) * 20 + 0.5) / 20 end
    U.auto, U.userScale = U.autoScale(U.vp), isFiniteNum(U.prefs.scale) and clampNum(U.prefs.scale, 0.5, 2) or 1
    -- where the floating ball is, or will be (the window is built before the ball)
    U.BALL = 52
    function U.ballRect(v)
        local bs = U.BALL * U.auto
        if U.ball then return U.ball.Position.X.Offset, U.ball.Position.Y.Offset, bs end
        local bp = U.prefs.ball
        if type(bp) == "table" and isFiniteNum(bp[1]) and isFiniteNum(bp[2]) then
            return clampNum(bp[1], 4, math.max(4, v.X - bs - 4)), clampNum(bp[2], 4, math.max(4, v.Y - bs - 4)), bs
        end
        return 12, math.floor(v.Y * 0.35), bs
    end
    -- the part of the top strip that Roblox's own buttons leave free, nil when it is not known
    function U.topFree()
        local ok, r = pcall(function() return U.guiService.TopbarInset end)
        if ok and typeof(r) == "Rect" and r.Height > 0 and r.Min.X > 0 and r.Max.X > r.Min.X then return r.Min.X, r.Max.X end
        return nil
    end
    -- the window's own size (in its units, s = scale) and place: centred under the top bar and beside the ball. A phone
    -- held sideways is too low for that, so there it also uses the free part of the top strip; upright it goes below the ball.
    function U.fit(v, s)
        local top = U.topInset()
        local bx, by, bs = U.ballRect(v)
        local left, right, maxW = 8, v.X - 8, 640
        if v.X < 560 and v.Y - (by + bs) - 16 >= 320 * s then
            top = by + bs
        else
            if bx + bs / 2 < v.X / 2 then left = bx + bs + 8 else right = bx - 8 end
            if (v.Y - top - 16) / s < 340 then
                local a, b = U.topFree()
                if a then
                    a, b = math.max(left, a + 6), math.min(right, b - 8)
                    if b - a >= 540 * s then left, right, top, maxW = a, b, 0, 600 end
                end
            end
        end
        local w = clampNum(math.floor((right - left) / s), 260, maxW)
        local h = clampNum(math.floor((v.Y - top - 16) / s), 180, 400)
        local x = clampNum(math.floor((v.X - w * s) / 2), left, math.max(left, math.floor(right - w * s)))
        return w, h, x, math.floor(top + (v.Y - top - h * s) / 2)
    end
    local S0 = U.auto * U.userScale
    local W, H, X0, Y0 = U.fit(U.vp, S0)
    local ps, pp = U.prefs.size, U.prefs.pos
    if type(ps) == "table" and isFiniteNum(ps[1]) and isFiniteNum(ps[2]) then
        W = math.floor(clampNum(ps[1], 300, math.max(300, (U.vp.X - 8) / S0)))
        H = math.floor(clampNum(ps[2], 200, math.max(200, (U.vp.Y - 8) / S0)))
        U.userSized = true
        X0 = math.floor(clampNum((U.vp.X - W * S0) / 2, 4, math.max(4, U.vp.X - W * S0 - 4)))
        Y0 = math.floor(clampNum(U.topInset() + (U.vp.Y - U.topInset() - H * S0) / 2, 4, math.max(4, U.vp.Y - H * S0 - 4)))
    end
    if type(pp) == "table" and isFiniteNum(pp[1]) and isFiniteNum(pp[2]) then
        X0 = math.floor(clampNum(pp[1], 4, math.max(4, U.vp.X - W * S0 - 4)))
        Y0 = math.floor(clampNum(pp[2], 4, math.max(4, U.vp.Y - H * S0 - 4)))
        U.placed = true
    end
    U.HEAD, U.R = 54, 18
    -- the dark panel of the look, used for the window and for the loading card, so one can turn into the other.
    -- Active: a tap on it never reaches the game behind it. Returns the panel and the gradient of its edge.
    function U.panel(parent)
        local body = new("Frame", { Parent = parent, BorderSizePixel = 0, BackgroundTransparency = 0.02, Size = UDim2.fromScale(1, 1), Active = true })
        U.paint(body, "BackgroundColor3", "Bg")
        corner(body, U.R)
        new("UIGradient", { Parent = body, Rotation = 90, Color = ColorSequence.new(U.white, rgb(172, 168, 180)) })
        -- light of the two theme colours from opposite corners
        local tint = new("Frame", { Parent = body, BorderSizePixel = 0, BackgroundColor3 = U.white, Size = UDim2.fromScale(1, 1) })
        corner(tint, U.R)
        local tg = new("UIGradient", { Parent = tint, Rotation = 32, Transparency = NumberSequence.new({ U.NSK(0, 0.72), U.NSK(0.2, 0.89), U.NSK(0.42, 1), U.NSK(0.7, 1), U.NSK(1, 0.88) }) })
        U.paintFn(tg, function() tg.Color = U.grad("Accent", "Accent2") end)
        U.topLight(body)
        return body, U.edge(body, 1.4)
    end

    -- main only carries place, size and scale; what you see are its children: the shadow, the body and the content
    local main = new("Frame", {
        Parent = gui, BorderSizePixel = 0, BackgroundTransparency = 1,
        Size = UDim2.fromOffset(W, H), Position = UDim2.fromOffset(X0, Y0), Visible = false,
    })
    U.main = main
    U.scale = new("UIScale", { Parent = main, Scale = S0 })
    U.shadow(main, 1.6, 12, 0.35, true)
    do
        local body, edge = U.panel(main)
        U.body, U.edgeGrad = body, edge
        -- the left column is a little darker; the gradient's cut sits at its edge (set in relayout)
        local shade = new("Frame", { Parent = body, BorderSizePixel = 0, BackgroundColor3 = U.black, Size = UDim2.fromScale(1, 1) })
        corner(shade, U.R)
        U.shadeGrad = new("UIGradient", { Parent = shade })
        U.divV = U.fadeLine(body, true, 0.45)
        U.headLine = U.fadeLine(body, false, 0.55)
        maid:Give(RunService.RenderStepped:Connect(function(dt)
            if U.busy then U.ballRing.Rotation = (U.ballRing.Rotation + dt * 230) % 360 end
            if not main.Visible then return end
            U.edgeGrad.Rotation = (U.edgeGrad.Rotation + dt * 28) % 360
            U.logoRing.Rotation = (U.logoRing.Rotation + dt * (U.busy and 230 or 40)) % 360
        end))
    end
    function win.SetScale(v)
        U.userScale = clampNum(tonumber(v) or 1, 0.5, 2)
        U.prefs.scale = U.userScale ~= 1 and U.userScale or nil
        U.savePrefs()
        if U.ball then U.onViewport(U.vp) else U.scale.Scale = U.auto * U.userScale end
    end

    -- top strip: brand on the left, then the open tab's name and search, STOP and minimise
    local header = new("Frame", { Parent = main, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, U.HEAD), ZIndex = 3 })
    U.header = header
    do
        U.logo = new("Frame", { Parent = header, AnchorPoint = U.mid, Size = UDim2.fromOffset(32, 32), ZIndex = 2 })
        U.orb(U.logo, 15)
        U.logoRing = U.ring(U.logo, 40, 1.6)
        U.logoGlow = U.glow(header, 76, "Accent", 0.35)
        U.title = new("TextLabel", { Parent = header, BackgroundTransparency = 1, Text = "BRANDZ HUB", Font = Enum.Font.GothamBlack, TextSize = 16,
            TextColor3 = U.white, TextXAlignment = Enum.TextXAlignment.Left })
        U.title.Size = UDim2.fromOffset(math.ceil(U.textW(U.title.Text, U.title.TextSize, U.title.Font)) + 2, 21)
        local tg = new("UIGradient", { Parent = U.title })
        U.paintFn(tg, function() tg.Color = ColorSequence.new({ U.CSK(0, Theme.Accent), U.CSK(0.45, U.white), U.CSK(1, Theme.Accent2) }) end)
        U.status = U.lbl(header, "", 0, 0, UDim2.fromOffset(10, 14), U.S.tiny, "SubText", Enum.Font.GothamMedium)
        U.status.RichText = true
        U.paintFn(U.status, function() if U.showStatus then U.showStatus() end end)

        U.pageChip = new("Frame", { Parent = header, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(32, 32), BackgroundTransparency = 0.84 })
        U.paint(U.pageChip, "BackgroundColor3", "Accent")
        corner(U.pageChip, 10)
        U.pageIcon = U.icon(U.pageChip, "dash", 17, "Accent", { AnchorPoint = U.mid, Position = UDim2.fromScale(0.5, 0.5) })
        U.pageTitle = U.lbl(header, "", 0, 0, UDim2.fromOffset(10, 22), U.S.title, "Text", Enum.Font.GothamBlack)
        U.pageSub = U.lbl(header, "", 0, 0, UDim2.fromOffset(10, 14), U.S.tiny, "SubText", Enum.Font.GothamMedium)

        U.tools = new("Frame", { Parent = header, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.fromOffset(3 * U.S.btn + 6, U.S.btn), BackgroundTransparency = 0.45 })
        U.paint(U.tools, "BackgroundColor3", "Element")
        corner(U.tools, 10)
    end
    -- the touch area reaches past the drawn button, so a thumb does not have to aim
    function U.toolButton(icon, slot, size)
        local b = new("TextButton", { Parent = U.tools, BackgroundTransparency = 1, Position = UDim2.fromOffset(3 + (slot - 1) * U.S.btn, -6), Size = UDim2.new(0, U.S.btn, 1, 12),
            Text = "", AutoButtonColor = false })
        local face = new("Frame", { Parent = b, BorderSizePixel = 0, AnchorPoint = U.mid, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(U.S.btn, U.S.btn - 6),
            BackgroundTransparency = 1, BackgroundColor3 = U.white, Name = "face" })
        corner(face, 8)
        local ic = U.icon(b, icon, size or 17, "SubText", { AnchorPoint = U.mid, Position = UDim2.fromScale(0.5, 0.5), ZIndex = 2 })
        if not U.mobile then
            maid:Give(b.MouseEnter:Connect(function() if not (b == U.stopBtn and U.stopArmed) then face.BackgroundTransparency = 0.92 end end))
            maid:Give(b.MouseLeave:Connect(function() if not (b == U.stopBtn and U.stopArmed) then face.BackgroundTransparency = 1 end end))
        end
        return b, ic
    end
    -- search turns into the close button while the search field is open
    U.searchBtn, U.searchIcon = U.toolButton("search", 1)
    U.stopBtn, U.stopIcon = U.toolButton("stop", 2, 20)
    U.paint(U.stopIcon, "ImageColor3", "Bad")
    U.minBtn = U.toolButton("minus", 3)
    -- STOP lights up while it waits for its second tap
    function U.armStop(on)
        U.stopArmed = on and os.clock() or nil
        U.stopBtn.face.BackgroundColor3 = on and Theme.Bad or U.white
        U.stopBtn.face.BackgroundTransparency = on and 0 or 1
        U.stopIcon.ImageColor3 = on and U.white or Theme.Bad
    end
    -- sidebar: categories of tabs in a scrolling column; everything in it is placed by U.sideLayout
    U.side = new("ScrollingFrame", { Parent = main, BorderSizePixel = 0, BackgroundTransparency = 1, ScrollBarThickness = 0, CanvasSize = UDim2.new(),
        ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 3 })
    U.paint(U.side, "BackgroundColor3", "Panel")
    -- the light behind the open tab slides from tab to tab
    U.sideHl = new("Frame", { Parent = U.side, BorderSizePixel = 0, BackgroundColor3 = U.white, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 0, U.S.tab), ZIndex = 0, Visible = false })
    corner(U.sideHl, 10)
    do
        local g = new("UIGradient", { Parent = U.sideHl, Transparency = NumberSequence.new({ U.NSK(0, 0.68), U.NSK(1, 0.93) }) })
        U.paintFn(g, function() g.Color = U.grad("Accent", "Accent2") end)
        local bar = new("Frame", { Parent = U.sideHl, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(3, 16) })
        U.paint(bar, "BackgroundColor3", "Accent")
        corner(bar, 2)
    end
    U.content = new("Frame", { Parent = main, BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 3 })
    -- the page and the tab list fade out at their lower edge instead of being cut off
    function U.fadeOut(side, dark)
        local f = new("Frame", { Parent = main, BorderSizePixel = 0, AnchorPoint = Vector2.new(side, 1), Position = UDim2.fromScale(side, 1), Size = UDim2.fromOffset(100, 40), ZIndex = 4 })
        corner(f, U.R)
        U.paintFn(f, function() f.BackgroundColor3 = Theme.Bg:Lerp(U.black, dark) end)
        new("UIGradient", { Parent = f, Rotation = 90, Transparency = NumberSequence.new({ U.NSK(0, 1), U.NSK(0.35, 0.9), U.NSK(1, 0.08) }) })
        return f
    end
    U.fade, U.sideFade = U.fadeOut(1, 0.3), U.fadeOut(0, 0.5)

    -- grip to resize the window (bottom right corner)
    U.grip = new("TextButton", {
        Parent = main, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -2, 1, -2), Size = UDim2.fromOffset(26, 26),
        BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 5,
    })
    for _, p in ipairs({ { 0, 0 }, { -5, 0 }, { 0, -5 } }) do
        local d = new("Frame", { Parent = U.grip, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, p[1] - 5, 1, p[2] - 5),
            Size = UDim2.fromOffset(2, 2), BackgroundTransparency = 0.45, ZIndex = 5 })
        U.paint(d, "BackgroundColor3", "SubText")
        corner(d, 1)
    end

    -- popup layer over the whole window (dropdown lists); it catches every tap while open
    U.overlay = new("TextButton", {
        Parent = main, Size = UDim2.fromScale(1, 1), BackgroundColor3 = U.black, BackgroundTransparency = 1, Text = "",
        AutoButtonColor = false, Visible = false, ZIndex = 50,
    })
    corner(U.overlay, U.R)

    -- ------------------------------------------------------------------------
    -- Layout
    -- ------------------------------------------------------------------------
    function U.styleTab(t)
        local on = U.current == t
        t.icon.ImageColor3 = on and Theme.Accent or Theme.SubText
        t.icon.Position = U.mini and UDim2.fromScale(0.5, 0.5) or UDim2.new(0, 20, 0.5, 0)
        t.lbl.TextColor3 = on and Theme.Text or Theme.SubText
        t.lbl.Font = on and Enum.Font.GothamBold or Enum.Font.GothamMedium
        t.lbl.Visible = not U.mini
        t.dot.Position = U.mini and UDim2.new(1, -9, 0, 9) or UDim2.new(1, -12, 0.5, 0)
        t.dot.BackgroundColor3 = Theme.Good
    end
    -- places the category names and tab buttons, and remembers where each tab is for the sliding light
    function U.sideLayout()
        table.sort(U.cats, function(a, b) return a.idx < b.idx end)
        local y = 4
        for i, c in ipairs(U.cats) do
            c.label.Visible, c.line.Visible = not U.mini, U.mini and i > 1
            if not U.mini then
                c.label.Position = UDim2.fromOffset(18, y + (i > 1 and 9 or 1))
                y = y + (i > 1 and 28 or 20)
            elseif i > 1 then
                c.line.Position = UDim2.fromOffset(18, y + 5)
                y = y + 11
            end
            table.sort(c.tabs, function(x, z) return x.idx < z.idx end)
            for _, t in ipairs(c.tabs) do
                t.y = y
                t.btn.Position = UDim2.fromOffset(8, y)
                y = y + U.S.tab + 2
            end
        end
        U.side.CanvasSize = UDim2.fromOffset(0, y + 14)
        U.moveLight(false)
    end
    function U.moveLight(animate)
        if U.lightTween then U.lightTween:Cancel() end
        local t = U.current
        U.sideHl.Visible = t ~= nil and t.y ~= nil
        if not U.sideHl.Visible then return end
        local goal = UDim2.fromOffset(8, t.y)
        if animate and main.Visible then
            U.lightTween = TweenService:Create(U.sideHl, TweenInfo.new(0.26, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = goal })
            U.lightTween:Play()
        else
            U.sideHl.Position = goal
        end
    end
    -- scrolls until obj sits `top` (window units) below the upper edge of the frame. It looks where obj really is and
    -- corrects for a few frames: a page that was opened just now may not be laid out yet, and whether CanvasPosition
    -- counts scaled or unscaled pixels under a UIScale is not documented
    U.scrolls = {}
    function U.scrollTo(sf, obj, top)
        local token = {}
        U.scrolls[sf] = token -- a newer call for the same frame takes over
        task.spawn(function()
            for i = 1, 6 do
                if U.scrolls[sf] ~= token or not (obj.Parent and sf.Parent and main.Visible) then return end
                local s, y = math.max(U.scale.Scale, 0.01), sf.CanvasPosition.Y
                local gap = obj.AbsolutePosition.Y - sf.AbsolutePosition.Y - top * s
                local there = math.abs(gap) < 2
                if not there then sf.CanvasPosition = Vector2.new(0, math.max(0, y + gap / s)) end
                task.wait()
                if i > 1 and (there or math.abs(sf.CanvasPosition.Y - y) < 1) then return end -- in place, or the list ends here
            end
        end)
    end
    -- brings the open tab's button into view when the tab was opened from somewhere else (search, a feature, start-up)
    function U.showTab(t)
        task.spawn(function()
            task.wait() -- a window that was shown just now is laid out a frame later
            if U.current ~= t or not (t.y and main.Visible) then return end
            local s = math.max(U.scale.Scale, 0.01)
            local y, view = (t.btn.AbsolutePosition.Y - U.side.AbsolutePosition.Y) / s, main.Size.Y.Offset - U.HEAD - 20
            if y >= 0 and y + U.S.tab <= view then return end
            U.scrollTo(U.side, t.btn, math.floor((view - U.S.tab) / 2))
        end)
    end
    function U.titleShown(on)
        U.pageTitle.Visible, U.pageChip.Visible, U.pageSub.Visible = on, on and not U.narrow, on and not U.narrow
    end
    -- controls that size themselves to the page's width: done for the open tab, for the others when they are opened.
    -- t.live are the texts that change while the tab is open; they give room they no longer need back here
    function U.fitTab(t, opened)
        local key = U.pageW .. "/" .. U.scale.Scale
        local new = t.fitted ~= key
        t.fitted = key
        if new then
            for _, fn in ipairs(t.fits) do fn() end
        end
        if new or opened then
            for _, fn in ipairs(t.live) do fn() end
        end
    end
    function U.relayout()
        local w = main.Size.X.Offset
        U.mini = U.prefs.mini == true or w < 520
        local sw = U.mini and 58 or 164
        local cy = math.floor(U.HEAD / 2)
        U.sw, U.pageW = sw, w - sw - 5
        local cut = clampNum(sw / math.max(w, 1), 0.01, 0.98)
        U.shadeGrad.Transparency = NumberSequence.new({ U.NSK(0, 0.7), U.NSK(cut, 0.7), U.NSK(cut + 0.0005, 1), U.NSK(1, 1) })
        U.divV.Position, U.divV.Size = UDim2.fromOffset(sw, 0), UDim2.new(0, 1, 1, 0)
        U.headLine.Position, U.headLine.Size = UDim2.fromOffset(sw + 1, U.HEAD), UDim2.new(1, -(sw + 1), 0, 1)

        header.Size = UDim2.new(1, 0, 0, U.HEAD)
        U.logo.Position = UDim2.fromOffset(U.mini and math.floor(sw / 2) or 30, cy)
        U.logoGlow.Position = U.logo.Position
        U.title.Visible, U.status.Visible = not U.mini, not U.mini
        U.title.Position = UDim2.fromOffset(57, cy - 18)
        U.status.Position, U.status.Size = UDim2.fromOffset(57, cy), UDim2.fromOffset(sw - 60, 18)
        U.showStatus()

        U.tools.Position = UDim2.new(1, -12, 0, cy)
        local right = 12 + 3 * U.S.btn + 6 + 12
        -- a very narrow window has no room for the icon and the description beside the title
        U.narrow = U.pageW < 330
        local tx = sw + (U.narrow and 14 or 57)
        U.pageChip.Position = UDim2.fromOffset(sw + 15, cy)
        U.pageTitle.Position, U.pageTitle.Size = UDim2.fromOffset(tx, cy - (U.narrow and 13 or 21)), UDim2.new(1, -(tx + right), 0, 26)
        U.pageSub.Position, U.pageSub.Size = UDim2.fromOffset(tx, cy + 1), UDim2.new(1, -(tx + right), 0, 18)
        U.titleShown(not U.searching)
        U.searchBar.Position, U.searchBar.Size = UDim2.fromOffset(sw + 13, cy), UDim2.new(1, -(sw + 13 + right - 4), 0, U.S.btn)

        U.side.Position, U.side.Size = UDim2.fromOffset(0, U.HEAD), UDim2.new(0, sw, 1, -(U.HEAD + 1))
        U.content.Position, U.content.Size = UDim2.fromOffset(sw + 1, U.HEAD + 1), UDim2.new(1, -(sw + 5), 1, -(U.HEAD + 2))
        U.fade.Size = UDim2.new(1, -(sw + 1), 0, 40)
        U.sideFade.Size = UDim2.fromOffset(sw, 40)
        for _, t in ipairs(U.tabs) do U.styleTab(t) end
        U.sideLayout()
        if U.current then U.fitTab(U.current) end
    end
    function U.onViewport(v)
        if not v or v.X < 1 or v.Y < 1 then return end
        U.vp, U.auto = v, U.autoScale(v)
        local s = U.auto * U.userScale
        U.scale.Scale, U.ballScale.Scale, U.toastScale.Scale = s, U.auto, U.auto
        local bx, by, bs = U.ballRect(v)
        U.ball.Position = UDim2.fromOffset(clampNum(bx, 4, math.max(4, v.X - bs - 4)), clampNum(by, 4, math.max(4, v.Y - bs - 4)))
        local w, h, x, y = U.fit(v, s)
        if U.userSized then
            w = math.floor(clampNum(main.Size.X.Offset, 300, math.max(300, (v.X - 8) / s)))
            h = math.floor(clampNum(main.Size.Y.Offset, 200, math.max(200, (v.Y - 8) / s)))
        end
        if U.placed or U.userSized then x, y = main.Position.X.Offset, main.Position.Y.Offset end
        main.Size = UDim2.fromOffset(w, h)
        main.Position = UDim2.fromOffset(clampNum(x, 4, math.max(4, v.X - w * s - 4)), clampNum(y, 4, math.max(4, v.Y - h * s - 4)))
        if U.SP then U.SP.layout() end
        U.relayout()
        if U.ballCheck then U.ballCheck() end
    end

    -- dragging: only the finger (or mouse button) that started it moves the target
    function U.draggable(handle, onMove, onClick, onDone)
        local drag
        maid:Give(handle.InputBegan:Connect(function(input)
            local ty = input.UserInputType
            if drag or (ty ~= Enum.UserInputType.MouseButton1 and ty ~= Enum.UserInputType.Touch) then return end
            drag = { input = input, start = input.Position, moved = 0 }
            if onMove then onMove(nil, drag) end
            local conn
            conn = input.Changed:Connect(function()
                local st = input.UserInputState
                if st ~= Enum.UserInputState.End and st ~= Enum.UserInputState.Cancel then return end
                conn:Disconnect()
                local d = drag
                drag = nil
                if not d then return end
                if d.moved < 6 and st == Enum.UserInputState.End and onClick then onClick() end
                if d.moved >= 6 and onDone then onDone() end
            end)
        end))
        maid:Give(UserInputService.InputChanged:Connect(function(input)
            local d = drag
            if not d then return end
            local mine = (input.UserInputType == Enum.UserInputType.Touch and input == d.input)
                or (input.UserInputType == Enum.UserInputType.MouseMovement and d.input.UserInputType == Enum.UserInputType.MouseButton1)
            if not mine then return end
            local delta = input.Position - d.start
            d.moved = math.max(d.moved, delta.Magnitude)
            if d.moved >= 6 then onMove(delta, d) end
        end))
    end
    U.draggable(header, function(delta, d)
        if not delta then
            d.pos = main.Position
            return
        end
        local scr, s = gui.AbsoluteSize, U.scale.Scale
        local w, h = main.Size.X.Offset * s, main.Size.Y.Offset * s
        main.Position = UDim2.fromOffset(clampNum(d.pos.X.Offset + delta.X, 4, math.max(scr.X - w - 4, 4)), clampNum(d.pos.Y.Offset + delta.Y, 4, math.max(scr.Y - h - 4, 4)))
    end, nil, function()
        U.placed = true
        U.prefs.pos = { main.Position.X.Offset, main.Position.Y.Offset }
        U.savePrefs()
        U.ballCheck()
    end)
    U.draggable(U.grip, function(delta, d)
        if not delta then
            d.size = main.Size
            return
        end
        local s, v = U.scale.Scale, U.vp
        local w = clampNum(d.size.X.Offset + delta.X / s, 300, math.max(300, (v.X - main.Position.X.Offset) / s - 4))
        local h = clampNum(d.size.Y.Offset + delta.Y / s, 200, math.max(200, (v.Y - main.Position.Y.Offset) / s - 4))
        main.Size = UDim2.fromOffset(math.floor(w), math.floor(h))
        U.relayout()
    end, nil, function()
        U.userSized = true
        U.prefs.size = { main.Size.X.Offset, main.Size.Y.Offset }
        U.savePrefs()
        U.ballCheck()
    end)

    -- floating ball: the loading screen's logo. Tap shows or hides the window, drag moves it; while a farm runs its
    -- ring turns and the green dot is on
    do
        local bx, by = U.ballRect(U.vp)
        local bs = U.BALL
        U.ball = new("TextButton", {
            Parent = gui, Size = UDim2.fromOffset(bs, bs), Position = UDim2.fromOffset(bx, by), Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Visible = false, ZIndex = 4,
        })
        U.ballScale = new("UIScale", { Parent = U.ball, Scale = U.auto })
        U.glow(U.ball, bs * 1.55, U.black, 0.25, { Position = UDim2.new(0.5, 0, 0.5, 4) })
        U.ballGlow = U.glow(U.ball, bs * 2.1, "Accent", 0.35, { Visible = false })
        U.ballText = U.orb(new("Frame", { Parent = U.ball, Size = UDim2.fromScale(1, 1) }), 22)
        U.ballRing, U.ballRingFrame = U.ring(U.ball, bs + 9, 2)
        U.ballRingFrame.Visible = false
        U.badge = new("Frame", { Parent = U.ball, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 1, 0, -1), Size = UDim2.fromOffset(13, 13), Visible = false, ZIndex = 3 })
        U.paint(U.badge, "BackgroundColor3", "Good")
        corner(U.badge, 7)
        local bst = new("UIStroke", { Parent = U.badge, Thickness = 2 })
        U.paint(bst, "Color", "Bg")
        U.draggable(U.ball, function(delta, d)
            if not delta then
                d.pos = U.ball.Position
                return
            end
            local scr, size = gui.AbsoluteSize, bs * U.auto
            U.ball.Position = UDim2.fromOffset(clampNum(d.pos.X.Offset + delta.X, 4, math.max(scr.X - size - 4, 4)), clampNum(d.pos.Y.Offset + delta.Y, 4, math.max(scr.Y - size - 4, 4)))
        end, function() win.ToggleVisible() end, function()
            U.prefs.ball = { U.ball.Position.X.Offset, U.ball.Position.Y.Offset }
            U.savePrefs()
            U.ballCheck()
        end)
    end

    -- true while the open window (or the loading card in its place) reaches into the strip between y1 and y2: what the
    -- hub shows at the top of the screen steps aside then. Only a phone's window goes up there.
    function U.covers(y1, y2)
        local y = main.Position.Y.Offset
        return (main.Visible or U.SP ~= nil) and y < y2 and y + main.Size.Y.Offset * U.scale.Scale > y1
    end

    -- toasts never cover the window's header: beside the window when there is room, otherwise under its header
    function U.placeToasts()
        if not U.toastHolder then return end
        local v, k = U.vp, U.auto
        local top = U.topInset() + 8
        local w = math.min(310 * k, v.X - 24)
        if main.Visible then
            local s = U.scale.Scale
            local ax, ay = main.Position.X.Offset, main.Position.Y.Offset
            local aw = main.Size.X.Offset * s
            local free = v.X - (ax + aw) - 20
            if free >= 230 * k then
                w = math.min(w, free)
            elseif ax + aw > v.X - 12 - w and ay < top + 300 then
                top = math.max(top, math.floor(ay + U.HEAD * s + 8))
            end
        end
        w = math.floor(w / k)
        if U.toastWidth ~= w then
            U.toastWidth = w
            for _, t in ipairs(U.toasts) do t.fit() end
        end
        local room = math.floor(math.max(120, math.min(520, (v.Y - top - 12) / k)))
        U.toastHolder.Size = UDim2.fromOffset(w, room)
        U.toastHolder.Position = UDim2.new(1, -12, 0, top)
        -- about 84 px per toast: on a short phone screen fewer fit before the stack would run off the bottom
        U.maxToasts = math.max(1, math.min(4, math.floor((room + 8) / 84)))
    end
    -- runs whenever the window or the ball moves, resizes, shows or hides. The ball always stays visible once the
    -- hub is up: on a phone the window is placed beside it, and if one is moved over the other the ball stays on top.
    function U.ballCheck()
        U.placeToasts()
        -- held while the loading screen's logo is flying into the ball's place
        if U.ballReady and not U.ballHeld then U.ball.Visible = true end
    end
    function win.SetVisible(v)
        U.ballReady = true
        if v and not main.Visible then
            main.Visible = true
            -- the loading card turns into the window in place; opened from the ball it slides up a little
            if not U.SP then
                -- hidden and shown again before it arrived: it still goes to the same place
                local to = { place = U.openTo and U.openTo.place or main.Position }
                U.openTo = to
                main.Position = to.place + UDim2.fromOffset(0, 12)
                tween(main, 0.18, { Position = to.place })
                task.delay(0.2, function() if U.openTo == to then U.openTo = nil end end)
            end
            if U.current then
                task.defer(U.showTab, U.current)
                if win.onTab then task.defer(win.onTab, U.current.name) end
            end
        elseif not v then
            U.closePop()
            if U.searching then U.closeSearch() end
            main.Visible = false
        end
        U.ballCheck()
    end
    function win.ToggleVisible() win.SetVisible(not main.Visible) end
    maid:Give(UserInputService.InputBegan:Connect(function(input, processed)
        if not processed and input.KeyCode == Enum.KeyCode.RightShift then win.ToggleVisible() end
    end))
    -- the line under the brand: sea and level, or level and how many features run
    function U.showStatus()
        local n, t = U.runCount or 0, U.statusText or ""
        if n > 0 then t = (U.statusShort or t) .. '  •  <font color="' .. U.hex(Theme.Good) .. '">' .. n .. " on</font>" end
        if U.status.Text ~= t then U.status.Text = t end
    end
    function win.SetStatus(t, short)
        U.statusText, U.statusShort = tostring(t), short
        U.showStatus()
    end
    -- ------------------------------------------------------------------------
    -- Toasts: newest at the bottom of a stack of at most four, the same message again only counts up. They never take
    -- a tap: a finger on a toast reaches the control or the game under it.
    -- ------------------------------------------------------------------------
    U.toastHolder = new("Frame", { Parent = gui, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(300, 500), ZIndex = 5 })
    U.toastScale = new("UIScale", { Parent = U.toastHolder, Scale = U.auto })
    new("UIListLayout", { Parent = U.toastHolder, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Right })
    U.toastWidth = 300
    U.placeToasts()
    U.kinds = { ok = { "Good", "check" }, err = { "Bad", "x" }, warn = { "Warn", "warn" }, info = { "Text", "info" } }
    function U.dropToast(t)
        for i, o in ipairs(U.toasts) do
            if o == t then
                table.remove(U.toasts, i)
                break
            end
        end
        if t.off then pcall(t.off) end
        pcall(function() t.frame:Destroy() end)
    end
    function U.toastTimer(t)
        if t.barTween then t.barTween:Cancel() end
        -- the bar keeps its size; moving the gradient's cut changes only how it is drawn, so no layout pass runs per frame
        t.barGrad.Offset = Vector2.new(0.5, 0)
        t.barTween = TweenService:Create(t.barGrad, TweenInfo.new(t.life, Enum.EasingStyle.Linear), { Offset = Vector2.new(-0.5, 0) })
        t.barTween:Play()
        t.untilT = os.clock() + t.life
        local function check()
            if not t.frame.Parent then return end
            local left = t.untilT - os.clock()
            if left > 0.05 then task.delay(left, check) else U.dropToast(t) end
        end
        task.delay(t.life, check)
    end
    function win.Notify(title, text, kind)
        title, text = tostring(title), tostring(text)
        for _, t in ipairs(U.toasts) do
            if t.title == title and t.text == text and t.frame.Parent then
                t.count = t.count + 1
                t.countLbl.Text = "×" .. t.count
                t.countLbl.Visible = true
                U.toastTimer(t)
                return
            end
        end
        while #U.toasts >= (U.maxToasts or 4) do U.dropToast(U.toasts[1]) end
        U.toastN = U.toastN + 1
        local k = U.kinds[kind] or U.kinds.info
        local color = Theme[k[1]]
        local t = { title = title, text = text, count = 1, life = (kind == "err" and 6) or (kind == "warn" and 5) or 4 }
        t.frame = new("Frame", { Parent = U.toastHolder, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), LayoutOrder = U.toastN })
        local box = new("Frame", { Parent = t.frame, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(30, 0) })
        local card = new("Frame", { Parent = box, BorderSizePixel = 0, BackgroundColor3 = Theme.Bg, BackgroundTransparency = 0.04, Size = UDim2.fromScale(1, 1) })
        corner(card, 14)
        -- the edge glows in the toast's colour on the icon's side and fades out to the right
        local st = new("UIStroke", { Parent = card, Color = color, Thickness = 1.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
        new("UIGradient", { Parent = st, Rotation = 20, Transparency = NumberSequence.new({ U.NSK(0, 0.15), U.NSK(0.55, 0.8), U.NSK(1, 0.7) }) })
        new("TextLabel", { Parent = card, BackgroundTransparency = 1, Position = UDim2.fromOffset(50, 9), Size = UDim2.new(1, -98, 0, 21), Text = title, Font = Enum.Font.GothamBold,
            TextSize = 16, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
        t.countLbl = new("TextLabel", { Parent = card, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 9), Size = UDim2.fromOffset(32, 20),
            Text = "", Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Right, Visible = false })
        new("TextLabel", { Parent = card, BackgroundTransparency = 1, Position = UDim2.fromOffset(50, 31), Size = UDim2.new(1, -64, 1, -44), Text = text, Font = Enum.Font.GothamMedium,
            TextSize = U.S.small, TextColor3 = Theme.SubText, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
        -- the card is as high as its text needs in the width toasts have right now
        function t.fit()
            t.frame.Size = UDim2.new(1, 0, 0, 49 + U.lines(text, U.S.small, Enum.Font.GothamMedium, U.toastWidth - 64) * U.S.small)
        end
        t.fit()
        t.bar = new("Frame", { Parent = card, BorderSizePixel = 0, BackgroundColor3 = color, BackgroundTransparency = 0.25, AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.new(0, 50, 1, -9), Size = UDim2.new(1, -64, 0, 2) })
        corner(t.bar, 1)
        t.barGrad = new("UIGradient", { Parent = t.bar, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0),
            NumberSequenceKeypoint.new(0.501, 1), NumberSequenceKeypoint.new(1, 1) }) })
        -- the icon sits in a filled circle, like a finished step on the loading screen
        U.glow(box, 64, color, 0.68, { Position = UDim2.fromOffset(26, 24), ZIndex = 1 })
        local disc = new("Frame", { Parent = box, BorderSizePixel = 0, Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = color, ZIndex = 2 })
        corner(disc, 12)
        U.icon(disc, k[2], 14, Theme.Bg, { AnchorPoint = U.mid, Position = UDim2.fromScale(0.5, 0.5) })
        U.toasts[#U.toasts + 1] = t
        TweenService:Create(box, TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 0) }):Play()
        U.toastTimer(t)
    end

    -- ------------------------------------------------------------------------
    -- Popup list (dropdowns)
    -- ------------------------------------------------------------------------
    function U.closePop()
        for _, off in ipairs(U.popConns) do pcall(off) end
        U.popConns = {}
        if U.popSearch then pcall(function() U.popSearch:Disconnect() end) U.popSearch = nil end
        if U.pop then pcall(function() U.pop.holder:Destroy() end) U.pop = nil end
        U.overlay.Visible = false
    end
    maid:Give(tapSignal(U.overlay, nil):Connect(function() U.closePop() end))
    -- the panel of a pop-up over the dimmed window, as large as asked for or as fits: title, a line under it, close button
    function U.popPanel(title, sub, w, h)
        U.closePop()
        local o = U.overlay
        o.BackgroundTransparency = 1
        o.Visible = true
        tween(o, 0.15, { BackgroundTransparency = 0.38 })
        w = math.floor(math.min(w, main.Size.X.Offset - 32))
        h = math.floor(math.min(h, main.Size.Y.Offset - 20))
        -- it slides in like a page; growing would move the lists inside it while they scroll to their place
        local holder = new("Frame", { Parent = o, BackgroundTransparency = 1, AnchorPoint = U.mid, Position = UDim2.new(0.5, 0, 0.5, 12), Size = UDim2.fromOffset(w, h) })
        TweenService:Create(holder, TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
        U.shadow(holder, 1.2, 8, 0.3)
        local panel = new("TextButton", { Parent = holder, AutoButtonColor = false, Text = "", BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Panel, Name = "Popup" })
        corner(panel, 16)
        new("UIGradient", { Parent = panel, Rotation = 90, Color = ColorSequence.new(U.white, rgb(190, 184, 194)) })
        U.edge(panel, 1.3, true)
        U.topLight(panel)
        new("TextLabel", { Parent = panel, BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 7), Size = UDim2.new(1, -72, 0, 24), Text = title,
            Font = Enum.Font.GothamBlack, TextSize = 18, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
        new("TextLabel", { Parent = panel, BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 28), Size = UDim2.new(1, -72, 0, 18), Text = sub,
            Font = Enum.Font.GothamMedium, TextSize = U.S.tiny, TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Left })
        local close = new("TextButton", { Parent = panel, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -11, 0, 11), Size = UDim2.fromOffset(32, 32),
            Text = "", BackgroundColor3 = Theme.ElementHover, BackgroundTransparency = 0.5, AutoButtonColor = false, Name = "Close" })
        corner(close, 10)
        U.icon(close, "x", 16, Theme.SubText, { AnchorPoint = U.mid, Position = UDim2.fromScale(0.5, 0.5) })
        U.popConns[#U.popConns + 1] = tapSignal(close, nil):Connect(function() U.closePop() end)
        return holder, panel, close
    end
    -- the whole log, newest line at the bottom; it keeps growing while it is open and follows the end until you scroll up
    function U.openLog(rich, plain)
        local holder, panel = U.popPanel("Log", "Newest line at the bottom", 600, 380)
        local well = new("Frame", { Parent = panel, BorderSizePixel = 0, BackgroundColor3 = Theme.Bg, BackgroundTransparency = 0.35, Position = UDim2.fromOffset(12, 52), Size = UDim2.new(1, -24, 1, -64) })
        corner(well, 10)
        local box = new("ScrollingFrame", { Parent = well, BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(4, 6), Size = UDim2.new(1, -8, 1, -12),
            ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.Accent, ScrollBarImageTransparency = 0.4, CanvasSize = UDim2.new(),
            ScrollingDirection = Enum.ScrollingDirection.Y, Name = "Lines" })
        local l = new("TextLabel", { Parent = box, BackgroundTransparency = 1, Position = UDim2.fromOffset(6, 0), Font = Enum.Font.Code, TextSize = 14, TextColor3 = Theme.SubText,
            TextWrapped = true, RichText = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
        local settling = false
        local function atEnd()
            return l.AbsolutePosition.Y + l.AbsoluteSize.Y <= box.AbsolutePosition.Y + box.AbsoluteSize.Y + 24 * U.scale.Scale
        end
        local function toEnd()
            if box.Parent then box.CanvasPosition = Vector2.new(0, 1e6) end -- kept in range by the engine
        end
        local function fill(richText, plainText)
            local follow = settling or atEnd()
            local h = U.lines(plainText, 14, l.Font, holder.Size.X.Offset - 48) * 14 + 8
            l.Text, l.Size, box.CanvasSize = richText, UDim2.new(1, -16, 0, h), UDim2.fromOffset(0, h)
            if not follow then return end
            settling = true
            toEnd()
            task.delay(0.05, function() -- again when the new length is laid out
                settling = false
                toEnd()
            end)
        end
        fill(rich, plain)
        U.pop = { holder = holder, panel = panel, spec = {}, log = fill, box = box }
    end
    function U.openPick(spec)
        local n = #spec.opts
        local rowH = 40
        local searchH = n > 10 and 42 or 0
        local listH = math.max(math.min(n, 7) * (rowH + 2) + 4, 48)
        local holder, panel, close = U.popPanel(spec.title, n .. (n == 1 and " option" or " options"), 380, 54 + searchH + listH + 10)
        local search
        if searchH > 0 then
            search = new("TextBox", { Parent = panel, BorderSizePixel = 0, Position = UDim2.fromOffset(12, 52), Size = UDim2.new(1, -24, 0, 34), Text = "",
                PlaceholderText = "Search " .. n .. " options…", PlaceholderColor3 = Theme.SubText, TextColor3 = Theme.Text, BackgroundColor3 = Theme.Bg, BackgroundTransparency = 0.25,
                Font = Enum.Font.GothamMedium, TextSize = 15, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, Name = "Search" })
            corner(search, 10)
            new("UIPadding", { Parent = search, PaddingLeft = UDim.new(0, 36), PaddingRight = UDim.new(0, 10) })
            U.icon(panel, "search", 15, Theme.SubText, { Position = UDim2.fromOffset(23, 61), ZIndex = 2 })
        end
        local list = new("ScrollingFrame", { Parent = panel, BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(8, 52 + searchH),
            Size = UDim2.new(1, -16, 1, -(60 + searchH)), ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.Accent, ScrollBarImageTransparency = 0.4, CanvasSize = UDim2.new(),
            ScrollingDirection = Enum.ScrollingDirection.Y, Name = "List" })
        new("UIListLayout", { Parent = list, Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder })
        new("UIPadding", { Parent = list, PaddingRight = UDim.new(0, 5), PaddingLeft = UDim.new(0, 3), PaddingTop = UDim.new(0, 1) })
        local chosen
        local function fill(filter)
            for _, off in ipairs(U.popConns) do pcall(off) end
            U.popConns = { tapSignal(close, nil):Connect(function() U.closePop() end) }
            for _, c in ipairs(list:GetChildren()) do
                if c:IsA("GuiObject") then c:Destroy() end
            end
            local shown = 0
            for i, opt in ipairs(spec.opts) do
                local s = tostring(opt)
                if not filter or filter == "" or string.find(string.lower(s), filter, 1, true) then
                    shown = shown + 1
                    local sel = opt == spec.selected
                    local b = new("TextButton", { Parent = list, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, rowH), Text = "", AutoButtonColor = false, LayoutOrder = i,
                        BackgroundColor3 = sel and Theme.Accent or U.white, BackgroundTransparency = sel and 0.8 or 1, Name = "Option" })
                    if sel then chosen = b end
                    corner(b, 10)
                    new("TextLabel", { Parent = b, BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -44, 1, 0), Text = s,
                        Font = sel and Enum.Font.GothamBold or Enum.Font.GothamMedium, TextSize = 16, TextColor3 = sel and Theme.Text or Theme.SubText,
                        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
                    if sel then U.icon(b, "check", 16, Theme.Accent, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0) }) end
                    if not U.mobile and not sel then
                        b.MouseEnter:Connect(function() b.BackgroundTransparency = 0.93 end)
                        b.MouseLeave:Connect(function() b.BackgroundTransparency = 1 end)
                    end
                    U.popConns[#U.popConns + 1] = tapSignal(b, list):Connect(function()
                        U.closePop()
                        spec.onPick(opt)
                    end)
                end
            end
            list.CanvasSize = UDim2.fromOffset(0, math.max(shown * (rowH + 2) + 2, 46))
            if shown == 0 then
                new("TextLabel", { Parent = list, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 44), Text = (n == 0 and "Nothing to pick yet" .. (spec.canRefresh and ": tap the refresh button next to the list" or "")) or "No match",
                    Font = Enum.Font.GothamMedium, TextSize = 15, TextColor3 = Theme.SubText, TextWrapped = true })
            end
        end
        fill(nil)
        if chosen then U.scrollTo(list, chosen, 2 * (rowH + 2)) end -- a long list opens at your choice
        if search then
            U.popSearch = search:GetPropertyChangedSignal("Text"):Connect(function() fill(string.lower(search.Text)) end)
        end
        U.pop = { holder = holder, panel = panel, spec = spec, fill = fill, search = search }
    end

    -- ------------------------------------------------------------------------
    -- Search over every control of every tab
    -- ------------------------------------------------------------------------
    U.searchBar = new("Frame", { Parent = header, Visible = false, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.new(1, -200, 0, U.S.btn), BackgroundTransparency = 0.2 })
    U.paint(U.searchBar, "BackgroundColor3", "Bg")
    corner(U.searchBar, 10)
    U.edge(U.searchBar, 1.2)
    U.icon(U.searchBar, "search", 15, "Accent", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 11, 0.5, 0) })
    U.searchBox = new("TextBox", { Parent = U.searchBar, BackgroundTransparency = 1, Position = UDim2.fromOffset(35, 0), Size = UDim2.new(1, -44, 1, 0), Text = "",
        PlaceholderText = "Search…", ClearTextOnFocus = false, Font = Enum.Font.GothamMedium, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, Name = "SearchBox" })
    U.paint(U.searchBox, "TextColor3", "Text")
    U.paint(U.searchBox, "PlaceholderColor3", "SubText")
    function U.newScroller(parent)
        local s = new("ScrollingFrame", {
            Parent = parent, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ScrollBarThickness = 3,
            CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarImageTransparency = 0.45,
        })
        U.paint(s, "ScrollBarImageColor3", "Accent")
        new("UIListLayout", { Parent = s, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
        new("UIPadding", { Parent = s, PaddingRight = UDim.new(0, 10), PaddingBottom = UDim.new(0, 26), PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 14) })
        return s
    end
    U.results = U.newScroller(U.content)
    U.results.Visible = false
    U.results.Name = "SearchResults"
    U.results.UIListLayout.Padding = UDim.new(0, 6)
    function U.clearResults()
        for _, off in ipairs(U.resConns) do pcall(off) end
        U.resConns = {}
        for _, c in ipairs(U.results:GetChildren()) do
            if c:IsA("GuiObject") then c:Destroy() end
        end
    end
    U.kindIcons = { toggle = "toggle", slider = "sliders", dropdown = "list", button = "tap", bigbutton = "zap", textbox = "type", section = "layers", tab = "dash" }
    function U.valueOf(e)
        local o = e.obj
        if not o then return nil end
        local ok, v = pcall(o.Get)
        if not ok then return nil end
        if e.kind == "toggle" then return v and "ON" or "OFF" end
        if e.kind == "slider" then return U.fmtNum(v) end
        if e.kind == "dropdown" then return v ~= nil and tostring(v) or "none" end
        return nil
    end
    function U.showResults(q)
        for _, o in ipairs(U.tabs) do o.page.Visible = false end
        U.results.Visible = true
        U.results.CanvasPosition = Vector2.new(0, 0)
        U.clearResults()
        q = string.lower(string.gsub(q or "", "^%s*(.-)%s*$", "%1"))
        local hits = {}
        if #q >= 1 then
            for _, t in ipairs(U.tabs) do
                if string.find(string.lower(t.name), q, 1, true) then hits[#hits + 1] = { kind = "tab", name = t.name, tab = t } end
            end
            for _, e in ipairs(U.index) do
                if #hits >= 60 then break end
                if string.find(string.lower(e.name), q, 1, true) then hits[#hits + 1] = e end
            end
        end
        local info = q == "" and "Type part of a name: every switch, slider, list and button of all tabs is searched."
            or (#hits == 0 and ("Nothing matches \"" .. q .. "\".") or (#hits .. (#hits >= 60 and "+" or "") .. " result" .. (#hits == 1 and "" or "s") .. ", tap one to jump there"))
        local ih = U.lines(info, U.S.small, Enum.Font.GothamMedium, U.pageW - 28) * U.S.small + 12
        U.results.CanvasSize = UDim2.fromOffset(0, 32 + ih + #hits * 58) -- padding, the line above, 52 px and a gap per result
        local il = new("TextLabel", { Parent = U.results, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, ih), Text = info,
            Font = Enum.Font.GothamMedium, TextSize = U.S.small, TextColor3 = Theme.SubText, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 0 })
        new("UIPadding", { Parent = il, PaddingLeft = UDim.new(0, 4) })
        for i, e in ipairs(hits) do
            local r = new("TextButton", { Parent = U.results, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 52), Text = "", AutoButtonColor = false,
                BackgroundColor3 = Theme.Panel, BackgroundTransparency = 0.25, LayoutOrder = i, Name = "Result" })
            corner(r, 12)
            new("UIStroke", { Parent = r, Color = Theme.Stroke, Thickness = 1, Transparency = 0.72, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
            local chip = new("Frame", { Parent = r, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(30, 30),
                BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.86 })
            corner(chip, 9)
            U.icon(chip, e.kind == "tab" and e.tab.meta[2] or U.kindIcons[e.kind] or "tap", 16, Theme.Accent, { AnchorPoint = U.mid, Position = UDim2.fromScale(0.5, 0.5) })
            local val = U.valueOf(e)
            local vw = val and math.min(math.ceil(U.textW(val, U.S.small, Enum.Font.GothamBold)) + 2, U.narrow and 90 or 160) or 16
            new("TextLabel", { Parent = r, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 50, 0.5, 2), Size = UDim2.new(1, -(vw + 72), 0, 20), Text = U.shown[e.name] or e.name,
                Font = Enum.Font.GothamMedium, TextSize = 16, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
            local path = e.kind == "tab" and ("Open the " .. e.name .. " tab") or (e.tab.name .. (e.sec and (" › " .. e.sec.name) or ""))
            new("TextLabel", { Parent = r, BackgroundTransparency = 1, Position = UDim2.new(0, 50, 0.5, 2), Size = UDim2.new(1, -(vw + 72), 0, 18), Text = path,
                Font = Enum.Font.GothamMedium, TextSize = U.S.tiny, TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
            if val then
                new("TextLabel", { Parent = r, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0), Size = UDim2.new(0, vw, 1, 0),
                    Text = val, Font = Enum.Font.GothamBold, TextSize = U.S.small, TextColor3 = (val == "ON" and Theme.Good) or (val == "OFF" and Theme.SubText) or Theme.Text,
                    TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd })
            else
                U.icon(r, "right", 15, Theme.SubText, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), ImageTransparency = 0.3 })
            end
            U.resConns[#U.resConns + 1] = tapSignal(r, U.results):Connect(function()
                if e.kind == "tab" then U.select(e.tab) else U.jump(e) end
            end)
        end
    end
    function U.openSearch()
        U.closePop()
        U.searching = true
        U.searchBar.Visible = true
        U.searchBox.PlaceholderText = "Search " .. #U.index .. " controls…"
        U.setIcon(U.searchIcon, "x")
        U.relayout()
        U.searchBox.Text = ""
        U.showResults("")
        pcall(function() U.searchBox:CaptureFocus() end)
    end
    function U.closeSearch()
        U.searching = false
        U.searchToken = nil
        U.searchBar.Visible = false
        U.setIcon(U.searchIcon, "search")
        U.results.Visible = false
        U.clearResults()
        if U.current then U.current.page.Visible = true end
        pcall(function() U.searchBox:ReleaseFocus() end)
        U.relayout()
    end
    maid:Give(U.searchBox:GetPropertyChangedSignal("Text"):Connect(function()
        if not U.searching then return end
        local token = {}
        U.searchToken = token
        task.delay(0.12, function()
            if U.searchToken == token and U.searching then U.showResults(U.searchBox.Text) end
        end)
    end))
    -- lights a control up for a second, so the eye finds it after a jump
    function U.flash(e)
        if not (e.row and e.row.Parent) then return end
        local h = U.hl(e.row)
        h.BackgroundColor3, h.BackgroundTransparency = Theme.Accent, 0.62
        task.delay(0.7, function()
            if h.Parent then tween(h, 0.6, { BackgroundTransparency = 1 }) end
        end)
    end
    function U.jump(e)
        U.closeSearch()
        U.select(e.tab)
        if e.sec and e.sec.collapsed then e.sec.set(false) end
        task.defer(function()
            task.wait()
            local page = e.tab.page
            if not (e.row.Parent and page.Parent) then return end
            U.scrollTo(page, e.row, 40)
            U.flash(e)
        end)
    end

    maid:Give(tapSignal(U.minBtn, nil):Connect(function() win.SetVisible(false) end))
    maid:Give(tapSignal(U.searchBtn, nil):Connect(function()
        if U.searching then U.closeSearch() else U.openSearch() end
    end))
    -- STOP needs two taps within 2.5 s, so a stray tap cannot end a long farm
    maid:Give(tapSignal(U.stopBtn, nil):Connect(function()
        if U.stopArmed and os.clock() - U.stopArmed < 2.5 then
            U.armStop(false)
            if X.panic then X.panic() end
            return
        end
        U.armStop(true)
        win.Notify("Stop everything?", "Tap the red stop button again within 2 seconds to switch every feature off.", "warn")
        task.delay(2.6, function()
            if U.stopArmed and os.clock() - U.stopArmed >= 2.5 then U.armStop(false) end
        end)
    end))

    -- ------------------------------------------------------------------------
    -- Loading screen: a short live system check on a card with the window's size and place. It is built when RunSplash
    -- starts; when it ends its logo flies into the BZ ball and the card turns into the window.
    -- steps: { label, doing, check } where check() returns "ok" | "warn" | "err" and a short detail.
    -- ------------------------------------------------------------------------
    U.splashTips = {
        "The magnifier searches every control of every tab.",
        "Tap the BZ ball to hide or show the hub. Drag it anywhere.",
        "Tap a slider's value to type an exact number.",
        "Misc has six colour themes and a size slider.",
        "Server Finder hops until it finds what you picked.",
        "Tap a section title to fold it away.",
        "Drag the dotted corner to resize the window.",
    }
    function U.buildSplash(list)
        local SP = { fx = {}, tw = {}, rows = {}, snow = {}, orbit = {}, conns = {}, gd = 0, pop = 0.94, fit = 1 }
        U.SP = SP
        local white, black, center = U.white, U.black, U.mid
        local CSK, NSK = U.CSK, U.NSK
        -- every part starts invisible and fades in to its own transparency after its group's delay (SP.gd)
        local function fx(inst, prop)
            SP.fx[#SP.fx + 1] = { inst, prop, inst[prop], SP.gd }
            inst[prop] = 1
            return inst
        end
        -- the same for a ready-made piece: panel, shadow, logo, drawn icon
        local function fxTree(root)
            local all = root:GetDescendants()
            all[#all + 1] = root
            for _, d in ipairs(all) do
                if d.Name == "ln" or (d.Parent and d.Parent.Name == "ln") then continue end -- follows its icon
                if d:IsA("UIStroke") then fx(d, "Transparency")
                elseif d:IsA("TextLabel") then fx(d, "TextTransparency")
                elseif d:IsA("ImageLabel") then fx(d, "ImageTransparency")
                elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then fx(d, "BackgroundTransparency") end
            end
            return root
        end
        local function round(inst)
            new("UICorner", { Parent = inst, CornerRadius = UDim.new(0.5, 0) })
            return inst
        end
        local function circle(parent, size, z, color, bt)
            return round(new("Frame", { Parent = parent, AnchorPoint = center, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size, size),
                BackgroundColor3 = color or white, BackgroundTransparency = bt or 0, BorderSizePixel = 0, ZIndex = z }))
        end
        local function label(parent, props)
            props.Parent = parent
            props.BackgroundTransparency = 1
            props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
            return fx(new("TextLabel", props), "TextTransparency")
        end
        -- icons made of frames: they are there even before the icon image has loaded
        local function drawn(parent, name, size, color, props)
            local ic = new("ImageLabel", { Parent = parent, BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size), ImageColor3 = color })
            for k, v in pairs(props or {}) do ic[k] = v end
            U.drawIcon(ic, name)
            return ic
        end
        -- a part that gets a new state must not be pulled back by an animation that is still running on it
        function SP.own(inst)
            for _, t in ipairs(SP.tw[inst] or {}) do t:Cancel() end
            SP.tw[inst] = nil
            return inst
        end
        function SP.to(inst, info, goal)
            SP.own(inst)
            local t = TweenService:Create(inst, info, goal)
            SP.tw[inst] = { t }
            t:Play()
        end

        -- backdrop: the game blurred and dimmed under a theme-tinted gradient, two slow colour glows and snow
        SP.backdrop = new("Frame", { Parent = gui, BackgroundColor3 = white, BackgroundTransparency = 0.2, BorderSizePixel = 0,
            Size = UDim2.fromScale(1, 1), ZIndex = 50 })
        new("UIGradient", { Parent = SP.backdrop, Rotation = 90,
            Color = ColorSequence.new({ CSK(0, Theme.Panel:Lerp(Theme.Bg, 0.35)), CSK(0.55, Theme.Bg), CSK(1, Theme.Bg:Lerp(black, 0.7)) }) })
        fx(SP.backdrop, "BackgroundTransparency")
        SP.blur = Instance.new("BlurEffect")
        SP.blur.Size = 0
        pcall(function() SP.blur.Parent = Lighting end)
        -- light of the two theme colours from opposite corners, slowly turning
        local tint = new("Frame", { Parent = SP.backdrop, BackgroundColor3 = white, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1) })
        SP.tintGrad = new("UIGradient", { Parent = tint, Rotation = 35, Color = ColorSequence.new(Theme.Accent, Theme.Accent2),
            Transparency = NumberSequence.new({ NSK(0, 0.8), NSK(0.42, 1), NSK(0.58, 1), NSK(1, 0.8) }) })
        fx(tint, "BackgroundTransparency")
        for i = 1, 36 do
            local depth = i % 3 + 1
            local s = depth * 1.5 + 1
            local f = fx(round(new("Frame", { Parent = SP.backdrop, BackgroundColor3 = white, BackgroundTransparency = 0.75 - depth * 0.17, BorderSizePixel = 0,
                Size = UDim2.fromOffset(s, s) })), "BackgroundTransparency")
            SP.snow[i] = { f = f, x = math.random(), y = math.random(), v = 0.02 + depth * 0.022 + math.random() * 0.015, sway = math.random() * 6.28, amp = 3 + depth * 3 }
        end

        -- the card is the window's own panel and shadow
        SP.holder = new("Frame", { Parent = SP.backdrop, BackgroundTransparency = 1, AnchorPoint = center, Size = UDim2.fromOffset(600, 340), ZIndex = 2 })
        SP.scale = new("UIScale", { Parent = SP.holder, Scale = 0.94 })
        fxTree(U.shadow(SP.holder, 1.6, 12, 0.35))
        SP.card, SP.borderGrad = U.panel(SP.holder)
        fxTree(SP.card)

        -- left column: logo, name, edition and progress
        SP.left = new("Frame", { Parent = SP.card, BackgroundTransparency = 1, Size = UDim2.fromOffset(252, 274), ZIndex = 2 })
        SP.gd = 0.08
        SP.emblem = new("Frame", { Parent = SP.left, BackgroundTransparency = 1, AnchorPoint = center, Position = UDim2.fromOffset(126, 78),
            Size = UDim2.fromOffset(112, 112) })
        SP.emScale = new("UIScale", { Parent = SP.emblem, Scale = 0.55 })
        -- the glow behind the logo; its holder breathes. Without images it is made of ten faint discs
        local glow = new("Frame", { Parent = SP.emblem, BackgroundTransparency = 1, AnchorPoint = center, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) })
        SP.glowScale = new("UIScale", { Parent = glow })
        if U.art.mode == "image" then
            fx(U.glow(glow, 236, Theme.Accent, 0.22), "ImageTransparency")
        else
            for j = 1, 10 do fx(circle(glow, 86 + j * 9, 1, Theme.Accent, 0.972), "BackgroundTransparency") end
        end
        local ring1 = circle(SP.emblem, 112, 2, white, 1)
        local r1 = new("UIStroke", { Parent = ring1, Thickness = 2.5, Color = white })
        SP.ring1g = new("UIGradient", { Parent = r1, Color = ColorSequence.new(Theme.Accent, Theme.Accent2),
            Transparency = NumberSequence.new({ NSK(0, 0), NSK(0.42, 0.1), NSK(0.62, 1), NSK(1, 1) }) })
        fx(r1, "Transparency")
        local ring2 = circle(SP.emblem, 98, 2, white, 1)
        local r2 = new("UIStroke", { Parent = ring2, Thickness = 1.5, Color = white })
        SP.ring2g = new("UIGradient", { Parent = r2, Color = ColorSequence.new(Theme.Accent2, white),
            Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.45, 1), NSK(0.75, 0.35), NSK(1, 0) }) })
        fx(r2, "Transparency")
        SP.core = new("Frame", { Parent = SP.emblem, AnchorPoint = center, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(84, 84), ZIndex = 3 })
        SP.mono = U.orb(SP.core, 36)
        SP.coreGrad = SP.core:FindFirstChildOfClass("UIGradient")
        fxTree(SP.core)
        for j, spec in ipairs({ { 6, "Accent", 63, 1.25 }, { 4, "Accent2", 63, 1.25 }, { 4, false, 50, -2.1 } }) do
            local d = fx(circle(SP.emblem, spec[1], 4, spec[2] and Theme[spec[2]] or white, 0), "BackgroundTransparency")
            SP.orbit[j] = { f = d, a = j * 2.094, r = spec[3], w = spec[4] }
        end
        SP.gd = 0.16
        SP.title = label(SP.left, { Position = UDim2.fromOffset(0, 146), Size = UDim2.new(1, 0, 0, 38), Text = "BRANDZ HUB", Font = Enum.Font.GothamBlack,
            TextSize = 34, TextColor3 = white, TextXAlignment = Enum.TextXAlignment.Center })
        SP.titleGrad = new("UIGradient", { Parent = SP.title, Color = ColorSequence.new({ CSK(0, Theme.Accent), CSK(0.5, white), CSK(1, Theme.Accent2) }) })
        SP.gd = 0.22
        label(SP.left, { Position = UDim2.fromOffset(0, 182), Size = UDim2.new(1, 0, 0, 18), Text = "BLOX FRUITS  ·  UPDATE 31", Font = Enum.Font.GothamBold,
            TextSize = 13, TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Center })
        local pills = new("Frame", { Parent = SP.left, BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 207), Size = UDim2.new(1, 0, 0, 22) })
        new("UIListLayout", { Parent = pills, FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
            VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
        for i, spec in ipairs({ { "v" .. VERSION, "Accent" }, { "Christmas edition", "Good", "pine" } }) do
            local color = Theme[spec[2]]
            local w = math.ceil(U.textW(spec[1], 13, Enum.Font.GothamBold)) + (spec[3] and 37 or 20) + 2
            local p = new("TextLabel", { Parent = pills, Size = UDim2.fromOffset(w, 22), BackgroundColor3 = color,
                BackgroundTransparency = 0.84, Text = spec[1], Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = color, LayoutOrder = i })
            corner(p, 11)
            new("UIPadding", { Parent = p, PaddingLeft = UDim.new(0, spec[3] and 27 or 10), PaddingRight = UDim.new(0, 10) })
            if spec[3] then fx(drawn(p, spec[3], 13, color, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -18, 0.5, 0) }), "ImageTransparency") end
            fx(fx(p, "BackgroundTransparency"), "TextTransparency")
            fx(new("UIStroke", { Parent = p, Color = color, Transparency = 0.6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }), "Transparency")
        end
        SP.gd = 0.3
        SP.avatar = round(new("ImageLabel", { Parent = SP.left, BackgroundColor3 = Theme.Element, BackgroundTransparency = 1, ImageTransparency = 1,
            Position = UDim2.fromOffset(0, 239), Size = UDim2.fromOffset(20, 20),
            Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(LocalPlayer.UserId) .. "&w=150&h=150" }))
        SP.status = label(SP.left, { Position = UDim2.fromOffset(0, 239), Size = UDim2.new(1, -46, 0, 20), Text = "", Font = Enum.Font.GothamBold, TextSize = 15,
            TextColor3 = Theme.Text, TextTruncate = Enum.TextTruncate.AtEnd })
        SP.pct = label(SP.left, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 239), Size = UDim2.fromOffset(46, 20), Text = "0%",
            Font = Enum.Font.GothamBlack, TextSize = 15, TextColor3 = Theme.Accent, TextXAlignment = Enum.TextXAlignment.Right })
        SP.barBg = new("Frame", { Parent = SP.left, BackgroundColor3 = Theme.Element, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 266), Size = UDim2.new(1, 0, 0, 6) })
        corner(SP.barBg, 3)
        fx(SP.barBg, "BackgroundTransparency")
        SP.barFill = new("Frame", { Parent = SP.barBg, BackgroundColor3 = white, BorderSizePixel = 0, Size = UDim2.new(0, 0, 1, 0), ClipsDescendants = true })
        corner(SP.barFill, 3)
        new("UIGradient", { Parent = SP.barFill, Color = ColorSequence.new(Theme.Accent, Theme.Accent2) })
        fx(SP.barFill, "BackgroundTransparency")
        SP.shine = new("Frame", { Parent = SP.barFill, BackgroundColor3 = white, BackgroundTransparency = 0.35, BorderSizePixel = 0, Size = UDim2.new(0, 48, 1, 0) })
        new("UIGradient", { Parent = SP.shine, Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.5, 0), NSK(1, 1) }) })
        fx(SP.shine, "BackgroundTransparency")
        SP.headGlow = fx(round(new("Frame", { Parent = SP.barBg, AnchorPoint = center, Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(20, 20),
            BackgroundColor3 = Theme.Accent2, BackgroundTransparency = 0.72, BorderSizePixel = 0, ZIndex = 2 })), "BackgroundTransparency")
        SP.head = fx(round(new("Frame", { Parent = SP.barBg, AnchorPoint = center, Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(10, 10),
            BackgroundColor3 = white, BorderSizePixel = 0, ZIndex = 3 })), "BackgroundTransparency")

        -- right column: the checklist; a highlight slides to the running step. SP.layout places the rows
        SP.right = new("Frame", { Parent = SP.card, BackgroundTransparency = 1, Size = UDim2.fromOffset(272, 266), ZIndex = 2 })
        SP.gd = 0.2
        label(SP.right, { Position = UDim2.fromOffset(0, -2), Size = UDim2.new(1, -60, 0, 18), Text = "SYSTEM CHECK", Font = Enum.Font.GothamBlack, TextSize = 13, TextColor3 = Theme.SubText })
        SP.count = label(SP.right, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, -2), Size = UDim2.fromOffset(60, 18), Text = "0 / " .. #list,
            Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = Theme.SubText, TextXAlignment = Enum.TextXAlignment.Right })
        SP.gd = 0.3
        SP.hl = new("Frame", { Parent = SP.right, BackgroundColor3 = Theme.Element, BackgroundTransparency = 0.3, BorderSizePixel = 0, Position = UDim2.fromOffset(-8, 24) })
        corner(SP.hl, 9)
        fx(SP.hl, "BackgroundTransparency")
        local hlBar = new("Frame", { Parent = SP.hl, BackgroundColor3 = Theme.Accent, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(3, 14) })
        corner(hlBar, 2)
        fx(hlBar, "BackgroundTransparency")
        for i, st in ipairs(list) do
            SP.gd = 0.26 + i * 0.035
            local row = { y = 24 }
            row.icon = round(new("Frame", { Parent = SP.right, BackgroundColor3 = Theme.SubText, BackgroundTransparency = 1, BorderSizePixel = 0, AnchorPoint = center,
                Size = UDim2.fromOffset(18, 18), ZIndex = 2 }))
            row.scale = new("UIScale", { Parent = row.icon })
            row.ring = new("UIStroke", { Parent = row.icon, Color = Theme.SubText, Thickness = 1.5, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
            row.ringGrad = new("UIGradient", { Parent = row.ring, Enabled = false,
                Transparency = NumberSequence.new({ NSK(0, 0), NSK(0.5, 0.15), NSK(0.72, 1), NSK(1, 1) }) })
            fx(row.ring, "Transparency")
            row.label = label(SP.right, { Text = tostring(st[1]), Font = Enum.Font.GothamMedium, TextSize = 16, TextColor3 = Theme.SubText, TextTransparency = 0.3, ZIndex = 2 })
            row.w = math.ceil(U.textW(row.label.Text, 16, Enum.Font.GothamMedium))
            row.detail = label(SP.right, { AnchorPoint = Vector2.new(1, 0), Text = "", Font = Enum.Font.GothamMedium, TextSize = 14, TextColor3 = Theme.SubText,
                TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 2 })
            SP.rows[i] = row
        end
        SP.divV = new("Frame", { Parent = SP.card, BackgroundColor3 = Theme.Stroke, BackgroundTransparency = 0.4, BorderSizePixel = 0 })
        SP.divVGrad = new("UIGradient", { Parent = SP.divV, Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.2, 0), NSK(0.8, 0), NSK(1, 1) }) })
        fx(SP.divV, "BackgroundTransparency")

        -- footer: a tip and the skip button
        SP.gd = 0.4
        SP.foot = new("Frame", { Parent = SP.card, BackgroundTransparency = 1, ZIndex = 2 })
        local divH = new("Frame", { Parent = SP.foot, BackgroundColor3 = Theme.Stroke, BackgroundTransparency = 0.4, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 1) })
        new("UIGradient", { Parent = divH, Transparency = NumberSequence.new({ NSK(0, 1), NSK(0.2, 0), NSK(0.8, 0), NSK(1, 1) }) })
        fx(divH, "BackgroundTransparency")
        fx(drawn(SP.foot, "info", 15, Theme.Accent, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0) }), "ImageTransparency")
        label(SP.foot, { Position = UDim2.fromOffset(23, 1), Size = UDim2.new(1, -119, 1, -1), Text = U.splashTips[math.random(1, #U.splashTips)],
            Font = Enum.Font.GothamMedium, TextSize = 14, TextColor3 = Theme.SubText, TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd })
        SP.skip = new("TextButton", { Parent = SP.foot, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(82, 30),
            BackgroundColor3 = Theme.Element, BackgroundTransparency = 0.25, AutoButtonColor = false, Text = "Skip  ›", Font = Enum.Font.GothamBold, TextSize = 15,
            TextColor3 = Theme.SubText, ZIndex = 2 })
        corner(SP.skip, 15)
        fx(fx(SP.skip, "BackgroundTransparency"), "TextTransparency")
        fx(new("UIStroke", { Parent = SP.skip, Color = Theme.Stroke, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }), "Transparency")
        SP.conns[1] = SP.skip.Activated:Connect(function() SP.skipped = true end)
        SP.conns[2] = SP.skip.MouseEnter:Connect(function() SP.skip.TextColor3 = Theme.Text end)
        SP.conns[3] = SP.skip.MouseLeave:Connect(function() SP.skip.TextColor3 = Theme.SubText end)

        -- the card lies exactly where the window will be; a narrow upright screen gets a taller one with the list below
        function SP.layout()
            if SP.exiting then return end
            local v, s, n = U.vp, U.auto * U.userScale, math.max(#SP.rows, 1)
            local cw, ch, rw, rowH, cx, cy
            local stacked = v.X < 560 and v.Y > v.X
            if stacked then
                local top = U.topInset()
                cw, ch, rw, rowH = 330, 342 + 27 * n + 44, 286, 27
                SP.fit = math.min(s, (v.X - 20) / cw, (v.Y - top - 16) / ch)
                cx, cy = v.X / 2, top + (v.Y - top) / 2
                SP.left.Position, SP.right.Position = UDim2.fromOffset(39, 8), UDim2.fromOffset(22, 308)
                SP.divV.Position, SP.divV.Size = UDim2.fromOffset(22, 294), UDim2.fromOffset(286, 1)
            else
                local w, h, x, y = U.fit(v, s)
                local k = math.max(1, 600 / w, 330 / h) -- on a tiny screen the card is laid out larger and scaled down
                cw, ch, SP.fit = math.floor(w * k), math.floor(h * k), s / k
                cx, cy = x + w * s / 2, y + h * s / 2
                local area = ch - 44
                rw, rowH = cw - 328, math.floor(clampNum((area - 48) / n, 18, 31))
                SP.left.Position = UDim2.fromOffset(24, math.floor((area - 274) / 2))
                SP.right.Position = UDim2.fromOffset(304, math.floor((area - 24 - rowH * n) / 2))
                SP.divV.Position, SP.divV.Size = UDim2.fromOffset(289, 34), UDim2.fromOffset(1, area - 60)
            end
            SP.divVGrad.Rotation = stacked and 0 or 90
            SP.right.Size, SP.hl.Size = UDim2.fromOffset(rw, 24 + rowH * n), UDim2.new(1, 16, 0, rowH)
            for i, row in ipairs(SP.rows) do
                row.y = 24 + (i - 1) * rowH
                row.icon.Position = UDim2.fromOffset(9, row.y + rowH / 2)
                row.label.Position, row.label.Size = UDim2.fromOffset(29, row.y), UDim2.fromOffset(rw - 29, rowH)
                row.detail.Position, row.detail.Size = UDim2.new(1, 0, 0, row.y), UDim2.fromOffset(rw - 29 - row.w - 10, rowH)
            end
            if SP.activeRow then SP.own(SP.hl).Position = UDim2.fromOffset(-8, SP.activeRow.y) end
            SP.foot.Position, SP.foot.Size = UDim2.fromOffset(24, ch - 44), UDim2.fromOffset(cw - 48, 44)
            SP.holder.Size, SP.holder.Position = UDim2.fromOffset(cw, ch), UDim2.fromOffset(cx, cy)
        end
        function SP.setProgress(p)
            SP.barFill.Size = UDim2.new(p, 0, 1, 0)
            SP.head.Position = UDim2.fromScale(p, 0.5)
            SP.headGlow.Position = SP.head.Position
            SP.pct.Text = math.floor(p * 100 + 0.5) .. "%"
        end
        local quick = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        function SP.setRow(i, state, detail)
            local row = SP.rows[i]
            if not row then return end
            if state == "run" then
                row.ring.Color, row.ring.Thickness = Theme.Accent, 2
                SP.to(row.ring, quick, { Transparency = 0 })
                row.ringGrad.Enabled = true
                SP.to(row.label, quick, { TextTransparency = 0, TextColor3 = Theme.Text })
                TweenService:Create(SP.hl, TweenInfo.new(0.26, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(-8, row.y) }):Play()
                SP.activeRow = row
                return
            end
            local color = Theme[(state == "ok" and "Good") or (state == "warn" and "Warn") or "Bad"]
            row.ringGrad.Enabled = false
            SP.own(row.ring).Transparency = 1
            row.icon.BackgroundColor3, row.icon.BackgroundTransparency = color, 0
            if state == "warn" then
                new("TextLabel", { Parent = row.icon, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "!", Font = Enum.Font.GothamBlack, TextSize = 15, TextColor3 = Theme.Bg })
            else
                drawn(row.icon, state == "ok" and "check" or "x", 13, Theme.Bg, { AnchorPoint = center, Position = UDim2.fromScale(0.5, 0.5) })
            end
            row.scale.Scale = 0.4
            SP.to(row.scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
            SP.own(row.label).TextTransparency, row.label.TextColor3 = 0, Theme.Text
            row.detail.Text = detail or ""
            row.detail.TextColor3 = state == "ok" and Theme.SubText or color
            SP.own(row.detail).TextTransparency = 1
            SP.to(row.detail, quick, { TextTransparency = 0 })
            if SP.activeRow == row then SP.activeRow = nil end
        end
        function SP.animate(now, dt)
            local t = now - SP.t0
            SP.ring1g.Rotation = (t * 150) % 360
            SP.ring2g.Rotation = (-t * 230) % 360
            SP.coreGrad.Rotation = 45 + math.sin(t * 1.3) * 30
            SP.borderGrad.Rotation = (30 + t * 28) % 360
            SP.titleGrad.Offset = Vector2.new(math.sin(t * 1.7) * 0.32, 0)
            SP.glowScale.Scale = 1 + math.sin(t * 2.3) * 0.045
            for _, o in ipairs(SP.orbit) do
                local a = o.a + t * o.w
                o.f.Position = UDim2.new(0.5, math.cos(a) * o.r, 0.5, math.sin(a) * o.r)
            end
            SP.tintGrad.Rotation = 35 + math.sin(t * 0.45) * 14
            for _, s in ipairs(SP.snow) do
                s.y += s.v * dt
                if s.y > 1.03 then s.y, s.x = -0.03, math.random() end
                s.f.Position = UDim2.new(s.x, math.sin(t * 1.4 + s.sway) * s.amp, s.y, 0)
            end
            local fillW = 252 * SP.barFill.Size.X.Scale
            SP.shine.Position = UDim2.fromOffset((t * 240) % (fillW + 120) - 60, 0)
            if SP.activeRow then SP.activeRow.ringGrad.Rotation = (t * 420) % 360 end
            if not SP.exiting then SP.scale.Scale = SP.fit * SP.pop end
        end
        -- a ring of sparks leaves the logo when every check is done
        function SP.burst()
            for j = 1, 12 do
                local a = j / 12 * math.pi * 2
                local key = (j % 3 == 0 and "Text") or (j % 2 == 0 and "Accent") or "Accent2"
                local d = circle(SP.emblem, j % 2 == 0 and 5 or 3, 4, Theme[key], 0)
                d.Position = UDim2.new(0.5, math.cos(a) * 34, 0.5, math.sin(a) * 34)
                TweenService:Create(d, TweenInfo.new(0.75, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                    Position = UDim2.new(0.5, math.cos(a) * 96, 0.5, math.sin(a) * 96), BackgroundTransparency = 1,
                }):Play()
            end
        end
        -- the logo, drawn exactly like the BZ ball, flies to where the ball will appear
        function SP.flyToBall()
            local ap, as = SP.core.AbsolutePosition, SP.core.AbsoluteSize
            if as.X < 1 or not U.ball then return end
            local bx, by, bs = U.ballRect(U.vp)
            local fly = new("Frame", { Parent = gui, AnchorPoint = center, Position = UDim2.fromOffset(ap.X + as.X / 2, ap.Y + as.Y / 2),
                Size = UDim2.fromOffset(as.X, as.Y), ZIndex = 60 })
            local mono = U.orb(fly, math.max(8, 36 * as.X / 84))
            SP.core.Visible = false
            U.ballHeld = true
            local info = TweenInfo.new(0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut)
            TweenService:Create(fly, info, { Position = UDim2.fromOffset(bx + bs / 2, by + bs / 2), Size = UDim2.fromOffset(bs, bs) }):Play()
            TweenService:Create(mono, info, { TextSize = U.ballText.TextSize * U.auto }):Play()
            task.delay(0.62, function()
                pcall(function() fly:Destroy() end)
                U.ballHeld = false
                if not State.unloaded then U.ballCheck() end
            end)
        end
        function SP.fade(root, t)
            local info = TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
            local all = root:GetDescendants()
            all[#all + 1] = root
            for _, d in ipairs(all) do
                local goal
                if d.Name == "ln" or (d.Parent and d.Parent.Name == "ln") then goal = nil -- follows its icon
                elseif d:IsA("TextLabel") or d:IsA("TextButton") then goal = { TextTransparency = 1, BackgroundTransparency = 1 }
                elseif d:IsA("ImageLabel") then goal = { ImageTransparency = 1, BackgroundTransparency = 1 }
                elseif d:IsA("GuiObject") then goal = { BackgroundTransparency = 1 }
                elseif d:IsA("UIStroke") then goal = { Transparency = 1 } end
                if goal then SP.to(d, info, goal) end
            end
        end
        return SP
    end
    function U.splashCleanup()
        local SP = U.SP
        if not SP then return end
        U.SP = nil
        for _, c in ipairs(SP.conns) do pcall(function() c:Disconnect() end) end
        pcall(function() SP.blur:Destroy() end)
        pcall(function() SP.backdrop:Destroy() end)
    end
    function win.Stats()
        return { tabs = #U.tabs, controls = #win.Registry, seconds = U.builtSeconds or (os.clock() - U.t0) }
    end
    -- returns false when the hub was unloaded meanwhile, else true and { warn, err, notes } of the checks; the window is
    -- shown by the caller right after that, while the card still covers it
    function win.RunSplash(seconds, steps)
        U.builtSeconds = os.clock() - U.t0
        local list = {}
        for i, s in ipairs(steps) do list[i] = type(s) == "table" and s or { tostring(s), tostring(s) } end
        local n = #list
        local SP = U.buildSplash(list)
        SP.layout()
        SP.t0 = os.clock()
        for _, e in ipairs(SP.fx) do
            local t = TweenService:Create(e[1], TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, e[4]), { [e[2]] = e[3] })
            SP.tw[e[1]] = SP.tw[e[1]] or {}
            table.insert(SP.tw[e[1]], t)
            t:Play()
        end
        TweenService:Create(SP.blur, TweenInfo.new(0.4), { Size = 18 }):Play()
        TweenService:Create(SP.emScale, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.06), { Scale = 1 }):Play()
        local report = { warn = 0, err = 0, notes = {} }
        local dwell = math.max(seconds, 0.2) / math.max(n, 1)
        local idx, stepT, shown, doneN, last = 0, 0, 0, 0, SP.t0
        local function finish(i)
            local st = list[i]
            local state, detail = "ok", ""
            if type(st[3]) == "function" then
                local ok, a, b = pcall(st[3])
                if ok then
                    state, detail = a, b
                else
                    state, detail = "err", "check failed"
                    Log.add("err", "Check " .. tostring(st[1]) .. " failed: " .. tostring(a))
                end
            end
            if state ~= "warn" and state ~= "err" then state = "ok" end
            detail = tostring(detail or "")
            if state ~= "ok" then
                report[state] += 1
                report.notes[#report.notes + 1] = tostring(st[1]) .. ": " .. detail
            end
            Log.add(state == "ok" and "info" or state, "Check " .. tostring(st[1]) .. (detail ~= "" and (": " .. detail) or ""))
            SP.setRow(i, state, detail)
            doneN = i
            SP.count.Text = i .. " / " .. n
        end
        local function frame()
            local now = os.clock()
            local dt = math.min(now - last, 0.1)
            last = now
            SP.animate(now, dt)
        end
        while true do
            if State.unloaded then U.splashCleanup() return false end
            local now = os.clock()
            local dt = math.min(now - last, 0.1)
            if idx == 0 and (now - SP.t0 >= 0.5 or SP.skipped) then
                idx, stepT = 1, now
                if n > 0 then SP.setRow(1, "run") end
            end
            if idx >= 1 and idx <= n and (SP.skipped or now - stepT >= dwell) then
                repeat
                    finish(idx)
                    idx += 1
                    if idx <= n then SP.setRow(idx, "run") end
                until idx > n or not SP.skipped
                stepT = now
            end
            local target = 0
            if idx > n then
                target = 1
            elseif idx >= 1 then
                target = (doneN + math.min(1, (now - stepT) / dwell) * 0.9) / n
                SP.status.Text = tostring(list[idx][2]) .. "…"
            end
            shown = SP.skipped and target or shown + (target - shown) * math.min(1, dt * 9)
            SP.setProgress(shown)
            frame()
            SP.pop += (1 - SP.pop) * math.min(1, dt * 7)
            if idx > n and shown >= 0.995 then break end
            RunService.RenderStepped:Wait()
        end
        SP.setProgress(1)
        SP.pop = 1
        SP.activeRow = nil
        SP.fade(SP.hl, 0.25)
        SP.status.Text = X.isOwner and "Welcome back, owner!" or "Welcome, " .. LocalPlayer.DisplayName .. "!"
        SP.status.Size = UDim2.new(1, -74, 0, 20)
        TweenService:Create(SP.status, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(28, 239) }):Play()
        SP.to(SP.avatar, TweenInfo.new(0.3), { ImageTransparency = 0, BackgroundTransparency = 0 })
        SP.burst()
        TweenService:Create(SP.emScale, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.08 }):Play()
        task.delay(0.14, function()
            if SP.emScale.Parent then TweenService:Create(SP.emScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play() end
        end)
        local hold = os.clock() + ((SP.skipped and 0.12) or ((report.warn + report.err > 0) and 1.6) or 0.7)
        SP.skipped = false
        while os.clock() < hold and not SP.skipped do
            if State.unloaded then U.splashCleanup() return false end
            frame()
            RunService.RenderStepped:Wait()
        end
        -- exit: the texts fade, the logo flies into the BZ ball, the card takes the window's place and then fades in front of it
        SP.exiting = true
        for inst in pairs(SP.tw) do SP.own(inst) end
        SP.flyToBall()
        for _, part in ipairs({ SP.left, SP.right, SP.foot, SP.divV }) do SP.fade(part, 0.18) end
        local s, move = U.scale.Scale, TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
        SP.to(SP.holder, move, { Size = main.Size,
            Position = main.Position + UDim2.fromOffset(main.Size.X.Offset * s / 2, main.Size.Y.Offset * s / 2) })
        SP.to(SP.scale, move, { Scale = s })
        local handOff = os.clock() + 0.24
        while os.clock() < handOff and not State.unloaded do
            frame()
            RunService.RenderStepped:Wait()
        end
        if State.unloaded then
            U.splashCleanup()
            return false
        end
        SP.fade(SP.backdrop, 0.3)
        SP.to(SP.blur, TweenInfo.new(0.35), { Size = 0 })
        task.spawn(function()
            local stop = os.clock() + 0.38
            while os.clock() < stop and U.SP == SP and not State.unloaded do
                frame()
                RunService.RenderStepped:Wait()
            end
            if U.SP == SP then U.splashCleanup() end
        end)
        return true, report
    end

    -- ------------------------------------------------------------------------
    -- Tabs: grouped by category in the sidebar; each one gets an icon and a line that says what it is for
    -- { category, icon, description, shorter name for the sidebar }
    -- ------------------------------------------------------------------------
    U.catOrder = { "MAIN", "EVENT", "COMBAT", "WORLD", "ITEMS", "VISUALS", "SERVER", "SYSTEM", "MORE" }
    U.tabOrder = { "Info", "One Click", "Farm", "Quests", "Mastery", "Materials", "Christmas", "First Sea Secrets", "PvP", "Bosses", "Raid Bosses", "Raids",
        "Teleport", "World", "Sea", "Islands", "Fruits", "Shop", "Stats", "ESP", "Player", "Server Finder", "Server", "Join User", "Alerts", "Automation",
        "Misc", "Console" }
    U.meta = {
        ["Info"] = { "MAIN", "dash", "Your account and session" },
        ["One Click"] = { "MAIN", "zap", "Whole routines in a single tap" },
        ["Farm"] = { "MAIN", "swords", "Auto farm, kill aura, fast attack" },
        ["Quests"] = { "MAIN", "scroll", "Quest plan, givers and macros" },
        ["Mastery"] = { "MAIN", "grad", "Level up fruits, swords and guns" },
        ["Materials"] = { "MAIN", "boxes", "Farm what drops a material" },
        ["Christmas"] = { "EVENT", "pine", "Gifts, chimneys and Candy" },
        ["First Sea Secrets"] = { "EVENT", "key", "Island secrets, awakened bosses", "Sea Secrets" },
        ["PvP"] = { "COMBAT", "cross", "Aim lock, silent aim, targets" },
        ["Bosses"] = { "COMBAT", "skull", "Find, track and farm bosses" },
        ["Raid Bosses"] = { "COMBAT", "crown", "Tyrant of the Skies helper" },
        ["Raids"] = { "COMBAT", "flame", "Auto raid, chips and islands" },
        ["Teleport"] = { "WORLD", "nav", "Players, saved spots, positions" },
        ["World"] = { "WORLD", "globe", "Islands, NPCs, chests and codes" },
        ["Sea"] = { "WORLD", "boat", "Boats, auto drive, sea events" },
        ["Islands"] = { "WORLD", "palm", "Mirage, Kitsune, Prehistoric" },
        ["Fruits"] = { "ITEMS", "apple", "Fruit finder, sniper and alerts" },
        ["Shop"] = { "ITEMS", "bag", "Fighting styles and abilities" },
        ["Stats"] = { "ITEMS", "chart", "Spends stat points for you" },
        ["ESP"] = { "VISUALS", "eye", "See players, enemies and fruits" },
        ["Player"] = { "VISUALS", "person", "Speed, jump, fly and camera" },
        ["Server Finder"] = { "SERVER", "radar", "Hops until it finds your target", "Finder" },
        ["Server"] = { "SERVER", "server", "Server browser and join tools" },
        ["Join User"] = { "SERVER", "users", "Join a player's server by name" },
        ["Alerts"] = { "SERVER", "bell", "Discord webhook alerts" },
        ["Automation"] = { "SERVER", "timer", "Timers that hop, rejoin or stop" },
        ["Misc"] = { "SYSTEM", "gear", "Interface, settings and tools" },
        ["Console"] = { "SYSTEM", "term", "Everything the hub did, in order" },
    }
    function U.category(name)
        for _, c in ipairs(U.cats) do
            if c.name == name then return c end
        end
        local c = { name = name, idx = table.find(U.catOrder, name) or #U.catOrder, tabs = {} }
        c.label = U.lbl(U.side, name, 18, 0, UDim2.new(1, -28, 0, 18), U.S.caps, "SubText", Enum.Font.GothamBlack)
        c.label.TextTransparency = 0.35
        c.line = new("Frame", { Parent = U.side, BorderSizePixel = 0, BackgroundTransparency = 0.6, Size = UDim2.new(1, -36, 0, 1), Visible = false })
        U.paint(c.line, "BackgroundColor3", "Stroke")
        U.cats[#U.cats + 1] = c
        return c
    end
    function U.select(t)
        if U.searching then U.closeSearch() end
        U.closePop()
        U.fitTab(t, true)
        local prev = U.current
        U.current = t
        for _, o in ipairs(U.tabs) do
            o.page.Visible = (o == t)
            U.styleTab(o)
        end
        U.setIcon(U.pageIcon, t.meta[2])
        U.pageTitle.Text, U.pageSub.Text = t.name, t.meta[3]
        U.moveLight(prev ~= t)
        if prev ~= t then
            U.showTab(t)
            t.page.Position = UDim2.fromOffset(0, 12)
            TweenService:Create(t.page, TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(0, 0) }):Play()
            if U.built then
                U.prefs.tab = t.name
                U.savePrefs()
            end
            if win.onTab then task.defer(win.onTab, t.name) end
        end
    end

    -- ------------------------------------------------------------------------
    -- Controls
    -- ------------------------------------------------------------------------
    U.drag = nil
    maid:Give(UserInputService.InputChanged:Connect(function(input)
        local d = U.drag
        if not d then return end
        local isMove = (input.UserInputType == Enum.UserInputType.MouseMovement and d.input.UserInputType == Enum.UserInputType.MouseButton1
            and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1))
            or (input.UserInputType == Enum.UserInputType.Touch and input == d.input)
        if not isMove then return end
        if d.pending then
            local delta = input.Position - d.start
            if math.abs(delta.X) > 8 and math.abs(delta.X) > math.abs(delta.Y) then
                d.pending, d.dragging = false, true
                d.frame.ScrollingEnabled = false
                d.fromX(input.Position.X)
            elseif math.abs(delta.Y) > 10 then
                U.drag = nil
            end
        elseif d.dragging then
            d.fromX(input.Position.X)
        end
    end))
    maid:Give(UserInputService.InputEnded:Connect(function(input)
        local d = U.drag
        if not d then return end
        if input ~= d.input and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
        if d.pending and (input.Position - d.start).Magnitude <= 8 then d.fromX(input.Position.X) end
        if d.dragging then d.frame.ScrollingEnabled = true end
        U.drag = nil
    end))
    U.verbs = {}
    for icon, words in pairs({
        nav = "Teleport Go Travel Up Down Forward Respawn", copy = "Copy", file = "Log Print List Show Resolver Is Preview", cart = "Buy",
        trash = "Clear Delete Forget", stop = "Stop Leave", skip = "Skip", save = "Save Load", undo = "Reset Undo Rebuild", right = "Open",
        play = "Start Play Auto Redeem", hop = "Hop Join Rejoin Server", search = "Test Scan Search Find Hunt", refresh = "Refresh Update Fetch",
        edit = "Rename", plus = "Add Import", check = "Accept", swords = "Equip", x = "Unequip", person = "Sit", bell = "Send", zap = "Awaken",
        power = "Panic Unload Disable Turn",
    }) do
        for w in string.gmatch(words, "%a+") do U.verbs[w] = icon end
    end
    -- controls whose name is a key in saved settings keep it and only show a nicer one
    U.shown = { ["HUNT: hop servers until a selected target is found"] = "Hunt: hop servers until a selected target is found" }
    -- "Name: value | Name: value" lines get bright values; anything longer stays a plain note. Returns the rich text and
    -- the same text without its tags, which is what can be measured
    function U.hex(c) return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)) end
    function U.richStatus(s)
        local e = U.esc(s)
        if #s > 150 or not (string.find(s, " | ", 1, true) or string.find(s, "^[%w ,'/%-]+: .")) then return e, s end
        local bright, out = U.hex(Theme.Text), {}
        for part in string.gmatch(string.gsub(e, " | ", "\1") .. "\1", "([^\1]*)\1") do
            local k, v = string.match(part, "^([%w ,'/%-]+:) (.+)$")
            if k and #v <= 60 then
                out[#out + 1] = k .. ' <font color="' .. bright .. '">' .. v .. "</font>"
            elseif not k and #part <= 60 then
                out[#out + 1] = '<font color="' .. bright .. '">' .. part .. "</font>"
            else
                out[#out + 1] = part
            end
        end
        return table.concat(out, "  •  "), (string.gsub(s, " | ", "  •  "))
    end
    -- 1234567 -> "1.23M", 123456789 -> "123M"; below a million the whole number
    function U.short(n)
        for _, u in ipairs({ { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" } }) do
            local v = math.abs(n) / u[1]
            if v >= 1 then return string.format((v >= 100 and "%.0f%s") or (v >= 10 and "%.1f%s") or "%.2f%s", n / u[1], u[2]) end
        end
        return U.fmtNum(math.floor(n + 0.5))
    end

    function U.makePage(t)
        local frame, tabName = t.page, t.name
        local page = { frame = frame }
        local order = 0
        local sec, group
        local blocks, groupOf = {}, {}
        -- Every height in a page is counted here. Roblox miscounts AutomaticSize and AutomaticCanvasSize under a
        -- UIScale (open bug reports), and that is how the window is drawn on a big monitor.
        function t.measure()
            local h, n = 32, 0 -- the page's padding above and below
            for _, b in ipairs(blocks) do
                if b.Visible then h, n = h + b.Size.Y.Offset, n + 1 end
            end
            frame.CanvasSize = UDim2.fromOffset(0, h + math.max(n - 1, 0) * 8)
        end
        local function height(inst, h)
            local g = groupOf[inst]
            if g then
                g.h = g.h + h - (g.rows[inst] or 0)
                g.rows[inst] = h
                g.frame.Size = UDim2.new(1, 0, 0, g.h)
            end
            inst.Size = UDim2.new(1, 0, 0, h)
            if U.built then t.measure() end
        end
        -- something that stands on its own in the page (a panel of rows, an action card); it folds with its section
        local function place(inst)
            order = order + 1
            inst.LayoutOrder = order
            blocks[#blocks + 1] = inst
            if sec then
                sec.items[#sec.items + 1] = inst
                if sec.collapsed then inst.Visible = false end
            end
            inst.Parent = frame
            return inst
        end
        -- for a text that changes while its tab is open: it may grow at any time, but gives room back only when the tab
        -- is opened again or the page gets another width. Otherwise every row below would jump up under a finger in the
        -- middle of a tap. room() = the width it has, apply(h) = puts a height into effect
        local function live(size, font, room, apply)
            local lines, plain = 1, ""
            local function fit(shrink)
                local n = U.lines(plain, size, font, room())
                n = shrink and n or math.max(n, lines)
                if n ~= lines or shrink then
                    lines = n
                    apply(n * size)
                end
            end
            t.live[#t.live + 1] = function() fit(true) end
            return function(text)
                plain = text
                fit(false)
            end
        end
        local function index(kind, name, r)
            local e = { tab = t, name = name, kind = kind, row = r, sec = sec }
            U.index[#U.index + 1] = e
            return e
        end
        -- rows share one rounded panel until something else comes between them
        local function row(h, kind, name, plain)
            if not group then
                local g = new("Frame", { Name = "group", BorderSizePixel = 0, BackgroundTransparency = 0.25, Size = UDim2.new(1, 0, 0, 0) })
                U.paint(g, "BackgroundColor3", "Panel")
                corner(g, 14)
                local st = new("UIStroke", { Parent = g, Thickness = 1, Transparency = 0.7, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
                U.paint(st, "Color", "Stroke")
                new("UIListLayout", { Parent = g, SortOrder = Enum.SortOrder.LayoutOrder })
                group = { frame = place(g), n = 0, h = 0, rows = {} }
            end
            group.n = group.n + 1
            if kind ~= "label" then group.tight = nil end
            local r = new("Frame", { Parent = group.frame, BackgroundTransparency = 1, LayoutOrder = group.n, Name = kind .. (name and (":" .. name) or "") })
            groupOf[r] = group
            height(r, h)
            if group.n > 1 and not plain then
                local line = new("Frame", { Parent = r, Name = "line", BorderSizePixel = 0, BackgroundTransparency = 0.78, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 0, 1) })
                U.paint(line, "BackgroundColor3", "Stroke")
            end
            return r, name and index(kind, name, r) or nil
        end
        local function hitbox(r, name)
            return new("TextButton", { Parent = r, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "", AutoButtonColor = false, ZIndex = 2, Name = name or "Hit" })
        end
        -- the name (and description) on the left of a row; right = the room its control needs. Text that is too long for
        -- the window's width wraps and the row grows, nothing is cut off
        local function texts(r, name, desc, right, color)
            local shown, font = U.shown[name] or name, Enum.Font.GothamMedium
            local tl = U.lbl(r, shown, 14, 0, UDim2.new(1, -(14 + right), 0, U.S.text), U.S.text, color or "Text", font)
            tl.TextWrapped = true
            local dl
            if desc then
                dl = U.lbl(r, desc, 14, 0, UDim2.new(1, -(14 + right), 0, U.S.small), U.S.small, "SubText", font)
                dl.TextWrapped = true
            end
            local function fit()
                local w = (U.pageW or 471) - 24 - 14 - right
                local th = U.lines(shown, U.S.text, font, w) * U.S.text
                local dh = desc and U.lines(desc, U.S.small, font, w) * U.S.small or 0
                local all = th + (desc and dh + 3 or 0)
                height(r, math.max(desc and U.S.rowD or U.S.row, all + 22))
                -- the boxes are 4 px higher than their lines: scaled text rounds up, and a line that does not fit is not drawn
                tl.Size = UDim2.new(1, -(14 + right), 0, th + 4)
                tl.Position = UDim2.new(0, 14, 0.5, -math.floor(all / 2) - 2)
                if dl then
                    dl.Size = UDim2.new(1, -(14 + right), 0, dh + 4)
                    dl.Position = UDim2.new(0, 14, 0.5, -math.floor(all / 2) + th + 1)
                end
            end
            fit()
            t.fits[#t.fits + 1] = fit
            return tl
        end

        function page.Section(text)
            local s = { items = {}, collapsed = false, name = text }
            sec, group = nil, nil
            local b = place(new("TextButton", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, order == 0 and 24 or 32), Text = "", AutoButtonColor = false, Name = "section:" .. text }))
            local l = U.lbl(b, string.upper(text), 4, 0, UDim2.new(1, -40, 1, -4), U.S.caps + 1, "SubText", Enum.Font.GothamBlack)
            l.TextYAlignment = Enum.TextYAlignment.Bottom
            local chev = U.icon(b, "down", 15, "SubText", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -4, 1, -2), ImageTransparency = 0.35 })
            function s.set(collapsed)
                s.collapsed = collapsed
                U.setIcon(chev, collapsed and "right" or "down")
                for _, r in ipairs(s.items) do r.Visible = not collapsed end
                t.measure()
            end
            maid:Give(tapSignal(b, frame):Connect(function() s.set(not s.collapsed) end))
            index("section", text, b)
            sec = s
        end

        -- a note or a live status line. A long text that opens a panel gets an info icon; under a control it reads as
        -- that control's footnote.
        function page.Label(text)
            text = tostring(text)
            local first = group == nil
            local note = first and #text > 60 and not string.find(text, " | ", 1, true)
            local r = row(0, "label", nil, true)
            local x, top, bottom, th = note and 40 or 14, first and 12 or 4, 12, U.S.small
            local l = new("TextLabel", { Parent = r, BackgroundTransparency = 1, Position = UDim2.fromOffset(x, top), Text = "", RichText = true,
                Font = Enum.Font.GothamMedium, TextSize = U.S.small, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top })
            local function apply(h)
                th = h
                l.Size = UDim2.new(1, -(x + 14), 0, h + 4)
                height(r, top + h + bottom)
            end
            apply(th)
            -- lines of text that follow each other stand closer together
            if group.tight then group.tight() end
            group.tight = function()
                bottom = 2
                apply(th)
            end
            local measure = live(U.S.small, Enum.Font.GothamMedium, function() return (U.pageW or 471) - 24 - x - 14 end, apply)
            if note then U.icon(r, "info", 16, "Accent", { Position = UDim2.fromOffset(14, 11) }) end
            local function show()
                local rich, plain = U.richStatus(text)
                if l.Text == rich then return end
                l.Text = rich
                measure(plain)
            end
            U.paintFn(l, function()
                l.TextColor3 = Theme.SubText
                show()
            end)
            return { tab = tabName, Set = function(s)
                text = tostring(s)
                show()
            end }
        end

        -- a section of "name  value" lines (the Info tab); Set(key, value) changes one line
        function page.InfoCard(title, rows)
            page.Section(title)
            local vals = {}
            for i, spec in ipairs(rows) do
                local top, bottom = i == 1 and 11 or 5, i == #rows and 12 or 5
                local r = row(top + 15 + bottom, "info", nil, true)
                U.lbl(r, spec[2], 14, top - 2, UDim2.new(0.34, -14, 0, 19), 15, "SubText", Enum.Font.GothamMedium)
                local v = new("TextLabel", { Parent = r, BackgroundTransparency = 1, Position = UDim2.new(0.34, 0, 0, top), Size = UDim2.new(0.66, -14, 0, 19),
                    Text = "…", Font = Enum.Font.GothamBold, TextSize = 15, TextWrapped = true,
                    TextXAlignment = Enum.TextXAlignment.Right, TextYAlignment = Enum.TextYAlignment.Top })
                U.paint(v, "TextColor3", "Text")
                local measure = live(15, Enum.Font.GothamBold, function() return ((U.pageW or 471) - 24) * 0.66 - 14 end, function(h)
                    v.Size = UDim2.new(0.66, -14, 0, h + 4)
                    height(r, top + h + bottom)
                end)
                vals[spec[1]] = function(s)
                    if v.Text == s then return end
                    v.Text = s
                    measure(s)
                end
            end
            return { tab = tabName, Set = function(key, value)
                if vals[key] then vals[key](tostring(value)) end
            end }
        end

        -- the Info tab's banner: who you are on the left, your level on the right
        function page.Banner()
            group = nil
            local r = place(new("Frame", { Name = "banner", BorderSizePixel = 0, BackgroundColor3 = U.white, Size = UDim2.new(1, 0, 0, 92) }))
            corner(r, 16)
            local g = new("UIGradient", { Parent = r, Rotation = 12, Transparency = NumberSequence.new({ U.NSK(0, 0.55), U.NSK(0.6, 0.88), U.NSK(1, 0.74) }) })
            U.paintFn(g, function() g.Color = U.grad("Accent", "Accent2") end)
            U.edge(r, 1.2)
            U.topLight(r)
            local size = 58
            U.glow(r, size * 2, "Accent", 0.55, { Position = UDim2.new(0, 16 + size / 2, 0.5, 0) })
            local av = new("ImageLabel", { Parent = r, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.fromOffset(size, size),
                Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(LocalPlayer.UserId) .. "&w=150&h=150", ZIndex = 2 })
            U.paint(av, "BackgroundColor3", "Element")
            corner(av, size / 2)
            new("UIStroke", { Parent = av, Thickness = 2, Color = U.white, Transparency = 0.2 })
            local x, left = 16 + size + 14, {}
            local function line(text, y, h, size2, color, font)
                local l = U.lbl(r, text, x, 0, UDim2.new(1, -(x + 140), 0, h + 4), size2, color, font)
                l.Position = UDim2.new(0, x, 0.5, y - 2)
                left[#left + 1] = l
                return l
            end
            line(X.isOwner and "WELCOME BACK, OWNER" or "WELCOME BACK", -31, 13, U.S.caps + 1, X.isOwner and "Accent2" or "SubText", Enum.Font.GothamBlack)
            line(LocalPlayer.DisplayName, -16, 27, 26, "Text", Enum.Font.GothamBlack)
            local where = line("@" .. LocalPlayer.Name, 15, 15, U.S.small, "SubText", Enum.Font.GothamMedium)
            local function right(text, y, h, size2, color, font)
                local l = U.lbl(r, text, 0, 0, UDim2.fromOffset(150, h + 4), size2, color, font, Enum.TextXAlignment.Right)
                l.AnchorPoint, l.Position = Vector2.new(1, 0), UDim2.new(1, -18, 0.5, y - 2)
                return l
            end
            right("LEVEL", -31, 13, U.S.caps + 1, "SubText", Enum.Font.GothamBlack)
            local num = right("…", -19, 34, 34, "Text", Enum.Font.GothamBlack)
            num.TextColor3 = U.white
            local ng = new("UIGradient", { Parent = num, Rotation = 90 })
            U.paintFn(ng, function()
                num.TextColor3 = U.white
                ng.Color = ColorSequence.new(U.white, Theme.Accent2:Lerp(U.white, 0.2))
            end)
            local gain = right("", 15, 15, U.S.small, "SubText", Enum.Font.GothamMedium)
            local sea, under = nil, ""
            local function fit()
                -- a narrow page keeps to the short forms: "+3" and the name without the sea
                gain.Text = U.narrow and string.match(under, "^%+%S*") or (U.narrow and "" or under)
                local side = math.ceil(math.max(U.textW(num.Text, 34, num.Font), U.textW(gain.Text, U.S.small, gain.Font), 54)) + 18
                local at = U.narrow and 82 or x
                av.Position = UDim2.new(0, U.narrow and 12 or 16, 0.5, 0)
                for _, l in ipairs(left) do
                    l.Position, l.Size = UDim2.new(0, at, 0.5, l.Position.Y.Offset), UDim2.new(1, -(at + side + 8), 0, l.Size.Y.Offset)
                end
                where.Text = "@" .. LocalPlayer.Name .. (sea and not U.narrow and "  •  " .. sea or "")
            end
            fit()
            t.fits[#t.fits + 1] = fit
            return { tab = tabName, Set = function(level, below, place)
                if num.Text == level and under == below and sea == place then return end
                num.Text, under, sea = level, below, place
                fit()
            end }
        end

        -- a line of number tiles: specs = { key, icon, name }; Set(key, value) changes one
        function page.Tiles(specs)
            group = nil
            local box = place(new("Frame", { Name = "tiles", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 66) }))
            local tiles, vals = {}, {}
            for i, spec in ipairs(specs) do
                local f = new("Frame", { Parent = box, BorderSizePixel = 0, BackgroundTransparency = 0.25 })
                U.paint(f, "BackgroundColor3", "Panel")
                corner(f, 14)
                local st = new("UIStroke", { Parent = f, Thickness = 1, Transparency = 0.7, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
                U.paint(st, "Color", "Stroke")
                U.icon(f, spec[2], 15, "Accent", { Position = UDim2.fromOffset(12, 11) })
                U.lbl(f, spec[3], 31, 9, UDim2.new(1, -33, 0, 19), U.S.tiny, "SubText", Enum.Font.GothamMedium)
                tiles[i], vals[spec[1]] = f, U.lbl(f, "…", 12, 31, UDim2.new(1, -14, 0, 25), 21, "Text", Enum.Font.GothamBlack)
            end
            local function fit()
                local cols, gap = (U.pageW or 471) >= 410 and #tiles or 2, 8
                for i, f in ipairs(tiles) do
                    local c, line = (i - 1) % cols, math.floor((i - 1) / cols)
                    f.Position = UDim2.new(c / cols, gap * c / cols, 0, line * 74)
                    f.Size = UDim2.new(1 / cols, -gap * (cols - 1) / cols, 0, 66)
                end
                height(box, math.ceil(#tiles / cols) * 74 - 8)
            end
            fit()
            t.fits[#t.fits + 1] = fit
            return { tab = tabName, Set = function(key, value)
                local v = vals[key]
                if v and v.Text ~= value then v.Text = value end
            end }
        end

        -- danger = true: something you would not want to tap by accident
        function page.Button(name, callback, danger)
            local r = row(U.S.row, "button", name)
            local b = hitbox(r)
            local color = danger and "Bad" or "Accent"
            texts(r, name, nil, 52, danger and "Bad" or "Text")
            local chip = new("Frame", { Parent = r, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(30, 30), BackgroundTransparency = 0.86 })
            U.paint(chip, "BackgroundColor3", color)
            corner(chip, 9)
            U.icon(chip, U.verbs[string.match(name, "^%a+")] or "tap", 16, color, { AnchorPoint = U.mid, Position = UDim2.fromScale(0.5, 0.5) })
            U.hover(b, r)
            maid:Give(tapSignal(b, frame):Connect(function()
                U.press(r)
                safeCall(callback)
            end))
        end

        -- an action card: a whole routine behind one tap. danger paints it red
        function page.BigButton(name, sub, callback, icon, danger)
            group = nil
            local a, b2 = danger and "Bad" or "Accent", danger and "Bad" or "Accent2"
            local r = place(new("Frame", { Name = "bigbutton:" .. name, BorderSizePixel = 0, BackgroundTransparency = 0.25, Size = UDim2.new(1, 0, 0, 70) }))
            U.paint(r, "BackgroundColor3", "Panel")
            corner(r, 16)
            index("bigbutton", name, r)
            local st = new("UIStroke", { Parent = r, Thickness = 1.2, Color = U.white, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
            local sg = new("UIGradient", { Parent = st, Transparency = NumberSequence.new({ U.NSK(0, 0.3), U.NSK(0.5, 0.8), U.NSK(1, 0.8) }) })
            U.paintFn(sg, function() sg.Color = U.grad(a, b2) end)
            local wash = new("Frame", { Parent = r, BorderSizePixel = 0, BackgroundColor3 = U.white, Size = UDim2.fromScale(1, 1), ZIndex = 0 })
            corner(wash, 16)
            local wg = new("UIGradient", { Parent = wash, Transparency = NumberSequence.new({ U.NSK(0, 0.76), U.NSK(0.6, 1), U.NSK(1, 1) }) })
            U.paintFn(wg, function() wg.Color = U.grad(a, b2) end)
            U.glow(r, 92, a, 0.6, { Position = UDim2.new(0, 36, 0.5, 0) })
            local chip = new("Frame", { Parent = r, BorderSizePixel = 0, BackgroundColor3 = U.white, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0), Size = UDim2.fromOffset(44, 44) })
            corner(chip, 13)
            local cg = new("UIGradient", { Parent = chip, Rotation = 45 })
            local ic = U.icon(chip, icon or "zap", 23, U.white, { AnchorPoint = U.mid, Position = UDim2.fromScale(0.5, 0.5) })
            U.paintFn(cg, function()
                cg.Color = U.grad(a, b2)
                ic.ImageColor3 = U.onAccent()
            end)
            local tl = U.lbl(r, name, 72, 0, UDim2.new(1, -130, 0, 21), 20, "Text", Enum.Font.GothamBlack)
            local sl = U.lbl(r, sub, 72, 0, UDim2.new(1, -130, 0, 15), U.S.small, "SubText", Enum.Font.GothamMedium)
            tl.TextWrapped, sl.TextWrapped = true, true
            local go = new("Frame", { Parent = r, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(36, 36), BackgroundTransparency = 0.84 })
            U.paint(go, "BackgroundColor3", a)
            corner(go, 18)
            U.icon(go, danger and "stop" or "play", danger and 20 or 17, a, { AnchorPoint = U.mid, Position = UDim2.new(0.5, danger and 0 or 1, 0.5, 0) })
            local function fit()
                go.Visible = not U.narrow
                local side = U.narrow and 86 or 130
                local w = (U.pageW or 471) - 24 - side
                local th, sh = U.lines(name, 20, tl.Font, w) * 20, U.lines(sub, U.S.small, sl.Font, w) * U.S.small
                height(r, math.max(70, th + sh + 30))
                local top = -math.floor((th + sh + 4) / 2)
                tl.Position, tl.Size = UDim2.new(0, 72, 0.5, top - 2), UDim2.new(1, -side, 0, th + 4)
                sl.Position, sl.Size = UDim2.new(0, 72, 0.5, top + th + 2), UDim2.new(1, -side, 0, sh + 4)
            end
            fit()
            t.fits[#t.fits + 1] = fit
            local sc = new("UIScale", { Parent = r })
            local b = hitbox(r)
            U.hover(b, r)
            maid:Give(tapSignal(b, frame):Connect(function()
                tween(sc, 0.07, { Scale = 0.975 })
                task.delay(0.08, function() if r.Parent then tween(sc, 0.18, { Scale = 1 }) end end)
                U.press(r)
                safeCall(callback)
            end))
        end

        function page.Toggle(name, default, callback, desc)
            local r, entry = row(U.S.row, "toggle", name)
            local tw, th, ks = 48, 27, 21
            texts(r, name, desc, tw + 28)
            local track = new("Frame", { Parent = r, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(tw, th) })
            corner(track, 14)
            local tg = new("UIGradient", { Parent = track })
            local knob = new("Frame", { Parent = track, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), Size = UDim2.fromOffset(ks, ks), ZIndex = 2 })
            corner(knob, 11)
            local state = default and true or false
            local onPos, offPos = UDim2.new(0, tw - ks - 3, 0.5, 0), UDim2.new(0, 3, 0.5, 0)
            local light
            local function render(animate)
                tg.Color = U.grad("Accent", "Accent2")
                tg.Enabled = state
                if state and not light then light = U.glow(r, tw * 2.1, "Accent", 0.7, { Position = UDim2.new(1, -14 - tw / 2, 0.5, 0) }) end
                if light then light.Visible = state end
                local bg = state and U.white or Theme.ElementHover
                local kc = state and U.white or Theme.SubText
                if animate then
                    tween(track, 0.15, { BackgroundColor3 = bg })
                    TweenService:Create(knob, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = state and onPos or offPos, BackgroundColor3 = kc }):Play()
                else
                    track.BackgroundColor3, knob.BackgroundColor3 = bg, kc
                    knob.Position = state and onPos or offPos
                end
            end
            U.paintFn(track, function() render(false) end)
            local obj = { default = state }
            function obj.Get() return state end
            function obj.Set(v, silent)
                v = v and true or false
                if v == state then return end
                state = v
                render(true)
                if not silent then safeCall(callback, v) end
            end
            local hit = hitbox(r)
            U.hover(hit, r)
            maid:Give(tapSignal(hit, frame):Connect(function() obj.Set(not state) end))
            reg("toggle", tabName, name, obj)
            t.toggles[#t.toggles + 1] = obj
            entry.obj = obj
            return obj
        end

        function page.Slider(name, min, max, default, callback, step, suffix)
            step = step or 1
            suffix = suffix or ""
            local r, entry = row(68, "slider", name)
            local function show(v) return U.fmtNum(v, step) .. suffix end
            -- the value sits between - and +, in a pill as wide as its longest text
            local vw = 0
            for _, v in ipairs({ min, max, clampNum(min + step, min, max), clampNum(max - step, min, max) }) do
                vw = math.max(vw, U.textW(show(v), 15, Enum.Font.GothamBold))
            end
            vw = math.floor(clampNum(vw + 12, 44, 130))
            local bw, ch, cy = 34, 30, 23 -- cy: the middle of the line with the name and the value
            local pillBg = new("Frame", { Parent = r, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0, cy), Size = UDim2.fromOffset(vw + 2 * bw, ch), BackgroundTransparency = 0.45 })
            U.paint(pillBg, "BackgroundColor3", "ElementHover")
            corner(pillBg, 10)
            local side = vw + 2 * bw + 36
            local nl = U.lbl(r, U.shown[name] or name, 14, cy - 18, UDim2.new(1, -side, 0, 36), U.S.text, "Text", Enum.Font.GothamMedium)
            nl.TextWrapped = true
            local function stepBtn(icon, right, nm)
                local b = new("TextButton", { Parent = r, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -right, 0, cy), Size = UDim2.fromOffset(bw, ch + 8), Text = "",
                    AutoButtonColor = false, BackgroundTransparency = 1, Name = nm, ZIndex = 3 })
                U.icon(b, icon, 15, "SubText", { AnchorPoint = U.mid, Position = UDim2.fromScale(0.5, 0.5) })
                return b
            end
            local plus = stepBtn("plus", 12, "Plus")
            local pill = new("TextButton", { Parent = r, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -(12 + bw), 0, cy), Size = UDim2.fromOffset(vw, ch),
                Text = "", Font = Enum.Font.GothamBold, TextSize = 15, AutoButtonColor = false, BackgroundTransparency = 1, Name = "Value", ZIndex = 3 })
            U.paint(pill, "TextColor3", "Text")
            local minus = stepBtn("minus", 12 + bw + vw, "Minus")
            local box = new("TextBox", { Parent = pill, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Text = "", Font = Enum.Font.GothamBold, TextSize = 15,
                ClearTextOnFocus = true, Visible = false, PlaceholderText = "type", Name = "Type" })
            U.paint(box, "BackgroundColor3", "Bg")
            U.paint(box, "TextColor3", "Accent")
            corner(box, 7)
            local function fit()
                local th = U.lines(nl.Text, U.S.text, nl.Font, (U.pageW or 471) - 24 - side) * U.S.text
                local y = math.max(cy, math.ceil(th / 2) + 11)
                height(r, math.max(68, y + math.ceil(th / 2) + 35))
                nl.Position, nl.Size = UDim2.fromOffset(14, y - math.ceil(th / 2) - 2), UDim2.new(1, -side, 0, th + 4)
                for _, o in ipairs({ pillBg, plus, pill, minus }) do o.Position = UDim2.new(1, o.Position.X.Offset, 0, y) end
            end
            fit()
            t.fits[#t.fits + 1] = fit
            local bar = new("Frame", { Parent = r, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 1, -17), Size = UDim2.new(1, -32, 0, 5) })
            U.paint(bar, "BackgroundColor3", "ElementHover")
            corner(bar, 3)
            local fill = new("Frame", { Parent = bar, BorderSizePixel = 0, BackgroundColor3 = U.white, Size = UDim2.new(0, 0, 1, 0) })
            corner(fill, 3)
            local fg = new("UIGradient", { Parent = fill })
            U.paintFn(fg, function() fg.Color = U.grad("Accent", "Accent2") end)
            -- the knob is the loading bar's head: a white dot in a halo
            local halo = new("Frame", { Parent = bar, BorderSizePixel = 0, BackgroundTransparency = 0.74, AnchorPoint = U.mid, Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(26, 26), ZIndex = 2 })
            U.paint(halo, "BackgroundColor3", "Accent2")
            corner(halo, 13)
            local knob = new("Frame", { Parent = halo, BorderSizePixel = 0, BackgroundColor3 = U.white, AnchorPoint = U.mid, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(15, 15) })
            corner(knob, 8)
            local value = clampNum(default, min, max)
            local function render()
                local pct = max > min and (value - min) / (max - min) or 0
                fill.Size = UDim2.new(pct, 0, 1, 0)
                halo.Position = UDim2.fromScale(pct, 0.5)
                pill.Text = show(value)
            end
            render()
            local obj = {}
            function obj.Get() return value end
            function obj.Set(v, silent)
                v = tonumber(v)
                if not v or v ~= v then return end
                v = clampNum(roundTo(v, step), min, max)
                if v == value then return end
                value = v
                render()
                if not silent then safeCall(callback, v) end
            end
            local function fromX(x)
                local pct = clampNum((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
                obj.Set(min + (max - min) * pct)
            end
            -- touching the slider changes nothing by itself: a mostly sideways drag moves it, an up/down swipe scrolls the
            -- page, a clean tap sets the value on release, - and + step it, and the value can be typed
            local hitArea = new("TextButton", { Parent = r, BackgroundTransparency = 1, Position = UDim2.new(0, 6, 1, -30), Size = UDim2.new(1, -12, 0, 30),
                Text = "", AutoButtonColor = false, Name = "Track", ZIndex = 2 })
            maid:Give(hitArea.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                    U.drag = { input = input, start = input.Position, pending = true, dragging = false, frame = frame, fromX = fromX }
                end
            end))
            maid:Give(tapSignal(minus, frame):Connect(function() obj.Set(value - step) end))
            maid:Give(tapSignal(plus, frame):Connect(function() obj.Set(value + step) end))
            maid:Give(tapSignal(pill, frame):Connect(function()
                box.Text = ""
                box.Visible = true
                pcall(function() box:CaptureFocus() end)
            end))
            maid:Give(box.FocusLost:Connect(function()
                local n = tonumber((string.gsub(box.Text, "[^%d%.%-]", "")))
                box.Visible = false
                if n then obj.Set(n) end
            end))
            U.hover(hitArea, r)
            reg("slider", tabName, name, obj)
            entry.obj = obj
            return obj
        end

        function page.Dropdown(name, options, default, callback, refreshFn)
            local r, entry = row(U.S.row, "dropdown", name)
            local rw = refreshFn and 40 or 0
            local nameLbl = U.lbl(r, U.shown[name] or name, 14, 0, UDim2.new(0.44, -14, 1, 0), U.S.text, "Text", Enum.Font.GothamMedium)
            nameLbl.TextWrapped = true
            local pill = new("Frame", { Parent = r, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -(12 + rw), 0.5, 0),
                Size = UDim2.fromOffset(100, 32), BackgroundTransparency = 0.45, Name = "Value" })
            U.paint(pill, "BackgroundColor3", "ElementHover")
            corner(pill, 10)
            local valLbl = new("TextLabel", { Parent = pill, BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -40, 1, 0), Text = "",
                Font = Enum.Font.GothamBold, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
            U.icon(pill, "updown", 15, "SubText", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -9, 0.5, 0) })
            local selected = default
            local opts = options or {}
            local rb
            -- the pill hugs its text beside the name; when both do not fit on one line it moves under the name
            local function fit()
                local total = (U.pageW or 471) - 24
                local w = math.ceil(U.textW(valLbl.Text, 15, valLbl.Font)) + 44
                local left = total - w - rw - 36
                local wide = U.textW(nameLbl.Text, U.S.text, nameLbl.Font) <= left
                local under = not wide and (left < 80 or U.lines(nameLbl.Text, U.S.text, nameLbl.Font, left) > 2)
                if under then
                    local th = U.lines(nameLbl.Text, U.S.text, nameLbl.Font, total - 28) * U.S.text
                    height(r, th + 66)
                    nameLbl.Position, nameLbl.Size = UDim2.fromOffset(14, 10), UDim2.new(1, -28, 0, th + 4)
                    pill.Position, pill.Size = UDim2.new(1, -(12 + rw), 1, -27), UDim2.fromOffset(total - 24 - rw, 32)
                else
                    height(r, U.S.row)
                    nameLbl.Position, nameLbl.Size = UDim2.fromOffset(14, 0), UDim2.new(1, -(w + rw + 36), 1, 0)
                    pill.Position, pill.Size = UDim2.new(1, -(12 + rw), 0.5, 0), UDim2.fromOffset(w, 32)
                end
                if rb then rb.Position = UDim2.new(1, -12, under and 1 or 0.5, under and -27 or 0) end
            end
            local function renderValue()
                valLbl.Text = selected ~= nil and tostring(selected) or "Select"
                valLbl.TextColor3 = selected ~= nil and Theme.Text or Theme.SubText
                fit()
            end
            U.paintFn(valLbl, renderValue)
            t.fits[#t.fits + 1] = fit
            local obj = {}
            local function open()
                U.openPick({ title = name, opts = opts, selected = selected, canRefresh = refreshFn ~= nil, onPick = function(o) obj.Set(o) end, owner = obj })
            end
            function obj.Get() return selected end
            function obj.Set(v, silent)
                selected = v
                renderValue()
                if not silent then safeCall(callback, v) end
            end
            function obj.SetOptions(newOpts)
                opts = newOpts or {}
                if U.pop and U.pop.spec.owner == obj then
                    U.pop.spec.opts = opts
                    U.pop.fill(U.pop.search and string.lower(U.pop.search.Text) or nil)
                end
            end
            local hit = hitbox(r, "Open")
            hit.Size = UDim2.new(1, -(rw > 0 and rw + 8 or 0), 1, 0)
            U.hover(hit, r)
            maid:Give(tapSignal(hit, frame):Connect(open))
            if refreshFn then
                rb = new("TextButton", { Parent = r, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
                    Size = UDim2.fromOffset(34, 32), Text = "", AutoButtonColor = false, BackgroundTransparency = 0.86, ZIndex = 3, Name = "Refresh" })
                U.paint(rb, "BackgroundColor3", "Accent")
                corner(rb, 10)
                fit()
                local ri = U.icon(rb, "refresh", 16, "Accent", { AnchorPoint = U.mid, Position = UDim2.fromScale(0.5, 0.5) })
                maid:Give(tapSignal(rb, frame):Connect(function()
                    ri.Rotation = 0
                    TweenService:Create(ri, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Rotation = 360 }):Play()
                    local ok, res = pcall(refreshFn)
                    if ok and type(res) == "table" then
                        obj.SetOptions(res)
                        notify("Refreshed", name .. ": " .. #res .. " entries", "ok")
                    else
                        Log.add("err", "refresh " .. name .. ": " .. tostring(res))
                        win.Notify(name, "The list could not be read again. Details in Console.", "err")
                    end
                end))
            end
            reg("dropdown", tabName, name, obj)
            entry.obj = obj
            return obj
        end

        function page.TextBox(name, placeholder, callback)
            local r = row(U.S.row, "textbox", name)
            local nl = U.lbl(r, name, 14, 0, UDim2.new(0.44, -20, 1, 0), U.S.text, "Text", Enum.Font.GothamMedium)
            nl.TextWrapped = true
            local holder = new("Frame", { Parent = r, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
                Size = UDim2.new(0.56, -12, 0, 32), BackgroundTransparency = 0.35 })
            U.paint(holder, "BackgroundColor3", "Bg")
            corner(holder, 10)
            -- a narrow page puts the field under the name
            local function fit()
                local total = (U.pageW or 471) - 24
                local under = U.narrow or U.lines(name, U.S.text, nl.Font, total * 0.44 - 20) > 2
                height(r, under and 83 or U.S.row)
                nl.Position, nl.Size = UDim2.fromOffset(14, under and 10 or 0), under and UDim2.new(1, -28, 0, 21) or UDim2.new(0.44, -20, 1, 0)
                holder.Position, holder.Size = UDim2.new(1, -12, under and 1 or 0.5, under and -27 or 0), under and UDim2.new(1, -24, 0, 32) or UDim2.new(0.56, -12, 0, 32)
            end
            fit()
            t.fits[#t.fits + 1] = fit
            local st = new("UIStroke", { Parent = holder, Thickness = 1, Transparency = 0.55, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
            U.paint(st, "Color", "Stroke")
            local tb = new("TextBox", { Parent = holder, BackgroundTransparency = 1, Position = UDim2.fromOffset(11, 0), Size = UDim2.new(1, -22, 1, 0), Text = "",
                PlaceholderText = placeholder or "", Font = Enum.Font.GothamMedium, TextSize = 15, ClearTextOnFocus = false,
                TextXAlignment = Enum.TextXAlignment.Left, ClipsDescendants = true })
            U.paint(tb, "TextColor3", "Text")
            U.paint(tb, "PlaceholderColor3", "SubText")
            maid:Give(tb.Focused:Connect(function() tween(st, 0.14, { Color = Theme.Accent, Transparency = 0.1 }) end))
            maid:Give(tb.FocusLost:Connect(function(enter)
                tween(st, 0.14, { Color = Theme.Stroke, Transparency = 0.55 })
                if callback then safeCall(callback, tb.Text, enter) end
            end))
            return { Get = function() return tb.Text end, Set = function(s) tb.Text = tostring(s) end }
        end

        -- the log: a preview of the newest lines, hung from its lower edge. It does not scroll itself (on a phone that
        -- would catch every swipe meant for the page); a tap opens the whole log
        function page.LogView()
            local r = row(184, "log", nil, true)
            local well = new("TextButton", { Parent = r, BorderSizePixel = 0, BackgroundTransparency = 0.45, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, -12),
                Text = "", AutoButtonColor = false, ClipsDescendants = true, Name = "Log" })
            U.paint(well, "BackgroundColor3", "Bg")
            corner(well, 10)
            local l = new("TextLabel", { Parent = well, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -6), Text = "",
                Font = Enum.Font.Code, TextSize = 14, TextWrapped = true, RichText = true,
                TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Bottom })
            U.paint(l, "TextColor3", "SubText")
            local chip = new("Frame", { Parent = well, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(28, 28), ZIndex = 2 })
            U.paint(chip, "BackgroundColor3", "ElementHover")
            corner(chip, 9)
            U.icon(chip, "expand", 15, "Accent", { AnchorPoint = U.mid, Position = UDim2.fromScale(0.5, 0.5) })
            local last = ""
            local function show()
                local rich, plain = U.richLog(last, 2500) -- more than the preview can show
                l.Text = rich
                l.Size = UDim2.new(1, -20, 0, U.lines(plain, 14, l.Font, (U.pageW or 471) - 24 - 24 - 20) * 14 + 4)
                if U.pop and U.pop.log then U.pop.log(U.richLog(last)) end
            end
            U.paintFn(l, show)
            t.fits[#t.fits + 1] = show
            U.hover(well, r)
            maid:Give(tapSignal(well, frame):Connect(function() U.openLog(U.richLog(last)) end))
            return { tab = tabName, Set = function(text)
                last = tostring(text)
                show()
            end }
        end

        return page
    end

    -- the log, coloured by kind; text is escaped for rich text and capped so a long session stays light
    U.logColors = { err = "Bad", warn = "Warn", ok = "Good", cmd = "Accent", quest = "Accent2", raid = "Accent2", christmas = "Accent2" }
    function U.esc(s)
        s = string.gsub(s, "&", "&amp;")
        s = string.gsub(s, "<", "&lt;")
        s = string.gsub(s, ">", "&gt;")
        return s
    end
    function U.richLog(text, most)
        most = most or 12000 -- Roblox draws no more than 16384 characters of a label
        if #text > most then
            text = string.gsub(string.sub(text, -most), "^[\128-\191]+", "") -- never from the middle of a character
            local cut = string.find(text, "\n", 1, true)
            if cut then text = string.sub(text, cut + 1) end
        end
        local out, lines = {}, {}
        for line in string.gmatch(text, "[^\n]+") do
            lines[#lines + 1] = line
            local kind = string.match(line, "^%[([%w%-]+)%]")
            local key = kind and U.logColors[kind]
            local e = U.esc(line)
            if key then
                local c = Theme[key]
                e = string.format('<font color="#%02X%02X%02X">%s</font>', math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5), e)
            end
            out[#out + 1] = e
        end
        return table.concat(out, "\n"), table.concat(lines, "\n")
    end

    function win.Tab(name)
        local m = U.meta[name] or { "MORE", "layers", "" }
        local cat = U.category(m[1])
        local btn = new("TextButton", { Parent = U.side, BorderSizePixel = 0, BackgroundColor3 = U.white, BackgroundTransparency = 1, Size = UDim2.new(1, -16, 0, U.S.tab),
            Text = "", AutoButtonColor = false, Name = "tab:" .. name })
        corner(btn, 10)
        local icon = U.icon(btn, m[2], 18, Theme.SubText, { AnchorPoint = U.mid, Position = UDim2.new(0, 20, 0.5, 0) })
        local lbl = new("TextLabel", { Parent = btn, BackgroundTransparency = 1, Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -56, 1, 0), Text = m[4] or name,
            Font = Enum.Font.GothamMedium, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
        local dot = new("Frame", { Parent = btn, BorderSizePixel = 0, AnchorPoint = U.mid, Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(6, 6), Visible = false })
        corner(dot, 3)
        local page = U.newScroller(U.content)
        page.Visible = false
        page.Name = "page:" .. name
        local t = { name = name, btn = btn, icon = icon, lbl = lbl, dot = dot, page = page, meta = m, toggles = {}, fits = {}, live = {}, fitted = U.pageW .. "/" .. U.scale.Scale,
            idx = table.find(U.tabOrder, name) or 100 + #U.tabs }
        U.tabs[#U.tabs + 1] = t
        cat.tabs[#cat.tabs + 1] = t
        U.paintFn(btn, function() U.styleTab(t) end)
        if not U.mobile then
            maid:Give(btn.MouseEnter:Connect(function() if U.current ~= t then btn.BackgroundTransparency = 0.95 end end))
            maid:Give(btn.MouseLeave:Connect(function() btn.BackgroundTransparency = 1 end))
        end
        maid:Give(tapSignal(btn, U.side):Connect(function()
            btn.BackgroundTransparency = 1
            U.select(t)
        end))
        if #U.tabs == 1 or name == U.startTab then U.select(t) end
        return U.makePage(t)
    end
    function win.SelectTab(name)
        for _, o in ipairs(U.tabs) do
            if o.name == name then
                win.SetVisible(true)
                U.select(o)
                return true
            end
        end
        return false
    end
    -- true while that tab is on screen: the status loop only refreshes what can be seen
    function win.Showing(name)
        return main.Visible and not U.searching and U.current ~= nil and U.current.name == name
    end
    function win.CurrentTab() return U.current and U.current.name or nil end
    -- dots on the tabs where a feature you switched on is running, a count under the brand, and a turning ring on the
    -- ball and the logo while a farm runs
    function win.RefreshBadges(farming)
        local running = 0
        for _, t in ipairs(U.tabs) do
            local on = false
            for _, o in ipairs(t.toggles) do
                if not o.default and o.Get() then
                    on = true
                    running = running + 1
                end
            end
            if t.dot.Visible ~= on then t.dot.Visible = on end
        end
        U.busy = farming == true
        if U.badge.Visible ~= U.busy then
            U.badge.Visible, U.ballRingFrame.Visible, U.ballGlow.Visible = U.busy, U.busy, U.busy
        end
        U.runCount = running
        U.showStatus()
    end
    function win.ThemeNames() return table.clone(U.themeOrder) end
    function win.ThemeName() return U.themeName end
    function win.SetTheme(name)
        if not U.setTheme(name) then return false end
        U.prefs.theme = name
        U.savePrefs()
        return true
    end
    function win.SidebarMini() return U.prefs.mini == true end
    function win.SetSidebarMini(v)
        U.prefs.mini = v and true or nil
        U.savePrefs()
        U.relayout()
        local e = X.regFind and X.regFind("Misc/Sidebar")
        local want = v and "Icons only" or "Full"
        if e and e.obj.Get() ~= want then e.obj.Set(want, true) end
    end
    function win.ResetLayout()
        U.userSized, U.placed = false, false
        U.prefs.size, U.prefs.pos = nil, nil
        U.savePrefs()
        U.onViewport(U.vp)
    end
    function win.Finish()
        U.built = true
        U.relayout()
        for _, t in ipairs(U.tabs) do t.measure() end
    end

    U.onViewport(U.vp)
    local function watchCamera(camera)
        if camera then
            maid:Give(camera:GetPropertyChangedSignal("ViewportSize"):Connect(function() U.onViewport(camera.ViewportSize) end))
            U.onViewport(camera.ViewportSize)
        end
    end
    watchCamera(Workspace.CurrentCamera)
    maid:Give(Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function() watchCamera(Workspace.CurrentCamera) end))

    U.artWatch()
    win.U = U
    return win
end

-- ============================================================================
-- Build tabs and wire features
-- ============================================================================
local win = buildUI()
X.registry = win.Registry
function X.regFind(key)
    for _, e in ipairs(win.Registry) do
        if e.key == key then return e end
    end
    return nil
end
notify = function(title, text, kind)
    Log.add(kind or "info", title .. ": " .. text)
    if not State.muteToasts or kind == "err" or kind == "warn" then win.Notify(title, text, kind) end
end

Farm.valid = (function()
    local valid, errors = validateQuests(Config.Quests)
    for _, e in ipairs(errors) do Log.add("warn", e) end
    return valid
end)()
QuestDB.rebuild()

-- Info tab
local infoTab = win.Tab("Info")
;(function()
    local order = { "level", "sea", "fruit", "race", "melee", "sword", "gun", "beli", "bounty", "server", "device", "session", "plan",
        "position", "vitals", "uptime", "place", "nearby", "gains", "tools", "clock", "perf" }
    local groups = {
        { "Account", { { "level", "Level" }, { "sea", "Sea" }, { "fruit", "Fruit" }, { "race", "Race" } } },
        { "Gear", { { "melee", "Melee" }, { "sword", "Sword" }, { "gun", "Gun" }, { "tools", "Tools" } } },
        { "Session", { { "session", "Farm" }, { "plan", "Quest" }, { "gains", "Gained" }, { "uptime", "Hub running" } } },
        { "Character", { { "position", "Position" }, { "vitals", "Health" }, { "nearby", "Players near" } } },
        { "Server", { { "server", "Players" }, { "place", "Place" }, { "device", "Device" }, { "clock", "World time" }, { "perf", "Performance" } } },
    }
    -- the copied text keeps whole lines; the cards show the value without the name in front
    local prefix = { level = "Level: ", sea = "Sea: ", fruit = "Fruit: ", race = "Race: ", melee = "Melee: ", sword = "Sword: ", gun = "Gun: ",
        beli = "Beli: ", bounty = "Bounty/Honor: ", server = "Players: ", session = "Farm session: ", plan = "Quest: ", position = "Position: ",
        uptime = "Hub running: ", nearby = "Players within 300 st: ", gains = "This session: ", tools = "Tools: ", clock = "World time: " }
    local cardOf, texts = {}, {}
    local banner = infoTab.Banner()
    local tiles = infoTab.Tiles({ { "beli", "coins", "Beli" }, { "frags", "gem", "Fragments" }, { "bounty", "trophy", "Bounty" }, { "kills", "swords", "Kills" } })
    for _, g in ipairs(groups) do
        local c = infoTab.InfoCard(g[1], g[2])
        for _, row in ipairs(g[2]) do cardOf[row[1]] = c end
    end
    local function setLine(key, text)
        texts[key] = text
        local p = prefix[key]
        if cardOf[key] then cardOf[key].Set(key, (p and string.sub(text, 1, #p) == p) and string.sub(text, #p + 1) or text) end
    end
    function X.infoUpdate()
        local data = LocalPlayer:FindFirstChild("Data")
        local level, points = Res.Level(), Res.Points()
        local function num(n)
            local v = numberValue(data, n)
            return v and string.format("%.0f", v) or "?"
        end
        setLine("level", "Level: " .. (level and string.format("%.0f", level) or "?") .. "  •  Points: " .. (points and string.format("%.0f", points) or "?"))
        setLine("sea", "Sea: " .. (Config.Places[game.PlaceId] or "unknown place"))
        local fruit = X.stringValue(data, "DevilFruit")
        setLine("fruit", "Fruit: " .. ((fruit and fruit ~= "") and fruit or "none or unknown") .. "  •  Tools: " .. X.toolNames("Devil Fruit"))
        local race = X.stringValue(data, "Race")
        setLine("race", "Race: " .. ((race and race ~= "") and race or "unknown"))
        setLine("melee", "Melee: " .. X.toolNames("Melee"))
        setLine("sword", "Sword: " .. X.toolNames("Sword"))
        setLine("gun", "Gun: " .. X.toolNames("Gun"))
        setLine("beli", "Beli: " .. num("Beli") .. "  •  Fragments: " .. num("Fragments"))
        local function short(v) return v and win.U.short(v) or "?" end
        tiles.Set("beli", short(numberValue(data, "Beli")))
        tiles.Set("frags", short(numberValue(data, "Fragments")))
        tiles.Set("kills", short(Farm.kills or 0))
        local gained = level and X.startLevel and level - X.startLevel or 0
        banner.Set(level and string.format("%.0f", level) or "?", (gained > 0 and string.format("+%.0f this session", gained)) or (points and points > 0 and string.format("%.0f points to spend", points)) or "",
            Config.Places[game.PlaceId] or "unknown place")
        local ls = LocalPlayer:FindFirstChild("leaderstats")
        local bounty = numberValue(ls, "Bounty/Honor")
        setLine("bounty", "Bounty/Honor: " .. (bounty and string.format("%.0f", bounty) or "?"))
        tiles.Set("bounty", short(bounty))
        setLine("server", "Players: " .. #Players:GetPlayers() .. "/" .. Players.MaxPlayers .. "  •  Ping: " .. (function() local p = X.pingMs() return p and string.format("%.0f ms", p) or "?" end)())
        setLine("device", Platform.name .. "  •  " .. Platform.executor)
        if Loops.farm and Farm.startedAt then
            setLine("session", string.format("Farm session: %d kills in %d min", Farm.kills, math.floor((os.clock() - Farm.startedAt) / 60)))
        else
            setLine("session", "Farm session: idle")
        end
        setLine("plan", "Quest: " .. QuestDB.describe(level))
        local hrp, hum = getHRP(), getHum()
        if hrp then
            local p = hrp.Position
            setLine("position", string.format("Position: %.0f, %.0f, %.0f", p.X, p.Y, p.Z))
        else
            setLine("position", "Position: no character")
        end
        local energy = LocalPlayer.Character and numberValue(LocalPlayer.Character, "Energy")
        if hum then
            setLine("vitals", string.format("HP %.0f/%.0f  •  Energy: %s", hum.Health, hum.MaxHealth, energy and string.format("%.0f", energy) or "?"))
        else
            setLine("vitals", "HP: no character")
        end
        local up = os.clock() - X.startClock
        setLine("uptime", string.format("Hub running: %dm %02ds", math.floor(up / 60), math.floor(up % 60)))
        setLine("place", string.format("Place %s v%s  •  Job %s", tostring(game.PlaceId), tostring(game.PlaceVersion), string.sub(game.JobId, 1, 8)))
        local count, nearest = 0, nil
        for _, pl in ipairs(Players:GetPlayers()) do
            local r = pl ~= LocalPlayer and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
            if r and hrp then
                local d = (r.Position - hrp.Position).Magnitude
                if d <= 300 then count = count + 1 end
                if not nearest or d < nearest then nearest = d end
            end
        end
        setLine("nearby", string.format("Players within 300 st: %d  •  Nearest: %s", count, nearest and string.format("%.0f st", nearest) or "none"))
        local function signed(n) return (n >= 0 and "+" or "") .. string.format("%.0f", n) end
        local beli = numberValue(data, "Beli")
        setLine("gains", "This session: level " .. ((level and X.startLevel) and signed(level - X.startLevel) or "?") .. ", beli " .. ((beli and X.startBeli) and signed(beli - X.startBeli) or "?"))
        setLine("tools", string.format("Tools: %d melee, %d sword, %d gun, %d fruit",
            #toolsOfType("Melee"), #toolsOfType("Sword"), #toolsOfType("Gun"), #toolsOfType("Devil Fruit")))
        local ct = Lighting.ClockTime
        setLine("clock", string.format("World time: %02d:%02d", math.floor(ct) % 24, math.floor((ct % 1) * 60)))
        local okm, mem = pcall(function() return game:GetService("Stats"):GetTotalMemoryUsageMb() end)
        setLine("perf", string.format("FPS %.0f  •  Memory %s", X.fps, okm and type(mem) == "number" and string.format("%.0f MB", mem) or "?"))
    end
    infoTab.Button("Copy info", function()
        local parts = {}
        for _, key in ipairs(order) do parts[#parts + 1] = texts[key] or "" end
        if copyText(table.concat(parts, "\n")) then notify("Info", "Copied.", "ok") else notify("Info", "No clipboard API.", "err") end
    end)
    X.infoUpdate()
end)()

-- Farm tab
local farmTab = win.Tab("Farm")
farmTab.Section("Target")
farmTab.Dropdown("Mob", listEnemyNames(), nil, function(v) State.mob = v end, listEnemyNames)
farmTab.Dropdown("Weapon", WeaponTypes, State.weaponType, function(v) State.weaponType = v end)
-- how fast hits are sent. Auto measures and keeps the fastest speed the server still counts; the others are a ceiling the
-- hub climbs to step by step (X.speedRamp).
farmTab.Dropdown("Hit speed", X.hitSpeedNames, State.hitSpeed, function(v)
    local wasGod = State.hitSpeed == "God mode"
    State.hitSpeed = v
    -- 9.2: God mode is the hit storm (vihieufarm's loop, every frame, every body part) at up to 6 calls a frame
    if v == "God mode" then
        State.stormCalls, State.stormAuto = 6, true
        local e = X.regFind("Farm/Storm calls per frame")
        if e then pcall(e.obj.Set, 6) end
        e = X.regFind("Farm/Hit storm")
        if e then pcall(e.obj.Set, true) else X.setStorm(true) end -- saved settings: the storm switch is built further down
    elseif wasGod then
        local e = X.regFind("Farm/Hit storm")
        if e then pcall(e.obj.Set, false) end
    end
    X.fast.capUntil, X.fast.capWait, X.fast.capLevel, X.fast.caps, X.fast.rampOk = nil, nil, nil, 0, nil
    if UI.hitSpeedLbl then UI.hitSpeedLbl.Set(X.hitSpeedHelp(v)) end
    if X.fast.phase ~= "use" and X.fast.method ~= "none" then X.startSearch(os.clock()) end
end)
UI.hitSpeedLbl = farmTab.Label(X.hitSpeedHelp(State.hitSpeed))
farmTab.Section("Auto farm")
local farmMobToggle = farmTab.Toggle("Auto farm selected mob", false, function(v)
    State.farmMob = v
    refreshFarmLoop()
end, "Bosses work if they spawn in workspace.Enemies")
local levelToggle
levelToggle = farmTab.Toggle("Auto farm by level", false, function(v)
    if v then
        if QuestDB.count() == 0 then
            notify("Auto farm by level", "No quest data: the game's Quests module was not readable and Config.Quests is empty. See Misc > Resolver status.", "err")
            levelToggle.Set(false, true)
            return
        end
        if not Res.CommF() then
            notify("Auto farm by level", "CommF_ remote not found; cannot start quests.", "err")
            levelToggle.Set(false, true)
            return
        end
    end
    State.levelFarm = v
    refreshFarmLoop()
end, "Quests come from the game module + Config.Quests")
local farmAnyToggle = farmTab.Toggle("Auto farm nearest (any mob)", false, function(v)
    State.farmAny = v
    refreshFarmLoop()
end, "Ignores the mob selection; walks to spawns if none is alive")
farmTab.Section("Settings")
farmTab.Toggle("Dodge when I lose HP", State.autoDodge, function(v) State.autoDodge = v end, "Goes higher and keeps hitting; leaves only when HP is really low")
farmTab.Slider("Height above mob", 2, 45, State.height, function(v) State.height = v end, 1, " st")
farmTab.Slider("Travel speed (uncalibrated)", 50, 375, State.speed, function(v) State.speed = v end, 5, " st/s")
farmTab.Toggle("Teleport and reset (islands)", false, function(v) State.tpReset = v end,
    "Island trips longer than " .. Config.TpReset.MinDistance .. " studs (World > Teleport to island, quests, mob spawns): dies on the island and respawns there. Never for gifts, chimneys, Santa, the sea, raids or bosses")
farmTab.Button("Test teleport and reset now", function()
    task.spawn(function()
        local ok = X.tpr.testTrip()
        notify("Teleport and reset test", tostring(X.tpr.last or "see Console"), ok and "ok" or "warn")
    end)
end)
farmTab.Dropdown("Reset method", { "Auto", "Die there", "Touch spawn", "Set spawn" }, State.tpResetMethod, function(v)
    State.tpResetMethod = v
    X.tpr.failed = {}
end)
farmTab.Slider("Respawn wait, at most (uncalibrated)", 5, 60, State.tpRespawnWait, function(v) State.tpRespawnWait = v end, 1, " s")
UI.tprLbl = farmTab.Label("Teleport and reset: not used yet")
farmTab.Toggle("Stay above the sea", State.waterSafe, function(v) State.waterSafe = v end,
    "Every trip crosses the sea at least " .. Config.WaterSafe.Height .. " studs above it and comes down only over land; when a trip ends over the sea you float there until you move")
UI.waterLbl = farmTab.Label("Stay above the sea: on")
farmTab.Toggle("Use portals (requestEntrance)", State.portals, function(v) State.portals = v end,
    "Quest, farm and island trips to a portal area (Cursed Ship, Underwater City, Upper Skylands, Sea 3 entrances) ask the server once for that entrance instead of flying across the sea. Positions from vihieufarm, unverified; when the server does not move you it flies")
UI.portalLbl = farmTab.Label("Portals: not used yet")
farmTab.Slider("Attack interval (uncalibrated)", 0.01, 1, State.attackInterval, function(v) State.attackInterval = v end, 0.01, " s")
farmTab.Toggle("Auto equip weapon", true, function(v) State.autoEquip = v end)
farmTab.Toggle("Auto Haki", false, function(v)
    State.autoHaki = v
    Farm.hakiTries = 0
end, "Uses recalled command, unverified")
farmTab.Toggle("Bring mobs", false, function(v)
    State.bring = v
    if v and Cap.hiddenprop then
        pcall(function() sethiddenproperty(LocalPlayer, "SimulationRadius", math.huge) end)
    elseif v then
        notify("Bring mobs", "sethiddenproperty missing; mobs may not move for the server.", "err")
    end
end, "Needs network ownership of mobs")
farmTab.Toggle("Bring every kind of mob", false, function(v) State.bringAll = v end,
    "Bring mobs pulls every enemy in the bring radius onto your target, not only the quest mob, so one hit reaches all of them")

;(function()
    local bossToggle = farmTab.Toggle("Auto farm strongest enemy (bosses)", false, function(v)
        State.farmBoss = v
        refreshFarmLoop()
    end, "Targets the highest max-HP enemy alive")
    Farm.syncToggles = function()
        farmMobToggle.Set(false, true)
        farmAnyToggle.Set(false, true)
        levelToggle.Set(false, true)
        bossToggle.Set(false, true)
    end
    farmTab.Section("Targeting")
    farmTab.Dropdown("Target priority", { "Nearest", "Lowest HP", "Highest HP" }, State.targetPriority, function(v) State.targetPriority = v end)
    farmTab.Dropdown("Hover position", { "Above", "Behind", "Below" }, State.hoverMode, function(v) State.hoverMode = v end)
    farmTab.Slider("Ignore targets farther than (0 = off)", 0, 2000, State.maxTargetDist, function(v) State.maxTargetDist = v end, 50, " st")
    farmTab.Section("Weapons and skills")
    farmTab.Toggle("Rotate weapon types", false, function(v) State.weaponRotate = v end, "Cycles the types you own")
    farmTab.Slider("Rotate every", 5, 120, State.rotateEvery, function(v) State.rotateEvery = v end, 1, " s")
    for _, k in ipairs({ "Z", "X", "C", "V", "F" }) do
        farmTab.Toggle("Auto skill " .. k, false, function(v)
            State["skill" .. k] = v
            X.refreshSkillLoop()
        end)
    end
    farmTab.Slider("Skill cycle interval", 0.5, 10, State.skillEvery, function(v) State.skillEvery = v end, 0.1, " s")
    farmTab.Slider("Key hold time", 0.05, 1, State.skillHold, function(v) State.skillHold = v end, 0.05, " s")
    farmTab.Section("Kill aura")
    farmTab.Toggle("Kill aura", false, function(v)
        State.aura = v
        if v then
            startLoop("aura", 0.02, auraTick)
            if State.auraPull and Cap.hiddenprop then
                pcall(function() sethiddenproperty(LocalPlayer, "SimulationRadius", math.huge) end)
            end
        else
            if not farmActive() then stopLoop("aura") end
            Aura.hasTarget = false
        end
    end, "On by default: hits every enemy that comes in range")
    do
        local e = X.regFind("Farm/Kill aura")
        if e then e.obj.Set(true) end
    end
    farmTab.Slider("Aura range (uncalibrated)", 10, 150, State.auraRange, function(v) State.auraRange = v end, 5, " st")
    farmTab.Toggle("Face nearest enemy (when standing still)", false, function(v) State.auraFace = v end)
    farmTab.Toggle("Pull enemies in front of me", false, function(v)
        State.auraPull = v
        if v and State.aura and Cap.hiddenprop then
            pcall(function() sethiddenproperty(LocalPlayer, "SimulationRadius", math.huge) end)
        elseif v and not Cap.hiddenprop then
            notify("Kill aura", "sethiddenproperty missing; pulled mobs may not move for the server.", "err")
        end
    end, "Needs network ownership of mobs")
    farmTab.Slider("Pull distance", 3, 20, State.auraPullDist, function(v) State.auraPullDist = v end, 1, " st")
    farmTab.Section("Safety")
    farmTab.Slider("Retreat below HP % (0 = off)", 0, 80, State.safeHP, function(v) State.safeHP = v end, 5, "%")
    farmTab.Slider("Pause if a player is within (0 = off)", 0, 300, State.pauseNearPlayers, function(v) State.pauseNearPlayers = v end, 10, " st")
    farmTab.Slider("Auto stop after (0 = off)", 0, 240, State.farmTimer, function(v) State.farmTimer = v end, 5, " min")
    farmTab.Section("Fast attack")
    farmTab.Toggle("Fast attack", true, function(v) X.enableFast(v) end, "Tries every way to hit and keeps the one that does damage")
    X.enableFast(true)
    farmTab.Dropdown("Fast attack mode", { "Auto", "Net", "Controller", "Replay", "Burst" }, State.fastMode, function(v) State.fastMode = v end)
    farmTab.Toggle("No hit cooldown", true, function(v) State.noCooldown = v end, "Clears stun, busy and cooldown blocks so hits never pause")
    X.loadWay()
    farmTab.Slider("Hit range", 20, 120, State.fastHitbox, function(v) State.fastHitbox = v end, 5, " st")
    farmTab.Slider("Multi-target hits", 1, 20, State.fastMulti, function(v) State.fastMulti = v end, 1, " mobs")
    farmTab.Section("Hit storm")
    farmTab.Toggle("Hit storm", State.storm == true, function(v) X.setStorm(v) end, "Every frame: one hit on every body part of every mob in range (vihieufarm style, no measuring)")
    farmTab.Slider("Storm calls per frame", 1, 6, State.stormCalls, function(v) State.stormCalls = v end, 1, "x")
    farmTab.Slider("God mode hits per second", 4, 60, State.godRate, function(v) State.godRate = v end, 1, "/s")
    farmTab.Toggle("God mode: also hit players", false, function(v) State.godPlayers = v end, "vihieufarm's first loop also hits workspace.Characters (other players); off = mobs only")
    farmTab.Toggle("Storm: auto calls", true, function(v) State.stormAuto = v end, "Climbs to the slider's number only while damage keeps going up; off = always the slider's number")
    farmTab.Slider("Storm range", 10, 120, State.stormRange, function(v) State.stormRange = v end, 5, " st")
    farmTab.Toggle("Storm: keyed twin hit", true, function(v) State.stormKeyed = v end, "Also sends the keyed RegisterHit copy (Config.HitKey)")
    farmTab.Toggle("Storm: weapon click remote", true, function(v) State.stormClick = v end, "Fruits with LeftClickRemote also fire it at each mob")
    UI.stormLbl = farmTab.Label("Hit storm: off")
    farmTab.Section("Freeze mobs")
    farmTab.Toggle("Freeze mobs", false, function(v) X.setFreezeMobs(v) end, "Mobs you simulate stand still where they are (or where Bring mobs put them)")
    farmTab.Slider("Freeze radius", 30, 400, State.freezeRadius, function(v) State.freezeRadius = v end, 10, " st")
    UI.freezeLbl = farmTab.Label("Freeze mobs: off")
    UI.fastLbl = farmTab.Label("Fast attack: idle")
    farmTab.Button("Test fast attack on nearest enemy", function()
        local m = findNearestEnemy(nil)
        if not m then notify("Fast attack", "No enemy is alive in workspace.Enemies.", "err") return end
        local before = X.fast.hits
        task.spawn(function()
            for _ = 1, 60 do
                if not enemyOk(m) then break end
                X.attackStep(m)
                task.wait(0.1)
            end
            local ok = X.fast.hits > before
            notify("Fast attack", ok and "Hits land. " .. X.fastStatus() or "No damage in 6 s. Stand next to an enemy and hit it once yourself.", ok and "ok" or "warn")
        end)
    end)
    farmTab.Button("Forget learned attack calls", function()
        X.fast.hit, X.fast.pre, X.fast.recentPre, X.fast.best, X.fast.method, X.fast.saved = nil, nil, nil, nil, "none", nil
        notify("Fast attack", "Cleared. It will learn again from your next normal attacks.", "ok")
    end)
    farmTab.Section("Attacking")
    farmTab.Toggle("Auto attack while farming", true, function(v) State.farmAutoAttack = v end, "Swings whenever a target is close")
    UI.attackLbl = farmTab.Label("No attack sent yet")
    farmTab.Button("Test attack now", function()
        attackOnce()
        notify("Attack test", "Swung " .. tostring(State.lastAttackTool) .. ". Did your character swing?")
    end)
    farmTab.Section("Session")
    UI.farmStatLbl = farmTab.Label("Farm idle")
    farmTab.Button("Reset session stats", function()
        Farm.kills = 0
        Farm.startedAt = os.clock()
    end)
end)()

;(function()
    farmTab.Section("More farm controls")
    farmTab.TextBox("Ignore mobs named", "Bandit, Monkey", function(text)
        State.ignoreMobs = {}
        for name in string.gmatch(text, "[^,]+") do
            local n = string.lower((string.gsub(name, "^%s*(.-)%s*$", "%1")))
            if n ~= "" then State.ignoreMobs[n] = true end
        end
    end)
    farmTab.Slider("Stop at level (0 = off)", 0, 3000, State.stopLevel, function(v) State.stopLevel = v end, 10)
    farmTab.Slider("Stop after kills (0 = off)", 0, 5000, State.stopKills, function(v) State.stopKills = v end, 10)
    farmTab.Slider("Bring radius", 50, 600, State.bringRadius, function(v) State.bringRadius = v end, 10, " st")
    farmTab.Button("Teleport to nearest enemy", function()
        local m = findNearestEnemy(nil)
        if not m then notify("Farm", "No enemy is alive in workspace.Enemies.", "err") return end
        travelTo(hoverCF(m.HumanoidRootPart))
    end)
end)()

;(function()
    farmTab.Section("Targeting extras")
    farmTab.Button("Skip the current target for 20 seconds", function()
        if Farm.target then
            Farm.blacklist[Farm.target] = os.clock() + 20
            Farm.target = nil
        end
    end)
    farmTab.Slider("Skip mobs above this max HP (0 = off)", 0, 5000000, State.maxMobHP, function(v) State.maxMobHP = v end, 1000)
    farmTab.TextBox("Mob queue (exact names)", "Bandit, Monkey", function(text)
        State.queue = {}
        for name in string.gmatch(text, "[^,]+") do
            local n = string.gsub(name, "^%s*(.-)%s*$", "%1")
            if n ~= "" then State.queue[#State.queue + 1] = n end
        end
        X.queueIdx, X.queueBase = 1, Farm.kills
    end)
    farmTab.Slider("Kills per queued mob", 1, 200, State.queueKills, function(v) State.queueKills = v end, 1)
    UI.farmTargetLbl = farmTab.Label("Target: none")
    farmTab.Toggle("F6 toggles farm nearest (PC)", false, function(v) State.farmHotkey = v end, Platform.mobile and "PC only" or "Press F6 in game")
    maid:Give(UserInputService.InputBegan:Connect(function(input, processed)
        if processed or not State.farmHotkey or Platform.mobile then return end
        if input.KeyCode == Enum.KeyCode.F6 then
            local e = X.regFind("Farm/Auto farm nearest (any mob)")
            if e then e.obj.Set(not e.obj.Get()) end
        end
    end))
end)()


-- Farm expansion: 15 working inspection and session controls
-- These controls use the script's existing enemy, inventory, movement and logging helpers.
;(function()
    farmTab.Section("Farm utilities")

    farmTab.Button("Scan live enemies", function()
        local folder = Res.Enemies()
        local alive, total = 0, folder and #folder:GetChildren() or 0
        if folder then
            for _, m in ipairs(folder:GetChildren()) do
                if enemyOk(m) then alive = alive + 1 end
            end
        end
        notify("Enemy scan", string.format("%d alive / %d models in Workspace.Enemies", alive, total), "ok")
    end)

    farmTab.Button("Copy enemy name list", function()
        local names = listEnemyNames()
        local value = #names > 0 and table.concat(names, "\n") or "No enemy names found"
        if copyText(value) then notify("Enemy scan", "Copied " .. #names .. " unique name(s).", "ok")
        else notify("Enemy scan", value, "info") end
    end)

    farmTab.Button("Log live enemy health", function()
        local folder = Res.Enemies()
        local count = 0
        if folder then
            for _, m in ipairs(folder:GetChildren()) do
                if enemyOk(m) then
                    local h = m:FindFirstChildOfClass("Humanoid")
                    Log.add("farm-scan", string.format("%s | HP %.0f/%.0f", m.Name, h.Health, h.MaxHealth))
                    count = count + 1
                end
            end
        end
        notify("Enemy scan", count .. " enemy record(s) added to Console.", "ok")
    end)

    farmTab.Button("Copy nearest enemy name", function()
        local m = findNearestEnemy(nil)
        if not m then notify("Farm", "No valid enemy is nearby.", "err") return end
        if copyText(m.Name) then notify("Farm", "Copied " .. m.Name, "ok") else notify("Farm", m.Name) end
    end)

    farmTab.Button("Copy nearest enemy coordinates", function()
        local m = findNearestEnemy(nil)
        local root = m and m:FindFirstChild("HumanoidRootPart")
        if not root then notify("Farm", "No valid enemy is nearby.", "err") return end
        local p = root.Position
        local value = string.format("%s: %.1f, %.1f, %.1f", m.Name, p.X, p.Y, p.Z)
        if copyText(value) then notify("Farm", "Enemy coordinates copied.", "ok") else notify("Farm", value) end
    end)

    farmTab.Button("Log nearest enemy distance", function()
        local m, hrp = findNearestEnemy(nil), getHRP()
        local root = m and m:FindFirstChild("HumanoidRootPart")
        if not (root and hrp) then notify("Farm", "Could not measure a nearest enemy.", "err") return end
        local d = (root.Position - hrp.Position).Magnitude
        Log.add("farm-scan", string.format("Nearest: %s | %.1f studs", m.Name, d))
        notify("Farm", string.format("%s is %.1f studs away.", m.Name, d), "ok")
    end)

    farmTab.Button("Skip nearest enemy for 20 seconds", function()
        local m = findNearestEnemy(nil)
        if not m then notify("Farm", "No valid enemy to skip.", "err") return end
        Farm.blacklist[m] = os.clock() + 20
        if Farm.target == m then Farm.target = nil end
        notify("Farm", "Temporarily skipped " .. m.Name, "ok")
    end)

    farmTab.Button("Clear skipped enemy list", function()
        Farm.blacklist = setmetatable({}, { __mode = "k" })
        Farm.skip = {}
        notify("Farm", "Skipped enemy list cleared.", "ok")
    end)

    farmTab.Button("Clear current farm target", function()
        Farm.target = nil
        notify("Farm", "Current target reference cleared.", "ok")
    end)

    farmTab.Button("Stop current movement goal", function()
        clearGoal()
        notify("Farm", "Active movement goal cleared.", "ok")
    end)

    farmTab.Button("Disable all farm modes", function()
        if Farm.syncToggles then Farm.syncToggles() end
        State.farmMob, State.farmAny, State.levelFarm, State.farmBoss = false, false, false, false
        refreshFarmLoop()
        notify("Farm", "Selected-mob, nearest, level and boss farm modes disabled.", "ok")
    end)

    farmTab.Button("Copy farm session summary", function()
        local elapsed = Farm.startedAt and math.max(0, os.clock() - Farm.startedAt) or 0
        local value = string.format("Kills: %d\nElapsed: %.0f seconds\nTarget: %s", Farm.kills or 0, elapsed, Farm.target and Farm.target.Name or "none")
        if copyText(value) then notify("Farm", "Session summary copied.", "ok") else notify("Farm", value) end
    end)

    farmTab.Button("Log owned weapon inventory", function()
        local rows = {}
        local function scan(container)
            if not container then return end
            for _, tool in ipairs(container:GetChildren()) do
                if tool:IsA("Tool") then
                    local tip = tool.ToolTip ~= "" and tool.ToolTip or "(none)"
                    rows[#rows + 1] = tool.Name .. " | " .. tip
                end
            end
        end
        scan(LocalPlayer:FindFirstChildOfClass("Backpack"))
        scan(LocalPlayer.Character)
        table.sort(rows)
        for _, line in ipairs(rows) do Log.add("farm-tools", line) end
        notify("Farm", #rows .. " tool(s) logged to Console.", "ok")
    end)

    farmTab.Button("Equip selected weapon type", function()
        local available = toolsOfType(State.weaponType)
        local hum = getHum()
        if not (hum and available[1]) then
            notify("Farm", "No " .. tostring(State.weaponType) .. " tool is available.", "err")
            return
        end
        local ok = pcall(function() hum:EquipTool(available[1]) end)
        notify("Farm", ok and ("Equipped " .. available[1].Name) or "Could not equip that tool.", ok and "ok" or "err")
    end)

    farmTab.Button("Reset farm session counter", function()
        Farm.kills = 0
        Farm.startedAt = os.clock()
        notify("Farm", "Kill counter and session timer reset.", "ok")
    end)
end)()

-- Fruits tab
local fruitTab = win.Tab("Fruits")
fruitTab.Section("Fruit finder")
fruitTab.Toggle("Auto collect nearest", false, function(v)
    State.fruitCollect = v
    if not v then clearGoal("fruit") end
    refreshFruitLoop()
end, "Moves to the fruit and touches it")
fruitTab.Button("Teleport to nearest fruit", function()
    local f = nearestFruit(scanFruits())
    if not f then notify("Fruits", "No fruit matched Config.FruitPattern.", "warn") return end
    goToFruit(f)
end)
fruitTab.Button("Log fruit candidates", function()
    local list = scanFruits()
    Log.add("fruit", #list .. " matching object(s) under Workspace")
    for _, f in ipairs(list) do Log.add("fruit", f.inst.ClassName .. " " .. f.inst.Name) end
    notify("Fruits", #list .. " match(es), details in Console.")
end)

;(function()
    fruitTab.Section("Tools")
    UI.fruitCountLbl = fruitTab.Label("Fruits in server: ?")
    local fruitDD = fruitTab.Dropdown("Fruit", X.fruitOptions(), nil, function() end, X.fruitOptions)
    fruitTab.Button("Teleport to selected fruit", function()
        local f = X.fruitMap[fruitDD.Get()]
        if not f or not f.inst.Parent then notify("Fruits", "Pick a fruit (refresh with R).", "warn") return end
        goToFruit(f)
    end)
    fruitTab.Button("Log my fruits (backpack)", X.logMyFruits)
    UI.sniperToggle = fruitTab.Toggle("Fruit sniper (server hop until one spawns)", false, function(v)
        State.fruitSniper = v
        X.sniper.emptySince = nil
        if v then startLoop("sniper", 1, X.sniperTick) else stopLoop("sniper") end
    end, "Pair with Misc > Re-execute after teleport")
    fruitTab.Slider("Sniper waits before hopping", 3, 60, State.sniperDelay, function(v) State.sniperDelay = v end, 1, " s")
    fruitTab.Toggle("Auto buy random fruit", false, function(v)
        State.autoBuyFruit = v
        X.refreshBuyLoop()
    end, "Recalled command, spends in-game currency")
    fruitTab.Slider("Buy every", 10, 600, State.buyEvery, function(v)
        State.buyEvery = v
        if State.autoBuyFruit then X.refreshBuyLoop() end
    end, 10, " s")
end)()

;(function()
    fruitTab.Section("More fruit tools")
    fruitTab.Button("Equip my fruit", function()
        local list = toolsOfType("Devil Fruit")
        local hum = getHum()
        if not (hum and list[1]) then notify("Fruits", "No tool with ToolTip 'Blox Fruit' found.", "err") return end
        hum:EquipTool(list[1])
    end)
    fruitTab.TextBox("Fruit name contains", Config.FruitPattern, function(text)
        if text ~= "" then
            Config.FruitPattern = text
            notify("Fruits", "Matching names containing '" .. text .. "'.", "ok")
        end
    end)
    fruitTab.Slider("Auto collect max distance", 100, 10000, State.collectMax, function(v) State.collectMax = v end, 100, " st")
    fruitTab.Toggle("Sound when a fruit spawns", false, function(v) State.fruitSound = v end, "Plays with the spawn notifier (ESP tab)")
    fruitTab.Button("Copy nearest fruit position", function()
        local f = nearestFruit(scanFruits())
        if not f then notify("Fruits", "No fruit matched the name filter.", "warn") return end
        local p = f.part.Position
        local text = string.format("Vector3.new(%.1f, %.1f, %.1f)", p.X, p.Y, p.Z)
        if copyText(text) then notify("Fruits", "Copied " .. text, "ok") else notify("Fruits", text) end
    end)
end)()

;(function()
    fruitTab.Section("Fruit extras")
    fruitTab.Slider("Skip fruits with a player within (0 = off)", 0, 300, State.fruitAvoidPlayers, function(v) State.fruitAvoidPlayers = v end, 10, " st")
    fruitTab.Button("Print fruits seen this session", function()
        for _, line in ipairs(X.fruitHistory) do Log.add("fruit", line) end
        notify("Fruits", #X.fruitHistory .. " fruit(s) seen, details in Console.")
    end)
    fruitTab.Button("Copy fruits seen this session", function()
        if #X.fruitHistory == 0 then notify("Fruits", "None seen yet.", "warn") return end
        if copyText(table.concat(X.fruitHistory, "\n")) then notify("Fruits", "Copied.", "ok") else notify("Fruits", "No clipboard API.", "err") end
    end)
    fruitTab.TextBox("Discord webhook URL", "https://...", function(text) State.fruitWebhookUrl = text end)
    fruitTab.Toggle("Send fruit spawn alerts to that webhook", false, function(v)
        State.fruitWebhookOn = v
        if v and not Cap.http then notify("Webhook", "No HTTP request function in this executor.", "err") end
        if v and (State.fruitWebhookUrl == "" or string.sub(State.fruitWebhookUrl, 1, 8) ~= "https://") then notify("Webhook", "Paste an https:// webhook URL first.", "warn") end
    end, "Alerts need the fruit loop running (turn on ESP or the notifier)")
end)()

-- Player tab
local playerTab = win.Tab("Player")
playerTab.Section("Movement")
playerTab.Toggle("Walk speed", true, function(v)
    State.wsOn = v
    local hum = getHum()
    if v then
        if hum then Orig.wsHum, Orig.ws = hum, hum.WalkSpeed end
    elseif hum then
        hum.WalkSpeed = (Orig.wsHum == hum and Orig.ws) or 16
    end
end, "On by default at 350")
playerTab.Slider("Walk speed value", 16, 375, State.ws, function(v) State.ws = v end, 1)
playerTab.Toggle("Jump power", false, function(v)
    State.jpOn = v
    local hum = getHum()
    if v then
        if hum then Orig.jp = hum.JumpPower end
    elseif hum and Orig.jp then
        hum.JumpPower = Orig.jp
    end
end)
playerTab.Slider("Jump power value", 50, 250, State.jp, function(v) State.jp = v end, 1)
playerTab.Toggle("Infinite jump", false, function(v) State.infJump = v end)
playerTab.Toggle("Noclip", false, function(v) State.noclip = v end)
playerTab.Toggle("Fly", false, function(v)
    State.fly = v
    if not v then stopFly() end
end, Platform.mobile and "Flies where the camera looks" or "Camera-directed; Space/Shift = up/down")
playerTab.Slider("Fly speed", 20, 250, State.flySpeed, function(v) State.flySpeed = v end, 5)
playerTab.Section("Visuals")
playerTab.Toggle("Fullbright", false, function(v)
    State.fullbright = v
    setFullbright(v)
end)
playerTab.Toggle("Custom FOV", false, function(v)
    State.fovOn = v
    local cam = Workspace.CurrentCamera
    if v then
        if cam then Orig.fov = cam.FieldOfView end
    elseif cam and Orig.fov then
        cam.FieldOfView = Orig.fov
    end
end)
playerTab.Slider("FOV value", 40, 120, State.fov, function(v) State.fov = v end, 1)

;(function()
    playerTab.Section("More movement and camera")
    playerTab.Toggle("Custom gravity", false, function(v)
        State.gravityOn = v
        X.applyGravity()
    end)
    playerTab.Slider("Gravity value", 20, 400, State.gravityValue, function(v)
        State.gravityValue = v
        if State.gravityOn then X.applyGravity() end
    end, 5)
    playerTab.Toggle("Auto jump", false, function(v)
        State.autoJump = v
        if v then startLoop("autojump", 0.4, X.autoJumpTick) else stopLoop("autojump") end
    end)
    playerTab.Toggle("Anti-void", false, function(v)
        State.antiVoid = v
        if v then startLoop("antivoid", 0.25, X.antiVoidTick) else stopLoop("antivoid") end
    end, "Teleports back if you fall far below solid ground")
    local clickToggle
    clickToggle = playerTab.Toggle("Ctrl+click teleport", false, function(v)
        if v and Platform.mobile then
            notify("Click teleport", "PC only (hold Ctrl and click).", "warn")
            clickToggle.Set(false, true)
            return
        end
        State.clickTP = v
    end, Platform.mobile and "PC only" or "Hold Ctrl and left click")
    playerTab.Toggle("Unlimited camera zoom", false, function(v)
        State.zoomUnlimited = v
        X.setZoom(v)
    end)
    playerTab.Toggle("Custom time of day", false, function(v)
        State.clockOn = v
        X.refreshClock()
    end)
    playerTab.Slider("Time of day (hours)", 0, 24, State.clockTime, function(v) State.clockTime = v end, 0.5)
    playerTab.Toggle("Remove fog", false, function(v)
        State.noFog = v
        X.setNoFog(v)
    end)
    playerTab.Button("Respawn (reset character)", function()
        local h = getHum()
        if h then h.Health = 0 end
    end)
end)()

;(function()
    playerTab.Section("Body and state")
    playerTab.Toggle("Spin", false, function(v) State.spin = v end, "Rotates your character")
    playerTab.Slider("Spin speed", 45, 1440, State.spinSpeed, function(v) State.spinSpeed = v end, 15, " deg/s")
    playerTab.Toggle("Anti-ragdoll", false, function(v)
        State.antiRagdoll = v
        if v then startLoop("antiragdoll", 0.1, X.antiRagdollTick) else stopLoop("antiragdoll") end
    end, "Stands you back up after knockdowns")
    playerTab.Toggle("Custom hip height", false, function(v)
        State.hipOn = v
        X.setHip(v)
    end)
    playerTab.Slider("Hip height value", 0, 20, State.hipHeight, function(v) State.hipHeight = v end, 0.5)
    playerTab.Toggle("Freeze character", false, function(v)
        State.freeze = v
        local hrp = getHRP()
        if hrp then hrp.Anchored = v end
    end, "Anchors you in place")
    playerTab.Button("Sit / stand", function()
        local h = getHum()
        if h then h.Sit = not h.Sit end
    end)
end)()

;(function()
    playerTab.Section("Mobile and tools")
    local function makeFlyButton(icon, y, flag)
        local b = new("TextButton", {
            Parent = win.gui, BackgroundTransparency = 0.12, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -14, y, 0), Size = UDim2.fromOffset(56, 56), Text = "", AutoButtonColor = false, Visible = false,
        })
        win.U.paint(b, "BackgroundColor3", "Bg")
        corner(b, 28)
        win.U.edge(b, 1.6)
        win.U.icon(b, icon, 28, "Accent", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
        local finger
        maid:Give(b.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
                finger, X[flag] = input, true
            end
        end))
        -- held until that finger lifts, wherever it is by then: a thumb slides off a button, and flying must still stop
        maid:Give(UserInputService.InputEnded:Connect(function(input)
            if finger and (input == finger or input.UserInputType == Enum.UserInputType.MouseButton1) then finger, X[flag] = nil, false end
        end))
        return b
    end
    UI.flyUp = makeFlyButton("up", 0.40, "flyUp")
    UI.flyDown = makeFlyButton("down", 0.60, "flyDown")
    playerTab.Label("Round up and down buttons appear on the right of the screen while Fly is on (mobile).")
    playerTab.Button("Reset camera", function()
        local cam, hum = Workspace.CurrentCamera, getHum()
        if cam and hum then
            cam.CameraSubject = hum
            cam.CameraType = Enum.CameraType.Custom
        end
    end)
    playerTab.Button("Unequip held tool", function()
        local h = getHum()
        if h then h:UnequipTools() end
    end)
    playerTab.Dropdown("Walk speed preset", { "Normal (16)", "Fast (50)", "Very fast (100)", "Max (200)" }, nil, function(v)
        local speeds = { ["Normal (16)"] = 16, ["Fast (50)"] = 50, ["Very fast (100)"] = 100, ["Max (200)"] = 200 }
        local sl, tg = X.regFind("Player/Walk speed value"), X.regFind("Player/Walk speed")
        if sl and speeds[v] then sl.obj.Set(speeds[v]) end
        if tg then tg.obj.Set(speeds[v] ~= 16) end
    end)
end)()

-- Teleport tab
local tpTab = win.Tab("Teleport")
tpTab.Section("Players")
local playerDD = tpTab.Dropdown("Player", playerNames(), nil, function() end, playerNames)
tpTab.Button("Teleport to player", function()
    local name = playerDD.Get()
    local p = name and Players:FindFirstChild(name)
    local hrp = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then notify("Teleport", "Pick a player that is spawned in.", "warn") return end
    teleportTo(hrp.CFrame * CFrame.new(0, 0, 4))
end)
tpTab.Toggle("Smooth travel (stepped, uses travel speed)", true, function(v) State.smooth = v end)
tpTab.Section("My spots")
local spotDD
spotDD = tpTab.Dropdown("Spot", spotNames(), nil, function() end)
tpTab.Button("Save current position as spot", function()
    local hrp = getHRP()
    if not hrp then notify("Spots", "No character.", "err") return end
    X.addSpot("Spot", hrp.Position)
end)
tpTab.Button("Go to selected spot", function()
    local s = spotDD.Get() and findSpot(spotDD.Get())
    if not s then notify("Spots", "Select a spot first.", "warn") return end
    teleportTo(CFrame.new(s.pos))
end)
tpTab.Button("Delete selected spot", function()
    local name = spotDD.Get()
    local s, idx = findSpot(name)
    if not s then notify("Spots", "Select a spot first.", "warn") return end
    table.remove(Spots.list, idx)
    saveSpots()
    spotDD.SetOptions(spotNames())
    spotDD.Set(nil, true)
end)
tpTab.Section("Server")
local placeLbl = tpTab.Label("")
placeLbl.Set((Config.Places[game.PlaceId] or "Unknown place") .. "  |  PlaceId " .. tostring(game.PlaceId))
tpTab.Button("Server hop", function() task.spawn(serverHop) end)
tpTab.Button("Rejoin this server", rejoin)
tpTab.Button("Copy JobId", function()
    if copyText(game.JobId) then notify("JobId", "Copied.", "ok") else notify("JobId", game.JobId) end
end)

;(function()
    tpTab.Section("Coordinates and spots")
    local coordTB = tpTab.TextBox("Go to x, y, z", "100, 50, -200", function() end)
    tpTab.Button("Teleport to typed coordinates", function()
        local x, y, z = string.match(coordTB.Get(), "^%s*(-?[%d%.]+)%s*[, ]%s*(-?[%d%.]+)%s*[, ]%s*(-?[%d%.]+)%s*$")
        x, y, z = tonumber(x), tonumber(y), tonumber(z)
        if not (x and y and z and isFiniteNum(x) and isFiniteNum(y) and isFiniteNum(z)) then
            notify("Teleport", "Type three numbers like 100, 50, -200.", "warn")
            return
        end
        teleportTo(CFrame.new(x, y, z))
    end)
    local nameTB = tpTab.TextBox("Spot name", "My spot", function() end)
    tpTab.Button("Save position with that name", function()
        local hrp = getHRP()
        if not hrp then notify("Spots", "No character.", "err") return end
        X.addSpot(nameTB.Get(), hrp.Position)
    end)
    tpTab.Button("Rename selected spot to that name", function()
        local sp = spotDD.Get() and findSpot(spotDD.Get())
        local new_name = string.sub(nameTB.Get(), 1, 40)
        if not sp then notify("Spots", "Select a spot first.", "warn") return end
        if new_name == "" or findSpot(new_name) then notify("Spots", "Type a name that is not used yet.", "warn") return end
        sp.name = new_name
        saveSpots()
        Spots.onChange(new_name)
    end)
    tpTab.Button("Copy all spots (JSON)", function()
        if copyText(X.spotsJson()) then notify("Spots", "Copied.", "ok") else notify("Spots", "No clipboard API.", "err") end
    end)
    tpTab.Button("Delete all spots", function()
        Spots.list = {}
        saveSpots()
        Spots.onChange(nil)
        spotDD.Set(nil, true)
    end)
    tpTab.Section("Quick moves")
    tpTab.Button("Up 50 studs", function()
        local hrp = getHRP()
        if hrp then teleportTo(hrp.CFrame + Vector3.new(0, 50, 0)) end
    end)
    tpTab.Button("Down 50 studs", function()
        local hrp = getHRP()
        if hrp then teleportTo(hrp.CFrame - Vector3.new(0, 50, 0)) end
    end)
    tpTab.Button("Forward 100 studs", function()
        local hrp = getHRP()
        if hrp then teleportTo(hrp.CFrame * CFrame.new(0, 0, -100)) end
    end)
    tpTab.Button("Undo last teleport", function()
        if not State.lastPos then notify("Teleport", "Nothing to undo.", "warn") return end
        local back = State.lastPos
        teleportTo(back)
    end)
    tpTab.Section("Nearest player")
    tpTab.Button("Teleport to nearest player", function()
        local hrp = getHRP()
        if not hrp then return end
        local best, bestD
        for _, p in ipairs(Players:GetPlayers()) do
            local r = p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
            if r then
                local d = (r.Position - hrp.Position).Magnitude
                if not bestD or d < bestD then best, bestD = r, d end
            end
        end
        if not best then notify("Teleport", "No other player is spawned in.", "err") return end
        teleportTo(best.CFrame * CFrame.new(0, 0, 4))
    end)
    tpTab.Toggle("Follow selected player", false, function(v)
        State.followName = playerDD.Get()
        if v and not State.followName then notify("Follow", "Pick a player first.", "warn") end
        X.setFollow(v)
    end, "Hovers behind them; not while auto farm runs")
    tpTab.Toggle("Spectate selected player", false, function(v)
        State.followName = playerDD.Get()
        if v and not State.followName then notify("Spectate", "Pick a player first.", "warn") end
        X.setSpectate(v)
    end)
end)()

;(function()
    tpTab.Section("More teleports")
    tpTab.Button("Teleport to a random player", function()
        local list = {}
        for _, p in ipairs(Players:GetPlayers()) do
            local r = p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
            if r then list[#list + 1] = r end
        end
        if #list == 0 then notify("Teleport", "No other player is spawned in.", "err") return end
        teleportTo(list[math.random(1, #list)].CFrame * CFrame.new(0, 0, 4))
    end)
    tpTab.Toggle("Save a spot where I die", false, function(v)
        State.deathSpot = v
        if v then startLoop("deathspot", 0.3, X.deathTick) else stopLoop("deathspot") end
    end, "Creates a Death spot; use Go to selected spot")
    tpTab.Button("Go to the last saved spot", function()
        local sp = Spots.list[#Spots.list]
        if not sp then notify("Spots", "No spots saved yet.", "warn") return end
        teleportTo(CFrame.new(sp.pos))
    end)
    tpTab.Button("Go to the next spot in the list", function()
        if #Spots.list == 0 then notify("Spots", "No spots saved yet.", "warn") return end
        X.spotIdx = (X.spotIdx or 0) % #Spots.list + 1
        local sp = Spots.list[X.spotIdx]
        spotDD.Set(sp.name, true)
        teleportTo(CFrame.new(sp.pos))
    end)
    UI.spotDistLbl = tpTab.Label("Distance to selected spot: -")
end)()

;(function()
    tpTab.Section("Spot tools")
    tpTab.TextBox("Find spot", "part of a name", function(text)
        local pat = string.lower(text)
        if pat == "" then return end
        for _, sp in ipairs(Spots.list) do
            if string.find(string.lower(sp.name), pat, 1, true) then
                spotDD.Set(sp.name, true)
                notify("Spots", "Selected " .. sp.name)
                return
            end
        end
        notify("Spots", "No spot name contains '" .. text .. "'.", "warn")
    end)
    function X.leashTick()
        if farmActive() or State.goal then return end
        local sp = spotDD.Get() and findSpot(spotDD.Get())
        local hrp = getHRP()
        if sp and hrp and (hrp.Position - sp.pos).Magnitude > State.leashRadius then travelTo(CFrame.new(sp.pos)) end
    end
    tpTab.Toggle("Leash me to the selected spot", false, function(v)
        State.leash = v
        if v then startLoop("leash", 2, X.leashTick) else stopLoop("leash") end
    end, "Walks you back when you drift away (AFK helper)")
    tpTab.Slider("Leash radius", 30, 1000, State.leashRadius, function(v) State.leashRadius = v end, 10, " st")
    local importTB = tpTab.TextBox("Import spots JSON", "paste here", function() end)
    tpTab.Button("Import pasted spots", function()
        local ok, data = pcall(function() return HttpService:JSONDecode(importTB.Get()) end)
        if not ok or type(data) ~= "table" then notify("Spots", "That is not valid JSON.", "warn") return end
        local n = 0
        for i, e in ipairs(data) do
            if i > 100 then break end
            if type(e) == "table" and type(e.n) == "string" and isFiniteNum(e.x) and isFiniteNum(e.y) and isFiniteNum(e.z) then
                if X.addSpot(e.n, Vector3.new(e.x, e.y, e.z), true) then n = n + 1 end
            end
        end
        notify("Spots", n .. " spot(s) imported.", "ok")
    end)
    tpTab.Button("Print all spots", function()
        for _, sp in ipairs(Spots.list) do
            Log.add("spot", string.format("%s: %.0f, %.0f, %.0f", sp.name, sp.pos.X, sp.pos.Y, sp.pos.Z))
        end
        notify("Spots", #Spots.list .. " spot(s), details in Console.")
    end)
end)()

-- Quests tab
local questTab = win.Tab("Quests")
questTab.Section("Current plan")
local planLbl = questTab.Label("")
questTab.Button("Rebuild quest database", function()
    QuestDB.rebuild()
    notify("Quest database", QuestDB.count() .. " entries (" .. QuestDB.source .. ")", QuestDB.count() > 0 and "ok" or "err")
end)
questTab.Button("Print quests around my level", function()
    local level = Res.Level()
    if not level then notify("Quests", "Data.Level not found.", "err") return end
    local shown = 0
    for _, q in ipairs(QuestDB.entries) do
        if q.minLevel <= level and shown < 8 then
            shown = shown + 1
            Log.add("quest", string.format("req %.0f  %s #%s  mob %s  avail=%s  giver=%s", q.minLevel, q.quest, tostring(q.index), q.mob, tostring(mobAvailable(q.mob)), tostring(QuestDB.giverFor(q) ~= nil)))
        end
    end
    notify("Quests", shown .. " entries printed to Console.")
end)
questTab.Section("Quest givers")
local learnToggle
learnToggle = questTab.Toggle("Learn giver positions", State.learnQuests, function(v)
    if v and not installRemoteHook() then
        notify("Learn givers", "hookmetamethod/getnamecallmethod not available in this executor.", "err")
        learnToggle.Set(false, true)
        return
    end
    State.learnQuests = v
    updateHookEnabled()
end, "Accept quests by hand next to the NPC; positions are saved")
questTab.Button("Clear learned givers", function()
    QuestDB.givers = {}
    QuestDB.saveGivers()
    notify("Quest givers", "Cleared.", "ok")
end)
questTab.Section("Macros (secret quests)")
local macroDD
local recToggle
recToggle = questTab.Toggle("Record remote calls", false, function(v)
    if v and not installRemoteHook() then
        notify("Macro", "hookmetamethod/getnamecallmethod not available in this executor.", "err")
        recToggle.Set(false, true)
        return
    end
    if v then
        Macro.steps, Macro.lastT = {}, 0
    end
    Macro.recording = v
    updateHookEnabled()
    if not v then notify("Macro", #Macro.steps .. " step(s) recorded. Press Save to keep them.") end
end, "Do the quest steps by hand; spammy remotes are dropped")
macroDD = questTab.Dropdown("Macro", Macro.names(), nil, function() end, Macro.names)
questTab.Button("Save recording as new macro", function()
    if #Macro.steps == 0 then notify("Macro", "Nothing recorded.", "warn") return end
    local n = 1
    while Macro.saved["Macro " .. n] do n = n + 1 end
    local name = "Macro " .. n
    Macro.saved[name] = Macro.steps
    Macro.steps = {}
    Macro.saveFile()
    macroDD.SetOptions(Macro.names())
    macroDD.Set(name, true)
    notify("Macro", "Saved " .. name .. (Cap.files and "" or " (memory only, no file API)"), "ok")
end)
questTab.Button("Play selected macro", function()
    local name = macroDD.Get()
    if not name or not Macro.saved[name] then notify("Macro", "Select a macro first.", "warn") return end
    Macro.play(name)
end)
questTab.Button("Stop macro", function() Macro.stop() end)
questTab.Button("Delete selected macro", function()
    local name = macroDD.Get()
    if not name or not Macro.saved[name] then notify("Macro", "Select a macro first.", "warn") return end
    Macro.saved[name] = nil
    Macro.saveFile()
    macroDD.SetOptions(Macro.names())
    macroDD.Set(nil, true)
end)

;(function()
    questTab.Section("Tuning")
    questTab.Slider("Quest level offset", -50, 50, State.questOffset, function(v) State.questOffset = v end, 1)
    questTab.Slider("Re-request quest after", 5, 120, State.questRefire, function(v) State.questRefire = v end, 1, " s")
    questTab.Button("Accept current quest now", function()
        local level = Res.Level()
        local q = level and QuestDB.pick(level)
        if not q then notify("Quests", "No quest data for your level.", "err") return end
        local function fire()
            local ok, res = invokeCommF(Config.Commands.StartQuest, q.quest, q.index)
            Log.add("cmd", "StartQuest " .. q.quest .. " #" .. tostring(q.index) .. " -> " .. tostring(ok) .. " / " .. tostring(res))
            notify("Quest", q.quest .. " #" .. tostring(q.index) .. " requested, see Console.")
        end
        local giver = QuestDB.giverFor(q)
        local hrp = getHRP()
        if giver and hrp and (hrp.Position - giver).Magnitude > 20 then travelTo(CFrame.new(giver), fire) else fire() end
    end)
    questTab.Button("Skip current quest (use the next lower one)", function()
        local level = Res.Level()
        local q = level and QuestDB.pick(level)
        if not q then return end
        Farm.skip[q.quest .. ":" .. tostring(q.index)] = true
        notify("Quests", "Skipped " .. q.quest .. " #" .. tostring(q.index) .. " (manual overrides are not skippable).")
    end)
    questTab.Button("Clear skipped quests", function()
        Farm.skip = {}
        notify("Quests", "Skip list cleared.", "ok")
    end)
    questTab.Button("Show next 5 quests above my level", function()
        local level = Res.Level()
        if not level then notify("Quests", "Data.Level not found.", "err") return end
        local upcoming = {}
        for _, q in ipairs(QuestDB.entries) do
            if q.minLevel > level and mobAvailable(q.mob) then upcoming[#upcoming + 1] = q end
        end
        table.sort(upcoming, function(a, b) return a.minLevel < b.minLevel end)
        for i = 1, math.min(5, #upcoming) do
            local q = upcoming[i]
            Log.add("quest", string.format("req %.0f  %s #%s  mob %s", q.minLevel, q.quest, tostring(q.index), q.mob))
        end
        notify("Quests", math.min(5, #upcoming) .. " entries printed to Console.")
    end)
    local searchTB = questTab.TextBox("Search quests by mob", "e.g. Bandit", function() end)
    questTab.Button("Search", function()
        local pat = string.lower(searchTB.Get())
        if pat == "" then return end
        local n = 0
        for _, q in ipairs(QuestDB.entries) do
            if string.find(string.lower(q.mob), pat, 1, true) then
                n = n + 1
                if n <= 15 then Log.add("quest", string.format("req %.0f  %s #%s  mob %s", q.minLevel, q.quest, tostring(q.index), q.mob)) end
            end
        end
        notify("Quests", n .. " match(es), details in Console.")
    end)
    questTab.Button("Copy learned givers (JSON)", function()
        local obj = {}
        for k, p in pairs(QuestDB.givers) do obj[k] = { x = p.X, y = p.Y, z = p.Z } end
        if copyText(HttpService:JSONEncode(obj)) then notify("Quests", "Copied.", "ok") else notify("Quests", "No clipboard API.", "err") end
    end)
    questTab.Section("Macro options")
    questTab.Slider("Repeat macro", 1, 50, State.macroLoops, function(v) State.macroLoops = v end, 1, "x")
    questTab.Slider("Macro speed", 0.5, 4, State.macroSpeed, function(v) State.macroSpeed = v end, 0.1, "x")
    questTab.Button("Copy selected macro (JSON)", function()
        local steps = macroDD.Get() and Macro.saved[macroDD.Get()]
        if not steps then notify("Macro", "Select a macro first.", "warn") return end
        if copyText(HttpService:JSONEncode(steps)) then notify("Macro", "Copied.", "ok") else notify("Macro", "No clipboard API.", "err") end
    end)
    local importTB = questTab.TextBox("Import macro JSON", "paste here", function() end)
    questTab.Button("Import pasted macro", function()
        local ok, data = pcall(function() return HttpService:JSONDecode(importTB.Get()) end)
        if not ok or type(data) ~= "table" or #data == 0 then notify("Macro", "That is not a macro JSON array.", "warn") return end
        for _, st in ipairs(data) do
            if not validMacroStep(st) then notify("Macro", "A step failed validation; nothing imported.", "err") return end
        end
        local n = 1
        while Macro.saved["Macro " .. n] do n = n + 1 end
        Macro.saved["Macro " .. n] = data
        Macro.saveFile()
        macroDD.SetOptions(Macro.names())
        macroDD.Set("Macro " .. n, true)
        notify("Macro", "Imported as Macro " .. n, "ok")
    end)
end)()

;(function()
    questTab.Section("Quest helpers")
    questTab.Button("Teleport to current quest giver", function()
        local level = Res.Level()
        local q = level and QuestDB.pick(level)
        local giver = q and QuestDB.giverFor(q)
        if not giver then notify("Quests", "Giver position unknown. Turn on 'Learn giver positions' and accept the quest by hand.", "warn") return end
        travelTo(CFrame.new(giver))
    end)
    questTab.Button("Forget the giver of the current quest", function()
        local level = Res.Level()
        local q = level and QuestDB.pick(level)
        if not q then notify("Quests", "No quest data for your level.", "err") return end
        QuestDB.givers[q.quest .. ":" .. tostring(q.index)] = nil
        QuestDB.saveGivers()
        notify("Quests", "Forgot the giver of " .. q.quest .. " #" .. tostring(q.index), "ok")
    end)
    questTab.Button("Is the current quest's mob spawned?", function()
        local level = Res.Level()
        local q = level and QuestDB.pick(level)
        if not q then notify("Quests", "No quest data for your level.", "err") return end
        QuestDB.avail = {}
        notify("Quests", q.mob .. (mobAvailable(q.mob) and " exists in Enemies or EnemySpawns." or " was not found in this sea."), mobAvailable(q.mob) and "ok" or "err")
    end)
    local renameTB = questTab.TextBox("New macro name", "My quest", function() end)
    questTab.Button("Rename selected macro", function()
        local old = macroDD.Get()
        local new_name = string.sub(renameTB.Get(), 1, 40)
        if not old or not Macro.saved[old] then notify("Macro", "Select a macro first.", "warn") return end
        if new_name == "" or Macro.saved[new_name] then notify("Macro", "Type a name that is not used yet.", "warn") return end
        Macro.saved[new_name] = Macro.saved[old]
        Macro.saved[old] = nil
        Macro.saveFile()
        macroDD.SetOptions(Macro.names())
        macroDD.Set(new_name, true)
    end)
    questTab.TextBox("Record only remotes named", "empty = all", function(text)
        State.macroFilter = string.lower(text)
    end)
end)()

;(function()
    questTab.Section("Quest tools")
    questTab.Button("Print quests I accepted this session", function()
        for _, h in ipairs(X.questHistory) do Log.add("quest", h) end
        notify("Quests", #X.questHistory .. " accepted, details in Console.")
    end)
    questTab.Button("Copy quest database (CSV)", function()
        local rows = { "minLevel,quest,index,mob" }
        for _, q in ipairs(QuestDB.entries) do
            rows[#rows + 1] = string.format("%.0f,%s,%s,%s", q.minLevel, q.quest, tostring(q.index), q.mob)
        end
        if #rows == 1 then notify("Quests", "The quest database is empty.", "err") return end
        if copyText(table.concat(rows, "\n")) then notify("Quests", (#rows - 1) .. " rows copied.", "ok") else notify("Quests", "No clipboard API.", "err") end
    end)
    questTab.Button("Print quests available in this sea", function()
        local n = 0
        for _, q in ipairs(QuestDB.entries) do
            if mobAvailable(q.mob) then
                n = n + 1
                if n <= 25 then Log.add("quest", string.format("req %.0f  %s #%s  mob %s", q.minLevel, q.quest, tostring(q.index), q.mob)) end
            end
        end
        notify("Quests", n .. " quest(s) have their mob here (first 25 in Console).")
    end)
    questTab.Slider("Re-accept the quest every (0 = off)", 0, 60, State.questForce, function(v) State.questForce = v end, 1, " min")
end)()

-- First Sea Island Secrets tracker and boss helper
local secretTab = win.Tab("First Sea Secrets")
;(function()
    local secretTasks = {
        {"Middle Town", "Early Access", "Find the tester-house route, wait for Janus, then retrieve the Sea Animation System."},
        {"Middle Town", "Lookout Duty", "Keep lookout with the Experienced Captain and answer all four ship-wave questions correctly."},
        {"Middle Town", "X Marks the Spot", "Collect map pieces around town, follow the map, dig up the treasure and defeat the skeletons."},
        {"Middle Town", "The Finale", "After the other secrets, use the Middle Town teleporter and complete its island sequence."},
        {"Jungle", "Zipline Repair", "Find and use the grappling hook to repair the zipline route."},
        {"Jungle", "The Thieving Monkey", "Wait for footprints, reveal the monkey at the marked tree, defeat it and return the hat."},
        {"Jungle", "Awakened Gorilla King", "Wait for the banana event, gather bananas at the marked tree and defeat the awakened boss."},
        {"Pirate Village", "Free the Windmill", "Reach the windmill blades and cut their ropes with a sword; Air Jump helps."},
        {"Pirate Village", "Tavern Brawl", "Wait for the tavern trouble event, open the blocked entrance, defeat the pirates and speak to the owner."},
        {"Pirate Village", "Awakened Chef", "Use the upstairs cauldron and gather the recipe materials it requests, then defeat the boss."},
        {"Desert", "Save Hasan", "Open the hidden passage by the pyramid, defeat the attackers and speak with Hasan and the merchant."},
        {"Desert", "Rune Cleanup", "Clean the eight monoliths beside the temple using melee or sword attacks."},
        {"Desert", "Prickly Harvest", "Collect ten cactus petals and deliver them to the Desert Merchant."},
        {"Frozen Village", "Breaking the Ice", "Break the ice trapping the Ability Teacher inside the cave."},
        {"Frozen Village", "Build a Snowman", "During heavy snow, gather three snow piles and roll them together."},
        {"Frozen Village", "Awakened Yeti", "Destroy the three green ice blocks with Aura active, then defeat the awakened boss."},
        {"Marine Fortress", "Raise the Flag", "Reach the flag and raise it; Air Jump is useful."},
        {"Marine Fortress", "Pirate Raid", "Defend the fortress against the pirate ship raid and complete the cannon objective."},
        {"Marine Fortress", "Awakened Vice Admiral", "Find and defeat the awakened Vice Admiral."},
        {"Lower Skylands", "Missing Lightning Bolt", "Find the missing lightning bolt and return it to the quest NPC."},
        {"Lower Skylands", "Return the Treasure", "Locate the misplaced treasure and return it."},
        {"Lower Skylands", "Unexpected Guest", "Wait for the island event and deal with the unexpected visitor."},
        {"Prison", "Prison Break", "Find the three escaping prisoners and stop their escape."},
        {"Prison", "Mysterious Key", "Find the key and complete the locked-room objective."},
        {"Prison", "Awakened Warden", "Find and defeat the awakened Warden."},
        {"Colosseum", "Gladiatorial Combat", "Complete the Colosseum combat challenge."},
        {"Colosseum", "Previous Champions", "Find the previous champions and complete their challenge."},
        {"Colosseum", "Crowded Colosseum", "Complete the crowd-related Colosseum objective."},
        {"Magma Village", "Magma Nest", "Investigate and clear the Magma Nest objective."},
        {"Magma Village", "Magma Ore Extraction", "Collect the required Magma Ore and deliver it."},
        {"Magma Village", "Awakened Magma General", "Find and defeat the awakened Magma General."},
        {"Underwater City", "Ride the Bubble", "Use the bubble route to complete the underwater travel objective."},
        {"Underwater City", "Scattered Light", "Find and restore the scattered light sources."},
        {"Underwater City", "Awakened Fishman Lord", "Find and defeat the awakened Fishman Lord."},
        {"Upper Skylands", "The Old Temple", "Explore the old temple and complete its hidden objective."},
        {"Upper Skylands", "Awakened Sky Warlord", "Find and defeat the awakened Sky Warlord."},
        {"Upper Skylands", "Awakened Lightning God", "Find and defeat the awakened Lightning God."},
        {"Fountain City", "Pipe Repairs", "Locate and repair the broken pipes around Fountain City."},
        {"Fountain City", "Sewer Gang", "Find and defeat the sewer gang."},
        {"Fountain City", "Awakened Cyborg", "Wait for the junkyard event, repair its wires with attacks and defeat the awakened Cyborg."},
    }
    local secretDone = {}
    local secretStatus = secretTab.Label("Progress: 0 / 40 marked complete")
    local function updateSecretProgress()
        local n = 0
        for i = 1, #secretTasks do if secretDone[i] then n = n + 1 end end
        secretStatus.Set("Progress: " .. n .. " / " .. #secretTasks .. " marked complete")
    end
    secretTab.Section("All 40 First Sea secrets")
    secretTab.Label("Use the toggles to track completed secrets. Puzzle, waiting-event and item tasks still require their in-game steps.")
    for i, taskInfo in ipairs(secretTasks) do
        local taskIndex = i
        local island, taskName = taskInfo[1], taskInfo[2]
        secretTab.Toggle(string.format("%02d. %s — %s", taskIndex, island, taskName), false, function(v)
            secretDone[taskIndex] = v
            updateSecretProgress()
        end, taskInfo[3])
    end
    secretTab.Section("Travel and boss assistance")
    local islandNames = { "Middle Town", "Jungle", "Pirate Village", "Desert", "Frozen Village", "Marine Fortress", "Lower Skylands", "Prison", "Colosseum", "Magma Village", "Underwater City", "Upper Skylands", "Fountain City" }
    local secretIsland = secretTab.Dropdown("Island", islandNames, "Middle Town", function() end)
    secretTab.Button("Travel to selected island", function()
        local name = secretIsland.Get()
        local cf = pivotOf(Res.Map(), name)
        if not cf then notify("First Sea Secrets", name .. " was not found in the current map. Make sure you are in the First Sea.", "err") return end
        X.travelIsland(CFrame.new(cf.Position + Vector3.new(0, 80, 0)))
    end)
    local awakenedBosses = { "Awakened Gorilla King", "Awakened Chef", "Awakened Yeti", "Awakened Vice Admiral", "Awakened Warden", "Awakened Magma General", "Awakened Fishman Lord", "Awakened Sky Warlord", "Awakened Lightning God", "Awakened Cyborg" }

    -- Select one of the 40 secrets. The helper can route to its island and
    -- automatically engage the matching awakened boss where that is supported.
    local secretOptions, secretByOption = {}, {}
    for i, taskInfo in ipairs(secretTasks) do
        local option = string.format("%02d | %s — %s", i, taskInfo[1], taskInfo[2])
        secretOptions[#secretOptions + 1] = option
        secretByOption[option] = i
    end
    local selectedSecretDD = secretTab.Dropdown("Select First Sea secret", secretOptions, secretOptions[1], function() end)
    local selectedSecretGuide = secretTab.Label("Select a secret, then press Show steps or Start selected secret.")
    secretTab.Button("Show selected secret steps", function()
        local option = selectedSecretDD.Get()
        local index = secretByOption[option]
        local taskInfo = index and secretTasks[index]
        if not taskInfo then notify("First Sea Secrets", "Select a secret first.", "warn") return end
        selectedSecretGuide.Set(string.format("%s — %s\n\n%s\n\nThe script can travel to the island. Event timing, dialogue choices, puzzles and item collection may still need your input.", taskInfo[1], taskInfo[2], taskInfo[3]))
    end)
    secretTab.Button("Start selected secret", function()
        if Config.Places[game.PlaceId] ~= "Sea 1" then
            notify("First Sea Secrets", "Travel to the First Sea before starting a secret.", "warn")
            return
        end
        local option = selectedSecretDD.Get()
        local index = secretByOption[option]
        local taskInfo = index and secretTasks[index]
        if not taskInfo then notify("First Sea Secrets", "Select a secret first.", "warn") return end

        selectedSecretGuide.Set(string.format("%s — %s\n\n%s", taskInfo[1], taskInfo[2], taskInfo[3]))
        local islandCF = pivotOf(Res.Map(), taskInfo[1])
        if not islandCF then
            notify("First Sea Secrets", taskInfo[1] .. " was not found in the current map.", "err")
            return
        end
        X.travelIsland(CFrame.new(islandCF.Position + Vector3.new(0, 80, 0)))

        local bossName
        for _, candidate in ipairs(awakenedBosses) do
            if taskInfo[2] == candidate then bossName = candidate break end
        end
        if bossName then
            local mobEntry = X.regFind("Farm/Mob")
            local farmEntry = X.regFind("Farm/Auto farm selected mob")
            if mobEntry and farmEntry then
                mobEntry.obj.Set(bossName)
                farmEntry.obj.Set(true)
                notify("First Sea Secrets", "Travelled to " .. taskInfo[1] .. " and set the farm target to " .. bossName .. ". Wait for its event/spawn if it is not present yet.", "ok")
            else
                notify("First Sea Secrets", "Travelled to " .. taskInfo[1] .. ". Farm controls were unavailable, so use the guide steps.", "err")
            end
        else
            notify("First Sea Secrets", "Travelled to " .. taskInfo[1] .. ". Follow the displayed steps; this secret needs its own event, puzzle, item or interaction.", "ok")
        end
    end)

    local awakenedDD = secretTab.Dropdown("Awakened boss", awakenedBosses, awakenedBosses[1], function() end)
    secretTab.Button("Auto farm selected awakened boss", function()
        if Config.Places[game.PlaceId] ~= "Sea 1" then notify("First Sea Secrets", "Travel to the First Sea before farming its awakened bosses.", "warn") return end
        local mobEntry = X.regFind("Farm/Mob")
        local farmEntry = X.regFind("Farm/Auto farm selected mob")
        local name = awakenedDD.Get()
        if not mobEntry or not farmEntry or not name then notify("First Sea Secrets", "Farm controls are unavailable.", "err") return end
        mobEntry.obj.Set(name)
        farmEntry.obj.Set(true)
        notify("First Sea Secrets", "Farm target set to " .. name .. ". It will attack when that boss is present.", "ok")
    end)
    secretTab.Button("Stop selected boss farm", function()
        local farmEntry = X.regFind("Farm/Auto farm selected mob")
        if farmEntry then farmEntry.obj.Set(false) end
    end)
    secretTab.Button("Print all secret task hints to Console", function()
        for i, t in ipairs(secretTasks) do Log.add("secret", string.format("%02d | %s | %s — %s", i, t[1], t[2], t[3])) end
        notify("First Sea Secrets", "All 40 task hints printed to Console.", "ok")
    end)
end)()

-- World tab
local worldTab = win.Tab("World")
worldTab.Section("Islands")
local islandDD = worldTab.Dropdown("Island", listIslands(), nil, function() end, listIslands)
worldTab.Slider("Arrival height", 20, 300, State.islandHeight, function(v) State.islandHeight = v end, 5, " st")
worldTab.Button("Teleport to island", function()
    local cf = pivotOf(Res.Map(), islandDD.Get())
    if not cf then notify("Islands", "Pick an island (workspace.Map missing or empty).", "err") return end
    local to = CFrame.new(cf.Position + Vector3.new(0, State.islandHeight, 0))
    if State.smooth or State.tpReset then X.travelIsland(to) else teleportTo(to) end
end)
worldTab.Section("NPCs")
local npcDD = worldTab.Dropdown("NPC", listNPCs(), nil, function() end, listNPCs)
worldTab.Button("Teleport to NPC", function()
    local cf = pivotOf(Res.NPCs(), npcDD.Get())
    if not cf then notify("NPCs", "Pick an NPC (workspace.NPCs missing or empty).", "err") return end
    teleportTo(cf * CFrame.new(0, 3, 6))
end)
worldTab.Section("Chests")
worldTab.Toggle("Auto collect chests", false, function(v)
    State.chestCollect = v
    if not v then clearGoal("fruit") end
    refreshChestLoop()
end, "Only runs while auto farm is off")
worldTab.Button("Log chest candidates", function()
    local list = scanChests()
    Log.add("chest", #list .. " matching object(s)")
    for i, f in ipairs(list) do
        if i > 40 then break end
        Log.add("chest", f.inst.ClassName .. " " .. f.inst:GetFullName())
    end
    notify("Chests", #list .. " match(es), details in Console.")
end)
worldTab.Section("Account actions (unverified)")
local teamDD = worldTab.Dropdown("Team", { "Pirates", "Marines" }, "Pirates", function() end)
worldTab.Button("Join selected team", function()
    local ok, res = invokeCommF(Config.Commands.SetTeam, teamDD.Get())
    Log.add("cmd", "SetTeam " .. tostring(teamDD.Get()) .. " -> " .. tostring(ok) .. " / " .. tostring(res))
    notify("Team", ok and "Request sent, see Console." or tostring(res), (not ok) and "err" or nil)
end)
worldTab.Button("Buy random fruit", function()
    local ok, res = invokeCommF(table.unpack(Config.Commands.RandomFruit))
    Log.add("cmd", "RandomFruit -> " .. tostring(ok) .. " / " .. tostring(res))
    notify("Random fruit", ok and "Request sent, see Console." or tostring(res), (not ok) and "err" or nil)
end)

;(function()
    worldTab.Section("Nearest and labels")
    worldTab.Button("Teleport to nearest island", function()
        local cf = X.nearestPivot(Res.Map())
        if not cf then notify("Islands", "workspace.Map missing or empty.", "err") return end
        teleportTo(CFrame.new(cf.Position + Vector3.new(0, State.islandHeight, 0)))
    end)
    worldTab.Button("Teleport to nearest NPC", function()
        local cf = X.nearestPivot(Res.NPCs())
        if not cf then notify("NPCs", "workspace.NPCs missing or empty.", "err") return end
        teleportTo(cf * CFrame.new(0, 3, 6))
    end)
    worldTab.Button("Teleport to nearest chest", function()
        local f = nearestFruit(scanChests())
        if not f then notify("Chests", "No chest matched Config.ChestPattern.", "err") return end
        goToFruit(f)
    end)
    worldTab.Section("Codes")
    local codeTB = worldTab.TextBox("Code", "type a code", function() end)
    worldTab.Button("Redeem code", function()
        local code = codeTB.Get()
        if code == "" then notify("Redeem", "Type a code first.", "warn") return end
        local ok, res = X.redeem(code)
        Log.add("cmd", "Redeem " .. code .. " -> " .. tostring(ok) .. " / " .. tostring(res))
        notify("Redeem", ok and "Request sent, see Console." or tostring(res), (not ok) and "err" or nil)
    end)
end)()

;(function()
    worldTab.Section("Travel between seas (unverified)")
    for _, name in ipairs({ "Sea 1", "Sea 2", "Sea 3" }) do
        worldTab.Button("Travel to " .. name, function()
            local ok, res = invokeCommF(table.unpack(Config.Commands.Travel[name]))
            Log.add("cmd", "Travel " .. name .. " -> " .. tostring(ok) .. " / " .. tostring(res))
            notify("Travel", ok and "Request sent, see Console." or tostring(res), (not ok) and "err" or nil)
        end)
    end
end)()

;(function()
    worldTab.Section("Exploring")
    worldTab.Button("Teleport to a random island", function()
        local names = listIslands()
        if #names == 0 then notify("Islands", "workspace.Map missing or empty.", "err") return end
        local cf = pivotOf(Res.Map(), names[math.random(1, #names)])
        if cf then teleportTo(CFrame.new(cf.Position + Vector3.new(0, State.islandHeight, 0))) end
    end)
    worldTab.Toggle("Island tour", false, function(v)
        State.islandTour = v
        X.refreshTour()
    end, "Visits every island in turn; not while auto farm runs")
    worldTab.Slider("Tour stays on each island", 5, 120, State.tourDelay, function(v)
        State.tourDelay = v
        if State.islandTour then X.refreshTour() end
    end, 5, " s")
    local npcSearchTB = worldTab.TextBox("Find NPC named", "e.g. dealer", function() end)
    worldTab.Button("Teleport to that NPC", function()
        local text = string.lower(npcSearchTB.Get())
        if text == "" then notify("NPCs", "Type part of an NPC name first.", "warn") return end
        local it = X.nearestItem(X.findNPCs(text))
        if not it then notify("NPCs", "No NPC name contains '" .. text .. "'.", "warn") return end
        travelTo(CFrame.new(it.part.Position + Vector3.new(0, 3, 6)))
    end)
    UI.worldLbl = worldTab.Label("Islands ? | NPCs ? | Chests ?")
    worldTab.Button("Copy island names", function()
        local names = listIslands()
        if #names == 0 then notify("Islands", "workspace.Map missing or empty.", "err") return end
        if copyText(table.concat(names, "\n")) then notify("Islands", #names .. " names copied.", "ok") else notify("Islands", "No clipboard API.", "err") end
    end)
end)()

;(function()
    worldTab.Section("Search and spawns")
    worldTab.Button("Teleport to nearest enemy spawn", function()
        local cf = X.nearestPivot(Res.EnemySpawns())
        if not cf then notify("Spawns", "workspace._WorldOrigin.EnemySpawns not found.", "err") return end
        teleportTo(CFrame.new(cf.Position + Vector3.new(0, State.height + 5, 0)))
    end)
    worldTab.Button("Log enemy spawn names", function()
        local spawns = Res.EnemySpawns()
        if not spawns then notify("Spawns", "workspace._WorldOrigin.EnemySpawns not found.", "err") return end
        local seen, n = {}, 0
        for _, c in ipairs(spawns:GetChildren()) do
            if not seen[c.Name] then
                seen[c.Name] = true
                n = n + 1
                if n <= 80 then Log.add("spawn", c.Name) end
            end
        end
        notify("Spawns", n .. " distinct spawn name(s), details in Console.")
    end)
    local wsTB = worldTab.TextBox("Search Workspace", "object name", function() end)
    worldTab.Button("Search and teleport to the first match", function()
        task.spawn(function()
            local text = string.lower(wsTB.Get())
            if text == "" then notify("Search", "Type part of an object name first.", "warn") return end
            local results = X.bfs(function(inst)
                return inst:IsA("PVInstance") and string.find(string.lower(inst.Name), text, 1, true) ~= nil
            end, 4, 25)
            for _, r in ipairs(results) do Log.add("search", r:GetFullName()) end
            if #results == 0 then notify("Search", "Nothing matched (searched 4 levels deep).", "err") return end
            local ok, cf = pcall(function() return results[1]:GetPivot() end)
            if ok and isFiniteVec(cf.Position) then travelTo(CFrame.new(cf.Position + Vector3.new(0, 5, 0))) end
            notify("Search", #results .. " match(es), paths in Console.", "ok")
        end)
    end)
    worldTab.Button("Teleport to a spawn point", function()
        task.spawn(function()
            local results = X.bfs(function(inst) return inst:IsA("SpawnLocation") end, 4, 10)
            if #results == 0 then notify("Spawn point", "No SpawnLocation found within 4 levels.", "err") return end
            travelTo(CFrame.new(results[1].Position + Vector3.new(0, 5, 0)))
        end)
    end)
end)()

-- Sea tab
local seaTab = win.Tab("Sea")
seaTab.Section("Boat speed")
seaTab.Toggle("Boat speed multiplier", false, function(v)
    State.boatBoost = v
    if not v then restoreSeats() end
end, "Adaptive mode also assists with velocity when updated boat controllers ignore seat speed properties")
seaTab.Slider("Multiplier", 1, 5, State.boatMult, function(v) State.boatMult = v end, 0.1, "x")
seaTab.Dropdown("Boost mode", { "Adaptive", "Seat properties", "Velocity push" }, State.boatMode, function(v)
    State.boatMode = v
    restoreSeats()
end)
seaTab.Slider("Fallback speed for velocity assist (uncalibrated)", 20, 300, State.boatBase, function(v) State.boatBase = v end, 5, " st/s")
seaTab.Section("Auto drive")
driveToggle = seaTab.Toggle("Auto drive", false, function(v)
    State.autoDrive = v
    if v then Sea.patrolIdx = 1 end
end, "Automatically boards the nearest free boat and drives it; no obstacle avoidance")
seaTab.Dropdown("Drive mode", { "Hold heading", "Spot", "Patrol spots", "Danger zone" }, State.driveMode, function(v) State.driveMode = v end)
seaTab.Dropdown("Drive method", { "Sail", "Steer" }, State.driveMethod, function(v)
    State.driveMethod = v
    if v ~= "Sail" then X.sailRestore() end
end, "Sail: you and the boat are moved straight at the target (vihieufarm). Steer: the old velocity steering")
seaTab.Dropdown("Danger zone (Sea 3)", Config.SeaEvent.ZoneOrder, State.seaZone, function(v) State.seaZone = v end)
UI.driveSpotDD = seaTab.Dropdown("Drive spot", spotNames(), nil, function(v) State.driveSpot = v end, spotNames)
seaTab.Slider("Drive speed (uncalibrated)", 20, 400, State.driveSpeed, function(v) State.driveSpeed = v end, 5, " st/s")
seaTab.Slider("Turn rate (uncalibrated)", 0.5, 6, State.turnRate, function(v) State.turnRate = v end, 0.1)
seaTab.Slider("Arrival radius", 10, 150, State.driveArrive, function(v) State.driveArrive = v end, 5, " st")
seaTab.Section("Sea events")
local beastToggle, autoSeaToggle
-- 9.2h: sea event, sea beast and boat fly each move you; turning one on switches off the others and the Christmas
-- and farm drivers (X.takeWheel), and they switch the sea off when they start
X.steer = X.steer or {}
local function seaWheel(who)
    if X.takeWheel then X.takeWheel(who) return end
    for name, stop in pairs(X.steer) do if name ~= who then pcall(stop) end end
end
X.steer.sea = function()
    local any = false
    if autoSeaToggle and autoSeaToggle.Get() then autoSeaToggle.Set(false) any = true end
    if beastToggle and beastToggle.Get() then beastToggle.Set(false) any = true end
    if any then notify("Sea", "Auto sea event / sea beast switched off: something else moves you now.", "warn") end
end
beastToggle = seaTab.Toggle("Auto sea beast", false, function(v)
    if v and farmActive() then
        notify("Sea", "Turn auto farm off first; both drive your movement.", "warn")
        beastToggle.Set(false, true)
        return
    end
    if v then seaWheel("sea") end
    State.seaBeast = v
    refreshSeaLoop()
end, "Hovers over the nearest target and attacks")
autoSeaToggle = seaTab.Toggle("Auto sea event", false, function(v)
    if v and farmActive() then
        notify("Sea", "Turn auto farm off first; both drive your movement.", "warn")
        autoSeaToggle.Set(false, true)
        return
    end
    if v then seaWheel("sea") end
    State.seaAuto = v
    if v then Sea.patrolIdx, Sea.sailStart = 1, nil end
    refreshSeaLoop()
end, "Gets a boat (buys one), sits on it, sails (saved spots, Sea 3 danger zone, Sea 2 straight out), stands up to fight what shows up, goes back to the boat")
UI.seaLbl = seaTab.Label("Sea: off")
seaTab.Toggle("Fight sea mobs (sharks, piranhas, crews)", true, function(v) State.seaMobs = v end, "Hovers over them like the farm and hits them (hit storm / fast attack)")
seaTab.Toggle("Fight enemy boats", true, function(v) State.seaBoats = v end, "Stands at the boat's Engine (vihieufarm's spots) and uses skills")
seaTab.Toggle("Fight sea beasts", true, function(v) State.seaBeasts = v end, "Hovers over the water above the beast and uses skills")
seaTab.Toggle("Use skills on beasts and boats", true, function(v) State.seaSkills = v end,
    "Per weapon type: holds the tool, presses its keys (Melee ZXC, Sword ZX, Fruit ZXCVF, Gun ZX). The hit position goes to the target when the executor can hook")
seaTab.Slider("Sail speed (uncalibrated)", 50, 600, State.sailSpeed, function(v) State.sailSpeed = v end, 10, " st/s")
seaTab.Slider("Hover over sea beasts", 50, 400, State.seaBeastHover, function(v) State.seaBeastHover = v end, 10, " st")
seaTab.Button("Log sea target candidates", function()
    local list = scanSeaTargets()
    Log.add("sea", #list .. " target(s) matched Config.SeaFolders / SeaEnemyPatterns")
    for i, t in ipairs(list) do
        if i > 30 then break end
        Log.add("sea", t.inst.ClassName .. " " .. t.inst:GetFullName())
    end
    notify("Sea", #list .. " target(s), details in Console.")
end)
seaTab.Button("Log Workspace objects named sea/boat", function()
    local n = 0
    for _, c in ipairs(Workspace:GetChildren()) do
        local l = string.lower(c.Name)
        if string.find(l, "sea", 1, true) or string.find(l, "boat", 1, true) then
            n = n + 1
            if n <= 40 then Log.add("sea", c.ClassName .. " " .. c.Name .. " (" .. #c:GetChildren() .. " children)") end
        end
    end
    notify("Sea", n .. " object(s), details in Console.")
end)
;(function()
    seaTab.Section("Your boat")
    seaTab.Toggle("Buy a boat when you have none", true, function(v) State.seaBuyBoat = v end,
        "Auto drive / Auto sea event: flies to the boat dealer and buys the boat below (Sea 3 dealer from vihieufarm; elsewhere an NPC named Boat Dealer)")
    seaTab.Dropdown("Boat to buy", X.boatNames(), State.seaBoatName, function(v) State.seaBoatName = v end, X.boatNames)
    seaTab.Button("Buy boat now", function()
        local mine, how = X.myBoat()
        if mine then notify("Boats", "You already have a boat: " .. mine.Name .. " (" .. how .. ").", "ok") return end
        X.getBoat(true)
    end)
    -- 9.2h: one probe for Sea diagnose and the self test; add(kind, text) with kind "pass", "fail", "warn" or "info"
    function X.seaProbe(add)
        local hum = getHum()
        local seaName = Config.Places[game.PlaceId]
        add(seaName and "pass" or "warn", "place " .. tostring(game.PlaceId) .. " = " .. tostring(seaName or "unknown sea (not in Config.Places)") .. ", hub reads " .. tostring(X.seaName()))
        local boats = Workspace:FindFirstChild("Boats")
        add(boats and "pass" or "warn", "workspace.Boats: " .. (boats and (#boats:GetChildren() .. " boat(s)") or "missing"))
        for i, b in ipairs(boats and boats:GetChildren() or {}) do
            if i > 15 then break end
            local o = b:FindFirstChild("Owner")
            local seat = X.boatSeatOf(b)
            local okD, dis = pcall(function() return seat and seat.Disabled end)
            add("info", string.format("  %s | Owner %s (%s)%s | attr Owner %s | seat %s %s%s", b.Name, o and tostring(o.Value) or "none",
                o and o.ClassName or "-", (o and o:IsA("ValueBase") and tostring(o.Value) == tostring(LocalPlayer.UserId)) and " = your UserId" or "",
                tostring(b:GetAttribute("Owner")), seat and seat.ClassName or "none", seat and seat.Name or "", (okD and dis) and " DISABLED" or ""))
        end
        local mb, mbHow = X.myBoat()
        add(mb and "pass" or "info", "your boat: " .. (mb and (mb.Name .. " (by " .. mbHow .. ")") or "none (Sea > Buy boat now)"))
        if mb then
            local seat = X.boatSeatOf(mb)
            local okD, dis = pcall(function() return seat and seat.Disabled end)
            add(seat and not (okD and dis) and "pass" or "fail", "driver seat: " .. (seat and (seat:GetFullName() .. " (" .. seat.ClassName .. ")" .. ((okD and dis) and ", Disabled" or "")) or "none found in your boat"))
        end
        local n = 0
        for _, folder in ipairs({ Res.NPCs() or false, ReplicatedStorage:FindFirstChild("NPCs") or false }) do
            for _, c in ipairs(folder and folder:GetChildren() or {}) do
                if string.find(string.lower(c.Name), "boat", 1, true) or string.find(string.lower(c.Name), "ship", 1, true) then
                    n = n + 1
                    local ok, cf = pcall(function() return c:GetPivot() end)
                    if n <= 15 then add("info", string.format("  NPC %s in %s at %s", c.Name, folder:GetFullName(), ok and tostring(cf.Position) or "?")) end
                end
            end
        end
        local dPos, dName = X.boatDealer()
        local hrp = getHRP()
        add(dPos and "pass" or "warn", n .. " NPC(s) named boat/ship; dealer the hub would use: " .. tostring(dName)
            .. ((dPos and hrp) and string.format(" (%.0f studs away)", (dPos - hrp.Position).Magnitude) or ""))
        local B = X.boatBuy
        add("info", "last buy: " .. tostring(B.last) .. " | tries " .. B.tries .. " | failures in a row " .. tostring(B.fails or 0)
            .. ((B.pauseUntil and os.clock() < B.pauseUntil) and string.format(" | buying paused %.0f s more", B.pauseUntil - os.clock()) or "")
            .. " | team " .. tostring(LocalPlayer.Team and LocalPlayer.Team.Name) .. " | would buy " .. X.teamBoatName(State.seaBoatName)
            .. " | Beli " .. tostring(X.beli() or "unread"))
        local seat = hum and hum.SeatPart
        add("info", "seated on: " .. tostring(seat and seat:GetFullName() or "nothing"))
        local boat = seat and X.boatModel(seat) or mb
        if boat then
            local kinds = {}
            for _, d in ipairs(boat:GetDescendants()) do
                if X.bflyOff[d.ClassName] or X.bflyEnabled[d.ClassName] or d:IsA("Script") or d:IsA("LocalScript") then
                    kinds[d.ClassName] = (kinds[d.ClassName] or 0) + 1
                end
            end
            local parts = {}
            for k, v in pairs(kinds) do parts[#parts + 1] = k .. " x" .. v end
            add("info", "in " .. boat.Name .. ": " .. (#parts > 0 and table.concat(parts, ", ") or "no movers or scripts"))
            local s2 = X.boatSeatOf(boat)
            if s2 and type(isnetworkowner) == "function" then
                local okO, mine = pcall(isnetworkowner, s2)
                add("info", "network owner of the boat: " .. (okO and (mine and "you" or "the server / someone else") or "unknown"))
            end
            if s2 and s2:IsA("VehicleSeat") then
                add("info", string.format("seat: MaxSpeed %s Torque %s Throttle %s Steer %s", tostring(s2.MaxSpeed), tostring(s2.Torque), tostring(s2.ThrottleFloat), tostring(s2.SteerFloat)))
            end
        end
        add("info", X.boatFlyStatus())
        add("info", X.seaStatus())
        local A = X.seaAim
        local way = X.seaSk.way or X.seaAimPreview()
        add(X.vim and "pass" or "fail", "skills: VirtualInputManager " .. (X.vim and "yes" or "MISSING (no skills at sea)") .. ", last " .. tostring(X.seaSk.last))
        add(way == "camera" and "warn" or "info", "aim way: " .. way .. " | hookmetamethod " .. (Cap.hook and "yes" or "no")
            .. ", getrawmetatable " .. (type(getrawmetatable) == "function" and "yes" or "no") .. ", setreadonly " .. (type(setreadonly) == "function" and "yes" or "no")
            .. (A.rawWhy and (" (metatable hook: " .. A.rawWhy .. ")") or "") .. ", mousemoveabs " .. (type(mousemoveabs) == "function" and "yes" or "no"))
        add("info", string.format("aim so far: hook rewrote %d skill call(s); cursor moved %d time(s), on target %d, missed %d; last: %s; offset %.0f, %.0f px",
            X.aim.n, A.moves, A.good, A.miss, A.last, A.dx, A.dy))
        local list = scanSeaTargets()
        add("info", "sea targets now: " .. #list)
        for i, t in ipairs(list) do
            if i > 10 then break end
            add("info", string.format("  %s (%s) at %.0f studs", t.inst:GetFullName(), X.seaKind(t.inst), hrp and (t.part.Position - hrp.Position).Magnitude or -1))
        end
    end
    function X.seaDiagnose()
        X.seaProbe(function(_, t) Log.add("sea", t) end)
        notify("Sea", "Diagnose written to Console. Copy it and send it.", "ok")
    end
    -- self test (Test tab): read-only probe; aims the camera and cursor once at a point in front of you and puts the
    -- camera back; with opts.live sits on your boat and sails 3 s; with opts.buy tries one purchase
    X.selfTest = X.selfTest or {}
    X.selfTest["sea"] = function(report, opts)
        opts = opts or {}
        X.seaProbe(report)
        local cam = Workspace.CurrentCamera
        local hrp = getHRP()
        if cam and hrp and not (State.seaAuto or State.seaBeast) then
            local okM, mouse = pcall(function() return LocalPlayer:GetMouse() end)
            local okR, ray = pcall(function() return mouse.UnitRay end)
            report((okM and okR and typeof(ray) == "Ray") and "pass" or "warn", "Mouse.UnitRay " .. ((okM and okR and typeof(ray) == "Ray") and "readable" or "not readable: the cursor aim cannot be checked"))
            local A = X.seaAim
            local m0, g0 = A.moves, A.good
            local spot = hrp.Position + cam.CFrame.LookVector * 60 + cam.CFrame.RightVector * 25
            local hit = X.seaPoint(spot, X.vim ~= nil or type(mousemoveabs) == "function")
            X.seaAimRestore()
            report(hit and (A.moves > m0 and "pass" or "info") or "warn", "aim test at a point 60 studs ahead, 25 right: " .. tostring(A.last)
                .. ((A.moves > m0 and A.good == g0 and not hit) and " (cursor moved but the mouse ray missed)" or ""))
        end
        if opts.buy and not opts.live then
            report("info", "buy test skipped: it flies you to the dealer, so it needs the live switch too")
        elseif opts.buy and not X.myBoat() then
            X.getBoat(true)
            local t0 = os.clock()
            task.wait(0.5)
            while X.boatBuy.busy and os.clock() - t0 < 20 do task.wait(0.25) end
            report(X.myBoat() and "pass" or (X.boatBuy.busy and "info" or "fail"), "buy: " .. tostring(X.boatBuy.last))
        end
        if opts.live then
            local mb = X.myBoat()
            if not mb then report("info", "sail test skipped: no boat") return end
            local t0 = os.clock()
            while os.clock() - t0 < 10 and not X.sitOnBoat(mb) do task.wait(0.3) end
            local hum = getHum()
            local seat = hum and hum.SeatPart
            if not seat then clearGoal("boatseat") report("fail", "could not sit on " .. mb.Name .. " in 10 s") return end
            report("pass", "seated on " .. seat:GetFullName())
            if type(isnetworkowner) == "function" then
                local okO, mine = pcall(isnetworkowner, seat)
                report("info", "network owner once seated: " .. (okO and (mine and "you" or "the server / someone else") or "unknown"))
            end
            local h = getHRP()
            local from = h and h.Position
            local flat = h and Vector3.new(h.CFrame.LookVector.X, 0, h.CFrame.LookVector.Z)
            local target = from and (from + ((flat.Magnitude > 0.1) and flat.Unit or Vector3.xAxis) * 300)
            local last = os.clock()
            local t1 = os.clock()
            while target and os.clock() - t1 < 3 do
                local dt = task.wait()
                local now = os.clock()
                X.sailMove(target, 150, now - last)
                last = now
            end
            X.sailRestore()
            local h2 = getHRP()
            local d = (from and h2) and (Vector3.new(h2.Position.X, 0, h2.Position.Z) - Vector3.new(from.X, 0, from.Z)).Magnitude or 0
            report(d > 50 and "pass" or "fail", string.format("sailed %.0f studs in 3 s at 150 st/s (expected about 450)", d))
        end
    end
    seaTab.Button("Sea diagnose (send me the Console lines)", function() X.seaDiagnose() end)
    seaTab.Button("Sit on my boat", function()
        local own = X.myBoat()
        if not X.boatSeatOf(own) then notify("Boats", "You have no boat in workspace.Boats.", "err") return end
        task.spawn(function()
            local t0 = os.clock()
            while os.clock() - t0 < 40 and not State.unloaded do
                if X.sitOnBoat(own) then notify("Boats", "Seated on your " .. own.Name .. ".", "ok") return end
                task.wait(0.5)
            end
            notify("Boats", "Could not sit on your boat (Sea diagnose shows why).", "err")
        end)
    end)
    seaTab.Section("Boat fly")
    local boatFlyToggle
    boatFlyToggle = seaTab.Toggle("Boat fly", false, function(v)
        if v then
            if X.takeWheel then X.takeWheel("boatfly")
            else for name, stop in pairs(X.steer) do if name ~= "boatfly" then pcall(stop) end end end
        end
        X.setBoatFly(v)
    end, "Gets you onto your boat, then it flies where the camera looks: joystick or W/S forward and back (look up to climb, down to sink), A/D sideways, E or PageUp up, Q or PageDown down. Switches Auto sea event off")
    X.steer.boatfly = function()
        if boatFlyToggle.Get() then
            boatFlyToggle.Set(false)
            notify("Boat fly", "Boat fly switched off: something else moves you now.", "warn")
        end
    end
    seaTab.Toggle("Keep flying forward (phones)", false, function(v) State.boatFlyAuto = v end,
        "With no input the boat flies on where the camera looks: steer and climb with the camera, switch this off to hover")
    seaTab.Slider("Boat fly speed (uncalibrated)", 20, 375, State.boatFlySpeed, function(v) State.boatFlySpeed = v end, 5, " st/s")
    UI.boatFlyLbl = seaTab.Label("Boat fly: off")
    seaTab.Section("Boat tools")
    seaTab.Toggle("Boat noclip", false, function(v) State.boatNoclip = v end, "Always on while seated, not only when driving")
    seaTab.Toggle("Noclip during auto drive", true, function(v) State.driveNoclip = v end, "Holds boat height so it cannot sink")
    seaTab.Toggle("Anti-flip (keep boat upright)", false, function(v) State.antiFlip = v end)
    seaTab.Button("Sit on nearest free boat", X.sitNearestBoat)
    seaTab.Button("Stop boat", function()
        local seat = getHum() and getHum().SeatPart
        local root = seat and (seat.AssemblyRootPart or seat)
        if not root then notify("Boat", "Sit on a boat first.", "warn") return end
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end)
    seaTab.Button("Leave boat", function()
        local h = getHum()
        if h then
            h.Sit = false
            h.Jump = true
        end
    end)
    seaTab.Button("Save boat position as spot", function()
        local seat = getHum() and getHum().SeatPart
        if not seat then notify("Boat", "Sit on a boat first.", "warn") return end
        X.addSpot("Boat", seat.Position)
    end)
    UI.boatLbl = seaTab.Label("Not seated on a boat")
end)()

-- Stats tab
;(function()
    local waterToggle
    waterToggle = seaTab.Toggle("Walk on water", false, function(v)
        if not X.setWalkOnWater(v) and v then waterToggle.Set(false, true) end
    end, "Creates an invisible moving platform at the water surface")
end)()

;(function()
    seaTab.Section("More sea controls")
    seaTab.Toggle("Hold boat in place (anchor)", false, function(v)
        State.boatHold = v
        if v then startLoop("boathold", 0.03, X.boatHoldTick) else stopLoop("boathold") end
    end, "Cancels drift while seated and not driving")
    UI.seaTargetLbl = seaTab.Label("Nearest sea target: none")
    seaTab.Slider("Only engage targets within (0 = any)", 0, 3000, State.seaRange, function(v) State.seaRange = v end, 50, " st")
    seaTab.Toggle("Patrol spots in reverse order", false, function(v) State.patrolReverse = v end)
    seaTab.Button("Teleport to my last boat seat", function()
        local seat = Sea.boatSeat
        if not (seat and seat.Parent) then notify("Boat", "No boat seat remembered yet; sit on a boat once.", "warn") return end
        teleportTo(CFrame.new(seat.Position + Vector3.new(0, 4, 0)))
    end)
end)()

;(function()
    seaTab.Section("Boat comfort")
    seaTab.Slider("Drive acceleration time (0 = instant)", 0, 15, State.driveRamp, function(v) State.driveRamp = v end, 0.5, " s")
    seaTab.Toggle("Pause driving while a sea target exists", false, function(v) State.driveStopOnTarget = v end)
    seaTab.Toggle("Record my route as spots while seated", false, function(v)
        State.routeRecord = v
        if v then startLoop("route", State.routeEvery, X.routeTick) else stopLoop("route") end
    end, "Spots named Route, usable for patrol")
    seaTab.Slider("Route point every", 2, 60, State.routeEvery, function(v)
        State.routeEvery = v
        if State.routeRecord then startLoop("route", v, X.routeTick) end
    end, 1, " s")
    seaTab.Toggle("Get back on my boat if I fall off", false, function(v)
        State.autoResit = v
        if v then startLoop("resit", 1, X.resitTick) else stopLoop("resit") end
    end, "Only when the seat is within 80 studs")
end)()

-- Stats tab
local statsTab = win.Tab("Stats")
statsTab.Section("Auto allocate points")
statsTab.Dropdown("Stat", Config.Stats, State.stat, function(v) State.stat = v end)
statsTab.Slider("Points per call", 1, 50, State.statAmount, function(v) State.statAmount = v end, 1)
statsToggle = statsTab.Toggle("Auto add points", false, function(v)
    if v and not Res.CommF() then
        notify("Auto stats", "CommF_ remote not found.", "err")
        statsToggle.Set(false, true)
        return
    end
    State.autoStats = v
    Stats.lastPts, Stats.stuck = nil, 0
    if v then startLoop("stats", State.statInterval, statsTick) else stopLoop("stats") end
end, "AddPoint arguments are unverified")

;(function()
    statsTab.Section("Split points across stats")
    for _, name in ipairs(Config.Stats) do
        statsTab.Toggle("Include " .. name, false, function(v) State.statSplit[name] = v end)
    end
    statsTab.Slider("Keep this many points unspent", 0, 500, State.statReserve, function(v) State.statReserve = v end, 5)
    UI.statsLbl = statsTab.Label("Stats unknown")
    statsTab.Button("Print my Data values", function()
        local data = LocalPlayer:FindFirstChild("Data")
        if not data then notify("Data", "LocalPlayer.Data not found.", "err") return end
        local n = 0
        for _, c in ipairs(data:GetChildren()) do
            local ok, v = pcall(function() return c.Value end)
            if ok and (type(v) == "number" or type(v) == "string" or type(v) == "boolean") then
                n = n + 1
                if n <= 60 then Log.add("data", c.Name .. " = " .. tostring(v)) end
            end
        end
        notify("Data", n .. " value(s), details in Console.")
    end)
end)()

;(function()
    statsTab.Section("Presets and tools")
    local presets = {
        ["Melee + Defense"] = { Melee = true, Defense = true },
        ["Sword + Defense"] = { Sword = true, Defense = true },
        ["Gun + Defense"] = { Gun = true, Defense = true },
        ["Fruit + Defense"] = { ["Demon Fruit"] = true, Defense = true },
        ["Balanced (all five)"] = { Melee = true, Defense = true, Sword = true, Gun = true, ["Demon Fruit"] = true },
    }
    local function applySplit(want)
        for _, name in ipairs(Config.Stats) do
            for _, e in ipairs(win.Registry) do
                if e.key == "Stats/Include " .. name then e.obj.Set(want[name] == true) end
            end
        end
    end
    statsTab.Dropdown("Preset", X.sortedKeys(presets), nil, function(v) applySplit(presets[v] or {}) end)
    statsTab.Button("Clear split selection", function() applySplit({}) end)
    statsTab.Button("Add all points to the primary stat now", function()
        local pts = Res.Points()
        if not pts or pts <= 0 then notify("Stats", "No unspent points (or Data.Points missing).", "err") return end
        local ok, res = invokeCommF(Config.Commands.AddPoint, State.stat, pts)
        Log.add("cmd", "AddPoint " .. State.stat .. " x" .. string.format("%.0f", pts) .. " -> " .. tostring(ok) .. " / " .. tostring(res))
        notify("Stats", ok and "Request sent, see Console." or tostring(res), (not ok) and "err" or nil)
    end)
    statsTab.Slider("Auto stats interval", 0.5, 10, State.statInterval, function(v)
        State.statInterval = v
        if State.autoStats then startLoop("stats", v, statsTick) end
    end, 0.5, " s")
    statsTab.Toggle("Notify when points are available", false, function(v) State.statNotify = v end)
end)()

;(function()
    statsTab.Section("Stats extras")
    statsTab.Slider("Level milestone alert every (0 = off)", 0, 500, State.statMilestone, function(v)
        State.statMilestone = v
        X.lastMilestone = nil
    end, 10)
    statsTab.Toggle("Only auto-spend when I am not fighting", false, function(v) State.statIdleOnly = v end)
    statsTab.Button("Copy my Data values", function()
        local data = LocalPlayer:FindFirstChild("Data")
        if not data then notify("Data", "LocalPlayer.Data not found.", "err") return end
        local rows = {}
        for _, c in ipairs(data:GetChildren()) do
            local ok, v = pcall(function() return c.Value end)
            if ok and (type(v) == "number" or type(v) == "string" or type(v) == "boolean") then rows[#rows + 1] = c.Name .. " = " .. tostring(v) end
        end
        if copyText(table.concat(rows, "\n")) then notify("Data", #rows .. " value(s) copied.", "ok") else notify("Data", "No clipboard API.", "err") end
    end)
    statsTab.Button("Preview the next spend", function()
        local pts = Res.Points()
        if not pts then notify("Stats", "Data.Points not found.", "err") return end
        local chosen = {}
        for _, name in ipairs(Config.Stats) do
            if State.statSplit[name] then chosen[#chosen + 1] = name end
        end
        if #chosen == 0 then chosen[1] = State.stat end
        local usable = math.max(0, pts - State.statReserve)
        local per = math.max(1, math.floor(math.min(usable, State.statAmount * #chosen) / #chosen))
        Log.add("stats", string.format("%.0f points, reserve %.0f: %d call(s) of %d to %s", pts, State.statReserve, #chosen, per, table.concat(chosen, ", ")))
        notify("Stats", "Plan printed to Console.")
    end)
end)()

-- PvP tab
local pvpTab = win.Tab("PvP")
;(function()
    UI.fovCircle = new("Frame", {
        Parent = win.gui, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
        Size = UDim2.fromOffset(State.aimFov * 2, State.aimFov * 2), Position = UDim2.fromScale(0.5, 0.5), Visible = false,
    })
    new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = UI.fovCircle })
    stroke(UI.fovCircle, Theme.Accent, 1.5)

    pvpTab.Section("Aim lock")
    pvpTab.Toggle("Aim lock (camera)", false, function(v) State.aimLock = v end, "Locks onto the best player inside the circle")
    pvpTab.Toggle("Hold right mouse to aim (PC)", false, function(v) State.aimHoldRMB = v end, Platform.mobile and "PC only" or "Otherwise always on")
    pvpTab.Slider("Smoothing (0 = snap)", 0, 0.95, State.aimSmooth, function(v) State.aimSmooth = v end, 0.05)
    pvpTab.Section("Silent aim")
    local silentToggle
    silentToggle = pvpTab.Toggle("Silent aim", false, function(v)
        if v then
            local way = X.silentWay()
            if way == "none" then
                notify("Silent aim", X.silentNotice(), "err")
                silentToggle.Set(false, true)
                return
            end
            if way == "hook" then
                local okI, okP = X.installIndexHook(), X.installPvpHook()
                if not okP then
                    notify("Silent aim", "The call redirect hook did not install (Console has the error). Pick Camera on press.", "err")
                    silentToggle.Set(false, true)
                    return
                end
                if not okI then Log.add("warn", "Silent aim: the Mouse.Hit hook did not install, the call redirect still works") end
            end
            notify("Silent aim", X.silentNotice(), "ok")
        end
        State.silentAim = v
        if not v then
            HookState.silent = false
            X.assistRelease()
        end
    end, Cap.hook and "Sends your skills and gun shots at the locked target" or "No hook here: the camera fallback turns to the target on Z X C V F and clicks")
    pvpTab.Dropdown("Silent aim way", { "Auto", "Hook", "Camera on press" }, State.silentMode, function(v)
        State.silentMode = v
        if State.silentAim then
            silentToggle.Set(false)
            silentToggle.Set(true)
        end
    end)
    pvpTab.Slider("Hit chance", 1, 100, State.silentChance, function(v) State.silentChance = v end, 1, "%")
    pvpTab.Toggle("Silent aim: gun shots too", true, function(v) State.silentGuns = v end, "Modules.Net RE/ShootGunEvent: position and hit list")
    pvpTab.Toggle("Silent aim: every call that starts with a position", false, function(v) State.silentWide = v end, "vihieufarm's PvP way; can also redirect movement skills")
    pvpTab.Slider("Camera fallback: stay on target after the key", 0, 1, State.silentLinger, function(v) State.silentLinger = v end, 0.05, " s")
    UI.silentLbl = pvpTab.Label("Silent aim: off")
    pvpTab.Section("Targeting")
    pvpTab.Dropdown("Target part", { "HumanoidRootPart", "Head", "UpperTorso" }, State.aimPart, function(v) State.aimPart = v end)
    pvpTab.Slider("FOV radius", 30, 600, State.aimFov, function(v)
        State.aimFov = v
        UI.fovCircle.Size = UDim2.fromOffset(v * 2, v * 2)
    end, 5, " px")
    pvpTab.Toggle("Show FOV circle", false, function(v) State.showFov = v end)
    pvpTab.Slider("Max distance", 100, 5000, State.aimMaxDist, function(v) State.aimMaxDist = v end, 50, " st")
    pvpTab.Slider("Prediction", 0, 0.5, State.aimPredict, function(v) State.aimPredict = v end, 0.01, " s")
    pvpTab.Toggle("Team check (skip my team)", false, function(v) State.aimTeamCheck = v end)
    pvpTab.Toggle("Wall check", true, function(v) State.aimWallCheck = v end)
    pvpTab.Toggle("Also target NPC enemies", false, function(v) State.aimNPC = v end)
    UI.pvpLbl = pvpTab.Label("No target")
    pvpTab.Section("Target tools")
    pvpTab.Button("Teleport to nearest player", function()
        local r = X.nearestPlayerRoot()
        if not r then notify("PvP", "No other player is spawned in.", "err") return end
        teleportTo(r.CFrame * CFrame.new(0, 0, 4))
    end)
    pvpTab.Toggle("Orbit nearest player", false, function(v) X.setOrbit(v) end, "Not while auto farm runs")
    pvpTab.Slider("Orbit radius", 5, 60, State.orbitRadius, function(v) State.orbitRadius = v end, 1, " st")
    pvpTab.Slider("Orbit speed", 0.5, 8, State.orbitSpeed, function(v) State.orbitSpeed = v end, 0.1)
end)()

;(function()
    pvpTab.Section("More aim options")
    pvpTab.Toggle("Sticky target", false, function(v) State.aimSticky = v end, "Keeps the same target until it dies or leaves range")
    pvpTab.Dropdown("Target priority", { "Closest to aim", "Nearest player", "Lowest HP" }, State.aimPriority, function(v) State.aimPriority = v end)
    pvpTab.TextBox("Never target (names)", "Friend1, Friend2", function(text)
        State.aimIgnore = {}
        for name in string.gmatch(text, "[^,]+") do
            local n = string.lower((string.gsub(name, "^%s*(.-)%s*$", "%1")))
            if n ~= "" then State.aimIgnore[n] = true end
        end
    end)
    pvpTab.Toggle("Highlight my target", false, function(v) State.aimHighlight = v end)
    pvpTab.Toggle("Q toggles aim lock (PC)", false, function(v) State.aimHotkey = v end, Platform.mobile and "PC only" or "Press Q in game")
    maid:Give(UserInputService.InputBegan:Connect(function(input, processed)
        if processed or not State.aimHotkey or Platform.mobile then return end
        if input.KeyCode == Enum.KeyCode.Q then
            for _, e in ipairs(win.Registry) do
                if e.key == "PvP/Aim lock (camera)" then e.obj.Set(not e.obj.Get()) end
            end
        end
    end))
end)()

;(function()
    pvpTab.Section("PvP extras")
    pvpTab.Toggle("Triggerbot (attack the locked target when close)", false, function(v) State.pvpTrigger = v end, "Needs aim lock or silent aim on")
    pvpTab.Slider("Trigger range", 5, 200, State.triggerRange, function(v) State.triggerRange = v end, 1, " st")
    pvpTab.Toggle("Notify when my target goes down", false, function(v) State.pvpKillNotify = v end)
    pvpTab.Button("Teleport behind the current target", function()
        local part = X.pvp.part
        if not part then notify("PvP", "No locked target. Turn on aim lock and aim near a player.", "warn") return end
        teleportTo(part.CFrame * CFrame.new(0, 0, 4))
    end)
    local specToggle
    specToggle = pvpTab.Toggle("Spectate the current target", false, function(v)
        if v then
            local pl = X.pvp.target and Players:GetPlayerFromCharacter(X.pvp.target)
            if not pl then
                notify("PvP", "Lock onto a player first.", "warn")
                specToggle.Set(false, true)
                return
            end
            State.followName = pl.Name
        end
        X.setSpectate(v)
    end)
end)()

-- ESP tab
local espTab = win.Tab("ESP")
;(function()
    espTab.Section("Players and enemies")
    espTab.Toggle("Player ESP", false, function(v)
        State.playerESP = v
        if v then
            startLoop("playerESP", State.espRate, playerESPTick)
        else
            stopLoop("playerESP")
            clearPlayerESP()
        end
    end)
    espTab.Toggle("Mob ESP (nearest 20)", false, function(v)
        State.mobESP = v
        if v then
            startLoop("mobESP", 0.5, mobESPTick)
        else
            stopLoop("mobESP")
            clearMobESP()
        end
    end)
    espTab.Section("Dealers and berries")
    espTab.Toggle("Legendary Sword Dealer ESP", false, function(v) State.lsdESP = v X.refreshFinderLoop() end, "Matches NPC names containing 'legendary sword dealer'")
    espTab.Toggle("Legendary Sword Dealer notifier", false, function(v) State.lsdNotify = v X.refreshFinderLoop() end)
    espTab.Button("Teleport to Legendary Sword Dealer", function()
        X.goToItem(X.nearestItem(X.findNPCs("legendary sword dealer")), "Legendary Sword Dealer")
    end)
    espTab.Toggle("Barista Cousin ESP", false, function(v) State.baristaESP = v X.refreshFinderLoop() end, "Matches NPC names containing 'barista'")
    espTab.Button("Teleport to Barista Cousin", function()
        X.goToItem(X.nearestItem(X.findNPCs("barista")), "Barista Cousin")
    end)
    espTab.Toggle("Berry ESP", false, function(v) State.berryESP = v X.refreshFinderLoop() end, "Bushes tagged BerryBush (recalled)")
    espTab.Toggle("Only bushes that show berries", true, function(v) State.berryOnlyRipe = v end, "Bushes with attributes set (guess)")
    espTab.Toggle("Auto collect berries", false, function(v)
        State.berryCollect = v
        if v then startLoop("berryCollect", 1, X.berryCollectTick) else
            stopLoop("berryCollect")
            clearGoal("berry")
        end
    end, "Walks to the nearest bush and presses its prompt")
    espTab.Button("Teleport to nearest berry bush", function()
        X.goToItem(X.nearestItem(X.findBerries()), "Berry")
    end)
    espTab.Section("Items")
    espTab.Toggle("Fruit ESP", false, function(v) State.fruitESP = v refreshFruitLoop() end, "Matches names containing Config.FruitPattern")
    espTab.Toggle("Fruit spawn notifier", false, function(v) State.fruitNotify = v refreshFruitLoop() end)
    espTab.Slider("Fruit ESP max distance", 100, 10000, State.espMaxDist, function(v) State.espMaxDist = v end, 100, " st")
    espTab.Toggle("Chest ESP", false, function(v) State.chestESP = v refreshChestLoop() end, "Names containing Config.ChestPattern")
    espTab.Section("World labels")
    espTab.Toggle("NPC name labels", false, function(v) State.npcESP = v X.refreshLabelLoop() end)
    espTab.Toggle("Island name labels", false, function(v) State.islandESP = v X.refreshLabelLoop() end)
    espTab.Toggle("Boat ESP", false, function(v)
        State.boatESP = v
        X.refreshBoatESP()
    end, "Boats under workspace.Boats (recalled path)")
    espTab.Toggle("Sea target ESP", false, function(v) State.seaESP = v refreshSeaWatch() end)
    espTab.Toggle("Sea target notifier", false, function(v) State.seaNotify = v refreshSeaWatch() end)
    espTab.Section("Discovery")
    espTab.Button("Log NPC names", function()
        local npcs = Res.NPCs()
        if not npcs then notify("NPCs", "workspace.NPCs not found.", "err") return end
        local n = 0
        for _, c in ipairs(npcs:GetChildren()) do
            n = n + 1
            if n <= 80 then Log.add("npc", c.ClassName .. " " .. c.Name) end
        end
        notify("NPCs", n .. " entries, details in Console.")
    end)
    espTab.Button("Log berry candidates", function()
        local list = X.findBerries()
        for i, it in ipairs(list) do
            if i <= 40 then Log.add("berry", it.name .. " @ " .. it.inst:GetFullName()) end
        end
        notify("Berries", #list .. " candidate(s), details in Console.")
    end)
end)()

;(function()
    espTab.Section("Player ESP options")
    espTab.Toggle("Color players by team", false, function(v) State.espTeamColor = v end)
    espTab.Slider("Player ESP max distance", 100, 10000, State.playerESPMax, function(v) State.playerESPMax = v end, 100, " st")
    espTab.Toggle("Show held weapon", false, function(v) State.espShowTool = v end)
    espTab.Toggle("Outline only (no fill)", false, function(v) State.espOutlineOnly = v end)
    espTab.Toggle("Hide text labels", false, function(v) State.espHideLabels = v end)
end)()

;(function()
    espTab.Section("ESP tuning")
    espTab.Slider("Mob ESP: minimum max HP (0 = all)", 0, 5000000, State.mobESPMinHP, function(v) State.mobESPMinHP = v end, 1000)
    espTab.Slider("Player ESP update interval", 0.05, 2, State.espRate, function(v)
        State.espRate = v
        if State.playerESP then startLoop("playerESP", v, playerESPTick) end
    end, 0.05, " s")
    espTab.Slider("Label text size (new labels)", 8, 24, State.espTextSize, function(v) State.espTextSize = v end, 1)
    espTab.Toggle("Hide highlights behind walls", false, function(v) State.espOccluded = v end, "Applies to new highlights")
    espTab.Button("Turn every ESP off", function()
        for _, e in ipairs(win.Registry) do
            if e.kind == "toggle" and string.sub(e.key, 1, 4) == "ESP/" then e.obj.Set(false) end
        end
    end)
end)()

-- Shop tab
local shopTab = win.Tab("Shop")
;(function()
    shopTab.Section("Shops")
    shopTab.Button("Open advanced shop", function() X.openShop("Advanced") end)
    shopTab.Button("Open normal shop", function() X.openShop("Normal") end)
    shopTab.Section("Fighting styles and weapons")
    local styleDD = shopTab.Dropdown("Fighting style", X.sortedKeys(Config.Shop.Styles), nil, function() end)
    shopTab.Button("Buy selected fighting style", function()
        local n = styleDD.Get()
        X.buy(n and Config.Shop.Styles[n], n or "fighting style")
    end)
    local weaponShopDD = shopTab.Dropdown("Weapon", X.sortedKeys(Config.Shop.Weapons), nil, function() end)
    shopTab.Button("Buy selected weapon", function()
        local n = weaponShopDD.Get()
        X.buy(n and Config.Shop.Weapons[n], n or "weapon")
    end)
    shopTab.Section("Abilities")
    local abilityDD = shopTab.Dropdown("Ability", X.sortedKeys(Config.Shop.Abilities), nil, function() end)
    shopTab.Button("Buy selected ability", function()
        local n = abilityDD.Get()
        X.buy(n and Config.Shop.Abilities[n], n or "ability")
    end)
    shopTab.Section("Batch and safety")
    shopTab.Toggle("Confirm before buying", false, function(v) State.confirmBuy = v end, "Press a buy button twice within 5 seconds")
    shopTab.Slider("Delay between purchases", 0.2, 3, State.buyDelay, function(v) State.buyDelay = v end, 0.1, " s")
    shopTab.Button("Buy every fighting style in order", function() X.buyBatch(Config.Shop.Styles, "all fighting styles") end)
    shopTab.Button("Buy every ability", function() X.buyBatch(Config.Shop.Abilities, "all abilities") end)
    local fruitCountSlider = shopTab.Slider("Random fruits to buy", 1, 20, 3, function() end, 1, "x")
    shopTab.Button("Buy that many random fruits", function() X.buyRandomFruits(fruitCountSlider.Get()) end)
    shopTab.TextBox("Search item", "type a name", function(text)
        local pat = string.lower(text)
        if pat == "" then return end
        local function find(group)
            for _, k in ipairs(X.sortedKeys(group)) do
                if string.find(string.lower(k), pat, 1, true) then return k end
            end
            return nil
        end
        local k = find(Config.Shop.Styles)
        if k then styleDD.Set(k, true) notify("Shop", "Selected fighting style " .. k) return end
        k = find(Config.Shop.Weapons)
        if k then weaponShopDD.Set(k, true) notify("Shop", "Selected weapon " .. k) return end
        k = find(Config.Shop.Abilities)
        if k then abilityDD.Set(k, true) notify("Shop", "Selected ability " .. k) return end
        notify("Shop", "Nothing matches '" .. text .. "'.", "warn")
    end)
end)()

;(function()
    shopTab.Section("Favorites and tools")
    local function selectedOf(label)
        local e = X.regFind("Shop/" .. label)
        return e and e.obj.Get()
    end
    shopTab.Button("Add the selected items to favorites", function()
        local added = 0
        for _, p in ipairs({ { "Fighting style", "Styles" }, { "Weapon", "Weapons" }, { "Ability", "Abilities" } }) do
            local name = selectedOf(p[1])
            if name then
                State.favorites[#State.favorites + 1] = { group = p[2], name = name }
                added = added + 1
            end
        end
        notify("Shop", added .. " item(s) added to favorites.", "ok")
    end)
    shopTab.Button("Buy all favorites", function()
        if #State.favorites == 0 then notify("Shop", "No favorites yet.", "warn") return end
        if not X.confirm("all favorites") then return end
        task.spawn(function()
            for _, f in ipairs(State.favorites) do
                if State.unloaded then return end
                local entry = Config.Shop[f.group] and Config.Shop[f.group][f.name]
                if entry then
                    local ok, res = invokeCommF(table.unpack(entry))
                    Log.add("cmd", "Buy " .. f.name .. " -> " .. tostring(ok) .. " / " .. tostring(res))
                    X.buyLog[#X.buyLog + 1] = os.date("%H:%M:%S") .. " " .. f.name .. " -> " .. tostring(ok)
                end
                task.wait(State.buyDelay)
            end
            notify("Shop", "Favorites: all requests sent.", "ok")
        end)
    end)
    shopTab.Button("Clear favorites", function()
        State.favorites = {}
        notify("Shop", "Favorites cleared.", "ok")
    end)
    shopTab.Button("Print purchases this session", function()
        for _, line in ipairs(X.buyLog) do Log.add("cmd", line) end
        notify("Shop", #X.buyLog .. " purchase request(s), details in Console.")
    end)
    shopTab.Toggle("B opens the normal shop (PC)", false, function(v) State.shopHotkey = v end, Platform.mobile and "PC only" or "Press B in game")
    maid:Give(UserInputService.InputBegan:Connect(function(input, processed)
        if processed or not State.shopHotkey or Platform.mobile then return end
        if input.KeyCode == Enum.KeyCode.B then X.openShop("Normal") end
    end))
    shopTab.Button("Copy the shop item list", function()
        local rows = {}
        for _, group in ipairs({ "Styles", "Weapons", "Abilities" }) do
            for _, k in ipairs(X.sortedKeys(Config.Shop[group])) do rows[#rows + 1] = group .. ": " .. k end
        end
        if copyText(table.concat(rows, "\n")) then notify("Shop", #rows .. " item(s) copied.", "ok") else notify("Shop", "No clipboard API.", "err") end
    end)
end)()

-- Raids tab
local raidTab = win.Tab("Raids")
;(function()
    raidTab.Section("Auto raid")
    raidTab.Toggle("Auto raid", false, function(v) X.setAutoRaid(v) end, "Fights through raid islands with fast attack and aura")
    raidTab.Toggle("Start raids automatically", true, function(v) State.raidAutoStart = v end, "Buys a chip if needed, then presses the summon button")
    raidTab.Toggle("Buy a chip before starting", true, function(v) State.raidBuyChip = v end)
    raidTab.Dropdown("Chip", Config.Raid.Chips, State.raidChip, function(v) State.raidChip = v end)
    raidTab.Slider("Wait between raid starts", 5, 60, State.raidCooldown, function(v) State.raidCooldown = v end, 5, " s")
    raidTab.Toggle("Notify when a raid ends", true, function(v) State.raidNotify = v end)
    UI.raidLbl = raidTab.Label("Raid: idle")
    raidTab.Section("Manual controls")
    raidTab.Button("Buy selected chip", function()
        local ok = X.buyChip()
        notify("Raid", ok and "Chip request sent, see Console." or "Chip request failed, see Console.", (not ok) and "err" or nil)
    end)
    raidTab.Button("Start raid now", function() X.startRaid() end)
    raidTab.Button("Teleport to the raid summon button", function()
        task.spawn(function()
            local cd = X.findSummon(true)
            local base = cd and cd.Parent and (cd.Parent:IsA("BasePart") and cd.Parent or seaPart(cd.Parent))
            if not base then notify("Raid", "Summon button not found.", "err") return end
            travelTo(CFrame.new(base.Position + Vector3.new(0, 3, 6)))
        end)
    end)
    local islandDD = raidTab.Dropdown("Raid island", { "1", "2", "3", "4", "5" }, "1", function() end)
    raidTab.Button("Teleport to that raid island", function()
        local p = X.raidIslands()[tonumber(islandDD.Get())]
        if not p then notify("Raid", "That island is not within " .. Config.Raid.IslandRange .. " studs of you (no raid of yours running).", "warn") return end
        teleportTo(CFrame.new(p + Vector3.new(0, State.height + 20, 0)))
    end)
    raidTab.Button("Awaken fruit (check, then awaken)", function()
        local c = Config.Raid.AwakenCheck
        local ok1, r1 = invokeCommF(c[1], c[2])
        Log.add("cmd", "Awaken check -> " .. tostring(ok1) .. " / " .. tostring(r1))
        local d = Config.Raid.AwakenDo
        local ok2, r2 = invokeCommF(d[1], d[2])
        Log.add("cmd", "Awaken -> " .. tostring(ok2) .. " / " .. tostring(r2))
        notify("Awaken", "Requests sent, results in Console.")
    end)
    raidTab.Section("Discovery")
    raidTab.Button("Log raid islands now", function()
        local isl = X.raidIslands(true)
        local n = 0
        for i = 1, 5 do
            if isl[i] then
                n = n + 1
                Log.add("raid", string.format("Island %d at %.0f, %.0f, %.0f", i, isl[i].X, isl[i].Y, isl[i].Z))
            end
        end
        notify("Raid", n .. " raid island(s) found.")
    end)
    raidTab.Button("Log raid summon candidates", function()
        task.spawn(function()
            X.summonCD = nil
            local cd = X.findSummon(true)
            if cd then
                Log.add("raid", "Summon ClickDetector: " .. cd:GetFullName())
                notify("Raid", "Found " .. cd.Parent.Name .. ", path in Console.", "ok")
            else
                notify("Raid", "No ClickDetector with 'raidsummon' in its parents under workspace.Map.", "err")
            end
        end)
    end)
end)()

;(function()
    raidTab.Section("Raid extras")
    UI.raidStatLbl = raidTab.Label("Raids finished: 0")
    raidTab.Button("Reset raid state (use this if a raid looks stuck)", function()
        X.resetRaidState()
        notify("Raid", "Raid detection and pending starts were reset.", "ok")
    end)
    raidTab.Toggle("Collect fruits after a raid", false, function(v) State.raidCollect = v end, "Auto collect for 90 seconds once the islands vanish")
    raidTab.Toggle("Raid island labels", false, function(v)
        State.raidIslandLabels = v
        X.refreshLabelLoop()
    end)
    raidTab.Slider("Hop server if a raid lasts longer than (0 = off)", 0, 60, State.raidMaxMin, function(v) State.raidMaxMin = v end, 1, " min")
end)()

;(function()
    raidTab.Section("Raid island control")
    raidTab.Dropdown("Lock to one island", { "Off", "1", "2", "3", "4", "5" }, "Off", function(v)
        State.raidLockIdx = tonumber(v)
        X.raidPickCache = nil
    end)
    raidTab.Label("Lock keeps you on that island for the whole raid.")
end)()

-- Islands tab
local isleTab = win.Tab("Islands")
;(function()
    isleTab.Section("Status")
    UI.isleLbl = {}
    for _, def in ipairs(Config.SpecialIslands) do
        UI.isleLbl[def.key] = isleTab.Label(def.title .. ": scanning...")
    end
    for _, def in ipairs(Config.SpecialIslands) do
        local key, title = def.key, def.title
        isleTab.Section(title)
        isleTab.Toggle("Notify when " .. title .. " spawns", false, function(v)
            State.isleNotify[key] = v
            X.refreshIsleLoop()
        end)
        isleTab.Toggle(title .. " ESP label", false, function(v)
            State.isleESP[key] = v
            X.refreshIsleLoop()
        end)
        isleTab.Toggle("Fly to " .. title .. " when it spawns", false, function(v)
            State.isleGo[key] = v
            X.refreshIsleLoop()
        end)
        isleTab.Button("Teleport to " .. title, function() X.goToIsle(key) end)
        isleTab.Button("Copy " .. title .. " position", function()
            local f = X.findSpecial(def)
            if not f then notify(title, "Not found in this server.", "err") return end
            local text = string.format("Vector3.new(%.1f, %.1f, %.1f)", f.pos.X, f.pos.Y, f.pos.Z)
            if copyText(text) then notify(title, "Copied " .. text, "ok") else notify(title, text) end
        end)
        if key == "mirage" then
            isleTab.Button("Teleport to the highest point of Mirage Island", function()
                task.spawn(function()
                    local f = X.findSpecial(def)
                    if not f then notify(title, "Not found in this server.", "err") return end
                    local part, y = X.highestPart(f.inst)
                    if not part then notify(title, "No solid part found inside the island.", "err") return end
                    travelTo(CFrame.new(part.Position.X, y + 6, part.Position.Z))
                end)
            end)
        elseif key == "kitsune" then
            isleTab.Button("Teleport to the Kitsune Shrine", function()
                task.spawn(function()
                    local f = X.findSpecial(def)
                    if not f then notify(title, "Not found in this server.", "err") return end
                    local shrine = X.findInside(f.inst, "shrine")
                    if not shrine then notify(title, "No object named like 'shrine' inside the island.", "err") return end
                    local ok, cf = pcall(function() return shrine:GetPivot() end)
                    if ok then travelTo(CFrame.new(cf.Position + Vector3.new(0, 8, 0))) end
                end)
            end)
        elseif key == "prehistoric" then
            isleTab.Button("Teleport to the volcano", function()
                task.spawn(function()
                    local f = X.findSpecial(def)
                    if not f then notify(title, "Not found in this server.", "err") return end
                    local volcano = X.findInside(f.inst, "volcano")
                    if not volcano then notify(title, "No object named like 'volcano' inside the island.", "err") return end
                    local ok, cf = pcall(function() return volcano:GetPivot() end)
                    if ok then travelTo(CFrame.new(cf.Position + Vector3.new(0, 60, 0))) end
                end)
            end)
        end
    end
    isleTab.Section("Island hunter")
    isleTab.Toggle("Island hunter (hop servers until found)", false, function(v)
        State.isleHunt = v
        X.huntEmptySince = nil
        if v then
            if Config.Places[game.PlaceId] ~= "Sea 3" then
                notify("Island hunter", "These islands are recalled as Sea 3 events; this server is " .. (Config.Places[game.PlaceId] or "an unknown place") .. ".", "warn")
            end
            if not State.reexec then
                notify("Island hunter", "Turn on Misc > Re-execute after teleport, or the hunt stops after the first hop.", "warn")
            end
        end
        X.refreshIsleLoop()
    end, "Needs Misc > Re-execute after teleport and saved settings to continue after hops")
    for _, def in ipairs(Config.SpecialIslands) do
        isleTab.Toggle("Hunt " .. def.title, true, function(v) State.isleHuntKeys[def.key] = v end)
    end
    isleTab.Slider("Wait this long before hopping", 5, 60, State.isleHuntDelay, function(v) State.isleHuntDelay = v end, 1, " s")
    isleTab.Toggle("Fly to the island once it is found", true, function(v) State.isleHuntGo = v end)
    isleTab.Toggle("Play a sound on notifications", false, function(v) State.isleSound = v end)
    isleTab.Slider("Arrival height above the island", 50, 600, State.isleHeight, function(v) State.isleHeight = v end, 10, " st")
    isleTab.Section("Discovery")
    isleTab.Button("Log island candidates", function()
        local n = 0
        for _, def in ipairs(Config.SpecialIslands) do
            local f = X.findSpecial(def)
            if f then
                n = n + 1
                Log.add("island", def.title .. " -> " .. f.inst:GetFullName())
            else
                Log.add("island", def.title .. " -> not found")
            end
        end
        notify("Islands", n .. " of " .. #Config.SpecialIslands .. " found, details in Console.")
    end)
    isleTab.Button("Log every child of workspace.Map", function()
        local map = Res.Map()
        if not map then notify("Islands", "workspace.Map not found.", "err") return end
        local n = 0
        for _, c in ipairs(map:GetChildren()) do
            n = n + 1
            if n <= 120 then Log.add("island", c.ClassName .. " " .. c.Name) end
        end
        notify("Islands", n .. " children, first 120 in Console.")
    end)
end)()

-- Bosses tab
local bossTab = win.Tab("Bosses")
;(function()
    bossTab.Section("Boss finder")
    bossTab.Slider("Boss minimum max HP (uncalibrated)", 1000, 5000000, State.bossMinHP, function(v) State.bossMinHP = v end, 1000)
    local bossDD = bossTab.Dropdown("Boss", X.bossOptions(), nil, function() end, X.bossOptions)
    UI.bossLbl = bossTab.Label("Bosses: scanning...")
    bossTab.Button("Teleport to the selected boss", function()
        local b = X.bossMap[bossDD.Get()]
        if not (b and enemyOk(b.inst)) then notify("Bosses", "Pick a boss (refresh with R) that is still alive.", "warn") return end
        travelTo(hoverCF(b.inst.HumanoidRootPart))
    end)
    bossTab.Button("Teleport to the strongest enemy alive", function()
        local m = findNearestEnemy(nil, true)
        if not m then notify("Bosses", "No enemy is alive in workspace.Enemies.", "err") return end
        travelTo(hoverCF(m.HumanoidRootPart))
    end)
    local bossFarmToggle
    bossFarmToggle = bossTab.Toggle("Auto farm the selected boss", false, function(v)
        local farmTg = X.regFind("Farm/Auto farm selected mob")
        if v then
            local b = X.bossMap[bossDD.Get()]
            if not b then
                notify("Bosses", "Pick a boss first.", "warn")
                bossFarmToggle.Set(false, true)
                return
            end
            local mobE = X.regFind("Farm/Mob")
            if mobE then mobE.obj.Set(b.name) end
            if farmTg then farmTg.obj.Set(true) end
        elseif farmTg then
            farmTg.obj.Set(false)
        end
    end, "Uses the Farm tab's mob farm with that boss name")
    bossTab.Toggle("Boss ESP", false, function(v) State.bossESP = v X.refreshBossLoop() end)
    bossTab.Toggle("Notify when a boss spawns", false, function(v) State.bossNotify = v X.refreshBossLoop() end)
    bossTab.Toggle("Boss hunter (hop servers until one spawns)", false, function(v)
        State.bossHunt = v
        X.bossEmptySince = nil
        if v and not State.reexec then notify("Boss hunter", "Turn on Misc > Re-execute after teleport, or the hunt stops after the first hop.", "warn") end
        X.refreshBossLoop()
    end)
    bossTab.Slider("Wait before hopping", 5, 60, State.bossHuntDelay, function(v) State.bossHuntDelay = v end, 1, " s")
end)()

-- Dedicated raid boss tab
local raidBossTab = win.Tab("Raid Bosses")
;(function()
    raidBossTab.Section("Tyrant of the Skies — Tiki Outpost")
    local tyrantStatus = raidBossTab.Label("Status: idle. Requires Third Sea.")
    raidBossTab.Label("Spawn route: defeat 300 Tiki Outpost enemies, then break the pots in the statue area three times.")
    raidBossTab.Button("Teleport to Tiki Outpost", function()
        local cf = pivotOf(Res.Map(), "Tiki Outpost")
        if not cf then notify("Tyrant", "Tiki Outpost was not found in workspace.Map. Travel there normally first.", "err") return end
        travelTo(CFrame.new(cf.Position + Vector3.new(0, 80, 0)))
    end)
    local tyrantNames = { "Isle Outlaw", "Island Boy", "Isle Champion", "Sun-kissed Warrior", "Serpent Hunter", "Skull Slayer" }
    local tyrantAuto = false
    local function setFarmMob(name)
        local mobEntry = X.regFind("Farm/Mob")
        local farmEntry = X.regFind("Farm/Auto farm selected mob")
        if not mobEntry or not farmEntry then return false end
        -- every second: only a real change goes through (8.0 rebuilt the Mob list each time)
        if mobEntry.obj.Get() ~= name then mobEntry.obj.Set(name) end
        if not farmEntry.obj.Get() then farmEntry.obj.Set(true) end
        return true
    end
    local function tyrantTick()
        if not tyrantAuto then return end
        if Config.Places[game.PlaceId] ~= "Sea 3" then
            tyrantStatus.Set("Status: go to the Third Sea to use Tyrant automation.")
            return
        end
        local folder = Res.Enemies()
        local bossFound = false
        if folder then
            for _, mob in ipairs(folder:GetChildren()) do
                if mob.Name == "Tyrant of the Skies" and enemyOk(mob) then bossFound = true break end
            end
        end
        if bossFound then
            if setFarmMob("Tyrant of the Skies") then
                tyrantStatus.Set("Status: Tyrant found — farming the boss.")
            else
                tyrantStatus.Set("Status: boss found, but Farm tab controls were not found.")
            end
            return
        end
        local selected = nil
        if folder then
            for _, wanted in ipairs(tyrantNames) do
                for _, mob in ipairs(folder:GetChildren()) do
                    if mob.Name == wanted and enemyOk(mob) then selected = wanted break end
                end
                if selected then break end
            end
        end
        selected = selected or "Isle Outlaw"
        if setFarmMob(selected) then
            tyrantStatus.Set("Status: preparing the summon — farming " .. selected .. ". Break the pots after the statue eyes glow.")
        else
            tyrantStatus.Set("Status: Farm tab controls unavailable. Open the Farm tab once and retry.")
        end
    end
    local tyrantToggle
    tyrantToggle = raidBossTab.Toggle("Auto summon and farm Tyrant", false, function(v)
        tyrantAuto = v
        if v then
            if Config.Places[game.PlaceId] ~= "Sea 3" then
                notify("Tyrant", "This automation only works in the Third Sea.", "warn")
            end
            startLoop("tyrantAuto", 1, tyrantTick)
            notify("Tyrant", "Automation enabled. It farms Tiki enemies and switches to the Tyrant when detected.", "ok")
        else
            stopLoop("tyrantAuto")
            local farmEntry = X.regFind("Farm/Auto farm selected mob")
            if farmEntry then farmEntry.obj.Set(false) end
            tyrantStatus.Set("Status: stopped.")
        end
    end, "Uses the existing Farm system; the pot-breaking step may still need your input.")
    raidBossTab.Button("Stop Tyrant automation", function() tyrantToggle.Set(false) end)
    raidBossTab.Button("Refresh boss list", function()
        local list = X.bossOptions()
        notify("Raid Bosses", #list .. " boss(es) currently detected.", #list > 0 and "ok" or "info")
        for _, b in ipairs(X.bossList()) do Log.add("boss", string.format("%s — %.0f / %.0f HP", b.name, b.inst:FindFirstChildOfClass("Humanoid").Health, b.maxhp)) end
    end)
end)()


-- Mastery finisher tab
local masteryTab = win.Tab("Mastery")
;(function()
    masteryTab.Section("NPC mastery finisher")
    masteryTab.Label("Farm normally, then switch to your chosen tool category when the NPC is low enough to finish for mastery.")
    masteryTab.Toggle("Enable mastery finisher", State.masteryFinish, function(v) State.masteryFinish = v end)
    masteryTab.Slider("Switch at NPC remaining HP (%)", 1, 50, State.masteryHPPercent, function(v) State.masteryHPPercent = v end, 1, "%")
    masteryTab.Dropdown("Mastery with", WeaponTypes, State.masteryType, function(v) State.masteryType = v end)
    masteryTab.Label("Choose Devil Fruit, Sword, Gun or Melee. The matching tool must be in your inventory; NPC health checks are client-side.")
end)()

-- Materials farming tab
local materialsTab = win.Tab("Materials")
;(function()
    materialsTab.Section("Choose a material to farm")
    local materialTargets = {
        ["Leather"] = {"Pirate", "Brute", "Desert Bandit", "Desert Officer"},
        ["Scrap Metal"] = {"Pirate", "Brute", "Marine", "Marine Captain"},
        ["Angel Wings"] = {"God's Guard"},
        ["Magma Ore"] = {"Military Soldier", "Military Spy"},
        ["Fish Tail"] = {"Fishman Warrior", "Fishman Commando"},
        ["Mystic Droplet"] = {"Sea Soldier", "Water Fighter"},
        ["Vampire Fang"] = {"Vampire"},
        ["Radioactive Material"] = {"Factory Staff"},
        ["Dragon Scale"] = {"Dragon Crew Warrior", "Dragon Crew Archer"},
        ["Conjured Cocoa"] = {"Cocoa Warrior", "Chocolate Bar Battler"},
        ["Demonic Wisp"] = {"Demonic Soul"},
        ["Gunpowder"] = {"Pistol Billionaire"},
        ["Mini Tusk"] = {"Mythological Pirate"},
        ["Bones"] = {"Reborn Skeleton", "Living Zombie", "Demonic Soul", "Possessed Mummy"},
    }
    local materialNames = {"Leather", "Scrap Metal", "Angel Wings", "Magma Ore", "Fish Tail", "Mystic Droplet", "Vampire Fang", "Radioactive Material", "Dragon Scale", "Conjured Cocoa", "Demonic Wisp", "Gunpowder", "Mini Tusk", "Bones"}
    local materialDD = materialsTab.Dropdown("Material", materialNames, "Leather", function() end)
    materialsTab.Label("Uses the Farm tab's selected-mob system. Pick a material, then start; choose a mob that exists in your current sea if the default isn't available.")
    local materialStatus = materialsTab.Label("Status: idle")
    local function startMaterialFarm()
        local material = materialDD.Get()
        local targets = materialTargets[material]
        if not targets or #targets == 0 then notify("Materials", "No target list for that material.", "err") return end
        local mobEntry = X.regFind("Farm/Mob")
        local farmEntry = X.regFind("Farm/Auto farm selected mob")
        if not mobEntry or not farmEntry then notify("Materials", "Farm controls unavailable. Open Farm tab once and retry.", "err") return end
        local chosen = targets[1]
        for _, targetName in ipairs(targets) do
            if mobAvailable(targetName) then chosen = targetName break end
        end
        mobEntry.obj.Set(chosen)
        if not farmEntry.obj.Get() then farmEntry.obj.Set(true) end
        materialStatus.Set("Status: farming " .. chosen .. " for " .. material .. ".")
        notify("Materials", "Farm started: " .. chosen .. " for " .. material .. ".", "ok")
    end
    materialsTab.Button("Start farming selected material", startMaterialFarm)
    materialsTab.Button("Stop material farming", function()
        local farmEntry = X.regFind("Farm/Auto farm selected mob")
        if farmEntry then farmEntry.obj.Set(false) end
        materialStatus.Set("Status: stopped")
        notify("Materials", "Selected-mob farm stopped.", "ok")
    end)
    materialsTab.Section("Material target guide")
    materialsTab.Button("Print selected material's mob targets", function()
        local targets = materialTargets[materialDD.Get()] or {}
        Log.add("materials", materialDD.Get() .. " targets: " .. table.concat(targets, ", "))
        notify("Materials", "Target names printed to Console.", "ok")
    end)
end)()

-- Christmas event tools (Update 31). All game paths are discovered at runtime;
-- no guessed CommF_ commands or automatic prompt/remote firing are used.
-- ============================================================================
-- Server Finder: checks each server you are in for the selected targets and hops until one is found.
-- Roblox's public server list only reports player counts, so the only way to know what a server has is to join it.
-- ============================================================================
;(function()
    local F = { sel = {}, fruitName = "", delay = 6, goTo = true, active = false, visited = {}, since = nil, lastHop = 0 }
    X.finder = F

    local function lowerHasAny(name, patterns)
        local l = string.lower(name)
        for _, p in ipairs(patterns) do
            if string.find(l, string.lower(p), 1, true) then return true end
        end
        return false
    end
    local function pivotPos(inst)
        local ok, cf = pcall(function()
            if inst:IsA("BasePart") then return inst.CFrame end
            return inst:GetPivot()
        end)
        if ok and typeof(cf) == "CFrame" and isFiniteVec(cf.Position) then return cf.Position end
        return nil
    end

    -- Gift boxes. Guides: scattered over the islands, broken with a normal M1 hit, enemies can come out.
    -- The scan is cached, returns whole gifts (not their parts), nearest first, and never lists people or their items.
    local G = { list = {}, t = -1e9, dirty = false, scanning = false, good = {}, bad = {}, fails = {}, skip = setmetatable({}, { __mode = "k" }),
        fresh = {}, known = setmetatable({}, { __mode = "k" }), spots = {}, emptied = {} }
    X.gifts = G
    -- when each gift was first seen, and where gifts opened lately: a box that turns up where one just opened is what it left behind
    G.firstSeen, G.openedAt, G.halfOf = setmetatable({}, { __mode = "k" }), {}, setmetatable({}, { __mode = "k" })
    -- places where gifts really opened, kept per sea
    local spotFile = "BFHub_gifts_" .. game.PlaceId .. ".json"
    if Cap.files then
        local ok, data = pcall(function() return isfile(spotFile) and HttpService:JSONDecode(readfile(spotFile)) or nil end)
        for _, q in ipairs(ok and type(data) == "table" and data or {}) do
            if type(q) == "table" and isFiniteNum(q[1]) and isFiniteNum(q[2]) and isFiniteNum(q[3]) and #G.spots < 200 then G.spots[#G.spots + 1] = Vector3.new(q[1], q[2], q[3]) end
        end
    end
    function G.remember(pos)
        for _, q in ipairs(G.spots) do if (q - pos).Magnitude < 40 then return end end
        G.spots[#G.spots + 1] = pos
        while #G.spots > 200 do table.remove(G.spots, 1) end
        if not Cap.files then return end
        local out = {}
        for i, q in ipairs(G.spots) do out[i] = { math.floor(q.X), math.floor(q.Y), math.floor(q.Z) } end
        pcall(function() writefile(spotFile, HttpService:JSONEncode(out)) end)
    end
    function G.named(name)
        local l = string.lower(name)
        for _, w in ipairs(Config.PresentExclude) do if string.find(l, w, 1, true) then return false end end
        return lowerHasAny(l, Config.PresentPatterns)
    end
    local function giftObject(inst) return inst:IsA("Model") or inst:IsA("BasePart") end
    local function siblingsNamed(parent)
        local n = 0
        for _, c in ipairs(parent:GetChildren()) do
            if c:IsA("Model") and G.named(c.Name) then n = n + 1 end
            if n > 1 then return true end
        end
        return false
    end
    -- the whole gift an instance belongs to, or nil
    function G.root(inst)
        if not (inst and inst.Parent and inst:IsDescendantOf(Workspace)) then return nil end
        local top
        local cur = inst
        while cur and cur ~= Workspace do
            if cur:IsA("Tool") or cur.Name == "Enemies" or cur.Name == "NPCs" or cur.Name == "Characters" then return nil end
            -- a character carrying a box is not a gift, and neither is anything inside a "Gift Giver"
            if cur:IsA("Model") and not G.named(cur.Name)
                and (cur:FindFirstChildOfClass("Humanoid") or lowerHasAny(cur.Name, Config.PresentPatterns)) then return nil end
            local parent = cur.Parent
            if giftObject(cur) then
                if G.named(cur.Name) and not (cur:IsA("Model") and siblingsNamed(cur)) then
                    top = cur
                elseif not top and parent and parent ~= Workspace and parent:IsA("Folder") and G.named(parent.Name) then
                    top = cur
                end
            end
            cur = parent
        end
        return top
    end
    function G.kind(inst) return inst.ClassName .. ":" .. inst.Name .. "@" .. (inst.Parent and inst.Parent.Name or "?") end
    -- signs that an object can be used: a health value, prompt, click or touch part, an outline, or any attribute
    function G.hint(inst)
        if next(inst:GetAttributes()) then return true end
        for _, d in ipairs(inst:GetDescendants()) do
            if d:IsA("Humanoid") or d:IsA("Highlight") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") or d:IsA("TouchTransmitter") or d:IsA("ValueBase") then return true end
        end
        return false
    end
    function G.visible(inst)
        if inst:IsA("BasePart") and inst.Transparency < 0.95 then return true end
        for _, d in ipairs(inst:GetDescendants()) do
            if d:IsA("BasePart") and d.Transparency < 0.95 then return true end
        end
        return false
    end
    function G.gone(inst) return not (inst.Parent and inst:IsDescendantOf(Workspace) and G.visible(inst)) end
    -- what a gift looks like from outside: loses parts = opened, any other change = the hits do something
    function G.look(inst)
        local parts, n, state = 0, 0, {}
        local function one(d)
            n = n + 1
            if d:IsA("BasePart") then
                if d.Transparency < 0.95 then parts = parts + 1 end
            elseif d:IsA("ValueBase") then state[#state + 1] = d.Name .. tostring(d.Value)
            elseif d:IsA("Humanoid") then state[#state + 1] = tostring(d.Health) end
        end
        one(inst)
        for _, d in ipairs(inst:GetDescendants()) do one(d) end
        for name, v in pairs(inst:GetAttributes()) do state[#state + 1] = name .. tostring(v) end
        table.sort(state)
        return parts, n .. "|" .. parts .. "|" .. table.concat(state, ",")
    end
    function G.scan(force)
        local now = os.clock()
        if G.scanning then return G.list end
        if not force and now - G.t < (G.dirty and 2 or 60) then
            -- streamed in or spawned since the last full scan (given a moment, so all its parts are there)
            for i = #G.fresh, 1, -1 do
                local f = G.fresh[i]
                if now - f.t > 0.15 then
                    table.remove(G.fresh, i)
                    local root = G.root(f.inst)
                    if root and not G.known[root] then
                        G.known[root] = true
                        local pos = pivotPos(root)
                        G.firstSeen[root] = G.firstSeen[root] or os.clock()
                        if pos then G.list[#G.list + 1] = { inst = root, pos = pos, kind = G.kind(root), hint = G.hint(root) } end
                    end
                end
            end
            return G.list
        end
        G.fresh = {}
        G.scanning = true
        local ok, err = pcall(function()
            local list, seen, n = {}, {}, 0
            for _, inst in ipairs(Workspace:GetDescendants()) do
                n = n + 1
                if n % 3000 == 0 then task.wait() end
                if giftObject(inst) and (G.named(inst.Name) or (inst.Parent and inst.Parent:IsA("Folder") and G.named(inst.Parent.Name))) then
                    local root = G.root(inst)
                    if root and not seen[root] then
                        seen[root] = true
                        local pos = pivotPos(root)
                        G.firstSeen[root] = G.firstSeen[root] or os.clock()
                        if pos then list[#list + 1] = { inst = root, pos = pos, kind = G.kind(root), hint = G.hint(root) } end
                    end
                end
            end
            G.list = list
            for root in pairs(seen) do G.known[root] = true end
        end)
        G.scanning, G.t, G.dirty = false, os.clock(), false
        if not ok then Log.add("err", "gift scan: " .. tostring(err)) end
        return G.list
    end
    maid:Give(Workspace.DescendantAdded:Connect(function(inst)
        if giftObject(inst) and #G.fresh < 3000 and (G.named(inst.Name) or (inst.Parent and inst.Parent:IsA("Folder") and G.named(inst.Parent.Name))) then
            G.fresh[#G.fresh + 1] = { inst = inst, t = os.clock() }
        end
    end))
    -- live gifts, best first: kinds that already opened, then ones that look usable, then by distance
    function X.findPresents(limit)
        local hrp, now = getHRP(), os.clock()
        local out = {}
        for i = #G.emptied, 1, -1 do if now - G.emptied[i].t > 600 then table.remove(G.emptied, i) end end
        -- only a new object in the place of an emptied box that is gone (the island loaded again). 6.0 matched any box within
        -- 4 studs that looked the same, and boxes of a pile stand 2.6 studs apart: the unopened neighbour was never hit.
        local function isEmptied(p)
            for _, e in ipairs(G.emptied) do
                if e.inst ~= p.inst and not (e.inst and e.inst.Parent) and (e.pos - p.pos).Magnitude < 1.5 then
                    local _, state = G.look(p.inst)
                    if state == e.state then return true end
                end
            end
            return false
        end
        for i = #G.openedAt, 1, -1 do if now - G.openedAt[i].t > 120 then table.remove(G.openedAt, i) end end
        local function leftBehind(p)
            local seen = G.firstSeen[p.inst]
            for _, o in ipairs(G.openedAt) do
                -- the same place, not the next box of a pile (2.6 studs apart)
                if seen and seen > o.t and (o.pos - p.pos).Magnitude < 1.5 then return true end
            end
            return false
        end
        for _, p in ipairs(G.scan()) do
            if not G.skip[p.inst] and not G.bad[p.kind] and not G.gone(p.inst) and not isEmptied(p) and not leftBehind(p) then
                p.rank = (G.good[p.kind] and 0) or (p.hint and 1) or 2
                p.dist = hrp and (p.pos - hrp.Position).Magnitude or 0
                out[#out + 1] = p
            end
        end
        -- a kind that opened before is worth a detour, a doubtful one is only tried when it is on the way
        for _, p in ipairs(out) do p.score = p.dist + p.rank * 400 end
        table.sort(out, function(a, b) return a.score < b.score end)
        while limit and #out > limit do out[#out] = nil end
        return out
    end
    -- Learns the game's own "hit a gift" call when you open one by hand (called for every remote the game fires).
    function X.giftCapture(remote, method, args)
        local function scan(v, depth)
            local t = typeof(v)
            if t == "Instance" then return G.root(v) end
            if t == "table" and depth < 4 then
                for _, val in pairs(v) do
                    local r = scan(val, depth + 1)
                    if r then return r end
                end
            end
            return nil
        end
        for i = 1, args.n do
            local root = scan(args[i], 0)
            if root and remote == X.keyRemotes() then
                -- the game opens gifts through the keyed call (user's log: "Learned how a gift is hit (22)" with
                -- 22 = the keyed remote). A copy goes stale; hitPresent already sends fresh keyed hits (X.keyAttack).
                if not G.keyedTold then
                    G.keyedTold = true
                    notify("Gifts", "Gifts are hit through the keyed call (" .. remote.Name .. "): sending fresh keyed hits, no copy.", "ok")
                end
                return
            end
            if root then
                if not G.call and not (G.toldFor and G.toldFor[remote.Name]) then
                    G.toldFor = G.toldFor or {}
                    G.toldFor[remote.Name] = true
                    notify("Gifts", "Learned how a gift is hit (" .. remote.Name .. ").", "ok")
                    -- everything given up on before this was hit the wrong way, so try it again
                    G.bad, G.fails = {}, {}
                    for k in pairs(G.skip) do G.skip[k] = nil end
                end
                local tpl = { n = args.n }
                local okT, errT = pcall(function()
                    for i2 = 1, args.n do
                        tpl[i2] = X.template(args[i2], function(v)
                            if v == root then return 1 end
                            if v:IsDescendantOf(root) then return 1, v.Name end
                            return nil
                        end, 0)
                    end
                end)
                if not okT then
                    if not G.copyErrTold then
                        G.copyErrTold = true
                        Log.add("err", "gift call could not be copied: " .. tostring(errT))
                    end
                    return
                end
                G.call = { remote = remote, method = method, args = tpl }
                G.good[G.kind(root)] = true
                return
            end
        end
    end
    function G.replay(inst, part)
        local c = G.call
        if not (c and c.remote.Parent) then return false end
        local args, targets = { n = c.args.n }, { { model = inst, part = part } }
        for i = 1, c.args.n do args[i] = X.subst(c.args[i], 0, targets) end
        local pre = X.fast.pre or X.fast.recentPre
        if pre and pre.remote.Parent and pre.remote ~= c.remote and pre.method == "FireServer" then
            local preArgs = { n = pre.args.n }
            for i = 1, pre.args.n do preArgs[i] = X.subst(pre.args[i], 0, targets) end
            X.fireOwn(pre.remote, "FireServer", preArgs)
        end
        X.fireOwn(c.remote, c.method, args)
        return true
    end
    function X.isFullMoon()
        local sky = Lighting:FindFirstChildOfClass("Sky")
        if not sky then return false end
        local tex = tostring(sky.MoonTextureId)
        for _, id in ipairs(Config.FullMoonTextures) do
            if string.find(tex, id, 1, true) then return true end
        end
        return false
    end
    function X.findTempleOfTime()
        local map = Workspace:FindFirstChild("Map")
        for _, root in ipairs({ map, Workspace }) do
            if root then
                for _, c in ipairs(root:GetChildren()) do
                    if lowerHasAny(c.Name, Config.TempleOfTimePatterns) then return c, pivotPos(c) end
                end
            end
        end
        return nil
    end

    -- Target list: each check returns { text = "...", pos = Vector3 or nil } when present, nil otherwise.
    F.targets = {}
    local function addTarget(group, key, title, check)
        F.targets[#F.targets + 1] = { group = group, key = key, title = title, check = check }
    end
    for _, def in ipairs(Config.SpecialIslands) do
        addTarget("Islands and moon", "isle:" .. def.key, def.title, function()
            local f = X.findSpecial(def)
            return f and { text = def.title, pos = f.pos } or nil
        end)
    end
    addTarget("Islands and moon", "fullmoon", "Full moon", function()
        return X.isFullMoon() and { text = "Full moon" } or nil
    end)
    addTarget("Islands and moon", "v4", "V4 trial ready (Mirage + full moon)", function()
        if not X.isFullMoon() then return nil end
        local f = X.findSpecial(X.specialDef("mirage"))
        return f and { text = "Mirage Island during a full moon", pos = f.pos } or nil
    end)
    addTarget("Fruits", "fruit:any", "Any fruit on the ground", function()
        local list = scanFruits()
        return list[1] and { text = list[1].inst.Name, pos = list[1].part.Position } or nil
    end)
    addTarget("Fruits", "fruit:named", "The fruit typed below", function()
        if F.fruitName == "" then return nil end
        for _, f in ipairs(scanFruits()) do
            if lowerHasAny(f.inst.Name, { F.fruitName }) then return { text = f.inst.Name, pos = f.part.Position } end
        end
        return nil
    end)
    for _, npc in ipairs(Config.FinderNpcs) do
        addTarget("NPCs and dealers", "npc:" .. npc.key, npc.title, function()
            local folder = Workspace:FindFirstChild("NPCs")
            if not folder then return nil end
            for _, c in ipairs(folder:GetChildren()) do
                if lowerHasAny(c.Name, npc.patterns) then return { text = c.Name, pos = pivotPos(c) } end
            end
            return nil
        end)
    end
    for _, boss in ipairs(Config.FinderBosses) do
        addTarget("Bosses", "boss:" .. boss, boss, function(cache)
            local m = cache.bosses[string.lower(boss)]
            return m and { text = m.Name, pos = pivotPos(m) } or nil
        end)
    end
    addTarget("Christmas", "presents", "Christmas presents in the server", function(cache)
        cache.presents = cache.presents or X.findPresents(20)
        local p = cache.presents[1]
        return p and { text = #cache.presents .. " present object(s)", pos = p.pos } or nil
    end)

    -- one pass per scan: living boss models from the Enemies folder, by lowercased name
    local function buildCache()
        local cache = { bosses = {} }
        local folder = Res.Enemies()
        if folder then
            for _, m in ipairs(folder:GetChildren()) do
                if enemyOk(m) then
                    local l = string.lower(m.Name)
                    for _, boss in ipairs(Config.FinderBosses) do
                        local bl = string.lower(boss)
                        if not cache.bosses[bl] and string.find(l, bl, 1, true) then cache.bosses[bl] = m end
                    end
                end
            end
        end
        return cache
    end
    function X.finderScan(onlySelected)
        local cache = buildCache()
        local found = {}
        for _, t in ipairs(F.targets) do
            if not onlySelected or F.sel[t.key] then
                local ok, r = pcall(t.check, cache)
                if ok and r then found[#found + 1] = { target = t, hit = r } end
            end
        end
        return found
    end

    local function saveFinder()
        if not Cap.files then return end
        local keys = {}
        for k, v in pairs(F.sel) do if v then keys[#keys + 1] = k end end
        local visited = {}
        for id in pairs(F.visited) do
            visited[#visited + 1] = id
            if #visited >= 150 then break end
        end
        local data = { active = F.active, sel = keys, fruitName = F.fruitName, delay = F.delay, goTo = F.goTo, visited = visited }
        pcall(writefile, Config.FinderFile, HttpService:JSONEncode(data))
    end
    local function loadFinder()
        if not Cap.files then return nil end
        local ok, raw = pcall(function() return isfile(Config.FinderFile) and readfile(Config.FinderFile) or nil end)
        if not ok or type(raw) ~= "string" then return nil end
        local ok2, data = pcall(function() return HttpService:JSONDecode(raw) end)
        if not ok2 or type(data) ~= "table" then return nil end
        return data
    end

    function X.finderHop()
        F.visited[game.JobId] = true
        local list, err = X.fetchServers()
        if not list then notify("Server Finder", "Server list failed: " .. tostring(err), "err") return end
        local pool = {}
        for _, sv in ipairs(list) do
            if sv.id ~= game.JobId and not F.visited[sv.id] and sv.playing < sv.max - 1 then pool[#pool + 1] = sv end
        end
        if #pool == 0 then
            F.visited = { [game.JobId] = true }
            for _, sv in ipairs(list) do
                if sv.id ~= game.JobId and sv.playing < sv.max - 1 then pool[#pool + 1] = sv end
            end
        end
        if #pool == 0 then notify("Server Finder", "No joinable server in the list right now.", "err") return end
        local pick = pool[math.random(1, #pool)]
        F.visited[pick.id] = true
        saveFinder()
        if Cap.queue then queueReexec() end
        notify("Server Finder", string.format("Nothing here, hopping (%d/%d players)...", pick.playing, pick.max))
        local ok, e = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, pick.id, LocalPlayer) end)
        if not ok then notify("Server Finder", tostring(e), "err") end
    end

    function X.finderStop(reason)
        F.active = false
        F.since = nil
        stopLoop("finder")
        saveFinder()
        if UI.finderHunt then UI.finderHunt.Set(false, true) end
        if UI.finderStatus then UI.finderStatus.Set("Status: " .. (reason or "stopped")) end
    end
    function X.finderTick()
        if not F.active then return end
        local any = false
        for _, v in pairs(F.sel) do if v then any = true break end end
        if not any then
            notify("Server Finder", "Select at least one target first.", "warn")
            X.finderStop("no target selected")
            return
        end
        local found = X.finderScan(true)
        if #found > 0 then
            local f = found[1]
            notify("Server Finder", "FOUND: " .. f.hit.text, "ok")
            X.ping()
            if State.webhookUrl ~= "" then
                X.sendWebhook((State.alertName and (LocalPlayer.Name .. ": ") or "") .. "Server Finder found " .. f.hit.text
                    .. " | join: game:GetService(\"TeleportService\"):TeleportToPlaceInstance(" .. game.PlaceId .. ", \"" .. game.JobId .. "\")")
            end
            X.finderStop("found " .. f.hit.text)
            if F.goTo and f.hit.pos then travelTo(CFrame.new(f.hit.pos + Vector3.new(0, 40, 0))) end
            return
        end
        local now = os.clock()
        F.since = F.since or now
        local left = math.max(0, F.delay - (now - F.since))
        if UI.finderStatus then UI.finderStatus.Set(string.format("Status: hunting, nothing here, hop in %.0fs", left)) end
        if left <= 0 and now - F.lastHop > 15 then
            F.lastHop = now
            task.spawn(X.finderHop)
        end
    end
    function X.finderStart()
        F.active = true
        F.since = nil
        F.visited[game.JobId] = true
        saveFinder()
        if not Cap.queue then
            notify("Server Finder", "No queue_on_teleport: the hunt stops after the first hop. Re-run the loadstring after each hop.", "warn")
        end
        startLoop("finder", 2, X.finderTick)
    end

    -- UI
    local tab = win.Tab("Server Finder")
    tab.Section("Find a server that has...")
    tab.Label("Pick what you want, then turn on the hunt. It checks each server you join and hops until it finds one. It also keeps hunting after each hop.")
    UI.finderStatus = tab.Label("Status: idle")
    local report = tab.Label("This server: not scanned")
    tab.Button("Scan THIS server for everything", function()
        task.spawn(function()
            report.Set("This server: scanning...")
            local found = X.finderScan(false)
            if #found == 0 then report.Set("This server: none of the targets found") return end
            local parts = {}
            for _, f in ipairs(found) do parts[#parts + 1] = f.hit.text end
            report.Set("This server has: " .. table.concat(parts, ", "))
            notify("Server Finder", #found .. " target(s) here, see the list.", "ok")
        end)
    end)
    UI.finderHunt = tab.Toggle("HUNT: hop servers until a selected target is found", false, function(v)
        if v then X.finderStart() else X.finderStop("stopped") end
    end)
    F.goToToggle = tab.Toggle("Fly to the target when found", true, function(v) F.goTo = v saveFinder() end)
    F.delaySlider = tab.Slider("Wait in each server before hopping", 3, 30, F.delay, function(v) F.delay = v saveFinder() end, 1, " s")
    tab.Button("Forget visited servers", function()
        F.visited = {}
        saveFinder()
        notify("Server Finder", "Visited list cleared.", "ok")
    end)

    F.toggles = {}
    local lastGroup
    for _, t in ipairs(F.targets) do
        if t.group ~= lastGroup then
            tab.Section(t.group)
            lastGroup = t.group
            if t.group == "Fruits" then
                F.fruitBox = tab.TextBox("Fruit name", "Kitsune, Dragon, Leopard", function(text)
                    F.fruitName = string.gsub(text, "^%s*(.-)%s*$", "%1")
                    saveFinder()
                end)
            end
        end
        F.toggles[t.key] = tab.Toggle(t.title, false, function(v)
            F.sel[t.key] = v or nil
            saveFinder()
        end)
    end

    tab.Section("Temple of Time (V4 race)")
    tab.Label("V4 trials need a full moon and Mirage Island, so hunt for \"V4 trial ready\" above. The Temple of Time itself is in every Third Sea server.")
    tab.Button("Teleport to the Temple of Time (if loaded)", function()
        local inst, pos = X.findTempleOfTime()
        if not (inst and pos) then
            notify("Temple of Time", "Not found in workspace.Map. Go to the Great Tree area first, or it is named differently on this build.", "err")
            return
        end
        travelTo(CFrame.new(pos + Vector3.new(0, 20, 0)))
    end)

    -- resume a hunt that was running before the last hop
    local saved = loadFinder()
    if saved then
        if type(saved.visited) == "table" then
            for _, id in ipairs(saved.visited) do if type(id) == "string" then F.visited[id] = true end end
        end
        if type(saved.delay) == "number" then F.delay = math.clamp(saved.delay, 3, 30) end
        if type(saved.goTo) == "boolean" then F.goTo = saved.goTo end
        if type(saved.fruitName) == "string" then F.fruitName = saved.fruitName end
        F.delaySlider.Set(F.delay, true)
        F.goToToggle.Set(F.goTo, true)
        if F.fruitBox then F.fruitBox.Set(F.fruitName) end
        if type(saved.sel) == "table" then
            for _, k in ipairs(saved.sel) do
                if type(k) == "string" and F.toggles[k] then F.toggles[k].Set(true) end
            end
        end
        if saved.active == true then
            task.delay(8, function()
                if State.unloaded then return end
                notify("Server Finder", "Resuming the hunt from the last server.", "ok")
                UI.finderHunt.Set(true)
            end)
        end
    end
end)()

local christmasTab = win.Tab("Christmas")
;(function()
    christmasTab.Section("Christmas event")
    local eventStatus = christmasTab.Label("Candy: ...")

    local function getInstanceCFrame(inst)
        if not inst then return nil end
        if inst:IsA("BasePart") then return inst.CFrame end
        if inst:IsA("Model") then
            local ok, cf = pcall(function() return inst:GetPivot() end)
            if ok and typeof(cf) == "CFrame" then return cf end
        end
        local part = inst:FindFirstChildWhichIsA("BasePart", true)
        return part and part.CFrame or nil
    end

    -- Map, _WorldOrigin and NPCs are all under Workspace, so one yielding pass over Workspace covers them.
    local function eachWorkspaceDescendant(fn)
        local n = 0
        for _, inst in ipairs(Workspace:GetDescendants()) do
            n = n + 1
            if n % 4000 == 0 then task.wait() end
            if fn(inst) then return end
        end
    end

    local function findNorthPole()
        local wanted = { northpole = true, ["north pole"] = true, ["christmas island"] = true, christmasisland = true }
        local foundInst, foundCf, partial, partialCf
        eachWorkspaceDescendant(function(inst)
            if inst.Parent and wanted[string.lower(inst.Name)] then
                local cf = getInstanceCFrame(inst)
                if cf then
                    foundInst, foundCf = inst, cf
                    return true
                end
            end
            -- 9.2h: the exact names are guesses; a Model named e.g. "NorthPoleIsland" is the next best
            if not partial and inst:IsA("Model") then
                local l = string.gsub(string.lower(inst.Name), "[%s_%-]", "")
                if string.find(l, "northpole", 1, true) then
                    local cf = getInstanceCFrame(inst)
                    if cf then partial, partialCf = inst, cf end
                end
            end
            return false
        end)
        if foundInst then return foundInst, foundCf, "exact name" end
        return partial, partialCf, partial and "name contains north pole" or nil
    end

    -- 9.2h: the place Candy was found is kept (9.2g walked every player descendant, PlayerGui included, 4 times a
    -- second while opening gifts); looked for again at most every 10 s while it is not found
    local candySrc = { t = -1e9 }
    local function readCandy()
        local src = candySrc
        if src.inst and src.inst.Parent then
            if src.attr then
                local v = src.inst:GetAttribute(src.attr)
                if type(v) == "number" then return v end
            else
                return src.inst.Value
            end
        end
        src.inst = nil
        if os.clock() - src.t < 10 then return nil end
        src.t = os.clock()
        local roots = { LocalPlayer:FindFirstChild("Data"), LocalPlayer:FindFirstChild("leaderstats"), LocalPlayer }
        for _, root in ipairs(roots) do
            if root then
                for name, v in pairs(root:GetAttributes()) do
                    if type(v) == "number" and string.find(string.lower(name), "candy", 1, true) then
                        src.inst, src.attr, src.path = root, name, root:GetFullName() .. " attribute " .. name
                        return v
                    end
                end
                local list = root:GetDescendants()
                if root == LocalPlayer then
                    -- every folder of the player except the GUI, scripts and tools (thousands of objects, never Candy)
                    list = {}
                    for _, c in ipairs(root:GetChildren()) do
                        if not (c:IsA("PlayerGui") or c:IsA("PlayerScripts") or c:IsA("Backpack")) then
                            list[#list + 1] = c
                            for _, d in ipairs(c:GetDescendants()) do list[#list + 1] = d end
                        end
                    end
                end
                for _, d in ipairs(list) do
                    if (d:IsA("IntValue") or d:IsA("NumberValue")) and string.find(string.lower(d.Name), "candy", 1, true) then
                        src.inst, src.attr, src.path = d, nil, d:GetFullName()
                        return d.Value
                    end
                end
            end
        end
        return nil
    end
    X.xmasCandy = function() return readCandy(), candySrc.path end

    -- event enemies: known names, plus every name that was seen coming out of a gift
    local XM = { npT = -1e9, np = nil, npCf = nil, questMobs = nil, questN = -1, learned = {} }
    function XM.northPole(force)
        if force or os.clock() - XM.npT > 60 then
            local was = XM.np
            XM.np, XM.npCf, XM.npHow = findNorthPole()
            XM.npT = os.clock()
            if XM.np ~= was then
                Log.add("christmas", XM.np and string.format("North Pole: %s at (%.0f, %.0f, %.0f), %s", XM.np:GetFullName(), XM.npCf.X, XM.npCf.Y, XM.npCf.Z, XM.npHow)
                    or "North Pole: not found (chimneys and Santa are searched on the whole map)")
            end
        end
        return XM.np, XM.npCf
    end
    function XM.isQuestMob(name)
        if not XM.questMobs or XM.questN ~= #QuestDB.entries + #Farm.valid then
            XM.questMobs, XM.questN = {}, #QuestDB.entries + #Farm.valid
            for _, q in ipairs(QuestDB.entries) do if q.mob then XM.questMobs[q.mob] = true end end
            for _, q in ipairs(Farm.valid) do if q.mob then XM.questMobs[q.mob] = true end end
        end
        return XM.questMobs[name] == true
    end
    function XM.isNamed(mob)
        if XM.learned[mob.Name] then return true end
        local lower = string.lower(mob.Name)
        for _, t in ipairs(Config.ChristmasEvent.EnemyTokens) do
            if string.find(lower, t, 1, true) then return true end
        end
        return false
    end

    christmasTab.Section("Gift boxes")
    local G = X.gifts
    local presentStatus = christmasTab.Label("Gifts: not scanned")
    local presentLabels = {}
    local presentState = { esp = false, auto = false, tour = true, kill = true, opened = 0, killed = 0, delay = 0, history = {}, run = 0, tourT = 0 }
    local function presentPart(inst)
        if inst:IsA("BasePart") then return inst end
        return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
    end
    local function clearPresentLabels()
        for inst, lbl in pairs(presentLabels) do
            destroyESPEntry(lbl)
            presentLabels[inst] = nil
        end
    end
    -- Where to stand: G.gap studs from the nearest box of the whole pile (not only the one that is hit), on the side away
    -- from the pile. 6.0 stood 3 studs from one box and ended up inside the pile. Closer only when the gift does not react.
    G.gap, G.minGap = 5, 2.5
    -- half the width of a gift: big boxes on the ground are as tall as you, small ones on roofs are 2 studs
    function G.half(p)
        local h = G.halfOf[p.inst]
        if h then return h end
        local ok, size = pcall(function()
            if p.inst:IsA("Model") then return p.inst:GetExtentsSize() end
            return p.inst.Size
        end)
        h = (ok and typeof(size) == "Vector3" and isFiniteVec(size)) and math.clamp(math.max(size.X, size.Z) / 2, 0.5, 8) or 1.25
        G.halfOf[p.inst] = h
        return h
    end
    -- the closest a gift may be: its own half width plus a little, so you never stand inside it (big boxes on the ground)
    function G.closest(p) return math.max(G.minGap, G.half(p) + 1.2) end
    function G.standPoint(p, gap)
        gap = math.max(gap, G.closest(p))
        local part = presentPart(p.inst)
        local c = part and part.Position or p.pos
        local pile, sum, n = {}, Vector3.zero, 0
        for _, q in ipairs(G.list) do
            if q.inst ~= p.inst and q.inst.Parent and (q.pos - c).Magnitude < 14 then
                pile[#pile + 1] = q.pos
                sum, n = sum + q.pos, n + 1
            end
        end
        local hrp = getHRP()
        local dir = Vector3.zero
        if n > 0 then
            local center = (sum + c) / (n + 1)
            dir = Vector3.new(c.X - center.X, 0, c.Z - center.Z)
        end
        if dir.Magnitude < 0.3 and hrp then dir = Vector3.new(hrp.Position.X - c.X, 0, hrp.Position.Z - c.Z) end
        if dir.Magnitude < 0.3 then dir = Vector3.new(0, 0, 1) end
        dir = dir.Unit
        local d = gap
        local at = c + dir * d + Vector3.new(0, 1, 0)
        for _ = 1, 8 do
            local close = false
            for _, q in ipairs(pile) do if (q - at).Magnitude < gap then close = true break end end
            if not close then break end
            d = d + 1
            at = c + dir * d + Vector3.new(0, 1, 0)
        end
        return CFrame.lookAt(at, Vector3.new(c.X, at.Y, c.Z))
    end
    local function hitPresent(p, gap)
        local part = presentPart(p.inst)
        local hrp = getHRP()
        if not (part and hrp) then return false end
        hrp.CFrame = G.standPoint(p, gap or G.gap)
        hrp.AssemblyLinearVelocity = Vector3.zero
        if State.autoEquip then pcall(equipSelected) end
        -- the normal swing opens gifts too: no cooldown and a short animation, like the farm's own punches
        if State.noCooldown then pcall(X.clearCooldown, os.clock()) end
        attackOnce()
        if State.noCooldown then pcall(X.quickSwing) end
        -- the keyed call (Config.HitKey) where the game has it: a copied plain call may not count there
        local kr, ks = X.keyRemotes()
        if kr and ks and type(bit32) == "table" then pcall(X.keyAttack, { { model = p.inst, part = part } }) end
        local forced = X.forcedSpeed and X.forcedSpeed()
        local extra = (forced == 10 and 2) or (forced == 9 and 1) or 0
        for _ = 1, extra do G.replay(p.inst, part) end
        if not G.replay(p.inst, part) then
            pcall(X.controllerAttack)
            -- no learned call yet: same shape as an enemy hit (recalled, unverified)
            local a, h = X.netRemotes()
            if a and h then
                X.fireOwn(a, "FireServer", { n = 1, 0 })
                X.fireOwn(h, "FireServer", { n = 2, part, { { p.inst, part } } })
            end
        end
        local prompt = p.inst:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt and type(fireproximityprompt) == "function" then
            pcall(fireproximityprompt, prompt)
        elseif prompt then
            -- 9.2h: no fireproximityprompt: the prompt's own InputHoldBegin / InputHoldEnd (Roblox API, works in reach)
            pcall(function() prompt.HoldDuration = 0 prompt:InputHoldBegin() end)
            task.delay(0.05, function() pcall(function() prompt:InputHoldEnd() end) end)
        end
        local click = p.inst:FindFirstChildWhichIsA("ClickDetector", true)
        if click and type(fireclickdetector) == "function" then pcall(fireclickdetector, click) end
        if Cap.touch and part:FindFirstChildOfClass("TouchTransmitter") then
            pcall(firetouchinterest, hrp, part, 0)
            pcall(firetouchinterest, hrp, part, 1)
        end
        return true
    end
    -- ------------------------------------------------------------------------
    -- Enemies that come out of gifts and chimneys. Every Humanoid that appears anywhere in Workspace is noted with its
    -- time, so it does not matter in which folder the game puts them or how late they come.
    -- ------------------------------------------------------------------------
    local born = setmetatable({}, { __mode = "k" })
    local noDamage = setmetatable({}, { __mode = "k" })
    local spots = {}      -- places that were hit lately: { pos, t = first hit, open = time it opened, done = last hit }
    local spawnLog = {}   -- for the report
    maid:Give(Workspace.DescendantAdded:Connect(function(d)
        if d:IsA("Humanoid") and d.Parent and d.Parent:IsA("Model") then born[d.Parent] = os.clock() end
    end))
    local function isPlayer(m)
        for _, pl in ipairs(Players:GetPlayers()) do if pl.Character == m then return true end end
        return false
    end
    local function giftOpened(p, sp)
        sp.open = os.clock()
        presentState.opened = presentState.opened + 1
        if not G.good[p.kind] then Log.add("christmas", "gift kind that opens: " .. p.kind) end
        G.good[p.kind], G.bad[p.kind], G.fails[p.kind] = true, nil, 0
        G.openedAt[#G.openedAt + 1] = { pos = p.pos, t = os.clock() }
        -- an empty box can stay behind, or come back as a new object when the island loads again
        G.skip[p.inst] = true
        task.delay(1.5, function()
            if G.gone(p.inst) then return end
            local _, state = G.look(p.inst)
            G.emptied[#G.emptied + 1] = { pos = p.pos, t = os.clock(), state = state, inst = p.inst }
        end)
        G.remember(p.pos)
    end
    local function markSpot(pos)
        local now = os.clock()
        for i = #spots, 1, -1 do if now - (spots[i].open or spots[i].t) > 25 then table.remove(spots, i) end end
        local sp = { pos = pos, t = now }
        spots[#spots + 1] = sp
        return sp
    end
    -- did m come out of a gift or chimney? Remembered, because it runs around afterwards.
    local function cameOut(m, onlySpot)
        if X.spawned[m] then return onlySpot == nil or X.spawned[m] == onlySpot end
        local t = born[m]
        if not t or not enemyOk(m) or XM.isQuestMob(X.baseName(m.Name)) then return false end
        -- which gift it came from: one that opened shortly before (enemies come late) beats the one being hit now.
        -- 6.0 took the newest place, so a late enemy of a pile marked the next box as opened and it was never hit again.
        local pos, sp, bestScore = m.HumanoidRootPart.Position, nil, nil
        for i = #spots, 1, -1 do
            local s = spots[i]
            local d = (pos - s.pos).Magnitude
            if t >= s.t and t <= (s.done or t) + 6 and d <= 90 then
                local score = (s.open and t >= s.open - 0.2) and d or 1000 + (#spots - i)
                if not bestScore or score < bestScore then sp, bestScore = s, score end
            end
        end
        if not sp then return false end
        if isPlayer(m) then return false end
        local folder = Res.NPCs()
        if folder and m:IsDescendantOf(folder) and not XM.isNamed(m) then return false end
        X.spawned[m] = sp
        if sp.gift and not sp.open then giftOpened(sp.gift, sp) end -- given up on, but it did open
        sp.enemies = (sp.enemies or 0) + 1
        presentState.delay = math.max(presentState.delay, math.min(t - (sp.open or sp.t), 3))
        if #spawnLog < 25 then spawnLog[#spawnLog + 1] = string.format("%s hp %.0f, %.1f s after the hit", m:GetFullName(), m:FindFirstChildOfClass("Humanoid").MaxHealth, t - sp.t) end
        if not XM.learned[m.Name] then
            XM.learned[m.Name] = true
            Log.add("christmas", "enemy came out: " .. m:GetFullName())
        end
        return onlySpot == nil or sp == onlySpot
    end
    -- nearest enemy that has to be killed now, or nil
    local function nextSpawned()
        if not presentState.kill then return nil end
        local hrp, now = getHRP(), os.clock()
        if not hrp then return nil end
        local best, bestD
        local function look(m, range)
            if not enemyOk(m) or now < (noDamage[m] or 0) then return end
            local d = (m.HumanoidRootPart.Position - hrp.Position).Magnitude
            if d <= range and (not bestD or d < bestD) then best, bestD = m, d end
        end
        for m, t in pairs(born) do
            if now - t < 180 and m.Parent and cameOut(m) then look(m, 1200) end
        end
        local folder = Res.Enemies()
        for _, m in ipairs(folder and folder:GetChildren() or {}) do
            if XM.isNamed(m) then look(m, 200) end
        end
        return best
    end
    -- only our own goals ("event...") may be running; anything else means you or another feature took over
    local function ours() return State.goal == nil or string.sub(State.goal.key, 1, 5) == "event" end
    -- Kills everything that came out, nearest first. Returns true when there was something to fight.
    local function killSpawned(keepGoing, status)
        local fought = false
        while keepGoing() and ours() and not State.unloaded do
            local m = nextSpawned()
            local hum, mine = m and m:FindFirstChildOfClass("Humanoid"), getHum()
            if not m or not mine or mine.Health <= 0 then break end
            fought = true
            presentState.serial = (presentState.serial or 0) + 1
            local hp, hurtT, t0 = hum.Health, os.clock(), os.clock()
            local stopped = false
            X.focus = m
            setGoal("event" .. presentState.serial, function()
                return enemyOk(m) and hoverCF(m.HumanoidRootPart) or nil
            end, State.speed, false)
            while enemyOk(m) and keepGoing() and not State.unloaded do
                mine = getHum()
                -- the hover goal is gone although the enemy lives: STOP, a teleport or your death
                if State.goal == nil or not ours() or not mine or mine.Health <= 0 then stopped = true break end
                status(string.format("fighting %s (%d%%)", m.Name, math.floor(hum.Health / math.max(hum.MaxHealth, 1) * 100)))
                if State.autoEquip then pcall(equipSelected) end
                if State.autoHaki then ensureHaki() end
                local me = getHRP()
                if hum.Health < hp then hp, hurtT = hum.Health, os.clock() end
                -- flying there or saving your life does not count as "cannot be hurt"
                if X.guard.flee or not me or (me.Position - m.HumanoidRootPart.Position).Magnitude > 60 then hurtT = os.clock() end
                if os.clock() - hurtT > 10 or os.clock() - t0 > 120 then
                    noDamage[m] = os.clock() + 60
                    Log.add("christmas", "left " .. m.Name .. " alone: " .. (os.clock() - t0 > 120 and "2 minutes were not enough" or "no damage for 10 s"))
                    break
                end
                task.wait()
            end
            if hum.Health <= 0 or not m.Parent then presentState.killed = presentState.killed + 1 end
            if stopped then break end
        end
        X.focus = nil
        clearGoal("event")
        return fought
    end
    -- After something was opened: how long is it worth waiting for enemies? Learned from the last ones, because some
    -- gifts hold only candy. A late enemy is not lost: the runner turns around as soon as it appears.
    local function waitForSpawn(sp, keepGoing, status, nextIsNear, fixed)
        if not presentState.kill then return end
        local h = presentState.history
        local held = 0
        for _, had in ipairs(h) do if had then held = held + 1 end end
        local limit = fixed or nextIsNear and 0.15 or held > 0 and math.min(presentState.delay + 0.4, 3) or #h < 3 and 1.5 or 0.4
        while os.clock() - (sp.open or sp.t) < limit and keepGoing() and not State.unloaded do
            if nextSpawned() then break end
            status("waiting for enemies to come out")
            task.wait()
        end
        task.delay(6, function()
            h[#h + 1] = sp.enemies ~= nil
            while #h > 6 do table.remove(h, 1) end
        end)
    end
    -- hits one gift until it opens. keepGoing() lets the caller stop it at any moment.
    -- Opened = it is gone, lost its parts, gave Candy, let an enemy out, or changed and then stays the same.
    local function collectPresent(p, keepGoing)
        local sp = markSpot(p.pos)
        sp.gift = p
        local parts0, seen = G.look(p.inst)
        local candy, candyT = readCandy(), os.clock()
        local progressT, changed, opened = os.clock(), false, false
        local gap = math.max(G.gap, G.closest(p))
        local closest = G.closest(p)
        -- a gift can need several hits: "no reaction" means clearly longer than gifts usually take here
        local wait = math.max(G.good[p.kind] and 3 or 2.5, (G.openT or 0) * 1.5)
        X.giftNow = { t = sp.t, gap = gap, start = gap, seen = os.clock() }
        while keepGoing() and not State.unloaded and os.clock() - sp.t < 12 + (G.gap - gap) * 2 + wait do
            X.giftNow.seen, X.giftNow.gap = os.clock(), gap
            if G.gone(p.inst) then opened = true break end
            local parts, now = G.look(p.inst)
            if now ~= seen then
                seen, progressT, changed = now, os.clock(), true
                if parts <= parts0 * 0.5 then opened = true break end
            end
            if candy and os.clock() - candyT > 0.25 then
                candyT = os.clock()
                if (readCandy() or 0) > candy then opened = true break end
            end
            for m, t in pairs(born) do
                if t >= sp.t and cameOut(m, sp) then opened = true break end
            end
            if opened or sp.open then break end
            local quiet = os.clock() - progressT
            if not changed and gap > closest and quiet > wait then
                -- no reaction at all from here: one step closer, never into the box
                gap = math.max(gap - 1, closest)
                progressT = os.clock()
            elseif quiet > (changed and 1.2 or G.good[p.kind] and 4 or 2.2) and (changed or gap <= closest) then
                opened = changed
                break
            end
            hitPresent(p, gap)
            task.wait(0.05)
        end
        sp.done = os.clock()
        X.giftNow = nil
        if opened or sp.open then
            if not sp.open then giftOpened(p, sp) end
            local took = os.clock() - sp.t
            G.openT = G.openT and (G.openT * 0.7 + took * 0.3) or took
            -- 7.0 stood closer for good after one slow gift (big gifts on the ground need several hits) and then stood
            -- inside every big box. Now it takes two gifts in a row that only opened after moving closer.
            if gap < G.gap - 0.01 then
                G.closerVotes = (G.closerVotes or 0) + 1
                if G.closerVotes >= 2 then
                    G.gap, G.closerVotes = math.max(gap, G.minGap), 0
                    Log.add("christmas", string.format("two gifts in a row opened only from %.1f studs: standing that close from now on", G.gap))
                end
            else
                G.closerVotes = 0
                if G.gap < 5 and took < 2 then G.gap = math.min(5, G.gap + 0.5) end
            end
            return true, sp
        end
        if keepGoing() and not State.unloaded then
            G.skip[p.inst] = true
            G.fails[p.kind] = (G.fails[p.kind] or 0) + 1
            if G.fails[p.kind] >= 2 and not G.good[p.kind] then
                G.bad[p.kind] = true
                Log.add("christmas", "treated as decoration (2 did not break): " .. p.kind)
            end
        end
        return false, sp
    end
    -- Places to visit when no gift is in view: where gifts were found before (kept in a file), then the islands.
    -- Nearest unvisited one first; a place counts as visited for 4 minutes.
    local visited = {}
    local function nextStop()
        local hrp, now = getHRP(), os.clock()
        if not hrp then return nil end
        local stops = {}
        local function add(name, pos, bonus)
            for _, o in ipairs(stops) do if (o.pos - pos).Magnitude < 250 then return end end
            stops[#stops + 1] = { name = name, pos = pos, bonus = bonus }
        end
        for _, pos in ipairs(G.spots) do add("a known gift place", pos, 1500) end
        local wo = Workspace:FindFirstChild("_WorldOrigin")
        local loc = wo and wo:FindFirstChild("Locations")
        for _, c in ipairs(loc and loc:GetChildren() or {}) do
            local cf = getInstanceCFrame(c)
            if cf and not string.find(string.lower(c.Name), "^sea") then add(c.Name, cf.Position, 0) end
        end
        for _ = 1, 2 do
            local best, bestScore
            for _, st in ipairs(stops) do
                local fresh = true
                for _, v in ipairs(visited) do if now - v.t < 240 and (v.pos - st.pos).Magnitude < 250 then fresh = false break end end
                local score = (st.pos - hrp.Position).Magnitude - st.bonus
                if fresh and (not bestScore or score < bestScore) then best, bestScore = st, score end
            end
            if best then return best end
            visited = {} -- everything was visited: start over
        end
        return nil
    end
    local function drawPresentLabels(list)
        local seen = {}
        if presentState.esp then
            for i = 1, math.min(#list, 30) do
                local p = list[i]
                local part = presentPart(p.inst)
                if part then
                    seen[p.inst] = true
                    local lbl = presentLabels[p.inst]
                    if not (lbl and lbl.bb.Parent) then
                        lbl = X.newLabel(part, Color3.fromRGB(255, 90, 110), "Gift")
                        presentLabels[p.inst] = lbl
                    end
                    local t = lbl.bb:FindFirstChildOfClass("TextLabel")
                    if t then t.Text = string.format("%s  %.0fm", p.inst.Name, p.dist) end
                end
            end
        end
        for inst, lbl in pairs(presentLabels) do
            if not seen[inst] then
                destroyESPEntry(lbl)
                presentLabels[inst] = nil
            end
        end
    end
    local function presentTick()
        local list = X.findPresents()
        drawPresentLabels(list)
        if not presentState.auto then
            presentStatus.Set("Gifts: " .. #list .. " possible")
            return
        end
        local run = presentState.run
        local function keepGoing() return presentState.auto and presentState.run == run end
        local function status(text)
            presentStatus.Set(string.format("Gifts: %d opened, %d enemies killed | %s", presentState.opened, presentState.killed, text))
        end
        local key = State.goal and State.goal.key
        if key and string.sub(key, 1, 4) ~= "gift" and string.sub(key, 1, 5) ~= "event" then return end -- you are travelling yourself
        local hum = getHum()
        if not hum or hum.Health <= 0 then clearGoal("gift") return end
        if nextSpawned() then
            clearGoal("gift")
            killSpawned(keepGoing, status)
            return
        end
        local p = list[1]
        if p then
            status(string.format("%d in view, next %.0fm", #list, p.dist))
            local at = G.standPoint(p, G.gap)
            setGoal("gift", function() return at end, State.speed, false)
            local t0 = os.clock()
            local goal = State.goal
            while keepGoing() and State.goal == goal and not State.unloaded do
                local me = getHRP()
                if not me or G.gone(p.inst) or os.clock() - t0 > p.dist / math.max(State.speed, 50) * 1.6 + 4 then break end
                if (me.Position - at.Position).Magnitude < 8 or nextSpawned() then break end
                task.wait()
            end
            local me = getHRP()
            local there = State.goal == goal and me and (me.Position - at.Position).Magnitude < 8 and not G.gone(p.inst)
            if State.goal == goal then clearGoal("gift") end
            if not there or nextSpawned() then return end
            status("opening")
            local ok, sp = collectPresent(p, keepGoing)
            if ok then
                local nxt = X.findPresents(1)[1]
                waitForSpawn(sp, keepGoing, status, nxt ~= nil and nxt.dist < 200)
            end
            return
        end
        if not presentState.tour then
            clearGoal("gift")
            status("none left here, waiting for new ones")
            return
        end
        -- flying to the next place; the check above stops the flight as soon as a gift comes into view
        if key == "gifttour" then return end
        if os.clock() - presentState.tourT < 1.5 then return end
        local stop = nextStop()
        if not stop then return end
        status("none in view, searching " .. stop.name)
        local over = CFrame.new(stop.pos + Vector3.new(0, 50, 0))
        setGoal("gifttour", function() return over end, State.speed, true, function()
            visited[#visited + 1] = { pos = stop.pos, t = os.clock() }
            presentState.tourT = os.clock()
        end)
    end
    local function refreshPresentLoop()
        if presentState.esp or presentState.auto then
            startLoop("xmasPresents", 0.05, presentTick)
        else
            stopLoop("xmasPresents")
            clearPresentLabels()
        end
    end
    -- only one thing can steer the character: turning one on switches the others off
    X.steer = X.steer or {}
    function X.takeWheel(who)
        for name, stop in pairs(X.steer) do if name ~= who then stop() end end
        for _, key in ipairs({ "Farm/Auto farm selected mob", "Farm/Auto farm by level", "Farm/Auto farm nearest (any mob)" }) do
            local e = X.regFind(key)
            if e and e.obj.Get() then e.obj.Set(false) end
        end
        clearGoal()
    end
    local autoGiftToggle = christmasTab.Toggle("Auto open gifts", false, function(v)
        if v then X.takeWheel("gifts") end
        presentState.auto = v
        presentState.run = presentState.run + 1
        if not v then
            clearGoal("gift")
            clearGoal("event")
            X.focus = nil
        else
            visited, noDamage = {}, setmetatable({}, { __mode = "k" })
        end
        refreshPresentLoop()
    end, "Flies to a gift, breaks it, kills what comes out, goes to the next")
    christmasTab.Toggle("Kill the enemies that spawn", true, function(v) presentState.kill = v end, "From gifts and chimneys, and event enemies on the way")
    X.steer.gifts = function() autoGiftToggle.Set(false) end
    christmasTab.Toggle("Search other islands when none are left", true, function(v) presentState.tour = v end)
    christmasTab.Toggle("Gift ESP", false, function(v)
        presentState.esp = v
        refreshPresentLoop()
    end, "Shows the 30 nearest gifts through walls")
    christmasTab.Button("Open the nearest gift", function()
        G.scan(true)
        local p = X.findPresents(1)[1]
        if not p then notify("Gifts", "No gift found here. Send me the Christmas report so I can see the real names.", "err") return end
        X.takeWheel()
        travelTo(CFrame.new(p.pos + Vector3.new(0, 3, 6)), function()
            local ok, sp = collectPresent(p, ours)
            if ok then
                local function status(text) presentStatus.Set("Gifts: " .. text) end
                waitForSpawn(sp, ours, status, false, 3) -- a single gift: nobody comes back for late ones
                killSpawned(ours, status)
            end
            notify("Gifts", ok and "Opened." or "It did not break. Open one by hand so the hub can learn it.", ok and "ok" or "err")
        end)
    end)
    christmasTab.Button("Forget what I learned about gifts", function()
        G.good, G.bad, G.fails, G.emptied, G.call, G.t = {}, {}, {}, {}, nil, -1e9
        for k in pairs(G.skip) do G.skip[k] = nil end
        notify("Gifts", "Cleared. Every gift will be tried again.", "ok")
    end)
    christmasTab.Button("Hunt servers that have gifts", function()
        if not (X.finder and X.finder.toggles.presents and UI.finderHunt) then return end
        X.finder.toggles.presents.Set(true)
        UI.finderHunt.Set(true)
        notify("Gifts", "Server Finder is hunting. Stop it in the Server Finder tab.", "ok")
    end)
    -- Chimneys, free fruit, Candy cap, event clock.
    ;(function()
        local CE = Config.ChristmasEvent
        local S = { chimney = false, fruit = false, cap = false, np = nil, npT = 0 }
        local function nameHas(name, patterns)
            local l = string.lower(name)
            for _, p in ipairs(patterns) do
                if string.find(l, p, 1, true) then return true end
            end
            return false
        end
        christmasTab.Section("Chimney deliveries")
        -- 9.2h, priority jobs (order and why: Config.ChristmasEvent.Priority): the free fruit and chimney delivery.
        -- While one has work it holds the wheel: each farm mode and Auto open gifts that is on goes off (switched on
        -- again meanwhile, it goes off again), and what it switched off goes back on when the job is done.
        local P = { owner = nil, why = "", paused = {}, order = {}, last = nil }
        X.xmasPriority = P
        P.keys = { "Farm/Auto farm selected mob", "Farm/Auto farm by level", "Farm/Auto farm nearest (any mob)",
            "Farm/Auto farm strongest enemy (bosses)", "Christmas/Auto open gifts" }
        UI.xmasPrioLbl = christmasTab.Label("Priority: no job has work")
        local function rank(who)
            for i, w in ipairs(CE.Priority or {}) do if w == who then return i end end
            return 99
        end
        function P.sweep()
            for _, key in ipairs(P.keys) do
                local e = X.regFind(key)
                if e and e.obj.Get() == true then
                    if not P.paused[key] then
                        P.paused[key] = true
                        P.order[#P.order + 1] = key
                    end
                    pcall(e.obj.Set, false)
                end
            end
        end
        local function grant(who, why)
            if P.owner ~= who then
                Log.add("christmas", string.format("priority: %s takes the wheel (%s)%s", who, why, P.owner and (", from " .. P.owner) or ""))
            end
            P.owner, P.why, P.since = who, why, os.clock()
            P.sweep()
        end
        -- true when `who` holds the wheel now (why: what it is doing, shown in the label). A job earlier in the order
        -- asks the holder to hand over at its next safe point (a flight or a wait). A raid is never interrupted.
        function P.take(who, why)
            if State.raidMode then return false end
            if P.owner == nil or P.owner == who then
                grant(who, why)
                return true
            end
            if rank(who) < rank(P.owner) then P.want, P.wantWhy = who, why end
            return false
        end
        -- the holder calls this at safe points. true: go on. false: it handed over, waited and holds the wheel again
        -- (or was stopped meanwhile, keepGoing() says which); the caller redoes its step.
        function P.yield(who, keepGoing)
            if P.owner ~= who or not P.want or P.want == who then return true end
            local w, why = P.want, P.wantWhy
            P.want, P.wantWhy = nil, nil
            P.waiting = who
            clearGoal()
            grant(w, why .. "; " .. who .. " waits")
            while P.owner ~= who and P.owner ~= nil and keepGoing() do task.wait(0.1) end
            if P.waiting == who then P.waiting = nil end
            if keepGoing() and P.owner == nil then grant(who, "back after " .. w) end
            return false
        end
        function P.give(who)
            if P.waiting == who then P.waiting = nil end
            if P.owner ~= who then return end
            if P.waiting then
                local w = P.waiting
                P.waiting = nil
                grant(w, "back after " .. who)
                return
            end
            P.owner, P.why, P.want = nil, "", nil
            local back = {}
            for _, key in ipairs(P.order) do
                local e = X.regFind(key)
                if e and e.obj.Get() ~= true then
                    pcall(e.obj.Set, true)
                    back[#back + 1] = key
                end
            end
            P.paused, P.order = {}, {}
            P.last = who .. " done " .. os.date("!%H:%M") .. " UTC"
            Log.add("christmas", "priority: " .. who .. " done, switched back on: " .. (#back > 0 and table.concat(back, ", ") or "nothing (nothing was on)"))
        end
        function P.text()
            if P.owner then return string.format("Priority: %s (%s)", P.owner, P.why) end
            return "Priority: no job has work" .. (P.last and (" | last: " .. P.last) or "")
        end
        local deliverStatus = christmasTab.Label("Chimneys: not started")

        -- Chimney delivery. Guides: take a batch of gifts from Santa Claus at the North Pole, then jump down
        -- 8 chimneys. A new batch every 30 minutes. How Santa hands the batch over is unknown, so if he has no
        -- usable prompt the hub parks next to him and waits for you to accept it.
        local C = { step = "idle", done = {}, count = 0, run = 0, nextBatch = 0 }
        -- 9.2h, my choices (not game data): one chimney is never wider than MaxWidth studs (wider is a group of chimneys
        -- or a house), the drop goes at most MaxDepth studs below its opening, a delivery shows within SignWait seconds
        -- and a chimney without any sign that is taller than MaxTall is smoke, a tower or a pole, never a target
        C.MaxWidth, C.MaxDepth, C.SignWait, C.MaxTall = 40, 30, 1.0, 60
        local function findRoots(patterns, near, radius)
            local out, seen = {}, {}
            eachWorkspaceDescendant(function(inst)
                if (inst:IsA("Model") or inst:IsA("BasePart")) and nameHas(inst.Name, patterns) then
                    local root = inst
                    while root.Parent and root.Parent ~= Workspace and root.Parent:IsA("Model") and nameHas(root.Parent.Name, patterns) do root = root.Parent end
                    if not seen[root] then
                        seen[root] = true
                        local cf = getInstanceCFrame(root)
                        if cf and (not near or (cf.Position - near).Magnitude <= radius) then out[#out + 1] = { inst = root, pos = cf.Position } end
                    end
                end
                return false
            end)
            return out
        end
        local function keep(run) return function() return not State.unloaded and S.chimney and C.run == run end end
        -- blocking move; false when it was stopped. 9.2h: chimney delivery has priority, so when something else takes
        -- the goal it is paused (P.sweep) and the trip goes on (at most 20 times; never against a raid).
        local function go(cf, run)
            local arrived, retakes = false, 0
            travelTo(cf, function() arrived = true end)
            local mine = State.goal
            while not arrived do
                if State.unloaded or not S.chimney or C.run ~= run then
                    if State.goal == mine then clearGoal("travel") end
                    return false
                end
                local handed = not P.yield("chimney delivery", keep(run))
                if handed or State.goal ~= mine then
                    task.wait()
                    if arrived then return true end
                    retakes = retakes + 1
                    if retakes > 20 or State.raidMode or not keep(run)() then return false end
                    P.sweep()
                    travelTo(cf, function() arrived = true end)
                    mine = State.goal
                end
                task.wait()
            end
            return true
        end
        local function hold(seconds, run)
            local t0 = os.clock()
            while os.clock() - t0 < seconds do
                if State.unloaded or not S.chimney or C.run ~= run then return false end
                P.yield("chimney delivery", keep(run))
                task.wait(0.1)
            end
            return true
        end
        -- 9.2f: every way the game may take an interaction, at once and without the hold time (the user: "it doesn't
        -- interact with the NPCs really fast"). Returns how many prompts / click detectors / touch parts it used.
        -- 9.2h: without fireproximityprompt (some executors) the prompt's own InputHoldBegin / InputHoldEnd (Roblox API).
        -- 9.2h: a chimney Part's OWN prompt / click detector counts too (9.2g looked only at the part itself, so a
        -- "Chimney" part with a ProximityPrompt inside was never used: "doesn't do the chimney quests")
        local function interact(inst, only)
            local hrp = getHRP()
            local n = 0
            local list = only and { only } or inst:GetDescendants()
            if not only and inst:IsA("BasePart") then table.insert(list, 1, inst) end
            for i, d in ipairs(list) do
                if i > 800 then break end
                if d:IsA("ProximityPrompt") then
                    pcall(function() d.HoldDuration = 0 d.RequiresLineOfSight = false end)
                    if type(fireproximityprompt) == "function" then
                        pcall(fireproximityprompt, d)
                    else
                        pcall(function() d:InputHoldBegin() end)
                        task.delay(0.05, function() pcall(function() d:InputHoldEnd() end) end)
                    end
                    n = n + 1
                elseif d:IsA("ClickDetector") and type(fireclickdetector) == "function" then
                    pcall(fireclickdetector, d)
                    n = n + 1
                elseif hrp and Cap.touch and d:IsA("BasePart") and d:FindFirstChildOfClass("TouchTransmitter") then
                    pcall(firetouchinterest, hrp, d, 0)
                    pcall(firetouchinterest, hrp, d, 1)
                    n = n + 1
                end
            end
            return n
        end
        local function v3s(v) return string.format("(%.0f, %.0f, %.0f)", v.X, v.Y, v.Z) end
        local function onCharacter(inst)
            for _, pl in ipairs(Players:GetPlayers()) do
                if pl.Character and inst:IsDescendantOf(pl.Character) then return true end
            end
            return false
        end
        -- the box around an object's own parts (9.2g used the model pivot, which can be anywhere)
        local function boxOf(inst)
            local lo, hi, n = nil, nil, 0
            local function add(p)
                local cf, sz = p.CFrame, p.Size
                local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
                local h = Vector3.new(math.abs(r.X) * sz.X / 2 + math.abs(u.X) * sz.Y / 2 + math.abs(l.X) * sz.Z / 2,
                    math.abs(r.Y) * sz.X / 2 + math.abs(u.Y) * sz.Y / 2 + math.abs(l.Y) * sz.Z / 2,
                    math.abs(r.Z) * sz.X / 2 + math.abs(u.Z) * sz.Y / 2 + math.abs(l.Z) * sz.Z / 2)
                local a, b = cf.Position - h, cf.Position + h
                if not lo then
                    lo, hi = a, b
                else
                    lo = Vector3.new(math.min(lo.X, a.X), math.min(lo.Y, a.Y), math.min(lo.Z, a.Z))
                    hi = Vector3.new(math.max(hi.X, b.X), math.max(hi.Y, b.Y), math.max(hi.Z, b.Z))
                end
            end
            if inst:IsA("BasePart") then add(inst) end
            for _, d in ipairs(inst:GetDescendants()) do
                n = n + 1
                if n > 600 then break end
                if d:IsA("BasePart") then add(d) end
            end
            if not (lo and isFiniteVec(lo) and isFiniteVec(hi)) then return nil end
            return { lo = lo, hi = hi, center = (lo + hi) / 2, size = hi - lo }
        end
        -- what makes a chimney look like part of the event: prompts, click detectors, touch parts, markers, attributes
        local function hintsOf(inst)
            local h, touch, total = {}, {}, 0
            local function note(k) h[k] = (h[k] or 0) + 1 total = total + 1 end
            local list = inst:GetDescendants()
            if inst:IsA("BasePart") then table.insert(list, 1, inst) end
            for i, d in ipairs(list) do
                if i > 600 then break end
                if d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
                    note(d:IsA("ProximityPrompt") and "prompt" or "click detector")
                    -- where you stand to use it: its part, attachment or model
                    local at = d.Parent
                    local pos = at and (at:IsA("BasePart") and at.Position or at:IsA("Attachment") and at.WorldPosition or nil)
                    if not pos and at then
                        local cf = getInstanceCFrame(at)
                        pos = cf and cf.Position
                    end
                    if pos and isFiniteVec(pos) then touch[#touch + 1] = { use = d, pos = pos } end
                elseif d:IsA("TouchTransmitter") then
                    note("touch part")
                    if d.Parent and d.Parent:IsA("BasePart") then touch[#touch + 1] = { part = d.Parent, pos = d.Parent.Position } end
                elseif d:IsA("Highlight") or d:IsA("BillboardGui") or d:IsA("Beam") then note("marker")
                end
            end
            if next(inst:GetAttributes()) then note("attributes") end
            return h, touch, total
        end
        local function hintText(h)
            local out = {}
            for k, v in pairs(h) do out[#out + 1] = k .. " x" .. v end
            table.sort(out)
            return table.concat(out, ", ")
        end
        -- 9.2h, the tester's 9.2g report: "Auto chimney: it just randomly teleports you to the sky and doesn't do the
        -- chimney quests". findRoots climbed from a chimney into every parent Model whose name also has "chimney", so a
        -- "Chimneys" group of all of them was ONE chimney: the hub stood 12 studs over the group's tallest part at its pivot
        -- (the sky), dropped once, called it done after 1.3 s without any check and waited 30 minutes.
        -- Now one chimney = the box of its own parts, never a group wider than C.MaxWidth (its children are the chimneys).
        -- Chimneys with a sign (prompt, click, touch part, marker, attributes) go first; when any has one, the plain
        -- decorations are skipped.
        function C.findChimneys(near, radius)
            local raw = {}
            eachWorkspaceDescendant(function(inst)
                if (inst:IsA("Model") or inst:IsA("BasePart")) and nameHas(inst.Name, CE.ChimneyPatterns) and not onCharacter(inst) then raw[#raw + 1] = inst end
                return false
            end)
            local roots, seen = {}, {}
            local function wide(b) return math.max(b.size.X, b.size.Z) > C.MaxWidth end
            local function consider(inst)
                if seen[inst] then return end
                local b = boxOf(inst)
                if not b then return end
                if wide(b) then
                    -- a group or a house: its own children are the chimneys
                    seen[inst] = true
                    for _, c in ipairs(inst:GetChildren()) do
                        if (c:IsA("Model") or c:IsA("BasePart")) and not seen[c] then
                            local cb = boxOf(c)
                            if cb and not wide(cb) then
                                seen[c] = true
                                roots[#roots + 1] = { inst = c, box = cb, via = inst:GetFullName() }
                            end
                        end
                    end
                    return
                end
                local root, rb, p = inst, b, inst.Parent
                while p and p ~= Workspace and p:IsA("Model") and nameHas(p.Name, CE.ChimneyPatterns) do
                    local pb = boxOf(p)
                    if not pb or wide(pb) then break end
                    root, rb, p = p, pb, p.Parent
                end
                if seen[root] then return end
                seen[root] = true
                roots[#roots + 1] = { inst = root, box = rb }
            end
            for _, inst in ipairs(raw) do consider(inst) end
            local out = {}
            for _, r in ipairs(roots) do
                local c = r.box.center
                if not near or (c - near).Magnitude <= radius then
                    local dup
                    for _, o in ipairs(out) do
                        -- same spot AND touching (within 4 studs up or down): smoke far above is not part of it
                        if (Vector3.new(o.box.center.X, 0, o.box.center.Z) - Vector3.new(c.X, 0, c.Z)).Magnitude < 8
                            and r.box.lo.Y <= o.box.hi.Y + 4 and o.box.lo.Y <= r.box.hi.Y + 4 then dup = o break end
                    end
                    if dup then
                        -- one chimney in two pieces (a top and a base): one box around both
                        local lo = Vector3.new(math.min(dup.box.lo.X, r.box.lo.X), math.min(dup.box.lo.Y, r.box.lo.Y), math.min(dup.box.lo.Z, r.box.lo.Z))
                        local hi = Vector3.new(math.max(dup.box.hi.X, r.box.hi.X), math.max(dup.box.hi.Y, r.box.hi.Y), math.max(dup.box.hi.Z, r.box.hi.Z))
                        dup.box = { lo = lo, hi = hi, center = (lo + hi) / 2, size = hi - lo }
                        dup.extra = dup.extra or {}
                        dup.extra[#dup.extra + 1] = r.inst
                    else
                        out[#out + 1] = r
                    end
                end
            end
            local marked = 0
            for _, r in ipairs(out) do
                r.hints, r.touch, r.signs = hintsOf(r.inst)
                for _, e in ipairs(r.extra or {}) do
                    local h2, t2, n2 = hintsOf(e)
                    for k, v in pairs(h2) do r.hints[k] = (r.hints[k] or 0) + v end
                    for _, tp in ipairs(t2) do r.touch[#r.touch + 1] = tp end
                    r.signs = r.signs + n2
                end
                r.pos = r.box.center
                if r.signs > 0 then marked = marked + 1 end
            end
            local list = {}
            for _, r in ipairs(out) do
                if (marked == 0 and r.box.size.Y <= C.MaxTall) or r.signs > 0 then
                    r.why = r.signs > 0 and ("it has " .. hintText(r.hints)) or "its name has \"chimney\" (no chimney here has a prompt, click, touch part or marker)"
                    if r.via then r.why = r.why .. ", one of the chimneys in " .. r.via end
                    list[#list + 1] = r
                end
            end
            return list, #out - #list, #raw
        end
        -- Santa: a model with a Humanoid and a prompt beats a decoration that only has "santa" in its name
        -- (a "Santa" sleigh or statue in the sky has neither a Humanoid nor a prompt: it is never a target, 9.2g flew to it)
        function C.findSanta(near)
            local best, bestScore, bestWhy
            local all = findRoots(CE.SantaPatterns, near, 3000)
            local me = getHRP()
            local ref = near or (me and me.Position)
            for _, c in ipairs(all) do
                if not onCharacter(c.inst) then
                    local h = hintsOf(c.inst)
                    local hum = c.inst:IsA("Model") and c.inst:FindFirstChildOfClass("Humanoid")
                    local useful = (h.prompt or 0) + (h["click detector"] or 0)
                    if hum or useful > 0 then
                        local score = (useful > 0 and 0 or 2) + (hum and 0 or 1)
                        if ref then score = score + math.min((c.pos - ref).Magnitude / 20000 + math.abs(c.pos.Y - ref.Y) / 2000, 0.9) end
                        if not bestScore or score < bestScore then
                            best, bestScore = c, score
                            bestWhy = (hum and "an NPC" or "no Humanoid") .. (useful > 0 and (" with " .. hintText(h)) or ", nothing to interact with")
                        end
                    end
                end
            end
            return best, bestWhy, #all
        end
        local function giftTools()
            local n = 0
            for _, holder in ipairs({ LocalPlayer:FindFirstChildOfClass("Backpack") or false, LocalPlayer.Character or false }) do
                for _, t in ipairs(holder and holder:GetChildren() or {}) do
                    if t:IsA("Tool") and nameHas(t.Name, Config.PresentPatterns) then n = n + 1 end
                end
            end
            return n
        end
        -- quest text on screen after Santa (what the game says to do), at most 3 lines
        local function questText()
            local pg = LocalPlayer:FindFirstChild("PlayerGui")
            local out, n = {}, 0
            for _, d in ipairs(pg and pg:GetDescendants() or {}) do
                n = n + 1
                if n > 20000 or #out >= 3 then break end
                if d:IsA("TextLabel") and d.Visible and not (X.hubGui and d:IsDescendantOf(X.hubGui)) then
                    local l = string.lower(d.Text)
                    if string.find(l, "chimney", 1, true) or string.find(l, "deliver", 1, true) then out[#out + 1] = string.sub(d.Text, 1, 80) end
                end
            end
            return #out > 0 and (" | on screen: " .. table.concat(out, " / ")) or ""
        end
        local function snapshot(ch)
            local prompts, markers = 0, 0
            for _, inst in ipairs({ ch.inst, table.unpack(ch.extra or {}) }) do
                for _, d in ipairs(inst:GetDescendants()) do
                    if d:IsA("ProximityPrompt") and d.Enabled then prompts = prompts + 1
                    elseif (d:IsA("Highlight") and d.Enabled) or (d:IsA("BillboardGui") and d.Enabled) or d:IsA("Beam") then markers = markers + 1 end
                end
            end
            return { candy = readCandy(), tools = giftTools(), prompts = prompts, markers = markers }
        end
        -- what says the chimney took the gift: Candy up, a gift tool used up, its prompt or marker gone
        local function signSince(ch, s0)
            if not ch.inst.Parent then return "the chimney object went away" end
            local s1 = snapshot(ch)
            if s0.candy and s1.candy and s1.candy > s0.candy then return "Candy +" .. tostring(s1.candy - s0.candy) end
            if s1.tools < s0.tools then return "a gift left your inventory" end
            if s1.prompts < s0.prompts then return "its prompt went away" end
            if s1.markers < s0.markers then return "its marker went away" end
            return nil
        end
        local NOSIGN = "no sign of a delivery"
        -- one chimney: over its opening, down its shaft (touch parts fire when you pass through them, also without
        -- firetouchinterest), through each of its touch parts, interact, wait for a sign, kill what came out, up again
        local function dropInto(ch, run, idx, total)
            local b = ch.box
            local cx, cz, top = b.center.X, b.center.Z, b.hi.Y
            local floor = math.max(b.lo.Y + 2, top - C.MaxDepth)
            local fph = tonumber(Workspace.FallenPartsDestroyHeight) or -500
            if floor < fph + 50 then floor = fph + 50 end -- never below the map
            Log.add("christmas", string.format("chimney %d/%d: %s, opening at %s, box %.0fx%.0fx%.0f, down to Y %.0f; chosen because %s",
                idx, total, ch.inst:GetFullName(), v3s(Vector3.new(cx, top, cz)), b.size.X, b.size.Y, b.size.Z, floor, ch.why))
            local sp = markSpot(ch.pos)
            if not go(CFrame.new(cx, top + 6, cz), run) then return false end
            local s0 = snapshot(ch)
            interact(ch.inst)
            -- an "event" goal holds you where the hub puts you, with collisions off (no fling out of the roof)
            local holdCF = CFrame.new(cx, top + 2, cz)
            setGoal("eventchimney", function() return holdCF end, State.speed, false)
            local function place(cf)
                holdCF = cf
                local hrp = getHRP()
                if hrp then
                    hrp.CFrame = cf
                    hrp.AssemblyLinearVelocity = Vector3.zero
                end
            end
            local function going() return S.chimney and C.run == run and not State.unloaded end
            local y = top + 2
            while y > floor do
                y = math.max(floor, y - 3)
                place(CFrame.new(cx, y, cz))
                task.wait()
                if not going() then clearGoal("event") return false end
            end
            -- each touch part (stand in it) and each prompt / click detector (stand next to it, use that one), at most 8
            -- (a trigger deeper than the drop is still visited: you are held there with collisions off and taken up
            -- after; never lower than 50 studs over the map's kill height)
            for i, t in ipairs(ch.touch) do
                if i > 8 or not going() then break end
                if t.part and t.part.Parent then
                    local tp = t.part.Position
                    place(CFrame.new(tp.X, math.max(tp.Y, fph + 50), tp.Z))
                    task.wait(0.1)
                elseif t.use and t.use.Parent then
                    place(CFrame.new(t.pos.X, math.max(t.pos.Y + 2, fph + 50), t.pos.Z))
                    task.wait()
                    interact(ch.inst, t.use)
                    task.wait(0.05)
                end
            end
            interact(ch.inst)
            for _, e in ipairs(ch.extra or {}) do interact(e) end
            sp.open, sp.done = os.clock(), os.clock()
            local sign
            while os.clock() - sp.open < C.SignWait and going() do
                sign = signSince(ch, s0)
                if sign then break end
                task.wait(0.1)
            end
            local function status(text) deliverStatus.Set("Chimneys: " .. text) end
            if going() then
                waitForSpawn(sp, going, status, false, 1)
                killSpawned(going, status)
            end
            sign = sign or signSince(ch, s0) or (sp.enemies and (sp.enemies .. " enemies came out")) or NOSIGN
            Log.add("christmas", string.format("chimney %d/%d result: %s", idx, total, sign))
            -- up again; the goal is cleared first, so the jump up is not taken for a server pull-back
            clearGoal("event")
            local me = getHRP()
            if me then me.CFrame = CFrame.new(cx, top + 6, cz) end
            if not going() then return false end
            return true, sign
        end
        local function deliverRound(run)
            if os.clock() < C.nextBatch then
                deliverStatus.Set(string.format("Chimneys: %s. Next round in %d min", C.lastRound or "waiting", math.ceil((C.nextBatch - os.clock()) / 60)))
                return
            end
            if not P.take("chimney delivery", "going for a batch of gifts") then
                deliverStatus.Set("Chimneys: waiting, " .. (State.raidMode and "a raid is running" or (tostring(P.owner) .. " goes first")))
                return
            end
            local _, npCf = XM.northPole(false)
            local near = npCf and npCf.Position
            local hrp = getHRP()
            if near and hrp and (hrp.Position - near).Magnitude > 1500 then
                deliverStatus.Set("Chimneys: flying to the North Pole")
                if not go(npCf + Vector3.new(0, 40, 0), run) then return end
            end
            local santa, santaWhy, santaN = C.findSanta(near)
            if santa then
                Log.add("christmas", string.format("Santa: %s at %s (%s; %d object(s) named santa)", santa.inst:GetFullName(), v3s(santa.pos), santaWhy, santaN))
                deliverStatus.Set("Chimneys: going to Santa")
                P.take("chimney delivery", "taking the batch from Santa")
                if not go(CFrame.new(santa.pos + Vector3.new(0, 1, 6)), run) then return end
                local tools0 = giftTools()
                local used = interact(santa.inst)
                if used > 0 then
                    -- the hub talked to Santa itself (prompt / click): twice more within half a second in case the first
                    -- came before the prompt was in reach, then straight on (the user: "talk to it really fast and then go back")
                    deliverStatus.Set("Chimneys: took the gifts from Santa (" .. used .. " interaction(s))")
                    for _ = 1, 2 do
                        if not hold(0.25, run) then return end
                        interact(santa.inst)
                    end
                else
                    notify("Chimneys", "Santa has no prompt the hub can use: talk to him and take the gifts. Deliveries start in 8 seconds.", "ok")
                    deliverStatus.Set("Chimneys: accept the gifts from Santa now")
                    if not hold(8, run) then return end
                end
                Log.add("christmas", string.format("after Santa: gift tools %d -> %d%s", tools0, giftTools(), questText()))
            else
                notifyOnce("xmasnosanta", "Chimneys", "Santa was not found. If you already hold the gifts this still works.", "warn")
            end
            local chims, skipped, rawN = C.findChimneys(near, 4000)
            Log.add("christmas", string.format("chimneys: %d to visit, %d skipped (no sign while others have one, or plain and taller than " .. C.MaxTall .. " studs), %d object(s) named chimney%s", #chims, skipped, rawN,
                near and string.format(" (within 4000 studs of %s)", v3s(near)) or " (North Pole not found: whole map)"))
            if #chims == 0 then
                -- 9.2h: no 30 s wait holding the wheel; the farm gets it back and the hub looks again in a minute
                deliverStatus.Set("Chimneys: no chimney object found. Tap Copy Christmas report and send it")
                C.nextBatch, C.lastRound = os.clock() + 60, "no chimney found"
                return
            end
            local delivered, signed, total = 0, 0, #chims
            while #chims > 0 do
                local me = getHRP()
                if not me then return end
                table.sort(chims, function(a, b) return (a.pos - me.Position).Magnitude < (b.pos - me.Position).Magnitude end)
                local ch = table.remove(chims, 1)
                deliverStatus.Set(string.format("Chimneys: visited %d, %d to go", delivered, #chims + 1))
                P.take("chimney delivery", string.format("carrying the gifts: chimney %d of %d", delivered + 1, total))
                local ok, sign = dropInto(ch, run, delivered + 1, total)
                if not ok then return end
                delivered = delivered + 1
                if sign ~= NOSIGN then signed = signed + 1 end
            end
            Log.add("christmas", "chimney round finished, visited " .. delivered .. ", " .. signed .. " with a sign of a delivery, Candy " .. tostring(readCandy() or "unknown"))
            if signed == 0 then
                -- nothing took a gift: try Santa and the chimneys again in 1 min, then 5 min, then every 30 min (each
                -- round pauses the farm, so a world where the hub cannot see a delivery must not take the wheel every minute)
                notifyOnce("xmasnosign", "Chimneys", "No chimney showed a delivery (no Candy, no gift used up, no prompt gone). Copy Christmas report and send it: it lists each chimney tried.", "warn")
                C.noSign = (C.noSign or 0) + 1
                C.nextBatch = os.clock() + (C.noSign == 1 and 60 or C.noSign == 2 and 300 or CE.BatchSeconds)
            else
                C.noSign = 0
                C.nextBatch = os.clock() + CE.BatchSeconds
            end
            C.lastRound = string.format("visited %d (%d took a gift)", delivered, signed)
            -- the wait for the next batch holds no priority: the farm and gifts get the wheel back now
        end
        -- 9.2h: no longer switches the farm or gifts off for good (X.takeWheel) and is not switched off by them: it takes
        -- the wheel for each round (P) and gives it back for the 30-minute wait
        local chimneyToggle = christmasTab.Toggle("Auto chimney delivery", false, function(v)
            S.chimney = v
            C.run = C.run + 1
            C.nextBatch, C.noSign = 0, 0
            local run = C.run
            if v then
                startLoop("xmasChimney", 1, function()
                    if not (S.chimney and C.run == run) then return end
                    local ok, err = pcall(deliverRound, run)
                    if not ok then Log.add("err", "chimney round: " .. tostring(err)) end
                    if C.run == run then
                        clearGoal("event")
                        P.give("chimney delivery")
                    end
                end)
            else
                stopLoop("xmasChimney")
                clearGoal("travel")
                clearGoal("event")
                P.give("chimney delivery")
                deliverStatus.Set("Chimneys: stopped")
            end
        end, "Goes to Santa, drops down every chimney and kills what spawns. New batch every 30 min. Has priority: farms and gifts pause during a round")

        -- free hourly fruit at the North Pole
        local function fruitWindow()
            local now = os.time()
            if now < CE.FreeFruitStart then return "before", CE.FreeFruitStart - now end
            if now > CE.FreeFruitEnd then return "after", 0 end
            return "open", CE.FreeFruitEnd - now
        end
        local function fruitTick()
            local w = fruitWindow()
            if w ~= "open" then return end
            local hrp = getHRP()
            if not hrp then return end
            if not S.np or os.clock() - S.npT > 60 then
                local _, cf = findNorthPole()
                S.np, S.npT = cf and cf.Position or nil, os.clock()
            end
            local best, bestD
            S.fruitSkip = S.fruitSkip or setmetatable({}, { __mode = "k" })
            for _, f in ipairs(scanFruits()) do
                local ref = S.np or hrp.Position
                local d = (f.part.Position - ref).Magnitude
                if (not S.np or d < 1500) and (not bestD or d < bestD) and os.clock() > (S.fruitSkip[f.inst] or 0) then best, bestD = f, d end
            end
            if not best then return end
            -- 9.2h: first in the priority order: the chimney round hands over at its next flight or wait
            local why = string.format("%s lies %.0f studs away", best.inst.Name, (best.part.Position - hrp.Position).Magnitude)
            local function here() return best.inst.Parent == Workspace and best.part.Parent ~= nil end
            local t0 = os.clock()
            while not P.take("free fruit", why) do
                if not S.fruit or State.unloaded or not here() or os.clock() - t0 > 30 then return end
                task.wait(0.2)
            end
            notifyOnce("xmasfruit" .. tostring(best.inst), "Free fruit", best.inst.Name .. " spotted, grabbing it.", "ok")
            goToFruit(best)
            t0 = os.clock()
            while here() and S.fruit and not State.unloaded and os.clock() - t0 < 25 do
                local g, me = State.goal, getHRP()
                if (not g or g.key ~= "fruit") and me and (me.Position - best.part.Position).Magnitude > 5 then
                    P.sweep()
                    goToFruit(best)
                end
                task.wait(0.1)
            end
            local got = not here()
            if not got then S.fruitSkip[best.inst] = os.clock() + 120 end
            Log.add("christmas", string.format("free fruit: %s %s after %.1f s", best.inst.Name, got and "picked up" or "still there, skipped for 2 min", os.clock() - t0))
            clearGoal("fruit")
            P.give("free fruit")
        end
        christmasTab.Section("Extras")
        christmasTab.Toggle("Hit storm + freeze on event enemies", false, function(v)
            local ok1 = X.regFind("Farm/Hit storm")
            local ok2 = X.regFind("Farm/Freeze mobs")
            if v then
                -- event fights are short: start at the max and let the auto level walk down if the server counts no
                -- more (a low level kept from an earlier fight cost ~3 s of climbing per gift run in the sim, 9.2d)
                X.storm.level, X.storm.rates, X.storm.holdUntil, X.storm.held = math.clamp(math.floor(State.stormCalls), 1, 6), {}, 0, false
            end
            if ok1 then pcall(ok1.obj.Set, v) end
            if ok2 then pcall(ok2.obj.Set, v) end
        end, "Turns on Farm > Hit storm and Farm > Freeze mobs: gift and chimney enemies are held and hit every frame")
        christmasTab.Toggle("Auto grab the free North Pole fruit", false, function(v)
            S.fruit = v
            if v then
                startLoop("xmasFreeFruit", 2, fruitTick)
            else
                stopLoop("xmasFreeFruit")
                clearGoal("fruit")
                P.give("free fruit")
            end
        end, "Only during the window from the guides: Dec 25 05:00 to Dec 27 03:00 UTC. Has priority over everything: farms, gifts and chimneys wait")

        -- Candy cap
        christmasTab.Toggle("Stop farming at the Candy cap (" .. CE.CandyCap .. ")", false, function(v)
            S.cap = v
            if not v then stopLoop("xmasCap") return end
            -- every 2 s: a gift run opens a box every few seconds, so a 10 s check went 50+ candy past the cap
            startLoop("xmasCap", 2, function()
                local candy = readCandy()
                if candy and candy >= CE.CandyCap then
                    X.takeWheel()
                    if S.chimney then chimneyToggle.Set(false) end -- 9.2h: chimneys are no longer in X.steer
                    clearGoal()
                    notify("Candy", "Candy is at " .. candy .. " (cap). Farming stopped: spend it at the gacha.", "ok")
                    stopLoop("xmasCap")
                end
            end)
        end, "Reads Candy from player Data; stops event farming and chimneys at the cap")
        startLoop("xmasPriority", 0.25, function()
            if P.owner == "chimney delivery" and not S.chimney then P.give(P.owner) end
            if P.owner == "free fruit" and not S.fruit then P.give(P.owner) end
            if P.owner and not State.raidMode then P.sweep() end
        end)
        -- status line
        local function fmt(sec)
            sec = math.max(0, math.floor(sec))
            return string.format("%dd %dh %dm", sec // 86400, (sec % 86400) // 3600, (sec % 3600) // 60)
        end
        startLoop("xmasClock", 10, function()
            local now = os.time()
            local w, left = fruitWindow()
            eventStatus.Set(string.format("Candy: %s | %s | %s", tostring(readCandy() or "not found"),
                now < CE.EventEnd and ("event ends in " .. fmt(CE.EventEnd - now)) or "event is over",
                (w == "open" and ("free fruit open, " .. fmt(left) .. " left")) or (w == "before" and ("free fruit in " .. fmt(left))) or "free fruit is over"))
        end)

        -- 9.2h self-test (Test tab). Without opts.live it only looks: nothing moves, nothing is hit or bought.
        -- With opts.live it flies to the nearest gift and opens it (at most ~22 s).
        local function useInfo(inst)
            local out = {}
            local list = inst:GetDescendants()
            if inst:IsA("BasePart") then table.insert(list, 1, inst) end
            for i, d in ipairs(list) do
                if i > 600 or #out >= 3 then break end
                if d:IsA("ProximityPrompt") then
                    out[#out + 1] = string.format("prompt \"%s\" hold %.1f s, reach %.0f, %s", d.ActionText, d.HoldDuration, d.MaxActivationDistance, d.Enabled and "on" or "off")
                elseif d:IsA("ClickDetector") then
                    out[#out + 1] = string.format("click detector reach %.0f", d.MaxActivationDistance)
                end
            end
            return #out > 0 and table.concat(out, "; ") or "nothing to use"
        end
        X.selfTest = X.selfTest or {}
        X.selfTest["christmas"] = function(report, opts)
            local hrp = getHRP()
            local me = hrp and hrp.Position
            local function dist(v) return me and string.format("%.0f studs", (v - me).Magnitude) or "? studs" end
            report("info", string.format("executor: fireproximityprompt %s, fireclickdetector %s, firetouchinterest %s, hook %s; gift hit %s",
                type(fireproximityprompt) == "function" and "yes" or "no (prompt InputHoldBegin instead)", type(fireclickdetector) == "function" and "yes" or "no",
                Cap.touch and "yes" or "no (touch parts are walked into)", Cap.hook and "yes" or "no (gift hits are not learned from the game)",
                G.call and ("learned: " .. G.call.remote:GetFullName()) or "not learned"))
            -- gifts by kind and folder
            local kinds, order = {}, {}
            for _, p in ipairs(G.scan(true)) do
                local k = kinds[p.kind]
                if not k then
                    k = { n = 0, best = nil, folder = p.inst.Parent and p.inst.Parent:GetFullName() or "?" }
                    kinds[p.kind] = k
                    order[#order + 1] = p.kind
                end
                k.n = k.n + 1
                local d = me and (p.pos - me).Magnitude or 0
                if not k.best or d < k.best then k.best = d end
            end
            if #order == 0 then report("warn", "gifts: none found here (none spawned, or streamed out: fly closer and run again)") end
            for i = 1, math.min(#order, 6) do
                local k = kinds[order[i]]
                report("pass", string.format("gifts: %d x %s in %s, nearest %.0f studs%s", k.n, order[i], k.folder, k.best or 0,
                    G.good[order[i]] and ", opens" or G.bad[order[i]] and ", decoration" or ""))
            end
            local np, npCf = XM.northPole(true)
            if np then report("pass", string.format("North Pole: %s (%s), %s", np:GetFullName(), tostring(XM.npHow), dist(npCf.Position)))
            else report("warn", "North Pole: not found by name (Santa and chimneys are searched on the whole map)") end
            local near = npCf and npCf.Position
            local santa, why, n = C.findSanta(near)
            if santa then report("pass", string.format("Santa: %s, %s, %s; %s", santa.inst:GetFullName(), dist(santa.pos), why, useInfo(santa.inst)))
            else report("warn", string.format("Santa: no NPC or prompt among %d object(s) named santa", n)) end
            local chims, skipped, raw = C.findChimneys(near, 4000)
            report(#chims > 0 and "pass" or "warn", string.format("chimneys: %d to visit, %d skipped, %d object(s) named chimney", #chims, skipped, raw))
            if me then table.sort(chims, function(a, b) return (a.pos - me).Magnitude < (b.pos - me).Magnitude end) end
            for i = 1, math.min(#chims, 3) do
                local c = chims[i]
                report("info", string.format("chimney %d: %s, %s, box %.0fx%.0fx%.0f, top Y %.0f; %s; %s", i, c.inst:GetFullName(), dist(c.pos),
                    c.box.size.X, c.box.size.Y, c.box.size.Z, c.box.hi.Y, c.why, useInfo(c.inst)))
            end
            local candy, src = X.xmasCandy()
            if candy then report("pass", string.format("Candy: %s (%s)", tostring(candy), tostring(src))) else report("warn", "Candy: not found in Data, leaderstats or the player") end
            local w, left = fruitWindow()
            report("info", string.format("free fruit window: %s%s | %s", w, w ~= "after" and string.format(", %.0f min", left / 60) or "", P.text()))
            if not (opts and opts.live) then return end
            -- live: the nearest gift, with the wheel borrowed like a priority job (farms and gifts pause, come back after)
            local p = X.findPresents(1)[1]
            if not p then report("warn", "live: no gift to open here") return end
            if P.owner then report("warn", "live: not run, " .. P.owner .. " holds the wheel") return end
            P.take("self test", "opening the nearest gift")
            local t0, giftName = os.clock(), p.inst:GetFullName() -- (an opened gift is gone, and so is its path)
            -- whatever happens in here, the wheel is given back (a stuck owner would pause the farm for good)
            local okL, errL = pcall(function()
                local function inTime() return not State.unloaded and os.clock() - t0 < 22 and P.owner == "self test" end
                local arrived = false
                travelTo(CFrame.new(p.pos + Vector3.new(0, 3, 6)), function() arrived = true end)
                while not arrived and inTime() and os.clock() - t0 < 12 do task.wait(0.1) end
                if not arrived then
                    report("fail", string.format("live: did not reach %s (%s) in %.0f s", giftName, dist(p.pos), os.clock() - t0))
                    return
                end
                local c0 = readCandy()
                local ok, sp = collectPresent(p, inTime)
                report(ok and "pass" or "fail", string.format("live: %s %s after %.1f s; Candy %s -> %s; %s enemies came out; gift hit %s",
                    giftName, ok and "opened" or "did not open", os.clock() - t0, tostring(c0), tostring(readCandy()),
                    tostring(sp and sp.enemies or 0), G.call and "learned" or "not learned"))
            end)
            clearGoal("travel")
            clearGoal("gift")
            P.give("self test")
            if not okL then report("fail", "live: " .. tostring(errL)) end
        end
    end)()
    -- one tap: everything needed to fix wrong names, on the clipboard and in the log file
    christmasTab.Button("Copy Christmas report (send this to me)", function()
        task.spawn(function()
            local out = {}
            local function add(...) out[#out + 1] = string.format(...) end
            add("hub %s | place %d | build %s | sea %s", VERSION, game.PlaceId, tostring(game.PlaceVersion), tostring(Config.Places[game.PlaceId] or "?"))
            add("%s", X.fastStatus())
            add("%s", X.stormStatus())
            add("%s", X.freezeStatus())
            add("gift call: %s | opened %d | spawned enemies killed %d", G.call and (G.call.remote:GetFullName() .. ":" .. G.call.method) or "not learned", presentState.opened, presentState.killed)
            local kinds, order = {}, {}
            for _, p in ipairs(G.scan(true)) do
                local k = kinds[p.kind]
                if not k then
                    k = { n = 0, sample = p }
                    kinds[p.kind] = k
                    order[#order + 1] = p.kind
                end
                k.n = k.n + 1
            end
            add("-- gifts: %d kind(s)", #order)
            for i = 1, math.min(#order, 25) do
                local k = kinds[order[i]]
                local inside, attrs = {}, {}
                for j, d in ipairs(k.sample.inst:GetDescendants()) do
                    if j > 12 then break end
                    inside[j] = d.ClassName .. ":" .. d.Name
                end
                for name, v in pairs(k.sample.inst:GetAttributes()) do attrs[#attrs + 1] = name .. "=" .. tostring(v) end
                add("%dx %s [%s] {%s} (%s) %s", k.n, k.sample.inst:GetFullName(), table.concat(inside, ","), table.concat(attrs, ","),
                    G.good[order[i]] and "opens" or (G.bad[order[i]] and "decoration") or "untried", tostring(k.sample.pos))
            end
            add("-- came out of gifts: %d", #spawnLog)
            for _, l in ipairs(spawnLog) do add("%s", l) end
            add("-- enemies")
            for _, n in ipairs(listEnemyNames()) do if not XM.isQuestMob(n) then add("%s", n) end end
            add("-- event objects")
            local n = 0
            eachWorkspaceDescendant(function(inst)
                if (inst:IsA("Model") or inst:IsA("BasePart") or inst:IsA("ProximityPrompt") or inst:IsA("ClickDetector")) and n < 60 then
                    local l = string.lower(inst.Name)
                    for _, t in ipairs({ "santa", "elf", "krampus", "chimney", "zioles", "sleigh", "stocking", "ornament" }) do
                        if string.find(l, t, 1, true) then
                            n = n + 1
                            local cf = getInstanceCFrame(inst)
                            add("%s %s %s", inst.ClassName, inst:GetFullName(), cf and tostring(cf.Position) or "")
                            break
                        end
                    end
                end
                return n >= 60
            end)
            add("-- player data")
            local data = LocalPlayer:FindFirstChild("Data")
            for _, c in ipairs(data and data:GetChildren() or {}) do add("%s:%s", c.ClassName, c.Name) end
            local rs = {}
            for _, d in ipairs(ReplicatedStorage:GetDescendants()) do
                if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") then
                    local l = string.lower(d.Name)
                    if string.find(l, "hit", 1, true) or string.find(l, "attack", 1, true) or string.find(l, "gift", 1, true) or string.find(l, "present", 1, true)
                        or string.find(l, "christmas", 1, true) or string.find(l, "santa", 1, true) or string.find(l, "candy", 1, true) then rs[#rs + 1] = d:GetFullName() end
                end
                if #rs >= 40 then break end
            end
            add("-- remotes")
            for _, r in ipairs(rs) do add("%s", r) end
            add("-- log")
            for i = math.max(1, #Log.lines - 30), #Log.lines do add("%s", Log.lines[i]) end
            local text = table.concat(out, "\n")
            local saved = Cap.files and pcall(writefile, "BFHub_christmas_report.txt", text)
            local copied = copyText(text)
            notify("Report", (copied and "Copied. Paste it in the chat." or "No clipboard API.") .. (saved and " Also saved as BFHub_christmas_report.txt." or ""), (copied or saved) and "ok" or "err")
        end)
    end)
end)()

-- State line: one small line at the top of the screen while farming or opening gifts, in plain words:
-- target, way of hitting, distance, damage per second, and why nothing lands when nothing does.
;(function()
    State.stateLine = true
    local ui = win.U
    local pill = new("Frame", { Name = "BZStateLine", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 3), Size = UDim2.fromOffset(200, 26),
        BackgroundTransparency = 0.12, BorderSizePixel = 0, Visible = false, ZIndex = 40 })
    ui.paint(pill, "BackgroundColor3", "Bg")
    corner(pill, 13)
    local pillScale = new("UIScale", { Parent = pill, Scale = ui.auto })
    ui.edge(pill, 1.2)
    ui.icon(pill, "swords", 15, "Accent", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0) })
    local line = new("TextLabel", { Parent = pill, BackgroundTransparency = 1, Position = UDim2.fromOffset(31, 0), Size = UDim2.new(1, -43, 1, 0), TextSize = 15,
        Font = Enum.Font.GothamMedium, Text = "", TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
    ui.paint(line, "TextColor3", "Text")
    pcall(function() pill.Parent = X.hubGui end)
    X.stateLabel = line
    local WAY = { replay = "copied game hit", net = "direct hit call", key = "keyed hit call", click = "weapon click remote", controller = "game combat", all = "all ways at once",
        swing = "own punches", mix = "testing ways", none = "not started" }
    local function giftsOn()
        local e = X.regFind("Christmas/Auto open gifts")
        return e and e.obj.Get() == true
    end
    function X.stateText()
        local hum, hrp, now = getHum(), getHRP(), os.clock()
        if not (hum and hrp) or hum.Health <= 0 then return "waiting for respawn" end
        local f, g = X.fast, X.guard
        local t = (X.focus and enemyOk(X.focus) and X.focus) or (Farm.target and enemyOk(Farm.target) and Farm.target) or nil
        local gn = X.giftNow
        if gn and now - gn.seen < 1 and not t then
            local s = string.format("gift: opening | %.0f studs | %.1f s", gn.gap, now - gn.t)
            if gn.gap < gn.start - 0.01 then s = s .. " | no reaction yet, moving closer" end
            return s
        end
        if not t then
            if farmActive() then return tostring(Farm.status or "looking for a target") end
            return giftsOn() and "gifts: looking for the next one" or ""
        end
        local root = t:FindFirstChild("HumanoidRootPart")
        local d = root and (root.Position - hrp.Position).Magnitude or 0
        local way = WAY[f.method] or tostring(f.method)
        if f.phase == "find" then way = way .. " (testing)" elseif f.phase == "tune" then way = way .. " (tuning)" end
        local dps = now - f.hurtT < 3 and (f.dps or 0) or 0
        local out = string.format("%s | %s | %.0f studs | %.0f dmg/s", X.baseName(t.Name), way, d, dps)
        local why
        if g.flee then why = "low HP: healing high up"
        elseif g.dodge then why = "losing HP: hitting from higher up"
        elseif now - f.hurtT > 2 then
            if d > X.standoff() + 8 then why = "flying to it"
            elseif Farm.stuckTarget == t and now - (Farm.stuckT or now) > 4 then why = "it takes no damage, switching soon"
            elseif f.phase ~= "use" then why = f.why or "testing ways to hit"
            else why = "hits not landing: the server ignores them right now" end
        end
        if why then out = out .. " | " .. why end
        if f.capUntil and now < f.capUntil then out = out .. string.format(" | %s held back: server limit (%d s)", State.hitSpeed, math.ceil(f.capUntil - now)) end
        return out
    end
    startLoop("stateLine", 0.5, function()
        local show = State.stateLine and not State.unloaded and (farmActive() or X.focus ~= nil or giftsOn())
        local text = show and X.stateText() or ""
        pill.Visible = show and text ~= "" and not ui.covers(0, 32 * ui.auto)
        if pill.Visible and line.Text ~= text then
            line.Text = text
            -- wide enough for the text, in steps, so the numbers in it do not make the line jitter
            local w = math.ceil((ui.textW(text, 15, Enum.Font.GothamMedium) + 48) / 24) * 24
            pillScale.Scale = ui.auto
            pill.Position = UDim2.new(0.5, 0, 0, ui.vp.X < 560 and ui.topInset() + 4 or 3)
            pill.Size = UDim2.fromOffset(math.min(w, math.floor(ui.vp.X * (ui.vp.X < 560 and 0.94 or 0.72) / ui.auto)), 26)
        end
    end)
    farmTab.Toggle("Show the state line on screen", true, function(v) State.stateLine = v end, "Target, way of hitting, distance, damage/s and why nothing lands")
end)()

-- Server tab
-- One Click tab: chains the hub's existing systems into single buttons.
;(function()
    local tab = win.Tab("One Click")
    local OC = { on = false, startLevel = nil, startT = 0 }
    X.oc = OC
    -- the quest whose mobs One Click farms instead of your own (Config.OneClickBoost), or nil
    function X.ocBoostLevel(level)
        local B = Config.OneClickBoost
        if not (OC.on and State.ocBoost and level) then return nil end
        if level >= B.FromLevel and level < B.UntilLevel then return B.MobLevel end
        return nil
    end
    function X.ocBoostQuest(level)
        local lv = X.ocBoostLevel(level)
        if not lv then return nil end
        local q = QuestDB.pick(lv)
        if q and q.mob and q ~= OC.boostTold then
            OC.boostTold = q
            notify("One Click", string.format("Level %.0f: farming %s (the level %d quest's mob) until level %d.", level, q.mob, lv, Config.OneClickBoost.UntilLevel), "ok")
        end
        return q
    end
    local function setReg(key, v)
        local e = X.regFind(key)
        if e then pcall(e.obj.Set, v) return true end
        Log.add("warn", "One Click: control not found: " .. key)
        return false
    end
    tab.Section("Level farm")
    tab.BigButton("Auto farm to max", "Quests • right sea • no hit cooldown", function() OC.tapMax() end, "trend")
    tab.Toggle("From level " .. Config.OneClickBoost.FromLevel .. ": farm the level " .. Config.OneClickBoost.MobLevel .. " mobs", true, function(v) State.ocBoost = v end,
        "Until level " .. Config.OneClickBoost.UntilLevel .. ", without their quest; then quests for your level as usual")
    local status = tab.Label("Auto farm to max: OFF")
    local stats = tab.Label("Level: ? | Points: ?")
    -- the real state of the farm decides, never a remembered flag: other features can stop the farm too
    local function farming() return State.levelFarm or State.farmAny end
    local RESUME = "BFHub_resume.json"
    -- Sea 2 opens at level 700 and Sea 3 at 1500; mobs of an older sea give almost no levels
    local function bestSea(level) return level >= 1500 and "Sea 3" or level >= 700 and "Sea 2" or "Sea 1" end
    -- true when the game really moves you (the hub then starts again by itself and continues)
    local function goToBestSea(run)
        local level, here = Res.Level(), Config.Places[game.PlaceId]
        local want = level and bestSea(level)
        OC.seaWhy = string.format("level %s, this place %s (%s), best %s, go to best sea %s%s", tostring(level), tostring(here or "unknown"),
            tostring(game.PlaceId), tostring(want), OC.autoSea and "on" or "off", OC.seaRefused and ", travel refused before" or "")
        Log.add("info", "sea check: " .. OC.seaWhy)
        if not (OC.autoSea and want and here) or want <= here or OC.seaRefused then return false end
        status.Set("Auto farm to max: moving to " .. want .. " (your level gets almost nothing in " .. here .. ")")
        notify("One Click", "Level " .. string.format("%.0f", level) .. " needs " .. want .. ". Moving you there.", "ok")
        if Cap.files then
            local team = LocalPlayer.Team
            pcall(function() writefile(RESUME, HttpService:JSONEncode({ t = os.time(), team = team and team.Name or "Pirates" })) end)
        end
        if Cap.queue then queueReexec() end
        local ok, res = invokeCommF(table.unpack(Config.Commands.Travel[want]))
        Log.add("cmd", "Travel " .. want .. " -> " .. tostring(ok) .. " / " .. tostring(res))
        local t0 = os.clock()
        while os.clock() - t0 < 12 do
            if OC.run ~= run or State.unloaded then return true end
            task.wait(0.5)
        end
        -- still here: not unlocked, or the command changed
        OC.seaRefused = true
        if Cap.files then pcall(function() writefile(RESUME, "{}") end) end
        notify("One Click", want .. " did not open (answer: " .. tostring(res) .. "). Unlock it first, or go there by boat NPC. Farming here for now, levels will be slow.", "err")
        return false
    end
    local function startMax()
        X.takeWheel("max")
        OC.run = {}
        OC.on, OC.startLevel, OC.startT, OC.toldMax = true, Res.Level(), os.clock(), false
        QuestDB.accepted = 0
        X.enableFast(true)
        setReg("Farm/Fast attack", true)
        setReg("Farm/No hit cooldown", true)
        -- "multi everything" (the user, 9.2g): every mob around is pulled in and hit, not only the quest mob
        setReg("Farm/Multi-target hits", 20)
        setReg("Farm/Bring every kind of mob", true)
        -- vihieufarm hits mobs within 60 studs ("Magnitude <= 60"); further ones may be out of the server's reach, so the
        -- pull (bring every kind) brings them in instead of a longer range (9.2g used 80)
        if State.stormRange < 60 then setReg("Farm/Storm range", 60) end
        setReg("Farm/Dodge when I lose HP", true)
        if State.height < 20 then setReg("Farm/Height above mob", 25) end -- out of the mobs' reach
        setReg("Farm/Auto equip weapon", true)
        setReg("Farm/Auto Haki", true)
        setReg("Farm/Bring mobs", type(isnetworkowner) == "function" or Cap.hiddenprop)
        setReg("Farm/Auto attack while farming", true)
        setReg("Farm/Kill aura", true)
        setReg("Farm/Hit storm", true)
        setReg("Farm/Freeze mobs", true)
        setReg("Misc/Anti-AFK", true)
        setReg("Stats/Points per call", 50)
        setReg("Stats/Auto add points", true)
        local run = OC.run
        task.spawn(function()
            OC.moving = true
            local ok, moved = pcall(goToBestSea, run)
            if OC.run ~= run then return end
            OC.moving = false
            if ok and moved then return end
            if QuestDB.count() == 0 then QuestDB.rebuild() end
            setReg("Farm/Auto farm by level", true)
            if not State.levelFarm then
                -- no quest data on this build: farm whatever is nearest
                setReg("Farm/Auto farm nearest (any mob)", true)
                notify("One Click", "Quest data unavailable, farming the nearest mobs instead.", "err")
            end
            status.Set("Auto farm to max: ON")
            notify("One Click", "Auto farm to max started. Tap again to stop.", "ok")
        end)
    end
    local function stopMax()
        OC.on, OC.run, OC.moving = false, nil, false
        -- 9.2h: a sea move asked before the stop must not start One Click again in the new server
        if Cap.files then pcall(function() writefile(RESUME, "{}") end) end
        setReg("Farm/Auto farm by level", false)
        setReg("Farm/Auto farm nearest (any mob)", false)
        setReg("Farm/Bring mobs", false)
        setReg("Farm/Bring every kind of mob", false)
        setReg("Farm/Freeze mobs", false)
        setReg("Stats/Auto add points", false)
        clearGoal()
        status.Set("Auto farm to max: OFF (kill aura and hit storm stay on)")
        notify("One Click", "Auto farm to max stopped.", "ok")
    end
    OC.deaths = 0
    maid:Give(LocalPlayer.CharacterAdded:Connect(function() if OC.on and not X.tpr.recent() then OC.deaths = OC.deaths + 1 end end))
    OC.autoSea = true
    -- 9.2h: Panic ends One Click too. Its 15 s max-level check still saw OC.on and switched the gift opening back on after a
    -- Panic (user's Solara log: "Panic: Every toggle switched off." then One Click again), and a sea move could resume it.
    function X.oneClickPanic()
        OC.on, OC.run, OC.moving, OC.maxGifts = false, nil, false, false
        if Cap.files then pcall(function() writefile(RESUME, "{}") end) end
    end
    function OC.tapMax()
        -- 9.2h: at max level One Click switched over to gifts; a tap then stops those instead of starting the farm again
        -- (which went to max level and back to gifts 15 s later: the user needed Panic to stop it)
        if OC.maxGifts then
            OC.maxGifts = false
            setReg("Christmas/Auto open gifts", false)
            setReg("Farm/Freeze mobs", false)
            status.Set("Auto farm to max: OFF (gift opening stopped)")
            notify("One Click", "Gift opening stopped.", "ok")
            return
        end
        if OC.on and (farming() or OC.moving) then stopMax() else startMax() end
    end
    tab.Toggle("Go to the best sea for my level", true, function(v) OC.autoSea, OC.seaRefused = v, false end, "Sea 2 from level 700, Sea 3 from 1500")
    -- 2x XP: one code at a time, the next one when the time of the last is over. Every code is tried once per account.
    local codes, codesFile = { used = {}, over = 0 }, "BFHub_codes_" .. tostring(LocalPlayer.UserId) .. ".json"
    if Cap.files then
        local ok, d = pcall(function() return isfile(codesFile) and HttpService:JSONDecode(readfile(codesFile)) or nil end)
        if ok and type(d) == "table" and type(d.used) == "table" and isFiniteNum(d.over) then codes = d end
    end
    -- A quest mob that is not in this sea (called by the farm): travel when One Click may, otherwise say it once.
    function X.seaHint(mob)
        local level, here = Res.Level(), Config.Places[game.PlaceId]
        local want = level and bestSea(level)
        Log.add("quest", string.format("sea check for %s: level %s, this place %s (%s), best %s", mob, tostring(level), tostring(here or "unknown"), tostring(game.PlaceId), tostring(want)))
        if not want or want == here then return end
        if here and OC.on and OC.autoSea and not OC.seaRefused and not OC.moving and want > here then
            local run = OC.run
            OC.moving = true
            task.spawn(function()
                pcall(goToBestSea, run)
                if OC.run == run then OC.moving = false end
            end)
            return
        end
        notifyOnce("seahint", "Auto farm", string.format("%s lives in another sea. Level %.0f fits %s%s. Until then I farm the best quest that exists here.",
            mob, level, want, here and "" or (" (place " .. tostring(game.PlaceId) .. " is not in my list, so I cannot tell which sea this is)")), "err")
    end
    -- From level 2800 quests and mobs give no more levels (told by the user). Said once per start, then the choice below.
    tab.Section("At max level")
    OC.atMax = "Keep farming"
    tab.Dropdown("When I reach level 2800", { "Keep farming", "Open gifts instead", "Stop farming" }, OC.atMax, function(v) OC.atMax = v end)
    tab.Button("Open the First Sea Secrets tab (last levels to 3000)", function() win.SelectTab("First Sea Secrets") end)
    function X.secretLevelsShown()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        local want, n = Config.SecretLevelsText, 0
        for _, d in ipairs(pg and pg:GetDescendants() or {}) do
            n = n + 1
            if n > 20000 then break end
            if d:IsA("TextLabel") and not (X.hubGui and d:IsDescendantOf(X.hubGui)) and string.find(string.lower(d.Text), want, 1, true) then return true end
        end
        return false
    end
    startLoop("oneClickMax", 15, function()
        if not OC.on or OC.toldMax then return end
        local level = Res.Level()
        if not level or level < Config.MaxNormalLevel - 100 then return end
        if level < Config.MaxNormalLevel and not X.secretLevelsShown() then return end
        OC.toldMax = true
        notify("One Click", string.format("Level %.0f: quests and mobs give no more levels. The last levels to 3000 come from the 40 First Sea Island Secrets (5 levels each): One Click > Open the First Sea Secrets tab.", level), "ok")
        if OC.atMax == "Open gifts instead" then
            stopMax()
            OC.maxGifts = true
            setReg("Christmas/Auto open gifts", true)
            status.Set("Auto farm to max: max level reached, opening gifts instead")
        elseif OC.atMax == "Stop farming" then
            stopMax()
            setReg("Farm/Kill aura", false) -- One Click turned it on; "stop farming" means no more kills
            status.Set("Auto farm to max: max level reached, stopped")
        else
            status.Set("Auto farm to max: ON | max level: farming on for mastery and money")
        end
    end)
    OC.useCodes = true
    tab.Toggle("Use 2x XP codes while farming", true, function(v) OC.useCodes = v end, "One code at a time. Each code works only once per account")
    startLoop("oneClickCodes", 5, function()
        if not (OC.on and OC.useCodes and farming()) or os.time() < codes.over then return end
        for _, c in ipairs(Config.XpCodes) do
            local code, minutes = c[1], c[2]
            if not codes.used[code] then
                codes.used[code] = true
                local ok, res = X.redeem(code)
                local answer = string.lower(tostring(res))
                local refused = not ok or res == false
                for _, w in ipairs({ "invalid", "expired", "already", "not found", "used", "doesn't", "does not", "error" }) do
                    if string.find(answer, w, 1, true) then refused = true break end
                end
                if not refused then codes.over = os.time() + minutes * 60 end
                if Cap.files then pcall(function() writefile(codesFile, HttpService:JSONEncode(codes)) end) end
                Log.add("cmd", "code " .. code .. " -> " .. tostring(ok) .. " / " .. tostring(res))
                if not refused then
                    notify("One Click", "2x XP code " .. code .. " sent, next one in " .. minutes .. " min.", "ok")
                    return
                end
                task.wait(1)
                if not (OC.on and OC.useCodes) then return end
            end
        end
        codes.over = os.time() + 3600 -- all used
    end)
    -- continue after the move to another sea
    task.spawn(function()
        if not Cap.files then return end
        local ok, d = pcall(function() return isfile(RESUME) and HttpService:JSONDecode(readfile(RESUME)) or nil end)
        if not (ok and type(d) == "table" and type(d.t) == "number" and os.time() - d.t < 240) then return end
        pcall(function() writefile(RESUME, "{}") end)
        task.wait(3)
        -- after a move the game asks for a team first; without one there is no character
        for _ = 1, 20 do
            if State.unloaded then return end
            if getHRP() and Res.Level() and LocalPlayer.Team then break end
            if not LocalPlayer.Team then invokeCommF(Config.Commands.SetTeam, d.team or "Pirates") end
            task.wait(1.5)
        end
        OC.seaRefused = true -- one move per start: never travel back and forth
        if not State.unloaded and not OC.on then startMax() end
    end)
    tab.Button("Copy report (send this to me)", function()
        local out = {}
        local function add(...) out[#out + 1] = string.format(...) end
        local level = Res.Level()
        add("hub %s | %s | level %s | farm: %s", VERSION, Config.Places[game.PlaceId] or tostring(game.PlaceId), tostring(level), tostring(Farm.status))
        if OC.seaWhy then add("sea check: %s", OC.seaWhy) end
        local miss = {}
        for m in pairs(QuestDB.missing) do miss[#miss + 1] = m end
        if #miss > 0 then add("quest mobs not in this server: %s", table.concat(miss, ", ")) end
        add("%s", X.fastStatus())
        local rates = {}
        for name, r in pairs(X.fast.table or {}) do rates[#rates + 1] = string.format("%s = %.0f", name, r) end
        table.sort(rates)
        add("damage/s: %s", #rates > 0 and table.concat(rates, " | ") or "not measured")
        local dists = {}
        for b = 0, 9 do
            if X.fast.sent[b] then dists[#dists + 1] = string.format("%d+: %d sent, %.0f dmg", b * 10, X.fast.sent[b], X.fast.byDist[b] or 0) end
        end
        add("by distance: %s", #dists > 0 and table.concat(dists, " | ") or "nothing sent")
        for _, shape in pairs(X.fast.shapes or {}) do add("call seen: %s", string.sub(shape, 1, 300)) end
        add("pulling: %s | isnetworkowner %s | quest window: %s", Farm.pullBad and "does nothing here" or (Farm.pullProof and "works" or "not proven"),
            type(isnetworkowner) == "function" and "yes" or "no", QuestDB.win and QuestDB.win.title.Parent and QuestDB.win.title:GetFullName() or "not found")
        if not QuestDB.win then
            -- texts that could be the quest window, so its real place can be read from this report
            local pg, n = LocalPlayer:FindFirstChild("PlayerGui"), 0
            for _, d in ipairs(pg and pg:GetDescendants() or {}) do
                if d:IsA("TextLabel") and n < 15 and not (X.hubGui and d:IsDescendantOf(X.hubGui))
                    and (string.find(d.Text, "%d+%s*/%s*%d+") or string.find(string.lower(d.Text), "defeat", 1, true) or string.find(string.lower(d.Text), "quest", 1, true)) then
                    n = n + 1
                    add("text: %s = %s (%s)", d:GetFullName(), string.sub(d.Text, 1, 60), QuestDB.shown(d) and "visible" or "hidden")
                end
            end
        end
        add("quests: asked %d, accepted %d, last: %s", QuestDB.asked, QuestDB.accepted, QuestDB.last)
        local q = level and QuestDB.pick(level)
        if q then
            add("picked: %s #%s mob %s req %s | check %s | known giver %s | guide %s", q.quest, tostring(q.index), q.mob, tostring(q.minLevel), tostring((QuestDB.check(q))),
                tostring(QuestDB.giverFor(q)), tostring(QuestDB.guideFor(q)))
            local camp = Farm.placesFor(q.mob)
            add("camps %d | npcs near: %s", #camp, (function()
                local n = {}
                for i, x in ipairs(camp[1] and QuestDB.npcsNear(camp[1]) or {}) do n[i] = x.name end
                return table.concat(n, ", ")
            end)())
        else
            add("picked: none of %d quests fits here", QuestDB.count())
        end
        add("quest text: %s", QuestDB.text())
        add("speed %s | anti snap-back: %s", tostring(State.speed), X.rbStatus())
        local hum, g = getHum(), X.guard
        add("me: hp %s | height %.0f | dodging %s | fled %d times | deaths %d | points %s | team %s", hum and string.format("%.0f/%.0f", hum.Health, hum.MaxHealth) or "?", (X.standoff()), tostring(g.dodge), g.saved,
            OC.deaths or 0, tostring(Res.Points()), LocalPlayer.Team and LocalPlayer.Team.Name or "none")
        add("-- log")
        for i = math.max(1, #Log.lines - 45), #Log.lines do add("%s", Log.lines[i]) end
        local text = table.concat(out, "\n")
        local saved = Cap.files and pcall(writefile, "BFHub_report.txt", text)
        local copied = copyText(text)
        notify("Report", (copied and "Copied. Paste it in the chat." or "No clipboard API.") .. (saved and " Also saved as BFHub_report.txt." or ""), (copied or saved) and "ok" or "err")
    end)

    tab.Section("More one-click modes")
    tab.BigButton("Open all gifts", "Breaks every gift • tap again to stop", function()
        local on = X.regFind("Christmas/Auto open gifts")
        if on and on.obj.Get() then
            setReg("Christmas/Auto open gifts", false)
            setReg("Farm/Freeze mobs", false)
            OC.maxGifts = false
            notify("One Click", "Gift opening stopped (kill aura and hit storm stay on).", "ok")
            return
        end
        X.enableFast(true)
        setReg("Farm/Kill aura", true)
        setReg("Farm/Hit storm", true)
        setReg("Farm/Freeze mobs", true)
        setReg("Christmas/Auto open gifts", true)
        notify("One Click", "Opening gifts with hit storm + freeze on the enemies that come out. Open one by hand first if they do not break.", "ok")
    end, "gift")
    tab.BigButton("Christmas Candy rush", "Chimney deliveries • tap again to stop", function()
        local on = X.regFind("Christmas/Auto chimney delivery")
        if on and on.obj.Get() then
            setReg("Christmas/Auto chimney delivery", false)
            setReg("Farm/Freeze mobs", false)
            notify("One Click", "Candy rush stopped (kill aura and hit storm stay on).", "ok")
            return
        end
        setReg("Christmas/Auto chimney delivery", true)
        setReg("Christmas/Stop farming at the Candy cap (" .. Config.ChristmasEvent.CandyCap .. ")", true)
        X.enableFast(true)
        setReg("Farm/Kill aura", true)
        setReg("Farm/Hit storm", true)
        setReg("Farm/Freeze mobs", true)
        notify("One Click", "Candy rush on: chimneys + kill aura + hit storm + freeze + Candy cap stop. Use the Christmas tab to stop.", "ok")
    end, "candy")
    tab.BigButton("Hunt Mirage and full moon", "Server hops until a V4 trial server is found", function()
        local t = X.finder and X.finder.toggles.v4
        if not (t and UI.finderHunt) then notify("One Click", "Server Finder unavailable.", "err") return end
        t.Set(true)
        UI.finderHunt.Set(true)
        notify("One Click", "Hunting. Turn on Misc > Re-execute after teleport so it continues after each hop.", "ok")
    end, "moon")
    tab.BigButton("Fruit sniper", "Hops servers and grabs the first fruit it finds", function()
        local t = X.finder and X.finder.toggles["fruit:any"]
        if not (t and UI.finderHunt) then notify("One Click", "Server Finder unavailable.", "err") return end
        t.Set(true)
        UI.finderHunt.Set(true)
    end, "apple")
    tab.BigButton("Stop everything", "Switches every toggle off", function()
        stopMax()
        if X.panic then X.panic() end
    end, "power", true)

    startLoop("oneClickStats", 2, function()
        local lv, pts = Res.Level(), Res.Points()
        local rate = ""
        if OC.on and OC.startLevel and lv and os.clock() - OC.startT > 60 then
            rate = string.format(" | %.0f levels/hour", (lv - OC.startLevel) / ((os.clock() - OC.startT) / 3600))
        end
        if OC.on and not farming() and not OC.moving and os.clock() - OC.startT > 2 then
            OC.on, OC.run = false, nil
            status.Set("Auto farm to max: OFF (another feature took over, tap to start again)")
        elseif OC.on and farming() then
            status.Set("Auto farm to max: ON | " .. tostring(Farm.status or "starting"))
        end
        stats.Set(string.format("Level: %s | Points: %s | Kills: %d | Quests: %d%s", tostring(lv or "?"), tostring(pts or "?"), Farm.kills or 0, QuestDB.accepted, rate))
    end)
end)()

local serverTab = win.Tab("Server")
;(function()
    serverTab.Section("Server browser")
    UI.serverLbl = serverTab.Label("Server: ...")
    local serverDD = serverTab.Dropdown("Server", {}, nil, function() end)
    serverTab.Button("Fetch the server list", function()
        task.spawn(function()
            local list, err = X.fetchServers()
            if not list then notify("Servers", "Could not fetch: " .. tostring(err), "err") return end
            X.servers = list
            serverDD.SetOptions(X.serverOptions())
            notify("Servers", #list .. " server(s) loaded.", "ok")
        end)
    end)
    serverTab.Button("Join the selected server", function()
        local sv = X.serverMap[serverDD.Get()]
        if not sv then notify("Servers", "Fetch the list and pick a server first.", "warn") return end
        X.joinJob(sv.id)
    end)
    serverTab.Slider("Hop target: minimum players", 1, 40, State.srvMin, function(v) State.srvMin = v end, 1)
    serverTab.Slider("Hop target: maximum players", 1, 40, State.srvMax, function(v) State.srvMax = v end, 1)
    serverTab.Button("Hop to a random server in that range", function()
        task.spawn(function()
            local list, err = X.fetchServers()
            if not list then notify("Servers", "Could not fetch: " .. tostring(err), "err") return end
            local pool = {}
            for _, sv in ipairs(list) do
                if sv.id ~= game.JobId and sv.playing >= State.srvMin and sv.playing <= State.srvMax and sv.playing < sv.max then pool[#pool + 1] = sv end
            end
            if #pool == 0 then notify("Servers", "No server has between " .. State.srvMin .. " and " .. State.srvMax .. " players.", "err") return end
            X.joinJob(pool[math.random(1, #pool)].id)
        end)
    end)
    serverTab.Button("Rejoin this exact server", rejoin)
    serverTab.Button("Copy a join script for this server", function()
        local text = string.format('game:GetService("TeleportService"):TeleportToPlaceInstance(%d, "%s", game.Players.LocalPlayer)', game.PlaceId, game.JobId)
        if copyText(text) then notify("Servers", "Join script copied.", "ok") else notify("Servers", "No clipboard API.", "err") end
    end)
end)()

-- Join User tab: look up a Roblox username and try to join their current public game.
local joinUserTab = win.Tab("Join User")
;(function()
    joinUserTab.Section("Join a user's game")
    local joinNameBox = joinUserTab.TextBox("Roblox username", "exact username", function() end)
    joinUserTab.Label("Works only when Roblox presence data is accessible and the user is in a joinable game.")
    joinUserTab.Button("Find user and join", function()
        task.spawn(function()
            local username = string.gsub(joinNameBox.Get() or "", "^%s*(.-)%s*$", "%1")
            if username == "" then notify("Join User", "Enter a Roblox username first.", "warn") return end
            local okId, userId = pcall(function() return Players:GetUserIdFromNameAsync(username) end)
            if not okId or not userId then notify("Join User", "Username not found or lookup failed.", "err") return end
            if not Cap.http then notify("Join User", "This executor has no HTTP request support for presence lookup.", "err") return end
            local okReq, response = pcall(Cap.http, {
                Url = "https://presence.roblox.com/v1/presence/users",
                Method = "POST",
                Headers = { ["Content-Type"] = "application/json" },
                Body = HttpService:JSONEncode({ userIds = { userId } })
            })
            if not okReq or not response or not response.Body then
                notify("Join User", "Could not read Roblox presence. Try joining through Roblox Friends instead.", "err") return
            end
            local okJson, data = pcall(function() return HttpService:JSONDecode(response.Body) end)
            local presence = okJson and data and data.userPresences and data.userPresences[1]
            if not presence or presence.userPresenceType ~= 2 or not presence.gameId or presence.gameId == "" then
                notify("Join User", username .. " is not in a joinable game, or Roblox did not return their server.", "err") return
            end
            local placeId = tonumber(presence.placeId) or game.PlaceId
            if placeId ~= game.PlaceId then
                notify("Join User", "They are playing a different experience. Join them through Roblox profile/Friends.", "err") return
            end
            X.joinJob(tostring(presence.gameId))
        end)
    end)
end)()

-- Alerts tab
local alertTab = win.Tab("Alerts")
;(function()
    alertTab.Section("Discord webhook")
    alertTab.TextBox("Webhook URL", "paste the webhook URL", function(text) State.webhookUrl = text end)
    alertTab.TextBox("Message prefix", "e.g. @everyone", function(text) State.alertPrefix = text ~= "" and (text .. " ") or "" end)
    alertTab.Toggle("Put my username in alerts", true, function(v) State.alertName = v end)
    alertTab.Button("Send a test message", function()
        if not Cap.http then notify("Alerts", "No HTTP request function in this executor.", "err") return end
        if string.sub((State.webhookUrl ~= "" and State.webhookUrl) or State.fruitWebhookUrl, 1, 8) ~= "https://" then notify("Alerts", "Paste an https:// webhook URL first.", "warn") return end
        X.sendWebhook((State.alertName and (LocalPlayer.Name .. ": ") or "") .. "test message from brandz hub")
        notify("Alerts", "Test message sent.", "ok")
    end)
    alertTab.Section("Send an alert when")
    alertTab.Toggle("I level up", false, function(v) State.alerts.level = v end)
    alertTab.Toggle("A raid finishes", false, function(v) State.alerts.raid = v end)
    alertTab.Toggle("Mirage, Kitsune or Prehistoric Island spawns", false, function(v)
        State.alerts.island = v
        X.refreshIsleLoop()
    end)
    alertTab.Toggle("A boss spawns", false, function(v)
        State.alerts.boss = v
        X.refreshBossLoop()
    end)
    alertTab.Toggle("A fruit spawns", false, function(v)
        State.alerts.fruit = v
        refreshFruitLoop()
    end)
    alertTab.Toggle("I die", false, function(v) State.alerts.death = v end)
end)()

-- Automation tab
local autoTab = win.Tab("Automation")
;(function()
    autoTab.Section("Timers (0 = off)")
    autoTab.Slider("Hop server every", 0, 120, State.autoHopMin, function(v) State.autoHopMin = v X.autoLast.hop = nil end, 1, " min")
    autoTab.Slider("Rejoin every", 0, 240, State.autoRejoinMin, function(v) State.autoRejoinMin = v X.autoLast.rejoin = nil end, 1, " min")
    autoTab.Slider("Play the selected macro every", 0, 120, State.autoMacroMin, function(v) State.autoMacroMin = v X.autoLast.macro = nil end, 1, " min")
    autoTab.Slider("Re-equip my weapon every", 0, 300, State.autoEquipSec, function(v) State.autoEquipSec = v X.autoLast.equip = nil end, 5, " s")
    autoTab.Slider("Reset my character every", 0, 120, State.autoResetMin, function(v) State.autoResetMin = v X.autoLast.reset = nil end, 1, " min")
    autoTab.Slider("Stop everything after (0 = off)", 0, 480, State.autoStopMin, function(v) State.autoStopMin = v X.autoLast.stop = nil end, 5, " min")
    autoTab.Label("Hop and rejoin need Misc > Re-execute after teleport to keep going.")
    startLoop("automation", 1, X.automationTick)
end)()

-- Misc tab
local miscTab = win.Tab("Misc")
miscTab.Section("Speed")
miscTab.Dropdown("Speed", { "250", "275", "320", "325", "350", "375" }, tostring(State.speed), function(v)
    local n = tonumber(v)
    if not n then return end
    State.speed, State.ws = n, n
    X.rbForget("you chose " .. n) -- your choice counts, not what an earlier pull-back lowered it to
    if State.goal then State.goal.speed = n end
    for _, key in ipairs({ "Farm/Travel speed (uncalibrated)", "Player/Walk speed value" }) do
        local e = X.regFind(key)
        if e then pcall(e.obj.Set, n, true) end
    end
    notify("Speed", "Flying and walking speed set to " .. n .. (n > 350 and ". If the game pulls you back, the hub lowers it by itself." or "."), "ok")
end)
miscTab.Section("Servers")
miscTab.Button("Open the Server Finder (Mirage, Kitsune, bosses, fruits, swords)", function()
    if not win.SelectTab("Server Finder") then notify("Server Finder", "Tab not found.", "err") end
end)
miscTab.Section("Session")
miscTab.Toggle("Anti-AFK", true, function(v) State.antiAfk = v end)
miscTab.Toggle("Auto rejoin after disconnect", false, function(v)
    State.autoRejoin = v
    if v then hookAutoRejoin() end
end)
miscTab.Toggle("Low graphics", false, function(v)
    State.lowGfx = v
    setLowGfx(v)
end, "Quality level 1 and post effects off")
miscTab.Toggle("Disable 3D rendering (AFK saver)", false, function(v)
    State.no3d = v
    pcall(function() RunService:Set3dRenderingEnabled(not v) end)
end, "Black screen, saves battery and GPU")
miscTab.Section("Update 31 compatibility")
miscTab.Button("Update 31 compatibility scan", function()
    local function report(name, value, detail)
        Log.add("u31", string.format("%-20s %s%s", name, value and "FOUND" or "MISSING", detail and (" | " .. tostring(detail)) or ""))
    end
    local enemies = Res.Enemies()
    local npcs = Res.NPCs()
    local map = Res.Map()
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local level = Res.Level()
    local fruitList = scanFruits()
    local seaList = scanSeaTargets()
    report("Place", Config.Places[game.PlaceId] ~= nil, tostring(game.PlaceId) .. " / " .. tostring(Config.Places[game.PlaceId] or "unknown place"))
    report("CommF_ RemoteFunction", Res.CommF() ~= nil)
    report("Player Data.Level", level ~= nil, level ~= nil and tostring(level) or "value unavailable")
    report("Player Data.Points", Res.Points() ~= nil)
    report("Workspace.Enemies", enemies ~= nil, enemies and (#enemies:GetChildren() .. " children") or nil)
    report("Workspace.NPCs", npcs ~= nil, npcs and (#npcs:GetChildren() .. " children") or nil)
    report("Workspace.Map", map ~= nil, map and (#map:GetChildren() .. " children") or nil)
    report("Remotes folder", remotes ~= nil)
    report("Redeem remote", remotes and remotes:FindFirstChild("Redeem") ~= nil)
    report("Sea target candidates", #seaList > 0, #seaList .. " candidate(s) via current configured patterns")
    report("Fruit candidates", #fruitList > 0, #fruitList .. " candidate(s) via current name filter")
    report("Character", getHRP() ~= nil)
    report("Quest module", Res.QuestModule() ~= nil)
    Log.add("u31", "This scan is observational. FOUND means a client object exists, not that a feature or remote is confirmed compatible.")
    notify("Update 31 scan", "Compatibility observations printed to Console.")
end)
miscTab.Button("Copy build fingerprint", function()
    local sea = Config.Places[game.PlaceId] or "unknown"
    local fingerprint = string.format("Brandz Hub | PlaceId=%s | PlaceVersion=%s | Sea=%s | JobId=%s | Executor=%s | Hub=%s",
        tostring(game.PlaceId), tostring(game.PlaceVersion), sea, string.sub(tostring(game.JobId), 1, 8),
        tostring(Platform.executor), VERSION)
    Log.add("fingerprint", fingerprint)
    if copyText(fingerprint) then notify("Build fingerprint", "Copied to clipboard.", "ok") else notify("Build fingerprint", "Fingerprint printed to Console.") end
end)
miscTab.Section("Discovery tools")
local remoteToggle
remoteToggle = miscTab.Toggle("Remote logger", false, function(v)
    if v and not installRemoteHook() then
        notify("Remote logger", "hookmetamethod/getnamecallmethod not available in this executor.", "err")
        remoteToggle.Set(false, true)
        return
    end
    State.remoteLog = v
    updateHookEnabled()
end, "Logs FireServer/InvokeServer from game scripts to Console")
miscTab.Button("Resolver status", function()
    local function line(name, v, extra)
        Log.add("probe", string.format("%-14s %s%s", name, v ~= nil and "OK" or "MISSING", extra and (" " .. extra) or ""))
    end
    line("Enemies", Res.Enemies())
    line("CommF_", Res.CommF())
    line("Data.Level", Res.Level(), tostring(Res.Level()))
    line("Data.Points", Res.Points(), tostring(Res.Points()))
    line("Quest gui", Res.QuestActive(), tostring(Res.QuestActive()))
    do -- 9.2h: where the quest window is on this build, and what PlayerGui holds named *quest*
        local where = QuestDB.windowNote()
        local seen = QuestDB.probeGui()
        Log.add("probe", "Quest window   " .. (where or "none yet (the farm finds it by its text once a quest is open)")
            .. " | named *quest*: " .. (#seen > 0 and table.concat(seen, "; ") or "none"))
    end
    line("HasBuso", Res.HasHaki(), tostring(Res.HasHaki()))
    line("Quests module", Res.QuestModule() and #QuestDB.entries > 0 or nil, QuestDB.count() .. " usable entries")
    line("EnemySpawns", Res.EnemySpawns())
    line("Map", Res.Map())
    line("NPCs", Res.NPCs())
    line("SeaBeasts folder", Workspace:FindFirstChild("SeaBeasts"))
    Log.add("probe", "Tool ToolTips you own: " .. (function() local t = listToolTips() return t ~= "" and t or "none" end)())
    line("Boats folder", Workspace:FindFirstChild("Boats"))
    line("Remotes.Redeem", ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Redeem"))
    Log.add("probe", "learned givers: " .. (function() local n = 0 for _ in pairs(QuestDB.givers) do n = n + 1 end return n end)())
    Log.add("probe", "Place: " .. (Config.Places[game.PlaceId] or "not in Config.Places") .. ", valid quests: " .. #Farm.valid)
    Log.add("probe", "caps: hook=" .. tostring(Cap.hook) .. " files=" .. tostring(Cap.files) .. " hiddenprop=" .. tostring(Cap.hiddenprop) .. " touch=" .. tostring(Cap.touch))
    notify("Resolver status", "Results in Console.")
end)
miscTab.Button("List enemies", function()
    local folder = Res.Enemies()
    if not folder then notify("Enemies", "workspace.Enemies not found.", "err") return end
    local counts, names = {}, {}
    for _, m in ipairs(folder:GetChildren()) do
        if not counts[m.Name] then names[#names + 1] = m.Name end
        counts[m.Name] = (counts[m.Name] or 0) + 1
    end
    table.sort(names)
    for _, n in ipairs(names) do Log.add("enemy", n .. " x" .. counts[n]) end
    notify("Enemies", #names .. " distinct name(s), details in Console.")
end)
miscTab.Button("Copy position as Vector3", function()
    local hrp = getHRP()
    if not hrp then notify("Position", "No character.", "err") return end
    local p = hrp.Position
    local s = string.format("Vector3.new(%.1f, %.1f, %.1f)", p.X, p.Y, p.Z)
    Log.add("pos", s)
    if copyText(s) then notify("Position", "Copied " .. s, "ok") else notify("Position", s) end
end)
miscTab.Section("Script")
miscTab.Button("Unload hub", function() if GENV.BFHub then GENV.BFHub.Unload() end end, true)

;(function()
    miscTab.Section("HUD and interface")
    local hudLabel = new("TextLabel", {
        Parent = win.gui, BackgroundTransparency = 0.12, BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 34), Size = UDim2.fromOffset(330, 24),
        Text = "", Font = Enum.Font.GothamMedium, TextSize = 14, Visible = false,
    })
    corner(hudLabel, 12)
    win.U.paint(hudLabel, "BackgroundColor3", "Bg")
    win.U.paint(hudLabel, "TextColor3", "Text")
    do
        local st = new("UIStroke", { Parent = hudLabel, Transparency = 0.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
        win.U.paint(st, "Color", "Stroke")
    end
    UI.hud = hudLabel
    miscTab.Toggle("FPS / ping HUD", false, function(v) State.hud = v end)
    miscTab.Toggle("Level-up notifier", true, function(v) State.levelNotify = v end)
    miscTab.Slider("Menu scale", 0.7, 1.4, 1, function(v) win.SetScale(v) end, 0.05, "x").Set(win.U.userScale, true)
    miscTab.Dropdown("Colour theme", win.ThemeNames(), win.ThemeName(), function(v)
        if v ~= win.ThemeName() and win.SetTheme(v) then notify("Theme", v .. " applied.", "ok") end
    end)
    miscTab.Dropdown("Sidebar", { "Full", "Icons only" }, win.SidebarMini() and "Icons only" or "Full", function(v)
        win.SetSidebarMini(v == "Icons only")
    end)
    miscTab.Button("Reset window size and position", function()
        win.ResetLayout()
        notify("Window", "Size and position reset.", "ok")
    end)
    miscTab.Button("Copy device and executor info", function()
        local s = Platform.name .. " | " .. Platform.executor .. " | PlaceId " .. tostring(game.PlaceId)
        if copyText(s) then notify("Device", s, "ok") else notify("Device", s) end
    end)
    miscTab.Section("Settings")
    local function snapshot()
        local values = {}
        for _, e in ipairs(win.Registry) do
            local ok, v = pcall(e.obj.Get)
            if ok and (type(v) == "boolean" or type(v) == "number" or type(v) == "string") then values[e.key] = v end
        end
        return values
    end
    local function apply(values)
        local n = 0
        for _, e in ipairs(win.Registry) do
            local v = values[e.key]
            local right = (e.kind == "toggle" and type(v) == "boolean") or (e.kind == "slider" and type(v) == "number")
                or (e.kind == "dropdown" and type(v) == "string")
            if right and e.key ~= "Misc/Auto-load saved settings" then
                local ok, err = pcall(e.obj.Set, v)
                if ok then n = n + 1 else Log.add("err", "settings " .. e.key .. ": " .. tostring(err)) end
            end
        end
        return n
    end
    function X.loadSettings(onlyIfAutoload)
        if not Cap.files then
            if not onlyIfAutoload then notify("Settings", "No file API in this executor.", "err") end
            return
        end
        local ok, raw = pcall(function()
            if isfile(Config.SettingsFile) then return readfile(Config.SettingsFile) end
            return nil
        end)
        if not ok or type(raw) ~= "string" then
            if not onlyIfAutoload then notify("Settings", "No saved settings file yet.", "err") end
            return
        end
        local ok2, data = pcall(function() return HttpService:JSONDecode(raw) end)
        if not ok2 or type(data) ~= "table" or type(data.values) ~= "table" then
            notify("Settings", "Settings file unreadable, ignored.", "err")
            return
        end
        if onlyIfAutoload and data.autoload ~= true then return end
        local n = apply(data.values)
        notify("Settings", "Applied " .. n .. " value(s).", "ok")
    end
    miscTab.Button("Save settings", function()
        if not Cap.files then notify("Settings", "No file API in this executor.", "err") return end
        local payload = { autoload = State.autoload == true, values = snapshot() }
        local ok, err = pcall(function() writefile(Config.SettingsFile, HttpService:JSONEncode(payload)) end)
        if ok then notify("Settings", "Saved.", "ok") else notify("Settings", tostring(err), "err") end
    end)
    miscTab.Button("Load settings", function() X.loadSettings(false) end)
    miscTab.Toggle("Auto-load saved settings", false, function(v) State.autoload = v end, "Applied one second after the hub starts; press Save to store")
    -- 9.2h: Panic stops features (switches that start off) and the walk speed. Switches that start on are settings of a
    -- feature ("Silent aim: gun shots too", "Use skills on beasts and boats", the sea's fight targets...): switching
    -- those off too left silent aim and the sea half off after the next start, without a word.
    local panicAlsoOff = { ["Player/Walk speed"] = true }
    local function panic()
        for _, e in ipairs(win.Registry) do
            if e.kind == "toggle" and e.key ~= "Misc/Anti-AFK" and (not e.obj.default or panicAlsoOff[e.key]) then
                pcall(e.obj.Set, false)
            end
        end
        Macro.stop()
        if X.oneClickPanic then pcall(X.oneClickPanic) end
        clearGoal()
        notify("Panic", "Every feature switched off (settings that start on are kept).", "warn")
    end
    X.panic = panic
    miscTab.Button("Panic: switch everything off", panic, true)
    maid:Give(UserInputService.InputBegan:Connect(function(input, processed)
        if not processed and input.KeyCode == Enum.KeyCode.End then panic() end
    end))
    miscTab.Section("Server")
    miscTab.Toggle("Re-execute after teleport", false, function(v)
        State.reexec = v
        if v then
            if not Cap.queue then notify("Re-execute", "queue_on_teleport is not available in this executor.", "err")
            elseif #Config.LoaderUrls == 0 and not (Cap.files and isfile("BFHub.lua")) then notify("Re-execute", "Save this script as BFHub.lua in the executor workspace folder.", "err") end
        end
    end, "Runs the hub again by itself after each server hop")
    miscTab.Button("Hop to the emptiest server", function() task.spawn(serverHop, "lowest") end)
    local jobTB = miscTab.TextBox("Join JobId", "paste a JobId", function() end)
    miscTab.Button("Join that server", function() X.joinJob(jobTB.Get()) end)
    miscTab.Section("Performance")
    miscTab.Toggle("Disable particle emitters", false, function(v)
        State.particlesOff = v
        X.setParticles(v)
    end)
    miscTab.Toggle("Disable shadows", false, function(v)
        State.shadowsOff = v
        X.setShadows(v)
    end)
end)()

;(function()
    miscTab.Section("Comfort")
    X.hideMenu = function() win.SetVisible(false) end
    miscTab.Toggle("Mute hub pop-ups", false, function(v) State.muteToasts = v end, "Errors still show; everything stays in Console")
    miscTab.Toggle("Hide menu when auto farm starts", false, function(v) State.hideOnFarm = v end)
    miscTab.Button("Print players in server", function()
        local hrp = getHRP()
        for _, p in ipairs(Players:GetPlayers()) do
            local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
            local d = (r and hrp) and string.format("%.0f st", (r.Position - hrp.Position).Magnitude) or "?"
            Log.add("player", p.Name .. " (" .. p.DisplayName .. ") " .. d)
        end
        notify("Players", #Players:GetPlayers() .. " player(s), details in Console.")
    end)
    miscTab.Toggle("Limit FPS", false, function(v)
        State.fpsCapOn = v
        if type(setfpscap) ~= "function" then notify("FPS limit", "setfpscap is not available in this executor.", "err") return end
        pcall(setfpscap, v and State.fpsCap or 0)
    end)
    miscTab.Slider("FPS limit value", 15, 240, State.fpsCap, function(v)
        State.fpsCap = v
        if State.fpsCapOn and type(setfpscap) == "function" then pcall(setfpscap, v) end
    end, 5)
    miscTab.Toggle("Mute game audio", false, function(v)
        State.muteAudio = v
        pcall(function()
            local gs = UserSettings():GetService("UserGameSettings")
            if v then
                X.audioOrig = X.audioOrig or gs.MasterVolume
                gs.MasterVolume = 0
            elseif X.audioOrig then
                gs.MasterVolume = X.audioOrig
                X.audioOrig = nil
            end
        end)
    end)
end)()

;(function()
    miscTab.Section("Hub tools")
    miscTab.Toggle("Notify when players join or leave", false, function(v) State.notifyJoins = v end)
    maid:Give(Players.PlayerAdded:Connect(function(p)
        if State.notifyJoins then notify("Player joined", p.DisplayName) end
    end))
    maid:Give(Players.PlayerRemoving:Connect(function(p)
        if State.notifyJoins then notify("Player left", p.DisplayName) end
    end))
    function X.saveSettingsNow()
        if not Cap.files then return false end
        local values = {}
        for _, e in ipairs(win.Registry) do
            local ok, v = pcall(e.obj.Get)
            if ok and (type(v) == "boolean" or type(v) == "number" or type(v) == "string") then values[e.key] = v end
        end
        return (pcall(function()
            writefile(Config.SettingsFile, HttpService:JSONEncode({ autoload = State.autoload == true, values = values }))
        end))
    end
    miscTab.Slider("Auto-save settings every (0 = off)", 0, 30, State.autoSaveMin, function(v)
        State.autoSaveMin = v
        if v > 0 then
            startLoop("autosave", v * 60, function() X.saveSettingsNow() end)
        else
            stopLoop("autosave")
        end
    end, 1, " min")
    miscTab.Button("Print executor capabilities", function()
        Log.add("caps", "hookmetamethod=" .. tostring(Cap.hook) .. " checkcaller=" .. tostring(Cap.checkcaller) .. " files=" .. tostring(Cap.files)
            .. " http=" .. tostring(Cap.http ~= nil) .. " clipboard=" .. tostring(Cap.clipboard ~= nil) .. " queue=" .. tostring(Cap.queue ~= nil)
            .. " hiddenprop=" .. tostring(Cap.hiddenprop) .. " touch=" .. tostring(Cap.touch))
        Log.add("caps", "fireproximityprompt=" .. tostring(type(fireproximityprompt) == "function") .. " fireclickdetector=" .. tostring(type(fireclickdetector) == "function")
            .. " getupvalues=" .. tostring(type(getupvalues) == "function" or (type(debug) == "table" and type(debug.getupvalues) == "function"))
            .. " setfpscap=" .. tostring(type(setfpscap) == "function"))
        notify("Capabilities", "Printed to Console.")
    end)
    miscTab.Button("Copy the last error line", function()
        for i = #Log.lines, 1, -1 do
            if string.sub(Log.lines[i], 1, 5) == "[err]" then
                if copyText(Log.lines[i]) then notify("Console", "Copied.", "ok") else notify("Console", Log.lines[i], "err") end
                return
            end
        end
        notify("Console", "No errors logged.", "ok")
    end)
    miscTab.Button("Delete the saved settings file", function()
        if type(delfile) == "function" and Cap.files and isfile(Config.SettingsFile) then
            pcall(delfile, Config.SettingsFile)
            notify("Settings", "Saved settings deleted.", "ok")
        else
            notify("Settings", "Nothing to delete, or delfile is not available.", "err")
        end
    end)
end)()

miscTab.Section("About " .. VERSION)
miscTab.Label("Brandz Hub " .. VERSION .. " for Blox Fruits (Update 31), made for Delta on phones and PCs. Game paths are listed in Config at the top of the script; each one is marked as recalled or checked.")
miscTab.Label("New in 9.1: one window for phones and PCs, only larger on a big monitor, in the red look of the new loading screen (which checks the executor and the game while it runs). Line icons, grouped panels, six colour themes, search over every control, lists that open at your choice, values you can type with - and + buttons, sections that fold, a compact sidebar, a log that opens full size, toasts that count repeats and never block a tap, and a STOP button that needs two taps.")
miscTab.Label("Fixed since 8.0: the hub starts again after a server hop, also when one address is dead, and never twice; the fly buttons stop when your finger lifts, also beside the button; walk speed goes back to the game's own value when the hub unloads or the switch goes off (8.0 left 350); kill aura rests while nothing is in range; the level farm finishes a half-done quest before a boss quest; auto board sits when the flight arrives; aim lock smoothing feels the same at any frame rate; fruit alerts use the fruit webhook; macros find objects whose names contain dots; warnings are amber and still show when pop-ups are muted; status lines refresh only for the tab on screen; toasts no longer cover the STOP, search and minimise buttons.")

-- Console tab
-- ============================================================================
-- Test tab: one run checks this executor, this server and every feature that registered a probe, and gives one
-- text to send. Areas register X.selfTest[name] = function(report, opts) ... end:
--   report(kind, text)   kind "pass" / "fail" / "warn" / "info" (report.pass(text) and friends, report.section(name))
--   opts.live            false in the quick test: read only, no movement, no deaths, no purchases, no hit calls
--                        true in the full test: the probe may move you, hit, and kill you once
--   opts.buy             true only with "Allow buying in the test" on (full test only)
-- Each probe runs in its own thread, at most TC.ProbeTimeout seconds; errors and timeouts become fail lines.
-- ============================================================================
;(function()
    local TC = {
        RawUrl = "https://raw.githubusercontent.com/hdhkd4549-ctrl/Walking-Dead-game/claude/keen-keller-t19olz/BrandzHub10.lua",
        ReportFile = "BFHub_test_report.txt",
        ProbeTimeout = 30,  -- seconds per area probe
        ConfirmWindow = 5,  -- seconds for the second tap of "Run full test"
        KeepLines = 400,    -- Console lines kept for the report (the Console tab itself keeps 150)
        SendLines = 200,
        RespawnWait = 20,   -- full test: how long to wait for a live character after a probe
        Order = { "teleport", "sea", "hitting", "christmas", "pvp", "raid" },
    }
    X.testCfg = TC
    X.selfTest = X.selfTest or {}

    -- the Console keeps 150 lines; the report bundle wants more, so every line is kept here as well
    local mirror = {}
    for _, l in ipairs(Log.lines) do mirror[#mirror + 1] = l end
    local logAdd = Log.add
    Log.add = function(kind, msg)
        logAdd(kind, msg)
        mirror[#mirror + 1] = Log.lines[#Log.lines]
        if #mirror > TC.KeepLines then table.remove(mirror, 1) end
    end

    -- "9.2" < "9.2b" < "9.2g" < "9.3" < "9.10"; -1 when a is older than b, 0 the same, 1 newer
    function X.versionCmp(a, b)
        local function tokens(v)
            local out = {}
            for tok in string.gmatch(tostring(v), "%d+%a*") do
                local n, w = string.match(tok, "^(%d+)(%a*)$")
                out[#out + 1] = tonumber(n)
                if w ~= "" then out[#out + 1] = string.lower(w) end
            end
            return out
        end
        local ta, tb = tokens(a), tokens(b)
        for i = 1, math.max(#ta, #tb) do
            local x, y = ta[i], tb[i]
            if x == nil then return -1 end
            if y == nil then return 1 end
            if type(x) ~= type(y) then return type(x) == "number" and 1 or -1 end
            if x ~= y then return x < y and -1 or 1 end
        end
        return 0
    end
    function X.loaderLine()
        return 'loadstring(game:HttpGet("' .. TC.RawUrl .. '?v=" .. os.time()))()'
    end

    -- is this the newest published build? The query string makes GitHub's cache hand out a fresh copy.
    X.build = { state = "not checked", text = "not checked yet", remote = nil, told = false }
    function X.buildCheck(quiet)
        local B = X.build
        local src, err = httpGet(TC.RawUrl .. "?v=" .. tostring(os.time()))
        if not src then
            B.state, B.text = "unknown", "could not read the newest copy (" .. tostring(err) .. ")"
        else
            local remote = string.match(src, 'local VERSION = "([^"]+)"')
            if not remote then
                B.state, B.text = "unknown", "the newest copy has no VERSION line (" .. #src .. " bytes)"
            else
                B.remote = remote
                local c = X.versionCmp(VERSION, remote)
                if c < 0 then
                    B.state, B.text = "older", string.format("you run %s, the newest is %s: run the loadstring below", VERSION, remote)
                    if not B.told then
                        B.told = true
                        notify("Old build", "You run Brandz Hub " .. VERSION .. ", the newest is " .. remote .. ". Load it with: " .. X.loaderLine()
                            .. " (Test > Copy the newest loadstring)", "warn")
                    end
                elseif c > 0 then
                    B.state, B.text = "newer", string.format("you run %s, newer than the published %s", VERSION, remote)
                else
                    B.state, B.text = "same", "you run the newest build (" .. VERSION .. ")"
                end
            end
        end
        if not quiet or B.state == "older" or B.state == "newer" then
            Log.add(B.state == "older" and "warn" or "info", "Build check: " .. B.text)
        end
        if UI.testBuildLbl then UI.testBuildLbl.Set("Build: " .. B.text) end
        return B.state, B.text
    end

    local T = { running = false, lines = {}, text = "", counts = { pass = 0, fail = 0, warn = 0, info = 0 }, armedT = -1e9, step = "idle", late = 0, runs = 0 }
    X.testState = T
    local kindMap = { pass = "pass", ok = "pass", good = "pass", fail = "fail", err = "fail", error = "fail", bad = "fail",
        warn = "warn", warning = "warn", info = "info", note = "info" }
    local function addLine(text)
        T.lines[#T.lines + 1] = text
        Log.add("test", text)
    end
    local function count(kind, text)
        T.counts[kind] = T.counts[kind] + 1
        addLine("[" .. string.upper(kind) .. "] " .. tostring(text))
    end
    -- accepts report(kind, text), report(text), report:add(kind, text), report.pass(text), report:pass(text)
    local function makeReport()
        local R = { closed = false }
        local function add(a, b, c)
            if a == R then a, b = b, c end
            if R.closed then T.late = T.late + 1 return end
            if b == nil then a, b = "info", a end
            count(kindMap[string.lower(tostring(a))] or "info", b)
        end
        R.add = add
        for _, k in ipairs({ "pass", "fail", "warn", "info" }) do
            R[k] = function(a, b) add(k, a == R and b or a) end
        end
        R.section = function(a, b)
            if R.closed then return end
            addLine("== " .. tostring(a == R and b or a) .. " ==")
        end
        return setmetatable(R, { __call = function(_, a, b) add(a, b) end })
    end
    local function describe(v)
        if typeof(v) == "Instance" then return v:GetFullName() end
        return tostring(v)
    end
    local function yn(v) return v and "yes" or "no" end
    local function kids(inst) return inst and (#inst:GetChildren() .. " children") or nil end

    local function header(opts)
        addLine("== Brandz Hub self test ==")
        count("info", string.format("Hub: Brandz Hub %s | %s test | buying allowed: %s | run %d", VERSION, opts.live and "full" or "quick", yn(opts.buy), T.runs))
        if httpGet then X.buildCheck(true) end
        local B = X.build
        count(B.state == "older" and "warn" or (B.state == "same" and "pass" or "info"), "Build: " .. B.text)
        local okE, exName, exVer = pcall(function() return identifyexecutor() end)
        count("info", "Executor: " .. (okE and (tostring(exName) .. " " .. tostring(exVer or "")) or Platform.executor))
        local keys = {}
        for k in pairs(Cap) do keys[#keys + 1] = k end
        table.sort(keys)
        local caps = {}
        for _, k in ipairs(keys) do caps[#caps + 1] = k .. "=" .. yn(Cap[k]) end
        count("info", "Executor features: " .. table.concat(caps, ", "))
        local fns = {
            { "fireproximityprompt", fireproximityprompt }, { "fireclickdetector", fireclickdetector }, { "firetouchinterest", firetouchinterest },
            { "isnetworkowner", isnetworkowner }, { "sethiddenproperty", sethiddenproperty }, { "setsimulationradius", setsimulationradius },
            { "hookmetamethod", hookmetamethod }, { "getnamecallmethod", getnamecallmethod }, { "hookfunction", hookfunction },
            { "newcclosure", newcclosure }, { "getconnections", getconnections }, { "firesignal", firesignal }, { "getrawmetatable", getrawmetatable },
            { "mousemoveabs", mousemoveabs }, { "mouse1click", mouse1click }, { "keypress", keypress }, { "setclipboard", setclipboard },
            { "writefile", writefile }, { "request", request }, { "queue_on_teleport", queue_on_teleport }, { "getcustomasset", getcustomasset },
        }
        local have = {}
        for _, f in ipairs(fns) do have[#have + 1] = f[1] .. " " .. yn(type(f[2]) == "function") end
        have[#have + 1] = "Drawing " .. yn(type(Drawing) == "table" and type(Drawing.new) == "function")
        have[#have + 1] = "VirtualInputManager " .. yn(X.vim ~= nil)
        count("info", "Executor functions: " .. table.concat(have, ", "))
        count("info", "Device: " .. Platform.name)
        local sea = Config.Places[game.PlaceId]
        count(sea and "info" or "warn", string.format("Place: %s = %s | place version %s | server %s | players %d/%s", tostring(game.PlaceId),
            sea or "unknown (not in Config.Places)", tostring(game.PlaceVersion), string.sub(tostring(game.JobId), 1, 8), #Players:GetPlayers(), tostring(Players.MaxPlayers)))
        local hum, hrp = getHum(), getHRP()
        local p = hrp and hrp.Position
        count("info", string.format("You: level %s | team %s | health %s | position %s | seated on %s", tostring(Res.Level()), tostring(LocalPlayer.Team and LocalPlayer.Team.Name),
            hum and string.format("%.0f/%.0f", hum.Health, hum.MaxHealth) or "no character", p and string.format("(%.0f, %.0f, %.0f)", p.X, p.Y, p.Z) or "?",
            tostring(hum and hum.SeatPart and hum.SeatPart:GetFullName() or "nothing")))
        local ping = X.pingMs and X.pingMs()
        count("info", string.format("Time: %s | FPS %.0f | ping %s ms", os.date("%Y-%m-%d %H:%M:%S"), X.fps or 0, ping and string.format("%.0f", ping) or "?"))
    end

    local function resolver(R)
        R.section("resolver")
        local function probe(label, fn, missing)
            local ok, v, extra = pcall(fn)
            if not ok then R("fail", label .. ": error " .. tostring(v))
            elseif v == nil or v == false then R(missing or "warn", label .. ": not found" .. (extra and (" (" .. extra .. ")") or ""))
            else R("pass", label .. ": " .. (extra or describe(v))) end
        end
        probe("Remotes.CommF_", function() return Res.CommF() end, "fail")
        probe("workspace.Enemies", function()
            local f = Res.Enemies()
            if not f then return nil end
            local alive = 0
            for _, m in ipairs(f:GetChildren()) do
                local h = m:FindFirstChildOfClass("Humanoid")
                if h and h.Health > 0 then alive = alive + 1 end
            end
            return f, string.format("%d models, %d alive", #f:GetChildren(), alive)
        end)
        probe("workspace.Map", function() local m = Res.Map() return m, kids(m) end)
        probe("workspace.NPCs", function() local n = Res.NPCs() return n, kids(n) end)
        probe("_WorldOrigin.EnemySpawns", function() local e = Res.EnemySpawns() return e, kids(e) end)
        probe("Player.Data", function() return LocalPlayer:FindFirstChild("Data") end, "fail")
        probe("Data.Level", function() return Res.Level() end)
        probe("Data.Points", function() return Res.Points() end)
        local okQ, q = pcall(Res.QuestActive)
        if not okQ then R("fail", "Quest gui: error " .. tostring(q)) elseif q == nil then R("warn", "Quest gui (PlayerGui.Main.Quest): not found")
        else R("pass", "Quest gui: found, a quest is open: " .. yn(q)) end
        local okH, hk = pcall(Res.HasHaki)
        if not okH then R("fail", "Haki flag: error " .. tostring(hk)) elseif hk == nil then R("warn", "Haki flag (HasBuso): not found")
        else R("pass", "Haki flag: found, value " .. tostring(hk)) end
        local qn = QuestDB.count()
        R(qn > 0 and "pass" or "warn", string.format("Quest database: %d entries (%s)", qn, tostring(QuestDB.source)))
        local givers = 0
        for _ in pairs(QuestDB.givers or {}) do givers = givers + 1 end
        R("info", "Learned quest givers: " .. givers .. ", manual quest overrides: " .. #Farm.valid)
        probe("workspace.SeaBeasts", function() local f = Workspace:FindFirstChild("SeaBeasts") return f, kids(f) end, "info")
        probe("workspace.Boats", function() local f = Workspace:FindFirstChild("Boats") return f, kids(f) end, "info")
        probe("Remotes.Redeem", function() local r = ReplicatedStorage:FindFirstChild("Remotes") return r and r:FindFirstChild("Redeem") end)
        local net = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("Net")
        for _, n in ipairs({ "RE/RegisterAttack", Config.HitKey.HitName, Config.HitKey.SeedRemote }) do
            probe("Modules.Net." .. n .. " (name from vihieufarm)", function() return net and net:FindFirstChild(n) end)
        end
        probe("keyed hit remote", function()
            local rem, seed = X.keyRemotes()
            if not rem then return nil, "no RemoteEvent with an " .. Config.HitKey.Attribute .. " attribute in " .. table.concat(Config.HitKey.Folders, "/") end
            return rem, rem:GetFullName() .. " (Id " .. tostring(X.key.id) .. "), seed " .. (seed and seed:GetFullName() or "missing")
        end)
        local okT, tips = pcall(listToolTips)
        R("info", "Tool ToolTips you own: " .. (okT and tips ~= "" and tips or "none"))
    end

    -- only used for the four main areas when their own probe is not there: facts the resolvers give, nothing else
    local generic = {}
    function generic.teleport(R)
        R("info", string.format("Teleport and reset: %s, method %s | last: %s | works: %s | used %d, failed %d", State.tpReset and "on" or "off",
            tostring(State.tpResetMethod), tostring(X.tpr.last), tostring(X.tpr.good), X.tpr.uses or 0, X.tpr.fails or 0))
        local okP, pts = pcall(X.tpr.islandPoints)
        R(okP and #pts > 0 and "pass" or "warn", "Island points for teleport and reset: " .. (okP and #pts or ("error " .. tostring(pts))))
        local wo = Workspace:FindFirstChild("_WorldOrigin")
        if not wo then R("warn", "workspace._WorldOrigin: not found") return end
        local names = {}
        for i, c in ipairs(wo:GetChildren()) do
            if i > 30 then break end
            names[#names + 1] = c.Name .. "(" .. #c:GetChildren() .. ")"
        end
        R("info", "_WorldOrigin children: " .. table.concat(names, ", "))
        local ps = wo:FindFirstChild("PlayerSpawns") -- path recalled from public scripts, unverified
        R(ps and "info" or "warn", "_WorldOrigin.PlayerSpawns (recalled path): " .. (ps and kids(ps) or "not found"))
    end
    function generic.sea(R)
        R("info", "Sea from the place id: " .. tostring(X.seaName and X.seaName() or Config.Places[game.PlaceId]))
        local own = X.ownBoat and X.ownBoat()
        R("info", "Your boat: " .. (own and own:GetFullName() or "none"))
        if X.boatDealer then
            local pos, name = X.boatDealer()
            R(pos and "pass" or "warn", "Boat dealer: " .. (pos and (tostring(name) .. " at " .. tostring(pos)) or "not found"))
        end
        local okS, list = pcall(scanSeaTargets)
        R("info", "Sea targets now: " .. (okS and #list or ("error " .. tostring(list))))
        R(X.vim and "pass" or "warn", "VirtualInputManager for skills: " .. yn(X.vim))
        R(Cap.hook and "pass" or "warn", "Hook for aiming skills at sea targets: " .. yn(Cap.hook))
    end
    function generic.hitting(R)
        if X.stormStatus then R("info", X.stormStatus()) end
        if X.fastStatus then R("info", X.fastStatus()) end
        local tool = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Tool")
        R("info", "Held tool: " .. (tool and (tool.Name .. ", ToolTip " .. tostring(tool.ToolTip) .. ", " .. Config.HitKey.WeaponAttr .. " " .. tostring(tool:GetAttribute(Config.HitKey.WeaponAttr))) or "none"))
    end
    function generic.christmas(R)
        local hits = {}
        for _, c in ipairs(Workspace:GetChildren()) do
            local l = string.lower(c.Name)
            if string.find(l, "gift", 1, true) or string.find(l, "christmas", 1, true) or string.find(l, "chimney", 1, true) or string.find(l, "santa", 1, true) then
                hits[#hits + 1] = c.Name .. "(" .. #c:GetChildren() .. ")"
            end
        end
        R(#hits > 0 and "info" or "warn", "Christmas objects in workspace: " .. (#hits > 0 and table.concat(hits, ", ") or "none"))
        local santa = 0
        for _, n in ipairs(Res.NPCs() and Res.NPCs():GetChildren() or {}) do
            if string.find(string.lower(n.Name), "santa", 1, true) then santa = santa + 1 end
        end
        R("info", "NPCs named Santa: " .. santa)
    end

    local function liveCharacter()
        local hum = getHum()
        return hum and hum.Health > 0 and getHRP() ~= nil
    end
    local function runProbe(name, fn, opts)
        local R = makeReport()
        local res
        local th = task.spawn(function() res = table.pack(pcall(fn, R, opts)) end)
        local t0 = os.clock()
        while not res and os.clock() - t0 < TC.ProbeTimeout and not State.unloaded do task.wait(0.1) end
        R.closed = true
        if not res then
            pcall(task.cancel, th)
            count("fail", string.format("%s: no answer within %d s, stopped", name, TC.ProbeTimeout))
        elseif not res[1] then
            count("fail", name .. ": error: " .. tostring(res[2]))
        elseif res[2] == false then
            count("fail", name .. ": " .. tostring(res[3] or "the probe said it failed"))
        end
    end

    local function setStatus(text)
        T.step = text
        if UI.testLbl then UI.testLbl.Set("Test: " .. text) end
    end
    function X.runSelfTest(opts)
        if T.running then
            notify("Test", "A test is running (" .. T.step .. ").", "warn")
            return false
        end
        opts = { live = opts and opts.live == true, buy = opts and opts.live == true and opts.buy == true }
        T.running, T.lines, T.late = true, {}, 0
        T.counts = { pass = 0, fail = 0, warn = 0, info = 0 }
        T.runs = T.runs + 1
        local t0 = os.clock()
        local hrp0 = getHRP()
        local pos0 = hrp0 and hrp0.Position
        local deaths, active = 0, true
        local conns = {}
        local function watch(char)
            local h = char and char:FindFirstChildOfClass("Humanoid")
            if h then conns[#conns + 1] = h.Died:Connect(function() deaths = deaths + 1 end) end
        end
        watch(LocalPlayer.Character)
        conns[#conns + 1] = LocalPlayer.CharacterAdded:Connect(function(c)
            task.wait(0.5)
            if active then watch(c) end
        end)
        local ok, err = pcall(function()
            setStatus("header")
            local okH, errH = pcall(header, opts)
            if not okH then count("fail", "report header stopped: " .. tostring(errH)) end
            setStatus("resolver")
            local okR, errR = pcall(resolver, makeReport())
            if not okR then count("fail", "resolver section stopped: " .. tostring(errR)) end
            local names, seen = {}, {}
            for _, n in ipairs(TC.Order) do names[#names + 1] = n seen[n] = true end
            local extra = {}
            for n in pairs(X.selfTest) do if not seen[n] then extra[#extra + 1] = n end end
            table.sort(extra)
            for _, n in ipairs(extra) do names[#names + 1] = n end
            for i, name in ipairs(names) do
                local fn = X.selfTest[name]
                if type(fn) == "function" or generic[name] then
                    setStatus(string.format("%d/%d %s", i, #names, name))
                    addLine("== " .. name .. (type(fn) == "function" and "" or " (generic: this area has no probe of its own yet)") .. " ==")
                    runProbe(name, type(fn) == "function" and fn or generic[name], opts)
                    if opts.live and not liveCharacter() then
                        local w = os.clock()
                        while not liveCharacter() and os.clock() - w < TC.RespawnWait and not State.unloaded do task.wait(0.25) end
                        if not liveCharacter() then count("warn", "no live character " .. TC.RespawnWait .. " s after " .. name) end
                    end
                end
                if State.unloaded then return end
            end
        end)
        active = false
        for _, c in ipairs(conns) do c:Disconnect() end
        if not ok then count("fail", "test runner: " .. tostring(err)) end
        addLine("== checks of the run ==")
        local hrp1 = getHRP()
        if not opts.live then
            local moved = pos0 and hrp1 and (hrp1.Position - pos0).Magnitude
            count(moved and moved < 5 and "pass" or "warn", "quick test left you where you were" .. (moved and string.format(" (moved %.1f studs)", moved) or " (no character)"))
            count(deaths == 0 and "pass" or "fail", "quick test: deaths " .. deaths)
        else
            count("info", "full test: deaths " .. deaths)
        end
        if T.late > 0 then count("warn", T.late .. " line(s) came after their probe's time was up and were dropped") end
        local C = T.counts
        local summary = string.format("Summary: %d pass, %d fail, %d warn, %d info | %s test | %.1f s | Brandz Hub %s", C.pass, C.fail, C.warn, C.info,
            opts.live and "full" or "quick", os.clock() - t0, VERSION)
        addLine(summary)
        T.text = table.concat(T.lines, "\n")
        T.running = false
        setStatus(string.format("done, %d pass, %d fail, %d warn. Copy the report and send it.", C.pass, C.fail, C.warn))
        notify("Test", summary, C.fail > 0 and "warn" or "ok")
        return true
    end
    function X.testTapFull()
        if T.running then
            notify("Test", "A test is running (" .. T.step .. ").", "warn")
            return false
        end
        if os.clock() - T.armedT <= TC.ConfirmWindow then
            T.armedT = -1e9
            task.spawn(X.runSelfTest, { live = true, buy = State.testBuy })
            return true
        end
        T.armedT = os.clock()
        notify("Test", "Tap Run full test again within " .. TC.ConfirmWindow .. " s to start. It may move you, hit mobs and kill you once (Teleport and reset). "
            .. (State.testBuy and "Buying is ALLOWED (spends Beli)." or "Nothing is bought."), "warn")
        return false
    end
    -- what to send: the report, then the Console without the report's own lines
    function X.testBundle()
        local parts = { T.text ~= "" and T.text or "(no test run yet: tap Run quick test first)" }
        local cons = {}
        for _, l in ipairs(mirror) do
            if string.sub(l, 1, 6) ~= "[test]" then cons[#cons + 1] = l end
        end
        local first = math.max(1, #cons - TC.SendLines + 1)
        parts[#parts + 1] = string.format("---- Console, last %d lines ----", #cons - first + 1)
        parts[#parts + 1] = table.concat(cons, "\n", first, #cons)
        return table.concat(parts, "\n")
    end

    if win.U and win.U.meta then win.U.meta["Test"] = { "SYSTEM", "check", "Self test: one report to send" } end
    local tab = win.Tab("Test")
    tab.Section("Self test")
    UI.testLbl = tab.Label("Test: not run yet. Quick test reads only; full test may move you, hit and kill you once.")
    UI.testBuildLbl = tab.Label("Build: " .. X.build.text)
    tab.Button("Run quick test (safe, reads only)", function() task.spawn(X.runSelfTest, { live = false }) end)
    tab.Button("Run full test (tap twice)", function() X.testTapFull() end)
    tab.Toggle("Allow buying in the test (spends Beli)", State.testBuy, function(v) State.testBuy = v end, "Full test only: the Sea probe may buy a boat")
    tab.Section("Send the result")
    tab.Button("Copy report + last " .. TC.SendLines .. " Console lines (send this)", function()
        if copyText(X.testBundle()) then notify("Test", "Report and Console copied. Paste it in the chat.", "ok") else notify("Test", "No clipboard API: use Save test report to file.", "err") end
    end)
    tab.Button("Copy test report", function()
        if T.text == "" then notify("Test", "Run a test first.", "warn") return end
        if copyText(T.text) then notify("Test", "Report copied.", "ok") else notify("Test", "No clipboard API: use Save test report to file.", "err") end
    end)
    tab.Button("Save test report to file", function()
        if type(writefile) ~= "function" then notify("Test", "No file API in this executor.", "err") return end
        local okW, errW = pcall(writefile, TC.ReportFile, X.testBundle())
        if okW then notify("Test", "Saved as " .. TC.ReportFile .. " in the executor's workspace folder (report + Console).", "ok") else notify("Test", tostring(errW), "err") end
    end)
    tab.Section("Build")
    tab.Button("Check for a newer build", function()
        task.spawn(function()
            local st, text = X.buildCheck(false)
            notify("Build", text, st == "older" and "warn" or "ok")
        end)
    end)
    tab.Button("Copy the newest loadstring", function()
        if copyText(X.loaderLine()) then notify("Build", "Loadstring copied: " .. X.loaderLine(), "ok") else notify("Build", X.loaderLine(), "warn") end
    end)
end)()

local consoleTab = win.Tab("Console")
consoleTab.Section("Log")
UI.logCountLbl = consoleTab.Label("0 lines stored")
local logView = consoleTab.LogView()
consoleTab.Button("Clear log", function()
    Log.lines = {}
    Log.dirty = true
end)
consoleTab.Button("Copy log", function()
    if copyText(table.concat(Log.lines, "\n")) then notify("Console", "Log copied.", "ok") else notify("Console", "No clipboard API.", "err") end
end)
consoleTab.Dropdown("Show", { "All", "err", "cmd", "remote", "macro", "quest", "probe", "farm", "sea", "fruit", "learn", "info", "warn", "test" }, "All", function(v)
    State.logFilter = v
    Log.dirty = true
end)
consoleTab.Button("Save log to file", function()
    if not Cap.files then notify("Console", "No file API in this executor.", "err") return end
    local ok, err = pcall(function() writefile(Config.LogFile, table.concat(Log.lines, "\n")) end)
    if ok then notify("Console", "Saved to " .. Config.LogFile, "ok") else notify("Console", tostring(err), "err") end
end)
consoleTab.Button("Copy last 20 lines", function()
    local first = math.max(1, #Log.lines - 19)
    if copyText(table.concat(Log.lines, "\n", first, #Log.lines)) then notify("Console", "Copied.", "ok") else notify("Console", "No clipboard API.", "err") end
end)
consoleTab.Section("Display")
consoleTab.Slider("Lines shown", 20, 150, State.logLines, function(v)
    State.logLines = v
    Log.dirty = true
end, 5)
consoleTab.TextBox("Search log", "text to find", function(text)
    State.logSearch = string.lower(text)
    Log.dirty = true
end)
consoleTab.Toggle("Pause updates", false, function(v)
    State.logPause = v
    Log.dirty = true
end)
consoleTab.Toggle("Show timestamps", false, function(v) Log.showTime = v end, "Applies to new lines only")
consoleTab.Button("Copy errors only", function()
    local out = {}
    for _, line in ipairs(Log.lines) do
        if string.sub(line, 1, 5) == "[err]" then out[#out + 1] = line end
    end
    if #out == 0 then notify("Console", "No errors logged.", "ok") return end
    if copyText(table.concat(out, "\n")) then notify("Console", #out .. " error line(s) copied.", "ok") else notify("Console", "No clipboard API.", "err") end
end)
local function filteredLog()
    local f = State.logFilter
    local search = State.logSearch
    local picked = {}
    for i = #Log.lines, 1, -1 do
        local line = Log.lines[i]
        local kindOk = f == "All" or string.sub(line, 1, #f + 2) == "[" .. f .. "]"
        if kindOk and (search == "" or string.find(string.lower(line), search, 1, true)) then
            picked[#picked + 1] = line
            if #picked >= State.logLines then break end
        end
    end
    local ordered = {}
    for i = #picked, 1, -1 do ordered[#ordered + 1] = picked[i] end
    return table.concat(ordered, "\n")
end
consoleTab.Section("Tools")
consoleTab.TextBox("Add a note line", "type, then press enter", function(text, enter)
    if text ~= "" and enter then Log.add("note", text) end
end)
consoleTab.Button("Copy the filtered view", function()
    if copyText(filteredLog()) then notify("Console", "Copied.", "ok") else notify("Console", "No clipboard API.", "err") end
end)
consoleTab.Button("Clear error lines only", function()
    local keep = {}
    for _, line in ipairs(Log.lines) do
        if string.sub(line, 1, 5) ~= "[err]" then keep[#keep + 1] = line end
    end
    Log.lines = keep
    Log.dirty = true
end)
-- Status lines are refreshed only for the tab on screen (8.0 rebuilt every tab's text twice a second, also with the
-- menu hidden); switching tabs or opening the menu refreshes at once. The notices and alerts below always run.
function X.seen(lbl) return lbl ~= nil and win.Showing(lbl.tab) end
win.Finish()
function X.uiTick()
    if Log.dirty and not State.logPause and X.seen(logView) then
        Log.dirty = false
        logView.Set(filteredLog())
    end
    local level = Res.Level()
    local sea = Config.Places[game.PlaceId] or "Unknown place"
    local lv = "Lv " .. (level and string.format("%.0f", level) or "?")
    win.SetStatus(sea .. "  •  " .. lv, lv)
    win.RefreshBadges(farmActive())
    if not X.startLevel then X.startLevel = level end
    if not X.startBeli then X.startBeli = numberValue(LocalPlayer:FindFirstChild("Data"), "Beli") end
    if X.seen(planLbl) then planLbl.Set(QuestDB.describe(level)) end

    if State.levelNotify and level then
        -- one pop-up per 2 minutes at most: low levels go up every few seconds while farming (6.0 showed each one)
        local now = os.clock()
        if X.lastLevel and level > X.lastLevel then
            X.levelFrom = X.levelFrom or X.lastLevel
            if now - (X.levelToastT or -1e9) > 120 then
                local gained = level - X.levelFrom
                notify("Level up", "You reached level " .. string.format("%.0f", level) .. (gained > 1 and string.format(" (+%.0f)", gained) or ""), "ok")
                X.alert("level", "reached level " .. string.format("%.0f", level))
                X.levelToastT, X.levelFrom = now, nil
            else
                Log.add("ok", "Level up: level " .. string.format("%.0f", level))
            end
        end
        X.lastLevel = level
    end

    if X.seen(UI.farmStatLbl) then
        if Loops.farm and Farm.startedAt then
            local el = os.clock() - Farm.startedAt
            local perHour = el > 5 and Farm.kills / el * 3600 or 0
            UI.farmStatLbl.Set(string.format("%s\nKills %d | %dm %02ds | %.0f/h", Farm.status or "Starting", Farm.kills, math.floor(el / 60), math.floor(el % 60), perHour))
        else
            UI.farmStatLbl.Set("Farm idle")
        end
    end

    if X.seen(UI.fruitCountLbl) and os.clock() - (X.lastFruitCount or 0) > 3 then
        X.lastFruitCount = os.clock()
        UI.fruitCountLbl.Set("Fruits in server: " .. #scanFruits())
    end

    if X.seen(UI.statsLbl) then
        local data = LocalPlayer:FindFirstChild("Data")
        local function v(n)
            local x = numberValue(data, n)
            return x and string.format("%.0f", x) or "?"
        end
        UI.statsLbl.Set("Lv " .. v("Level") .. " | Points " .. v("Points") .. " | Beli " .. v("Beli") .. " | Frag " .. v("Fragments"))
    end

    if X.seen(UI.boatLbl) then
        local hum = getHum()
        local seat = hum and hum.SeatPart
        if seat and (seat:IsA("VehicleSeat") or seat:IsA("Seat")) then
            local look = seat.CFrame.LookVector
            local heading = (math.deg(math.atan2(look.X, -look.Z)) + 360) % 360
            local root = seat.AssemblyRootPart or seat
            UI.boatLbl.Set(string.format("Heading %.0f | %.0f st/s | x %.0f z %.0f", heading, root.AssemblyLinearVelocity.Magnitude, seat.Position.X, seat.Position.Z))
        else
            UI.boatLbl.Set("Not seated on a boat")
        end
    end

    if UI.hud then UI.hud.Visible = State.hud == true and not win.U.covers(34, 58) end
    if UI.hud and UI.hud.Visible then
        local ping = X.pingMs()
        UI.hud.Text = string.format("FPS %.0f  •  Ping %s ms  •  %s", X.fps, ping and string.format("%.0f", ping) or "?", Platform.name)
    end

    if X.infoUpdate and win.Showing("Info") then X.infoUpdate() end

    if X.seen(UI.fastLbl) then UI.fastLbl.Set(X.fastStatus()) end
    if X.seen(UI.stormLbl) then UI.stormLbl.Set(X.stormStatus()) end
    if X.seen(UI.freezeLbl) then UI.freezeLbl.Set(X.freezeStatus()) end
    if X.seen(UI.boatFlyLbl) then UI.boatFlyLbl.Set(X.boatFlyStatus()) end
    if X.seen(UI.seaLbl) then UI.seaLbl.Set(X.seaStatus()) end
    if X.seen(UI.tprLbl) then UI.tprLbl.Set("Teleport and reset: " .. tostring(X.tpr.last or "not used yet") .. (X.tpr.good and (" | works: " .. X.tpr.good) or "")) end
    -- [labels: teleport]
    if X.seen(UI.waterLbl) then UI.waterLbl.Set(X.mv.status()) end
    if X.seen(UI.portalLbl) then UI.portalLbl.Set(X.portal.status()) end

    -- [labels: sea]

    -- [labels: hitting and farm]

    -- [labels: christmas]
    if X.seen(UI.xmasPrioLbl) and X.xmasPriority then UI.xmasPrioLbl.Set(X.xmasPriority.text()) end

    -- [labels: self test]

    -- [labels: compatibility]

    -- [labels: pvp and raid]
    if X.seen(UI.silentLbl) then UI.silentLbl.Set(X.silentStatus()) end

    if X.seen(UI.farmTargetLbl) then
        local ft = Farm.target
        if ft and enemyOk(ft) then
            local fh = ft:FindFirstChildOfClass("Humanoid")
            UI.farmTargetLbl.Set(string.format("Target: %s | HP %.0f/%.0f", ft.Name, fh.Health, fh.MaxHealth))
        else
            UI.farmTargetLbl.Set("Target: none")
        end
    end
    if UI.flyUp then
        local show = State.fly and Platform.mobile
        UI.flyUp.Visible = show
        UI.flyDown.Visible = show
    end
    if State.statMilestone > 0 and level then
        local m = math.floor(level / State.statMilestone)
        if X.lastMilestone and m > X.lastMilestone then notify("Milestone", "Level " .. string.format("%.0f", level) .. " reached.", "ok") end
        X.lastMilestone = m
    end
    do
        local tgt = X.pvp.target
        if tgt then X.watchT = tgt end
        if X.watchT then
            local wh = X.watchT:FindFirstChildOfClass("Humanoid")
            if wh and wh.Health <= 0 then
                if State.pvpKillNotify then notify("PvP", X.watchT.Name .. " is down.", "ok") end
                X.watchT = nil
            end
        end
    end
    if X.seen(UI.raidStatLbl) then
        UI.raidStatLbl.Set(string.format("Raids finished: %d | last took %s", X.raidsDone or 0, X.lastRaidDur and string.format("%.0f s", X.lastRaidDur) or "n/a"))
    end
    if X.seen(UI.logCountLbl) then UI.logCountLbl.Set(#Log.lines .. " lines stored") end
    do
        local dh = getHum()
        local dead = dh ~= nil and dh.Health <= 0
        if dead and not X.wasDead then X.alert("death", "died") end
        X.wasDead = dead
    end
    if X.seen(UI.bossLbl) and os.clock() - (X.bossLabelT or 0) > 2 then
        X.bossLabelT = os.clock()
        local list = X.bossList()
        if #list > 0 then
            UI.bossLbl.Set(string.format("Bosses alive: %d | strongest %s (%.0f HP)", #list, list[1].name, list[1].maxhp))
        else
            UI.bossLbl.Set("Bosses alive: none above the HP limit")
        end
    end
    if X.seen(UI.serverLbl) then
        local age = Workspace.DistributedGameTime
        UI.serverLbl.Set(string.format("Players %d/%d | server age %dh %02dm | %s", #Players:GetPlayers(), Players.MaxPlayers,
            math.floor(age / 3600), math.floor(age % 3600 / 60), string.sub(game.JobId, 1, 8)))
    end
    if UI.isleLbl and X.seen(UI.isleLbl[Config.SpecialIslands[1].key]) and os.clock() - (X.isleLabelT or 0) > 2 then
        X.isleLabelT = os.clock()
        local me = getHRP()
        local sea3 = Config.Places[game.PlaceId] == "Sea 3"
        for _, def in ipairs(Config.SpecialIslands) do
            local f = X.findSpecial(def)
            if f then
                UI.isleLbl[def.key].Set(string.format("%s: FOUND, %.0f st away (%.0f, %.0f, %.0f)", def.title,
                    me and (f.pos - me.Position).Magnitude or 0, f.pos.X, f.pos.Y, f.pos.Z))
            else
                UI.isleLbl[def.key].Set(def.title .. ": not spawned" .. (sea3 and "" or " (you are not in Sea 3)"))
            end
        end
    end
    if X.seen(UI.raidLbl) then UI.raidLbl.Set(X.raidStatus()) end

    if X.seen(UI.spotDistLbl) then
        local sp = spotDD.Get() and findSpot(spotDD.Get())
        local hrp = getHRP()
        if sp and hrp then
            UI.spotDistLbl.Set(string.format("Distance to %s: %.0f st", sp.name, (sp.pos - hrp.Position).Magnitude))
        else
            UI.spotDistLbl.Set("Distance to selected spot: -")
        end
    end
    if X.seen(UI.seaTargetLbl) then
        local t = nearestSeaTarget()
        local hrp = getHRP()
        if t and hrp then
            UI.seaTargetLbl.Set(string.format("Nearest sea target: %s (%.0f st)", t.inst.Name, (t.part.Position - hrp.Position).Magnitude))
        else
            UI.seaTargetLbl.Set("Nearest sea target: none")
        end
    end
    if X.seen(UI.worldLbl) and os.clock() - (X.lastWorldCount or 0) > 3 then
        X.lastWorldCount = os.clock()
        UI.worldLbl.Set(string.format("Islands %d | NPCs %d | Chests %d", #listIslands(), #listNPCs(), #scanChests()))
    end
    if State.statNotify then
        local pts = Res.Points()
        if pts and pts > 0 and (not X.lastPts or pts > X.lastPts) then
            notify("Stats", string.format("%.0f unspent point(s).", pts))
        end
        X.lastPts = pts
    end

    if X.seen(UI.attackLbl) then
        if State.lastAttackAt then
            UI.attackLbl.Set(string.format("Last attack %.1fs ago | %s | hit speed %s", os.clock() - State.lastAttackAt, tostring(State.lastAttackTool), tostring(State.hitSpeed)))
        else
            UI.attackLbl.Set("No attack sent yet")
        end
    end

    if X.seen(UI.pvpLbl) then
        local pvp = X.pvp
        local hrp = getHRP()
        if pvp.target and pvp.part and hrp then
            local h = pvp.target:FindFirstChildOfClass("Humanoid")
            UI.pvpLbl.Set(string.format("Target: %s | HP %.0f | %.0f st", pvp.target.Name, h and h.Health or 0, (pvp.part.Position - hrp.Position).Magnitude))
        else
            UI.pvpLbl.Set("No target")
        end
    end
end
startLoop("ui", 0.5, X.uiTick)
win.onTab = function()
    X.lastFruitCount, X.bossLabelT, X.isleLabelT, X.lastWorldCount = nil, nil, nil, nil
    if State.unloaded then return end
    local ok, err = pcall(X.uiTick)
    if not ok then Log.add("err", "ui: " .. tostring(err)) end
end

-- ============================================================================
-- Unload and init
-- ============================================================================
local function unload()
    if State.unloaded then return end
    State.unloaded = true
    HookState.enabled = false
    HookState.sink = nil
    HookState.aim, HookState.aimArgs = nil, nil
    for k in pairs(Loops) do Loops[k] = nil end
    State.goal = nil
    State.fly, State.noclip = false, false
    stopFly()
    local hum = getHum()
    if hum and State.wsOn then hum.WalkSpeed = (Orig.wsHum == hum and Orig.ws) or 16 end
    if hum and State.jpOn and Orig.jp then hum.JumpPower = Orig.jp end
    local cam = Workspace.CurrentCamera
    if cam and State.fovOn and Orig.fov then cam.FieldOfView = Orig.fov end
    setFullbright(false)
    State.learnQuests = false
    Macro.recording = false
    Macro.playing = nil
    setLowGfx(false)
    pcall(function() RunService:Set3dRenderingEnabled(true) end)
    clearPlayerESP()
    clearFruitESP()
    State.aura, State.autoDrive, State.seaAuto, State.seaBeast, State.boatBoost = false, false, false, false, false
    State.boatNoclip, State.driveNoclip = false, false
    restoreSeats()
    restoreBoatCollision()
    State.aimLock, State.silentAim, State.orbit = false, false, false
    State.autoRaid, State.raidMode, State.fastAttack, State.isleHunt, State.bossHunt = false, false, false, false, false
    HookState.silent = false
    HookState.silentPart, HookState.silentPos, HookState.pvpArgs = nil, nil, nil
    pcall(X.assistRelease)
    State.lsdESP, State.lsdNotify, State.baristaESP, State.berryESP = false, false, false, false
    X.finderTick()
    X.setStorm(false)
    X.setFreezeMobs(false)
    X.setBoatFly(false)
    X.cleanup()
    clearSeaESP()
    clearMobESP()
    clearChestESP()
    maid:Clean()
    GENV.BFHub = nil
end
-- self test: once per load, is this the newest published build? Quiet when it is.
task.spawn(function()
    task.wait(6)
    if not State.unloaded and X.buildCheck then pcall(X.buildCheck, true) end
end)
GENV.BFHub = { Unload = unload, Version = VERSION }

Spots.onChange = function(selected)
    spotDD.SetOptions(spotNames())
    if UI.driveSpotDD then UI.driveSpotDD.SetOptions(spotNames()) end
    if selected then spotDD.Set(selected, true) end
end
loadSpots()
spotDD.SetOptions(spotNames())
if UI.driveSpotDD then UI.driveSpotDD.SetOptions(spotNames()) end
QuestDB.loadGivers()
Macro.loadFile()
macroDD.SetOptions(Macro.names())
Log.add("info", "Quest database: " .. QuestDB.count() .. " entries (" .. QuestDB.source .. "), manual overrides: " .. #Farm.valid)
if QuestDB.count() == 0 then
    Log.add("warn", "No quest data readable: auto farm by level will refuse to start. Run Misc > Resolver status.")
end

-- the loading screen's system check: every line is a live probe of this executor and this server
function X.bootChecks()
    local caps = { "hook", "checkcaller", "gethui", "files", "images", "hiddenprop", "touch", "clipboard", "http", "queue" }
    return {
        { "Device", "Reading the device", function() return "ok", Platform.name end },
        { "Executor", "Asking the executor", function()
            if Platform.executor == "unknown executor" then return "warn", "unknown" end
            return "ok", Platform.executor
        end },
        { "Executor features", "Testing executor features", function()
            local miss = {}
            for _, k in ipairs(caps) do
                if not Cap[k] then miss[#miss + 1] = k end
            end
            if #miss == 0 then return "ok", #caps .. " of " .. #caps end
            Log.add("warn", "Executor features missing: " .. table.concat(miss, ", ") .. ". Switches that need them say so and stay off.")
            return "warn", (#caps - #miss) .. " of " .. #caps
        end },
        { "Game", "Identifying the game", function()
            local sea = Config.Places[game.PlaceId]
            if sea then return "ok", "Blox Fruits, " .. sea end
            Log.add("warn", "Place " .. tostring(game.PlaceId) .. " is not in Config.Places: sea-specific lists may not match this server.")
            return "warn", "unknown place"
        end },
        { "Game paths", "Probing game paths", function()
            local probes = {
                { "workspace.Enemies", Res.Enemies }, { "Remotes.CommF_", Res.CommF }, { "workspace.Map", Res.Map }, { "workspace.NPCs", Res.NPCs },
                { "_WorldOrigin.EnemySpawns", Res.EnemySpawns }, { "Player.Data", function() return LocalPlayer:FindFirstChild("Data") end },
            }
            local miss = {}
            for _, p in ipairs(probes) do
                local ok, v = pcall(p[2])
                if not ok or v == nil then miss[#miss + 1] = p[1] end
            end
            local found = #probes - #miss
            -- 9.2h: the quest window is not a required path. Without PlayerGui.Main.Quest the farm finds the window by its
            -- text once a quest is open, and until then asks for the quest again after the kills it needs: never blocked.
            local okQ, where = pcall(QuestDB.windowNote)
            if not (okQ and where) then
                local okP, seen = pcall(QuestDB.probeGui)
                Log.add("info", "Quest window: not at PlayerGui.Main.Quest on this build. Auto farm by level reads the window by its text "
                    .. "(mob name + 0/5) once a quest is open, and asks again after the kills until then; farming is not blocked. "
                    .. "Objects named *quest* in PlayerGui: " .. ((okP and #seen > 0) and table.concat(seen, "; ") or "none"))
            end
            if #miss == 0 then return "ok", found .. " of " .. #probes .. " found" end
            Log.add("warn", "Game paths not found: " .. table.concat(miss, ", ") .. ". Misc > Resolver status shows every probe.")
            return Res.CommF() and "warn" or "err", found .. " of " .. #probes .. " found"
        end },
        { "Quest database", "Reading the quest database", function()
            local count = QuestDB.count()
            if count > 0 then return "ok", count .. " quests" end
            return "warn", "empty"
        end },
        { "Your data", "Reading your data", function()
            local lv = Res.Level()
            if lv then return "ok", "Level " .. math.floor(lv) end
            return "warn", "not readable"
        end },
        { "Interface", "Building the interface", function()
            local st = win.Stats()
            Log.add("info", string.format("Interface built in %.2f s", st.seconds))
            return "ok", st.tabs .. " tabs, " .. st.controls .. " controls"
        end },
    }
end

task.spawn(function()
    local done, report = win.RunSplash(1.4, X.bootChecks())
    if not done or State.unloaded then return end
    win.SetVisible(true)
    notify("Brandz Hub " .. VERSION, "Loaded on " .. Platform.name .. ". " .. (Platform.mobile and "Tap the BZ ball to minimize/restore. The magnifier searches every control." or "Tap the BZ ball or press RightShift to minimize/restore; End for panic stop. The magnifier searches every control."), "ok")
    if report and report.warn + report.err > 0 then
        notify("System check", table.concat(report.notes, "; ") .. ". Details in Console.", report.err > 0 and "err" or "warn")
    end
    X.loadSettings(true)
end)
