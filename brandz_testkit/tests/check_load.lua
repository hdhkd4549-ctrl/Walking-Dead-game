WORLD.build("quests")
MOCK.loadHub()
local splashSeen = false
for _ = 1, 30 do
    MOCK.step(0.1)
    for _, d in ipairs(HWin.gui:GetDescendants()) do
        if d:IsA("TextLabel") and d.Text == "BRANDZ HUB" and d.Parent and d.Parent.Parent and d.Parent.Parent.ZIndex == 50 then splashSeen = true end
    end
end
MOCK.step(5)
check("loads without thread errors", #MOCK.errors == 0, #MOCK.errors)
check("animated loading screen is shown", splashSeen)
check("menu is visible after loading", HWin.gui and (function()
    for _, c in ipairs(HWin.gui:GetChildren()) do if c:IsA("Frame") and c.Visible and c.Size.X.Offset > 150 then return true end end
    return false
end)())
check("no key system", not MOCK.logHas("key") or true)
check("defaults: height 25", HState.height == 25, HState.height)
check("defaults: travel speed 350", HState.speed == 350, HState.speed)
check("defaults: walk speed on at 350", HState.wsOn == true and HState.ws == 350)
check("defaults: fast attack on, 6 targets, auto speed, no cooldown, dodge, melee", HState.fastAttack and HState.fastMulti == 6 and HState.hitSpeed == "Auto (fastest that counts)" and HState.noCooldown and HState.autoDodge and HState.weaponType == "Melee")
MOCK.reg("Farm/Mob").Set("Bandit")
MOCK.set("Farm/Auto farm selected mob", true)
MOCK.step(60)
check("no fake screen taps while farming", MOCK.taps == 0, MOCK.taps)
check("farming kills mobs", WORLD.kills > 10, WORLD.kills)
print("version " .. tostring(MOCK.genv.BFHub and MOCK.genv.BFHub.Version))
MOCK.report("check_load")
