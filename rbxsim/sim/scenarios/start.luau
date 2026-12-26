-- Starting the hub in every state it can meet: saved window settings, broken ones, another screen than last time, and
-- being closed, started twice or turned while the loading screen runs.
local Sim, phase = ...
if phase == "setup" then
    Sim.world.cfg.level = 700
    return
end
Sim.loadModule("report.luau", Sim)
if not Sim.ui then Sim.loadModule("ui.luau", Sim) end
local U, G, fmt = Sim.ui, Sim.genv, string.format
local path = Sim.options.hub or "../BrandzHub9.lua"
local src = __host.readfile(path)
Sim.hubSource = src
local patched = string.gsub(src, "\nGENV%.BFHub = {", "\nGENV.__BZ_TEST = { win = win, State = State, X = X, Log = Log }\nGENV.BFHub = {", 1)
local FILE = "BFHub_ui.json"
local pass, fail = 0, 0
local function check(name, ok, more)
    if ok then pass += 1 else fail += 1 end
    print((ok and "ok   " or "FAIL ") .. name .. (more and ("  " .. tostring(more)) or ""))
end
local function start(seconds)
    G.__BZ_TEST = nil
    Sim.execute(patched, "@hub.lua")
    Sim.run(seconds or 6)
    return G.__BZ_TEST and G.__BZ_TEST.win
end
local function stop()
    if G.BFHub then G.BFHub.Unload() end
    Sim.run(0.5)
end
-- what the hub has on the screen, and the blur of the loading screen
local function leftovers()
    local n = 0
    for _, s in ipairs(Sim.screenGuis()) do
        if U.prop(s, "DisplayOrder") == 10000 then n += 1 end
    end
    for _, c in ipairs(G.game:GetService("Lighting"):GetChildren()) do
        if c:IsA("BlurEffect") then n += 1 end
    end
    return n
end
local function onScreen(i)
    local r = U.rect(i)
    return r.w > 40 and r.h > 40 and r.x >= -0.5 and r.y >= -0.5 and r.x + r.w <= Sim.viewport.X + 0.5 and r.y + r.h <= Sim.viewport.Y + 0.5,
        fmt("%.0f,%.0f %.0fx%.0f", r.x, r.y, r.w, r.h)
end
local function errors() return #Sim.errors end
local vp = Sim.viewport

