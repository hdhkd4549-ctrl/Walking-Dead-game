-- One Click at level 800 in Sea 1 when the travel does not happen: say it once and farm here
local cfg = WORLD.cfg
cfg.level = 800
cfg.place = 2753915549
WORLD.build("real")
MOCK.loadHub()
MOCK.step(5)
local toasts = {}
local orig = HWin.Notify
HWin.Notify = function(title, text, kind) toasts[#toasts + 1] = title .. ": " .. text return orig(title, text, kind) end
MOCK.press("One Click/AUTO FARM TO MAX")
MOCK.step(90)
local refused = 0
for _, t in ipairs(toasts) do if string.find(t, "did not open", 1, true) then refused = refused + 1 end end
check("sea refused: told once", refused == 1, refused)
check("sea refused: farming here instead", WORLD.kills >= 10, WORLD.kills)
check("sea refused: travel asked only once", (WORLD.travelCalls or 1) == 1, tostring(WORLD.travelCalls))
MOCK.report("new_sea_refused")
