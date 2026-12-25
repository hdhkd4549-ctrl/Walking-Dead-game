WORLD.build("plain")
MOCK.loadHub()
MOCK.step(4)
for _, e in ipairs(HWin.Registry) do print(e.kind, e.key) end
local b = {} for k in pairs(HBtn) do b[#b+1] = k end table.sort(b)
for _, k in ipairs(b) do print("button", k) end
