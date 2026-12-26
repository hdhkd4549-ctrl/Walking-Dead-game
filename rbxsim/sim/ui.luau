--!nocheck
-- Finger-level GUI driver for scenarios: find things on screen, scroll them into view, tap, drag, type.
local Sim = ...
local D = Sim.D
local T = Sim.types
local U = {}
Sim.ui = U

local function prop(i, k) return Sim.getProp(i, k) end
local function cls(i) return D[i] and D[i].className end
local function isA(i, c) return D[i] and D[i].info.isA[c] end
local function kids(i) return D[i] and D[i].children or {} end
U.prop, U.cls, U.isA, U.kids = prop, cls, isA, kids

function U.descendants(root)
    local out = {}
    local function walk(i) for _, c in ipairs(kids(i)) do out[#out + 1] = c walk(c) end end
    walk(root)
    return out
end
function U.text(i)
    if isA(i, "TextLabel") or isA(i, "TextButton") or isA(i, "TextBox") then return D[i].props.Text or prop(i, "Text") end
    return nil
end
function U.rect(i)
    if Sim.layoutDirty then Sim.recomputeLayout() end
    return Sim.layoutCache[i] or Sim.layoutOf(i)
end
-- full-screen center of an object
function U.center(i)
    local r = U.rect(i)
    return r.x + r.w / 2, r.y + r.h / 2
end
function U.visibleChain(i)
    local cur = i
    while cur and D[cur] do
        local d = D[cur]
        if d.info.isA.GuiObject and not prop(cur, "Visible") then return false end
        if d.info.isA.ScreenGui then return prop(cur, "Enabled") end
        cur = d.parent
    end
    return false
end
-- is the object the thing a finger at its center would press (or inside it)?
function U.reachable(i, target)
    target = target or i
    local x, y = U.center(i)
    local chain, sinker = Sim.input.hitChain(x, y)
    if sinker == nil then return false, "nothing under the point" end
    if sinker == target or Sim.isDescendantOf(sinker, target) or Sim.isDescendantOf(target, sinker) then return true end
    return false, "covered by " .. Sim.fullName(sinker)
end
function U.scrollerOf(i)
    local cur = D[i] and D[i].parent
    while cur and D[cur] do
        if isA(cur, "ScrollingFrame") then return cur end
        cur = D[cur].parent
    end
    return nil
end

-- finger gestures ----------------------------------------------------------
function U.tap(i, hold)
    local x, y = U.center(i)
    return U.tapAt(x, y, hold)
end
function U.tapAt(x, y, hold)
    local h = Sim.input.touchBegin(x, y)
    Sim.run(hold or 0.08)
    Sim.input.touchEnd(h)
    Sim.run(0.25)
    return h
end
function U.drag(x1, y1, x2, y2, steps, seconds)
    steps = steps or 8
    local h = Sim.input.touchBegin(x1, y1)
    Sim.run(0.03)
    for k = 1, steps do
        local a = k / steps
        Sim.input.touchMove(h, x1 + (x2 - x1) * a, y1 + (y2 - y1) * a)
        Sim.run((seconds or 0.25) / steps)
    end
    Sim.input.touchEnd(h)
    Sim.run(0.2)
    return h
end

-- scroll a ScrollingFrame with finger drags until `i` sits fully inside its window
function U.scrollIntoView(i, maxDrags)
    local sc = U.scrollerOf(i)
    if not sc then return true end
    for _ = 1, maxDrags or 30 do
        local r, s = U.rect(i), U.rect(sc)
        local top, bottom = s.y - 0.5, s.y + s.h + 0.5
        if r.y >= top and r.y + r.h <= bottom then return true end
        -- a frame whose canvas fits its window cannot scroll: a drag there would only press what is under the finger
        local canvas = prop(sc, "AbsoluteCanvasSize")
        if canvas.Y <= s.h + 0.5 then return false end
        local cx = s.x + s.w * 0.5
        local amount
        -- at least 40 px: a shorter drag that hits the end of the list would count as a tap on what is under the finger
        local floor = math.min(40, s.h * 0.6)
        if r.y < top then amount = math.max(math.min(top - r.y + 20, s.h * 0.6), floor) else amount = -math.max(math.min(r.y + r.h - bottom + 20, s.h * 0.6), floor) end
        local y1 = s.y + s.h * 0.5 - amount / 2
        local before = prop(sc, "CanvasPosition")
        U.drag(cx, y1, cx, y1 + amount, 6, 0.2)
        if prop(sc, "CanvasPosition") == before then
            -- the drag did nothing (at the end of the canvas, covered, or scrolling disabled)
            r, s = U.rect(i), U.rect(sc)
            return r.y >= s.y - 0.5 and r.y + r.h <= s.y + s.h + 0.5
        end
    end
    local r, s = U.rect(i), U.rect(sc)
    return r.y >= s.y - 0.5 and r.y + r.h <= s.y + s.h + 0.5
end

return U
