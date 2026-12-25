-- 8.0: when nothing ever lands (every enemy immune here), "Hits are not landing yet" is shown once, not every pass
WORLD.cfg.shield = 1e9
WORLD.build("plain")
MOCK.loadHub()
local toasts = {}
local orig = HWin.Notify
HWin.Notify = function(title, text, kind) toasts[#toasts + 1] = title .. ": " .. text return orig(title, text, kind) end
MOCK.step(4)
MOCK.reg("Farm/Mob").Set("Bandit")
MOCK.set("Farm/Auto farm selected mob", true)
MOCK.step(120)
local n = 0
for _, t in ipairs(toasts) do if string.find(t, "Hits are not landing yet", 1, true) then n = n + 1 end end
check("nothing lands: the notice is shown", n >= 1, n)
check("nothing lands: shown once in 2 minutes", n == 1, n)
MOCK.report("new_no_hits")
