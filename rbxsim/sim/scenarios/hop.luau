-- "Re-execute after teleport": what the hub queues for the next server must start it again, also when an address is
-- dead. Hops twice (the first try fails in real life often enough), then runs the queued text the way an executor does
-- after a teleport, against several states of the web and the workspace folder.
local Sim, phase = ...
if phase == "setup" then
    Sim.world.cfg.level = 700
    return
end
Sim.loadModule("report.luau", Sim)
if not Sim.ui then Sim.loadModule("ui.luau", Sim) end
local path = Sim.options.hub or "../BrandzHub9.lua"
local src = __host.readfile(path)
Sim.hubSource = src
local hook = "GENV.__BZ_TEST = { win = win, State = State, X = X, Config = Config }\nGENV.BFHub = {"
Sim.execute((string.gsub(src, "\nGENV%.BFHub = {", "\n" .. hook, 1)), "@hub.lua")
Sim.run(12)
local hub = Sim.genv.__BZ_TEST
local G = Sim.genv
local toggle = hub.X.regFind("Misc/Re-execute after teleport")
toggle.obj.Set(true)
local base = Sim.httpResponder
local pass, fail = 0, 0
local function check(name, ok, more)
    if ok then pass += 1 else fail += 1 end
    print((ok and "ok   " or "FAIL ") .. name .. (more and ("  " .. tostring(more)) or ""))
end
Sim.queued = {}
-- the hop button runs serverHop, which queues first
local U = Sim.ui
hub.win.SetVisible(true)
hub.win.SelectTab("Misc")
Sim.run(0.5)
local row
for _, i in ipairs(U.descendants(hub.win.U.main)) do
    if U.prop(i, "Name") == "button:Hop to the emptiest server" then row = i end
end
check("hop button found", row ~= nil)
U.scrollIntoView(row)
for n = 1, 2 do
    U.tap(row)
    Sim.run(3)
end
check("two tries queued the script", #Sim.queued == 2, #Sim.queued)
local code = Sim.queued[1]
if not code then return end
check("it names both addresses", select(2, string.gsub(code, "https://", "")) == #hub.Config.LoaderUrls)

local stub = "getgenv().RAN = (getgenv().RAN or 0) + 1 -- stands in for the hub file; long enough to count as one"
local function run(name, responder, file, times, want)
    G.RAN, G.BFHubQueued = nil, nil
    Sim.httpResponder = function(method, url) return responder(url) end
    if file then G.writefile("BFHub.lua", file) elseif G.isfile("BFHub.lua") then G.delfile("BFHub.lua") end
    local before = Sim.report.count and Sim.report.count() or 0
    for _ = 1, times do Sim.execute(code, "@queued") end
    Sim.run(3)
    check(name, (G.RAN or 0) == want, "ran " .. (G.RAN or 0))
end
local main, branch = hub.Config.LoaderUrls[1], hub.Config.LoaderUrls[2]
run("main branch answers", function(u) return stub, 200 end, nil, 1, 1)
run("main is missing (404 raised), the second answers", function(u) if u == main then return "404: Not Found", 404 end return stub, 200 end, nil, 1, 1)
run("main is missing (404 as text), the second answers", function(u) if u == main then return "404: Not Found", 200 end return stub, 200 end, nil, 1, 1)
run("an HTML error page is not run", function(u) if u == main then return "<!DOCTYPE html><html><body>rate limited, try again later, thank you</body></html>", 200 end return stub, 200 end, nil, 1, 1)
run("no web: the file in the workspace runs", function() return "", 503 end, stub, 1, 1)
run("nothing available: no run, a warning", function() return "", 503 end, nil, 1, 0)
run("queued three times runs once", function() return stub, 200 end, nil, 3, 1)
Sim.httpResponder = base
print(string.format("hop: %d passed, %d failed", pass, fail))
Sim.report.errors()
