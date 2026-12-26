local Sim, phase = ...
if phase == "setup" then
    Sim.world.cfg.level = tonumber(Sim.options.level or "120")
    return
end
Sim.loadModule("report.luau", Sim)
local path = Sim.options.hub or "../BrandzHub9.lua"
local src = __host.readfile(path)
Sim.hubSource = src
-- test hook: expose the hub's internals to the harness (applied to the copy that runs here only)
local hook = "GENV.__BZ_TEST = { win = win, State = State, Log = Log, X = X, Farm = Farm, QuestDB = QuestDB, UI = UI }\nGENV.BFHub = {"
local patched, n = string.gsub(src, "\nGENV%.BFHub = {", "\n" .. hook, 1)
if n ~= 1 then print("WARN: test hook not applied") end
local t0 = __host.clock()
Sim.execute(patched, "@" .. (string.match(path, "[^/]+$") or "hub.lua"))
print(string.format("executed main chunk in %.2fs real", __host.clock() - t0))
Sim.hub = Sim.genv.__BZ_TEST
local t1 = __host.clock()
Sim.run(tonumber(Sim.options.seconds or "8"))
print(string.format("ran %.0fs virtual in %.2fs real, frame %d", Sim.now, __host.clock() - t1, Sim.frame))
Sim.report.errors()
Sim.report.globals()
Sim.report.output(20)
Sim.report.hubLog(40)
Sim.report.notes()
