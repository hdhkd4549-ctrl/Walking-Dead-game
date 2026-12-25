-- Reference for comparison, not the hub: the three hitting loops of the public script "vihieufarm" (github hieuhieu989/hieuhieu,
-- read Dec 2026), rewritten line by line for the fake server. Only change: require() of the game's own Net/CombatUtil modules
-- does not exist here, so the remotes are taken from Modules.Net directly (their Part 2 does the same). The character is kept
-- STAND studs above the nearest mob every frame, like an auto farm. Same SC switches as sc_farm.
local sc = SC or "easy"
local cfg = WORLD.cfg
if sc == "token" then cfg.mode = "token" end
if sc == "close" then cfg.sreach = 6 end
if sc == "slow" then cfg.slowLimit = 9 end
if sc == "hiccup" then cfg.hiccup = true end
if sc == "shield" then cfg.shield = 14 end
if sc == "only_m1" then cfg.mode = "only_m1" cfg.hitDmg = 6 end
if sc == "key" then cfg.mode = "key" cfg.hitDmg = 6 end
if sc == "click" then cfg.mode = "only_m1" cfg.hitDmg = 6 cfg.clickTool = true end
WORLD.build("plain")
local STANDH = STAND or 10
local Players, RS = game:GetService("Players"), game:GetService("ReplicatedStorage")
local Player = Players.LocalPlayer
local Net = RS.Modules.Net
local RegisterAttack, RegisterHit = Net:FindFirstChild("RE/RegisterAttack"), Net:FindFirstChild("RE/RegisterHit")
local function equip()
    local char = Player.Character
    if not char or char:FindFirstChildOfClass("Tool") then return end
    local t = WORLD.backpack:FindFirstChildOfClass("Tool")
    if t then t:SetAttribute("WeaponType", "Melee") t.Parent = char end
end
local function IsAlive(c) return c and c:FindFirstChild("Humanoid") and c.Humanoid.Health > 0 end
-- the farm part: stand above the nearest mob
task.spawn(function()
    while true do
        task.wait()
        equip()
        local char = Player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if root then
            local best, bd
            for _, m in ipairs(workspace.Enemies:GetChildren()) do
                local r = m:FindFirstChild("HumanoidRootPart")
                if r and IsAlive(m) then
                    local d = (r.Position - root.Position).Magnitude
                    if not bd or d < bd then best, bd = r, d end
                end
            end
            if best then root.CFrame = CFrame.new(best.Position + Vector3.new(0, STANDH, 0)) end
        end
    end
end)
-- Part 1 (rz_FastAttack)
task.spawn(function()
    while task.wait(0) do
        local Others, BasePart = {}, nil
        for _, folder in ipairs({ workspace.Enemies, workspace.Characters }) do
            for _, Enemy in ipairs(folder:GetChildren()) do
                local Head = Enemy:FindFirstChild("Head")
                if Head and IsAlive(Enemy) and Player:DistanceFromCharacter(Head.Position) < 1e300 and Enemy ~= Player.Character then
                    table.insert(Others, { Enemy, Head })
                    BasePart = Head
                end
            end
        end
        local character = Player.Character
        local tool = IsAlive(character) and character:FindFirstChildOfClass("Tool")
        if tool and tool.ToolTip ~= "Gun" then
            if tool:FindFirstChild("LeftClickRemote") then
                for _, e in ipairs(Others) do
                    local dir = (e[1].HumanoidRootPart.Position - character:GetPivot().Position).Unit
                    pcall(function() tool.LeftClickRemote:FireServer(dir, 1) end)
                end
            elseif BasePart and #Others > 0 then
                RegisterAttack:FireServer(0)
                RegisterHit:FireServer(BasePart, Others)
            end
        end
    end
end)
-- Part 2 (keyed)
local remote, idremote
for _, name in ipairs({ "Util", "Common", "Remotes", "Assets", "FX" }) do
    local v = RS:FindFirstChild(name)
    for _, n in ipairs(v and v:GetChildren() or {}) do
        if n:IsA("RemoteEvent") and n:GetAttribute("Id") then remote, idremote = n, n:GetAttribute("Id") end
    end
end
task.spawn(function()
    while task.wait(1e-95) do
        local char = Player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local parts = {}
        for _, x in ipairs({ workspace.Enemies, workspace.Characters }) do
            for _, v in ipairs(x:GetChildren()) do
                local hrp, hum = v:FindFirstChild("HumanoidRootPart"), v:FindFirstChild("Humanoid")
                if v ~= char and hrp and hum and hum.Health > 0 and root and (hrp.Position - root.Position).Magnitude <= 60 then
                    for _, p in ipairs(v:GetChildren()) do if p:IsA("BasePart") then parts[#parts + 1] = { v, p } end end
                end
            end
        end
        local tool = char and char:FindFirstChildOfClass("Tool")
        if #parts > 0 and tool and tool:GetAttribute("WeaponType") == "Melee" then
            pcall(function()
                RegisterAttack:FireServer()
                local head = parts[1][1]:FindFirstChild("Head")
                if not head then return end
                RegisterHit:FireServer(head, parts, {}, tostring(Player.UserId):sub(2, 4) .. tostring(coroutine.running()):sub(11, 15))
                if remote then
                    local key = math.floor(workspace:GetServerTimeNow() / 10 % 10) + 1
                    remote:FireServer(string.gsub("RE/RegisterHit", ".", function(c) return string.char(bit32.bxor(string.byte(c), key)) end),
                        bit32.bxor(idremote + 909090, Net.seed:InvokeServer() * 2), head, parts)
                end
            end)
        end
    end
end)
-- Part 3 (one call per mob)
task.spawn(function()
    while task.wait() do
        pcall(function()
            local char = Player.Character
            if char and char:FindFirstChild("Humanoid") and char.Humanoid.Health > 0 then
                local root = char.HumanoidRootPart
                local mobs = {}
                for _, mob in ipairs(workspace.Enemies:GetChildren()) do
                    local h, hum = mob:FindFirstChild("HumanoidRootPart"), mob:FindFirstChild("Humanoid")
                    if h and hum and hum.Health > 0 and (h.Position - root.Position).Magnitude <= 60 then mobs[#mobs + 1] = mob end
                end
                if #mobs > 0 then
                    RegisterAttack:FireServer()
                    for _, target in ipairs(mobs) do
                        local tool = char:FindFirstChildOfClass("Tool")
                        if tool then
                            local hrp = target:FindFirstChild("HumanoidRootPart")
                            RegisterHit:FireServer(hrp, { { target, hrp } }, nil, nil, tostring(Player.UserId):sub(2, 4) .. tostring(math.random(10000, 99999)))
                        end
                    end
                end
            end
        end)
    end
end)
local T = DURATION or 300
MOCK.step(T)
metric("kills", WORLD.kills)
metric("deaths", WORLD.deaths)
metric("dmg_per_s", string.format("%.1f", WORLD.dmg / T))
print(string.format("calls: hit %s attack %s key %s/%s click %s", tostring(WORLD.hitCalls), tostring(WORLD.attackCalls), tostring(WORLD.keyGood), tostring(WORLD.keyCalls), tostring(WORLD.clickCalls)))
MOCK.report("ref_vihieufarm " .. sc)
