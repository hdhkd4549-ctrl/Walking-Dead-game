-- Gifts: KIND = clean | messy | silent. 35 gifts (piles at the North Pole + other islands), 38 enemies inside.
local cfg = WORLD.cfg
cfg.mreach = MREACH or 0
WORLD.build("plain")
WORLD.giftSetup()
local V = Vector3.new
local np = WORLD.island("North Pole", V(2000, 0, 2000))
local n = 0
local function add(pos, enemies)
    n = n + 1
    WORLD.addGift(pos, { enemies = enemies })
end
-- 5 piles of 3 boxes next to houses
for p = 0, 4 do
    local c = V(2000 + p * 70, 3, 2000 + (p % 2) * 50)
    add(c, 1) add(c + V(2.6, 0, 0.4), 1) add(c + V(1.2, 0, 2.5), p < 3 and 2 or 1)
end
local isles = { V(-1500, 0, 800), V(900, 0, -1800), V(-600, 0, -2400), V(2600, 0, 400) }
for i, c in ipairs(isles) do
    WORLD.island("Isle " .. i, c)
    for k = 1, 5 do add(c + V(k * 30 - 90, 3, (k % 2) * 25), 1) end
end
assert(n == 35)
MOCK.loadHub()
MOCK.step(4)
local toasts = {}
do
    local orig = HWin.Notify
    HWin.Notify = function(title, text, kind) toasts[#toasts + 1] = title .. ": " .. text return orig(title, text, kind) end
end
MOCK.set("Christmas/Auto open gifts", true)
local T = DURATION or 420
local doneT, minD = nil, 1e9
local giftEnemiesKilled = function()
    local k = 0
    for _, mob in ipairs(WORLD.mobs) do if mob.fromGift and mob.dead then k = k + 1 end end
    return k
end
for s = 1, T * 10 do
    MOCK.step(0.1)
    -- closest approach to any closed box while standing at a gift (to see whether we end up inside the pile)
    if WORLD.alive() then
        local me = WORLD.root.Position
        for _, gift in ipairs(WORLD.gifts) do
            if not gift.opened and gift.model.Parent then
                local d = (gift.pos - me).Magnitude
                if d < minD then minD = d end
            end
        end
    end
    if not doneT and (WORLD.giftsOpened or 0) >= 35 and giftEnemiesKilled() >= (cfg.giftKind == "silent" and 0 or 38) then doneT = MOCK.t end
end
metric("opened", (WORLD.giftsOpened or 0) .. "/35")
metric("killed", giftEnemiesKilled() .. "/" .. (cfg.giftKind == "silent" and 0 or 38))
metric("done_after_s", doneT and math.floor(doneT - 4) or "not done")
metric("deaths", WORLD.deaths)
metric("closest_box", string.format("%.1f", minD))
if VERBOSE then MOCK.dumpLog(40) end
metric("popups", #toasts)
if VERBOSE then for _, t in ipairs(toasts) do print("  toast: " .. t) end end
MOCK.report("sc_gifts " .. cfg.giftKind)
