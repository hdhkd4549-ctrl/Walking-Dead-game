-- Renders the loading screen at chosen moments to HTML pages for browser screenshots.
-- times=0.3,1.2,...: seconds after the script starts; theme=<name> starts with that colour theme;
-- skip=<t>: taps Skip at that time; out=<dir>, prefix=<name>.
local Sim, phase = ...
if phase == "setup" then
    Sim.world.cfg.level = tonumber(Sim.options.level or "1850")
    return
end
Sim.loadModule("report.luau", Sim)
Sim.loadModule("ui.luau", Sim)
Sim.loadModule("render.luau", Sim)
local outDir = Sim.options.out or "shots"
local path = Sim.options.hub or "../BrandzHub9.lua"
local src = __host.readfile(path)
local patched, n = string.gsub(src, "\nGENV%.BFHub = {", "\nGENV.__BZ_TEST = { win = win, State = State, Log = Log }\nGENV.BFHub = {", 1)
assert(n == 1, "test hook not applied")
if Sim.options.theme then Sim.vfs["BFHub_ui.json"] = '{"look":2,"theme":"' .. Sim.options.theme .. '"}' end

local scene = [[
<div style="position:absolute;inset:0;background:linear-gradient(#5aa9e6 0%,#a9d8f5 48%,#d9f0fb 55%,#2f7fb3 56%,#1c5d8c 75%,#123f63 100%);"></div>
<div style="position:absolute;left:58%;top:47%;width:34%;height:16%;border-radius:50%;background:radial-gradient(ellipse at 50% 40%,#f3e3b0 0 45%,#d9c48a 60%,transparent 72%);"></div>
<div style="position:absolute;left:66%;top:36%;width:2.2%;height:14%;background:#7a5a36;border-radius:4px;transform:rotate(-8deg);"></div>
<div style="position:absolute;left:61%;top:31%;width:13%;height:9%;border-radius:50%;background:radial-gradient(ellipse,#3f9b4f 0 55%,transparent 60%);"></div>
<div style="position:absolute;left:8%;top:52%;width:20%;height:6%;border-radius:50%;background:radial-gradient(ellipse,#e8d9a6 0 50%,transparent 62%);"></div>
]]
local topbar = [[
<div style="position:absolute;left:14px;top:10px;width:40px;height:40px;border-radius:12px;background:rgba(18,22,30,.72);"></div>
<div style="position:absolute;left:26px;top:22px;width:16px;height:16px;border-radius:3px;border:3px solid #fff;box-sizing:border-box;transform:rotate(15deg);"></div>
<div style="position:absolute;left:62px;top:10px;width:40px;height:40px;border-radius:12px;background:rgba(18,22,30,.72);"></div>
<div style="position:absolute;left:73px;top:22px;width:18px;height:14px;border-radius:5px;background:#fff;"></div>
]]

if Sim.options.viewport == nil then Sim.setViewport(1280, 720) end
Sim.execute(patched, "@BrandzHub9.lua")
local hub = Sim.genv.__BZ_TEST
local L = hub.win.U
local prefix = Sim.options.prefix or "splash"
local skipAt = tonumber(Sim.options.skip or "")
local t = 0
local function advance(to)
    if skipAt and t < skipAt and to >= skipAt then
        Sim.run(skipAt - t)
        t = skipAt
        if L.SP and L.SP.skip then Sim.ui.tap(L.SP.skip) print(string.format("tapped Skip at %.2f s", t)) end
    end
    if to > t then Sim.run(to - t) end
    t = to
end
for ts in string.gmatch(Sim.options.times or "0.3,1.3,2.3,2.9,3.2,3.7", "[^,]+") do
    local at = tonumber(ts)
    advance(at)
    local nm = string.format("%s_%04d", prefix, math.floor(at * 1000 + 0.5))
    Sim.render.save(outDir .. "/" .. nm .. ".html", { scene = scene, overlay = topbar, backdrop = "background:#123f63;" })
    print(string.format("saved %s  splash=%s window=%s ball=%s held=%s", nm, tostring(L.SP ~= nil), tostring(L.main.Visible), tostring(L.ball.Visible), tostring(L.ballHeld)))
end
advance(t + 1.5)
print(string.format("after %.1f s: splash=%s window=%s ball=%s", t, tostring(L.SP ~= nil), tostring(L.main.Visible), tostring(L.ball.Visible)))
Sim.report.errors()
Sim.report.globals()
Sim.report.hubLog(20)
