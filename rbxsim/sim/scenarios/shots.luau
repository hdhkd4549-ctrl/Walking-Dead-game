-- Renders the 9.0 interface in several states to HTML pages (out=<dir>), for browser screenshots.
local Sim, phase = ...
if phase == "setup" then
    Sim.world.cfg.level = tonumber(Sim.options.level or "1850")
    return
end
Sim.loadModule("report.luau", Sim)
Sim.loadModule("ui.luau", Sim)
Sim.loadModule("render.luau", Sim)
local U = Sim.ui
local outDir = Sim.options.out or "shots"

local path = Sim.options.hub or "../BrandzHub9.lua"
local src = __host.readfile(path)
local patched, n = string.gsub(src, "\nGENV%.BFHub = {", "\nGENV.__BZ_TEST = { win = win, State = State, Log = Log, X = X, Farm = Farm, UI = UI, Theme = Theme }\nGENV.BFHub = {", 1)
assert(n == 1, "test hook not applied")

-- a simple painted scene behind the hub: sky, sea, an island, and a generic top bar
local scene = [[
<div style="position:absolute;inset:0;background:linear-gradient(#5aa9e6 0%,#a9d8f5 48%,#d9f0fb 55%,#2f7fb3 56%,#1c5d8c 75%,#123f63 100%);"></div>
<div style="position:absolute;left:58%;top:47%;width:34%;height:16%;border-radius:50%;background:radial-gradient(ellipse at 50% 40%,#f3e3b0 0 45%,#d9c48a 60%,transparent 72%);"></div>
<div style="position:absolute;left:66%;top:36%;width:2.2%;height:14%;background:#7a5a36;border-radius:4px;transform:rotate(-8deg);"></div>
<div style="position:absolute;left:61%;top:31%;width:13%;height:9%;border-radius:50%;background:radial-gradient(ellipse,#3f9b4f 0 55%,transparent 60%);"></div>
<div style="position:absolute;left:8%;top:52%;width:20%;height:6%;border-radius:50%;background:radial-gradient(ellipse,#e8d9a6 0 50%,transparent 62%);"></div>
<div style="position:absolute;left:0;right:0;top:0;height:58px;background:linear-gradient(rgba(0,0,0,.28),rgba(0,0,0,0));"></div>
<div style="position:absolute;left:14px;top:10px;width:40px;height:40px;border-radius:12px;background:rgba(18,22,30,.72);"></div>
<div style="position:absolute;left:26px;top:22px;width:16px;height:16px;border-radius:3px;border:3px solid #fff;box-sizing:border-box;transform:rotate(15deg);"></div>
<div style="position:absolute;left:62px;top:10px;width:40px;height:40px;border-radius:12px;background:rgba(18,22,30,.72);"></div>
<div style="position:absolute;left:73px;top:22px;width:18px;height:14px;border-radius:5px;background:#fff;"></div>
]]
local shots = {}
local function save(nm, note)
    local p = outDir .. "/" .. nm .. ".html"
    local size = Sim.render.save(p, { scene = scene, backdrop = "background:#123f63;" })
    shots[#shots + 1] = string.format("%s %dx%d %s", nm, Sim.viewport.X, Sim.viewport.Y, note or "")
    print(string.format("saved %s (%d bytes, %dx%d)", p, size, Sim.viewport.X, Sim.viewport.Y))
end

if Sim.options.viewport == nil then Sim.setViewport(1280, 720) end
Sim.execute(patched, "@BrandzHub9.lua")
local hub = Sim.genv.__BZ_TEST
local W = hub.win
local L = W.U
Sim.run(1.3)
save("01_loading", "loading screen")
Sim.run(3.5)
for _, t in ipairs(L.toasts) do L.dropToast(t) end

local function reg(key)
    for _, e in ipairs(W.Registry) do if e.key == key then return e end end
    return nil
end
-- show a few switches on without starting anything (silent sets only paint them)
for _, key in ipairs({ "Farm/Auto farm by level", "Farm/Kill aura", "Farm/Fast attack" }) do
    local e = reg(key)
    if e then e.obj.Set(true, true) end
end
W.SelectTab("Farm")
Sim.run(1)
save("02_farm_tab", "Farm tab")

W.SelectTab("Info")
Sim.run(1)
save("03_info_tab", "Info tab")

-- search
W.SelectTab("Farm")
Sim.run(0.3)
U.tap(L.searchBtn)
Sim.run(0.2)
Sim.input.typeText(L.searchBox, "boss", false)
Sim.run(0.5)
save("04_search", "search over every control")
U.tap(L.searchBtn)
Sim.run(0.3)

-- a long pop-up list with its search box
W.SelectTab("Teleport")
Sim.run(0.5)
local best, bestN
for _, e in ipairs(L.index) do
    if e.kind == "dropdown" and e.tab.name == "Teleport" and e.row.Parent then
        local okO, opts = pcall(function() return e.obj end)
        best = best or e
    end
end
for _, e in ipairs(L.index) do
    if e.kind == "dropdown" and e.tab.name == "Teleport" and string.find(string.lower(e.name), "island", 1, true) then best = e end
end
if best then
    U.scrollIntoView(best.row)
    local open
    for _, c in ipairs(U.kids(best.row)) do if U.prop(c, "Name") == "Open" then open = c end end
    if open then U.tap(open) Sim.run(0.4) end
    save("05_popup_list", "pop-up list: " .. best.name)
    L.closePop()
    Sim.run(0.2)
end

-- toasts
W.SelectTab("Sea")
Sim.run(0.4)
W.Notify("Auto farm", "Started: level 1850, quest Pirate Millionaire (2/5).", "ok")
W.Notify("Anti snap-back", "The server pulled you back. Travel speed lowered to 300.", "warn")
W.Notify("Fruit sniper", "Dough Fruit spawned 420 studs away.", "info")
W.Notify("Webhook", "Discord answered 401: check the URL.", "err")
W.Notify("Anti snap-back", "The server pulled you back. Travel speed lowered to 300.", "warn")
Sim.run(0.6)
save("06_toasts", "toast stack (a repeat shows x2)")
for _, t in ipairs(L.toasts) do L.dropToast(t) end

-- themes
local themed = { { "Crimson", "ESP" }, { "Emerald", "Quests" }, { "Sunset", "Christmas" }, { "Graphite", "Misc" } }
for i, th in ipairs(themed) do
    W.SetTheme(th[1])
    W.SelectTab(th[2])
    Sim.run(0.6)
    save(string.format("%02d_theme_%s", 6 + i, string.lower(th[1])), th[1] .. " theme, " .. th[2] .. " tab")
end
W.SetTheme("Ocean")

-- compact sidebar
W.SetSidebarMini(true)
W.SelectTab("PvP")
Sim.run(0.5)
save("11_compact_sidebar", "icons-only sidebar")
W.SetSidebarMini(false)

-- hidden: only the ball (with the farm dot)
W.SetVisible(false)
L.badge.Visible = true
Sim.run(0.3)
save("12_minimized", "minimized to the BZ ball")
W.SetVisible(true)
Sim.run(0.5)

-- phone in landscape
Sim.setViewport(800, 360)
Sim.run(0.6)
W.SelectTab("Farm")
Sim.run(0.6)
save("13_phone_farm", "phone 800x360, Farm tab")
local e = reg("Farm/Mob")
if e then
    for _, x in ipairs(L.index) do
        if x.obj == e.obj then
            U.scrollIntoView(x.row)
            for _, c in ipairs(U.kids(x.row)) do if U.prop(c, "Name") == "Open" then U.tap(c) Sim.run(0.4) end end
        end
    end
    save("14_phone_popup", "phone, Mob list")
    L.closePop()
end
Sim.run(0.3)
W.SelectTab("Info")
Sim.run(0.6)
save("15_phone_info", "phone, Info tab")

__host.writefile(outDir .. "/index.txt", table.concat(shots, "\n") .. "\n")
Sim.report.errors(20)
