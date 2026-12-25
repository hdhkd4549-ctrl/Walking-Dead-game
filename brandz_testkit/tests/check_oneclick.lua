-- AUTO FARM TO MAX from level 1 in a world with quests and a guide
WORLD.build("real")
MOCK.loadHub()
MOCK.step(5)
local toasts = {}
local orig = HWin.Notify
HWin.Notify = function(title, text, kind) toasts[#toasts + 1] = title .. ": " .. text return orig(title, text, kind) end
MOCK.press("One Click/AUTO FARM TO MAX")
MOCK.step(300)
for _, t in ipairs(toasts) do print("  toast: " .. t) end
check("one click: no message spam (at most 12 pop-ups in 5 minutes)", #toasts <= 12, #toasts)
check("one click: quests are taken and finished", WORLD.questsDone >= 15, WORLD.questsDone)
check("one click: level goes up", WORLD.data.Level.Value >= 60, WORLD.data.Level.Value)
check("one click: stat points are spent", WORLD.data.Points.Value <= 60, WORLD.data.Points.Value)
check("one click: haki is used", WORLD.char and WORLD.char:FindFirstChild("HasBuso") ~= nil)
check("one click: weapon equipped", WORLD.char and WORLD.char:FindFirstChildOfClass("Tool") ~= nil)
check("one click: 2x XP codes one at a time", WORLD.codes and #WORLD.codes == 1, WORLD.codes and #WORLD.codes)
check("one click: no fake taps", MOCK.taps == 0)
check("one click: no thread errors", #MOCK.errors == 0)
metric("oneclick_quests", WORLD.questsDone)
-- death: continues by itself
WORLD.hum.Health = 0
MOCK.step(20)
local q0 = WORLD.questsDone
MOCK.step(60)
check("one click: continues after death", WORLD.questsDone > q0, WORLD.questsDone - q0)
MOCK.report("check_oneclick")
