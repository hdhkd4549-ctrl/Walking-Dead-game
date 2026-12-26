-- Renders the window to HTML pages for browser screenshots.
-- view=pc|phone|portrait (or viewport=WxH)  tabs=Info,Farm,...  extra=popup,search,toasts,ball  theme=<name>  mini=1 (icons-only
-- sidebar)  scroll=<px>  level=<n>  out=<folder>
-- check=1 also prints every text that does not fit its box; dry=1 writes no pages
local Sim, phase = ...
if phase == "setup" then
    Sim.world.cfg.level = tonumber(Sim.options.level or "1850")
    if (Sim.options.view or "pc") == "pc" and Sim.options.touch ~= "1" then Sim.device.touch = false end
    return
end
Sim.loadModule("report.luau", Sim)
Sim.loadModule("ui.luau", Sim)
Sim.loadModule("render.luau", Sim)
local U = Sim.ui
local outDir = Sim.options.out or "shots"
local src = __host.readfile(Sim.options.hub or "../BrandzHub9.lua")
local patched, n = string.gsub(src, "\nGENV%.BFHub = {", "\nGENV.__BZ_TEST = { win = win, State = State, Log = Log, X = X, Farm = Farm, UI = UI, Theme = Theme }\nGENV.BFHub = {", 1)
assert(n == 1, "test hook not applied")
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
local view = Sim.options.view or "pc"
if view == "phone" then Sim.setViewport(800, 360) elseif view == "portrait" then Sim.setViewport(390, 760) elseif Sim.options.viewport == nil then Sim.setViewport(1280, 720) end
local function save(nm)
    local p = outDir .. "/" .. view .. "_" .. nm .. ".html"
    Sim.render.save(p, { scene = scene, backdrop = "background:#123f63;" })
    print("saved " .. p)
end
Sim.execute(patched, "@BrandzHub9.lua")
local hub = Sim.genv.__BZ_TEST
local W = hub.win
local L = W.U
Sim.run(tonumber(Sim.options.wait or "7"))
local function noToasts()
    while #L.toasts > 0 do L.dropToast(L.toasts[1]) end
end
if Sim.options.theme then W.SetTheme(Sim.options.theme) end
if Sim.options.mini then W.SetSidebarMini(true) end
local function reg(key)
    for _, e in ipairs(W.Registry) do if e.key == key then return e end end
    return nil
end
for _, key in ipairs({ "Farm/Auto farm by level", "Farm/Kill aura", "Farm/Fast attack", "ESP/Player ESP", "Player/Fly" }) do
    local e = reg(key)
    if e then e.obj.Set(true, true) end
end
for tab in string.gmatch(Sim.options.tabs or "Farm", "[^,]+") do
    W.SelectTab(tab)
    noToasts()
    Sim.run(0.8)
    if Sim.options.check then
        for _, p in ipairs(U.textProblems(L.main)) do
            print(string.format("TEXT %s [%s] %s: needs %.0f, has %.0f: %s", tab, U.prop(p[1], "Name"), p[3], p[4], p[5], string.sub(p[2], 1, 70)))
        end
    end
    if not Sim.options.dry then save((string.gsub(string.lower(tab), "%s+", "_"))) end
    local scroll = tonumber(Sim.options.scroll or "0")
    if scroll > 0 then
        L.current.page.CanvasPosition = Sim.genv.Vector2.new(0, scroll)
        Sim.run(0.3)
        save((string.gsub(string.lower(tab), "%s+", "_")) .. "_scrolled")
    end
end
local extra = "," .. (Sim.options.extra or "") .. ","
if string.find(extra, ",search,", 1, true) then
    U.tap(L.searchBtn)
    Sim.run(0.2)
    Sim.input.typeText(L.searchBox, "boss", false)
    Sim.run(0.5)
    save("search")
    U.tap(L.searchBtn)
    Sim.run(0.3)
end
if string.find(extra, ",popup,", 1, true) then
    W.SelectTab("Teleport")
    Sim.run(0.5)
    local best
    for _, e in ipairs(L.index) do
        if e.kind == "dropdown" and e.tab.name == "Farm" and e.name == "Mob" then best = e end
    end
    W.SelectTab("Farm")
    Sim.run(0.4)
    U.scrollIntoView(best.row)
    best.obj.Set("Gorilla [Lv. 20]", true)
    for _, c in ipairs(U.kids(best.row)) do if U.prop(c, "Name") == "Open" then U.tap(c) end end
    Sim.run(0.5)
    save("popup")
    L.closePop()
    Sim.run(0.2)
end
if string.find(extra, ",toasts,", 1, true) then
    W.SelectTab("Sea")
    Sim.run(0.4)
    noToasts()
    W.Notify("Auto farm", "Started: level 1850, quest Pirate Millionaire (2/5).", "ok")
    W.Notify("Anti snap-back", "The server pulled you back. Travel speed lowered to 300.", "warn")
    W.Notify("Fruit sniper", "Dough Fruit spawned 420 studs away.", "info")
    W.Notify("Webhook", "Discord answered 401: check the URL.", "err")
    W.Notify("Anti snap-back", "The server pulled you back. Travel speed lowered to 300.", "warn")
    Sim.run(0.8)
    save("toasts")
    noToasts()
end
if string.find(extra, ",ball,", 1, true) then
    W.SetVisible(false)
    noToasts()
    W.RefreshBadges(true)
    hub.State.stateLine = true
    local farm = reg("Farm/Auto farm by level")
    if farm then farm.obj.Set(false, true) farm.obj.Set(true) end
    if hub.UI.hud then hub.UI.hud.Visible = true end
    if hub.UI.flyUp then hub.UI.flyUp.Visible, hub.UI.flyDown.Visible = true, true end
    Sim.run(1.6)
    noToasts()
    Sim.run(0.1)
    save("ball")
    W.SetVisible(true)
end
Sim.report.errors(20)