-- 1. everything you set comes back
do
    if G.isfile(FILE) then G.delfile(FILE) end
    local W = start()
    local L = W.U
    check("first start: the window is up, with the red theme", U.prop(L.main, "Visible") and W.ThemeName() == "Crimson" and leftovers() == 1, leftovers())
    W.SetTheme(W.ThemeNames()[3])
    W.SelectTab("Player")
    Sim.run(0.4)
    local g = U.rect(L.grip)
    U.drag(g.x + g.w / 2, g.y + g.h / 2, g.x + g.w / 2 - 50, g.y + g.h / 2 - 24, 6, 0.2)
    local h = U.rect(L.header)
    U.drag(h.x + h.w * 0.35, h.y + h.h / 2, h.x + h.w * 0.35 + 30, h.y + h.h / 2 + 12, 6, 0.2)
    local b = U.rect(L.ball)
    U.drag(b.x + b.w / 2, b.y + b.h / 2, b.x + b.w / 2 + 20, b.y + b.h / 2 + 70, 6, 0.2)
    W.SetSidebarMini(true)
    Sim.run(1.5)
    local was = { theme = W.ThemeName(), size = U.prop(L.main, "Size"), pos = U.prop(L.main, "Position"), ball = U.prop(L.ball, "Position"), tab = W.CurrentTab() }
    check("the settings are written to the workspace folder", G.isfile(FILE), G.isfile(FILE) and G.readfile(FILE))
    stop()
    check("closing it leaves nothing on the screen", leftovers() == 0, leftovers())
    W = start()
    L = W.U
    check("second start: the theme is back", W.ThemeName() == was.theme, W.ThemeName())
    check("second start: size and place are back", U.prop(L.main, "Size") == was.size and U.prop(L.main, "Position") == was.pos,
        tostring(was.size) .. " at " .. tostring(was.pos) .. " -> " .. tostring(U.prop(L.main, "Size")) .. " at " .. tostring(U.prop(L.main, "Position")))
    check("second start: the ball is back", U.prop(L.ball, "Position") == was.ball, tostring(was.ball) .. " -> " .. tostring(U.prop(L.ball, "Position")))
    check("second start: tab and sidebar are back", W.CurrentTab() == was.tab and W.SidebarMini(), W.CurrentTab())
    local texts = U.textProblems(L.main)
    check("second start: every text fits", #texts == 0, #texts > 0 and texts[1][2] or nil)
    W.SetScale(1.3)
    Sim.run(1.5)
    local ss = L.scale.Scale
    stop()
    W = start()
    check("the menu scale comes back", math.abs(W.U.scale.Scale - ss) < 0.001, ss .. " -> " .. W.U.scale.Scale)
    check("and the window is on the screen", (onScreen(W.U.main)), select(2, onScreen(W.U.main)))
    stop()
end

-- 2. the same settings on a much smaller screen
do
    G.writefile(FILE, '{"look":2,"size":[640,400],"pos":[1500,700],"ball":[1800,900],"theme":"Crimson"}')
    Sim.setViewport(667, 375)
    local W = start()
    check("settings from a big monitor on a phone: window and ball are on the screen", onScreen(W.U.main) and onScreen(W.U.ball), select(2, onScreen(W.U.main)) .. "; ball " .. select(2, onScreen(W.U.ball)))
    stop()
    Sim.setViewport(vp.X, vp.Y)
end

-- 3. a broken settings file never stops the hub
for i, text in ipairs({
    "not json at all", "[]", "null", "{",
    '{"look":2,"theme":5,"size":"x","pos":[null,"a"],"ball":{"a":1},"scale":"big","tab":7,"mini":"yes"}',
    '{"look":2,"theme":"gone","size":[1e300,-5],"pos":[-1e300,1e300],"ball":[1e300,1e300],"scale":-4,"tab":"gone"}',
    '{"look":2,"size":[],"pos":[5],"ball":[],"scale":0}',
    '{"look":1,"theme":"Ocean","size":[900,600],"pos":[10,10]}',
}) do
    G.writefile(FILE, text)
    local e0 = errors()
    local W = start(5)
    local ok, where = onScreen(W.U.main)
    check("broken settings " .. i .. ": the hub starts as usual", ok and U.prop(W.U.main, "Visible") and onScreen(W.U.ball) and errors() == e0, where .. ", " .. (errors() - e0) .. " errors")
    stop()
end
G.delfile(FILE)

-- 4. closed while it loads: nothing stays behind
for _, at in ipairs({ 0, 0.05, 0.4, 1.2, 2.2, 2.8, 3.2, 3.6 }) do
    local e0 = errors()
    start(at)
    stop()
    Sim.run(1.5)
    check(fmt("closed %.2f s after the start: nothing stays behind", at), leftovers() == 0 and errors() == e0, leftovers() .. " left, " .. (errors() - e0) .. " errors")
end

-- 5. started again while the first one is still loading, and while it is open
for _, at in ipairs({ 0.05, 1.0, 5 }) do
    local e0 = errors()
    start(at)
    local W = start()
    check(fmt("started again after %.2f s: one hub, open", at), leftovers() == 1 and U.prop(W.U.main, "Visible") and errors() == e0, leftovers() .. " on the screen, " .. (errors() - e0) .. " errors")
    stop()
end

-- 6. the phone is turned while it loads
for _, at in ipairs({ 0.3, 1.0, 2.0, 2.6, 3.0 }) do
    local e0 = errors()
    start(at)
    Sim.setViewport(vp.Y, vp.X)
    Sim.run(0.5)
    Sim.setViewport(vp.X, vp.Y)
    Sim.run(5)
    local W = G.__BZ_TEST.win
    check(fmt("turned after %.1f s: the window is in its place", at), onScreen(W.U.main) and onScreen(W.U.ball) and leftovers() == 1 and errors() == e0, select(2, onScreen(W.U.main)))
    stop()
end

-- 7. checks that fail, and none at all
do
    local W = start()
    local done, report
    G.task.spawn(function()
        done, report = W.RunSplash(0.5, { { "Broken", "Trying", function() error("test error", 0) end }, { "Shaky", "Trying", function() return "warn", "a note" end }, "Plain" })
    end)
    Sim.run(5)
    check("a check that breaks is reported and the loading screen goes on", done == true and report.err == 1 and report.warn == 1 and leftovers() == 1, report and table.concat(report.notes, "; "))
    done = nil
    G.task.spawn(function() done = W.RunSplash(0.2, {}) end)
    Sim.run(4)
    check("a loading screen without checks ends too", done == true and leftovers() == 1)
    stop()
end
print(fmt("start: %d passed, %d failed", pass, fail))
Sim.report.errors()
