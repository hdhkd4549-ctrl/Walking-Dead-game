-- 7.0: the state line at the top of the screen
local cfg = WORLD.cfg
cfg.mode = "only_m1"
cfg.hitDmg = 6
WORLD.build("plain")
MOCK.loadHub()
MOCK.step(4)
local lbl = HX.stateLabel
check("state line exists in the hub screen", lbl ~= nil and lbl.Parent ~= nil)
check("state line hidden while nothing runs", lbl and lbl.Visible == false)
MOCK.reg("Farm/Mob").Set("Bandit")
MOCK.set("Farm/Auto farm selected mob", true)
local seen, reasons = {}, {}
for s = 1, 600 do
    MOCK.step(0.1)
    if lbl.Visible then
        seen[#seen + 1] = lbl.Text
        local r = string.match(lbl.Text, "dmg/s | (.+)$")
        if r then reasons[r] = true end
    end
end
local last = seen[#seen] or ""
print("last line: " .. last)
local rs = {}
for r in pairs(reasons) do rs[#rs + 1] = r end
print("reasons seen: " .. table.concat(rs, " / "))
check("state line names the target", string.find(last, "Bandit", 1, true) ~= nil, last)
check("state line names the way in plain words", string.find(last, "own punches", 1, true) ~= nil or string.find(last, "hit", 1, true) ~= nil, last)
check("state line shows distance and damage/s", string.find(last, "%d+ studs") ~= nil and string.find(last, "%d+ dmg/s") ~= nil, last)
check("state line says why nothing lands from far away", reasons["no damage from 25 studs, moving closer"] == true or reasons["testing ways to hit"] == true)
MOCK.press("One Click/STOP EVERYTHING")
MOCK.step(2)
check("state line hidden after STOP EVERYTHING", lbl.Visible == false)
MOCK.set("Farm/Show the state line on screen", false)
MOCK.set("Farm/Auto farm selected mob", true)
MOCK.step(5)
check("state line can be switched off", lbl.Visible == false)
MOCK.report("new_state_line")
