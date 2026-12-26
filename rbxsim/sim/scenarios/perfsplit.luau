-- splits real time between the simulator's GUI layout and everything else, per state
local Sim, phase = ...
local opt = Sim.options
if phase == "setup" then Sim.world.cfg.level = tonumber(opt.level or "60") return end
local fmt = string.format
local src = __host.readfile(opt.hub or "../BrandzHub9.lua")
local patched = string.gsub(src, "\nGENV%.BFHub = {", "\nGENV.__BZ_TEST = { win = win }\nGENV.BFHub = {", 1)
Sim.execute(patched, "@hub.lua")
local hub = Sim.genv.__BZ_TEST
Sim.run(5)
local lay, layN = 0, 0
local rl = Sim.recomputeLayout
Sim.recomputeLayout = function(...)
    local t = __host.clock()
    rl(...)
    lay += __host.clock() - t
    layN += 1
end
local function reg(key)
    for _, e in ipairs(hub.win.Registry) do if e.key == key then return e.obj end end
end
for _, st in ipairs({ "idle", "Farm/Auto farm by level=true" }) do
    if st ~= "idle" then
        local k, v = string.match(st, "^(.-)=(.*)$")
        reg(k).Set(v == "true")
    end
    Sim.run(3)
    lay, layN = 0, 0
    local t0 = __host.clock()
    Sim.run(20)
    local total = __host.clock() - t0
    -- win.U and win.CurrentTab exist in the 9.0 interface only
    local shown = hub.win.U and hub.win.U.main and hub.win.U.main.Visible
    local tab = hub.win.CurrentTab and hub.win.CurrentTab()
    print(fmt("[%s] real %.2fs: layout %.2fs (%d recomputes), rest %.2fs; window visible=%s tab=%s", st, total, lay, layN, total - lay,
        tostring(shown), tostring(tab)))
end
