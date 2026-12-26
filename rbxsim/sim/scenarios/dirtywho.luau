-- attributes GUI relayouts (false->true transitions of Sim.layoutDirty) to hub lines, tweens or the simulator
local Sim, phase = ...
local opt = Sim.options
if phase == "setup" then Sim.world.cfg.level = tonumber(opt.level or "60") return end
local fmt = string.format
local src = __host.readfile(opt.hub or "../BrandzHub9.lua")
local patched = string.gsub(src, "\nGENV%.BFHub = {", "\nGENV.__BZ_TEST = { win = win }\nGENV.BFHub = {", 1)
Sim.execute(patched, "@hub.lua")
local hub = Sim.genv.__BZ_TEST
Sim.run(5)
assert(getmetatable(Sim) == nil, "Sim already has a metatable")
local store = { v = Sim.layoutDirty }
rawset(Sim, "layoutDirty", nil)
local counts, inTween, tweenProps = {}, false, {}
setmetatable(Sim, {
    __index = function(_, k) if k == "layoutDirty" then return store.v end return nil end,
    __newindex = function(t, k, v)
        if k ~= "layoutDirty" then rawset(t, k, v) return end
        if v == true and not store.v then
            local key = "sim"
            if inTween then key = "tween" else
                for level = 2, 20 do
                    local s, l = debug.info(level, "sl")
                    if not s then break end
                    if s == "hub.lua" then key = "hub:" .. l break end
                end
            end
            counts[key] = (counts[key] or 0) + 1
        end
        store.v = v
    end,
})
local st = Sim.stepTweens
Sim.stepTweens = function(...) inTween = true local a, b = st(...) inTween = false return a, b end

local function reg(key)
    for _, e in ipairs(hub.win.Registry) do if e.key == key then return e.obj end end
end
for _, s in ipairs({ "idle", "farm" }) do
    if s == "farm" then reg("Farm/Auto farm by level").Set(true) end
    Sim.run(3)
    for k in pairs(counts) do counts[k] = nil end
    Sim.run(20)
    local list = {}
    for k, v in pairs(counts) do list[#list + 1] = { k = k, v = v } end
    table.sort(list, function(a, b) return a.v > b.v end)
    print("== " .. s)
    for i = 1, math.min(#list, 14) do print(fmt("   %-12s %5d", list[i].k, list[i].v)) end
end
