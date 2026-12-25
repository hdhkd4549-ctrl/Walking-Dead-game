WORLD.cfg.team = TEAM or "Marines"
WORLD.build("teams")
MOCK.loadHub()
MOCK.step(5)
-- speed list in the Misc tab
local opts = {}
for _, d in ipairs(HWin.gui:GetDescendants()) do
    if d:IsA("TextLabel") and string.sub(d.Text, 1, 7) == "Speed: " then
        local row = d.Parent
        local list = row:FindFirstChildOfClass("ScrollingFrame")
        local items = {}
        for _, b in ipairs(list and list:GetChildren() or {}) do if b:IsA("TextButton") then items[#items + 1] = b end end
        table.sort(items, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
        for _, b in ipairs(items) do opts[#opts + 1] = b.Text end
    end
end
check("speed list is 250, 275, 320, 325, 350, 375", table.concat(opts, ",") == "250,275,320,325,350,375", table.concat(opts, ","))
local sp = MOCK.reg("Misc/Speed")
sp.Set(320)
MOCK.step(1)
check("speed 320 sets travel and walk speed", HState.speed == 320 and HState.ws == 320, HState.speed .. "/" .. HState.ws)
sp.Set(350)
-- team quests
MOCK.set("Farm/Auto farm by level", true)
MOCK.step(90)
local want = WORLD.cfg.team == "Marines" and "Trainee" or "Bandit"
check("team: starter quest of my team (" .. WORLD.cfg.team .. ")", WORLD.killsBy[want] and WORLD.killsBy[want] >= 5 and (WORLD.questsDone >= 1), tostring(WORLD.killsBy[want]))
MOCK.report("check_speed_codes_team")
