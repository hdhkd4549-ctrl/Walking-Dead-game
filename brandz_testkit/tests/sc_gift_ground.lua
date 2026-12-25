-- Gifts on the ground, from the user's video (Dec 2026): big boxes (4.5 studs) standing on the snow, opened only by your own
-- punches (MODE only_m1), several swings each (the game's swing cooldown 0.7 s here: a guess). 7.0 stepped closer while the
-- gift was still taking hits, learned "open from 2.5 studs" and then stood inside every big box.
local cfg = WORLD.cfg
cfg.mode = "only_m1"
cfg.swingCd = SWINGCD or 0.7
cfg.hitDmg = 5
cfg.mreach = 0
WORLD.build("plain")
WORLD.giftSetup()
local V = Vector3.new
local places = { V(2000, 0, 2000), V(-1500, 0, 800), V(900, 0, -1800) }
local n = 0
for i, c in ipairs(places) do
    WORLD.island(i == 1 and "North Pole" or ("Isle " .. i), c)
    for k = 1, 4 do
        n = n + 1
        -- island top is at y = 1: the box stands on it
        WORLD.addGift(c + V(k * 25 - 60, 1 + 2.25, (k % 2) * 20), { size = 4.5, hp = 20, enemies = 0 })
    end
end
MOCK.loadHub()
MOCK.step(4)
MOCK.set("Christmas/Auto open gifts", true)
local T = DURATION or 240
local doneT, inside, minSurface, samples = nil, 0, 1e9, 0
local lines = {}
for s = 1, T * 10 do
    MOCK.step(0.1)
    if WORLD.alive() then
        local me = WORLD.root.Position
        for _, gift in ipairs(WORLD.gifts) do
            if not gift.opened and gift.model.Parent then
                local flat = V(me.X - gift.pos.X, 0, me.Z - gift.pos.Z).Magnitude
                if flat < 8 and math.abs(me.Y - gift.pos.Y) < 6 then
                    local surface = flat - gift.size / 2
                    samples = samples + 1
                    if surface < minSurface then minSurface = surface end
                    if surface < 0.5 then inside = inside + 1 end
                end
            end
        end
    end
    local txt = HX.stateLabel and HX.stateLabel.Visible and HX.stateLabel.Text
    if txt and string.find(txt, "gift", 1, true) then lines[txt:gsub("%d", "#")] = true end
    if not doneT and (WORLD.giftsOpened or 0) >= n then doneT = MOCK.t end
end
metric("opened", (WORLD.giftsOpened or 0) .. "/" .. n)
metric("done_after_s", doneT and math.floor(doneT - 4) or "not done")
metric("inside_box_pct", samples > 0 and math.floor(inside / samples * 100) or 0)
metric("closest_surface", string.format("%.1f", minSurface))
metric("deaths", WORLD.deaths)
local ls = {}
for l in pairs(lines) do ls[#ls + 1] = l end
table.sort(ls)
print("state lines seen: " .. table.concat(ls, " / "))
if VERBOSE then MOCK.dumpLog(30) end
MOCK.report("sc_gift_ground")
