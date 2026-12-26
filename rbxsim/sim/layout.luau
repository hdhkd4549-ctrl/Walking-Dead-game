--!nocheck
-- GUI layout: absolute rects, list/grid layouts, padding, UIScale, AutomaticSize, scrolling canvases,
-- constraints, clipping and paint order. Also text measurement (approximate font metrics).
local Sim = ...
local T = Sim.types
local D = Sim.D
local fmt = string.format

local cache = setmetatable({}, { __mode = "k" })
Sim.layoutCache = cache
Sim.layoutDirty = true

-- ---------------------------------------------------------------------------
-- text metrics
-- ---------------------------------------------------------------------------
local fontFactor = {
    Gotham = 1.06, GothamMedium = 1.08, GothamBold = 1.12, GothamBlack = 1.18, GothamSemibold = 1.10,
    Code = 1.08, RobotoMono = 1.08, SourceSans = 0.92, SourceSansBold = 0.98, SourceSansSemibold = 0.95, SourceSansLight = 0.9,
    Arial = 0.95, ArialBold = 1.0, Legacy = 1.0, Ubuntu = 0.98, Roboto = 0.96, Montserrat = 1.08, BuilderSans = 0.96,
    BuilderSansMedium = 0.98, BuilderSansBold = 1.02, BuilderSansExtraBold = 1.05, FredokaOne = 1.1, Highway = 0.9, Oswald = 0.82,
}
local function charWidth(c)
    if c == " " then return 0.28 end
    if string.find("ijl.,:;'!|`", c, 1, true) then return 0.26 end
    if string.find("frt()[]{}", c, 1, true) then return 0.36 end
    if string.find("mwMW@", c, 1, true) then return 0.86 end
    if string.match(c, "%u") then return 0.66 end
    if string.match(c, "%d") then return 0.57 end
    if string.match(c, "%l") then return 0.53 end
    if string.byte(c) and string.byte(c) >= 128 then return 0.6 end
    return 0.6
end
local function lineWidth(s, size, factor)
    local w = 0
    for _, cp in utf8.codes(s) do
        local ch = utf8.char(cp)
        w += charWidth(#ch == 1 and ch or "W")
    end
    return w * size * factor
end
local function fontName(font)
    if Sim.typeof(font) == "EnumItem" then return font.Name end
    if Sim.typeof(font) == "Font" then
        local fam = string.match(font.Family, "families/([%w]+)") or "Legacy"
        local w = font.Weight and font.Weight.Name or "Regular"
        if w == "Bold" then return fam .. "Bold" end
        if w == "Heavy" or w == "ExtraBold" then return fam .. "Black" end
        if w == "Medium" or w == "SemiBold" then return fam .. "Medium" end
        return fam
    end
    return "Legacy"
end
function Sim.stripRich(s)
    s = string.gsub(s, "<br%s*/?>", "\n")
    s = string.gsub(s, "<[^>]+>", "")
    s = string.gsub(s, "&lt;", "<")
    s = string.gsub(s, "&gt;", ">")
    s = string.gsub(s, "&quot;", '"')
    s = string.gsub(s, "&apos;", "'")
    s = string.gsub(s, "&amp;", "&")
    return s
end
-- returns Vector2 bounds and the wrapped lines
local function measure(text, size, font, maxWidth, wrapped)
    local factor = fontFactor[fontName(font)] or 1
    local lines = {}
    for raw in string.gmatch(text .. "\n", "([^\n]*)\n") do
        if wrapped and maxWidth and maxWidth < math.huge then
            local cur = ""
            for word, sp in string.gmatch(raw, "(%S*)(%s*)") do
                if word == "" and sp == "" then break end
                local candidate = cur .. word
                if cur ~= "" and lineWidth(candidate, size, factor) > maxWidth + 0.5 then
                    table.insert(lines, (string.gsub(cur, "%s+$", "")))
                    cur = word .. sp
                else
                    cur = candidate .. sp
                end
            end
            table.insert(lines, (string.gsub(cur, "%s+$", "")))
        else
            table.insert(lines, raw)
        end
    end
    local w = 0
    for _, l in ipairs(lines) do w = math.max(w, lineWidth(l, size, factor)) end
    if text == "" then return T.v2(0, 0), lines end
    return T.v2(math.ceil(w), size * #lines), lines
end
Sim.measureLines = measure
function Sim.measureText(text, size, font, width, wrapped)
    local b = measure(tostring(text), size or 14, font, width, wrapped)
    return b
end

-- ---------------------------------------------------------------------------
-- helpers
-- ---------------------------------------------------------------------------
local function prop(inst, k) return Sim.getProp(inst, k) end
local function isGui(inst) local d = D[inst] return d and d.info.isA.GuiObject end
local function childOfClass(inst, cls)
    for _, c in ipairs(D[inst].children) do
        if D[c].className == cls then return c end
    end
    return nil
end
local function childWhichIsA(inst, cls)
    for _, c in ipairs(D[inst].children) do
        if D[c].info.isA[cls] then return c end
    end
    return nil
end

local function intersect(a, b)
    if not a then return b end
    if not b then return a end
    local x1, y1 = math.max(a.x, b.x), math.max(a.y, b.y)
    local x2, y2 = math.min(a.x + a.w, b.x + b.w), math.min(a.y + a.h, b.y + b.h)
    return { x = x1, y = y1, w = math.max(0, x2 - x1), h = math.max(0, y2 - y1) }
end

local paintCounter = 0
local function sortedChildren(inst)
    local list = {}
    for i, c in ipairs(D[inst].children) do
        if isGui(c) then list[#list + 1] = { c = c, i = i } end
    end
    return list
end

-- size of a child from its Size UDim2 inside a content box (w, h), scaled
local function sizeIn(inst, cw, ch, scale)
    local s = prop(inst, "Size")
    local w = s.X.Scale * cw + s.X.Offset * scale
    local h = s.Y.Scale * ch + s.Y.Offset * scale
    local sc = childOfClass(inst, "UISizeConstraint")
    if sc then
        local mn, mx = prop(sc, "MinSize"), prop(sc, "MaxSize")
        w = math.clamp(w, mn.X * scale, math.max(mn.X, mx.X) * scale)
        h = math.clamp(h, mn.Y * scale, math.max(mn.Y, mx.Y) * scale)
    end
    local ar = childOfClass(inst, "UIAspectRatioConstraint")
    if ar then
        local ratio = prop(ar, "AspectRatio")
        if ratio > 0 then
            local at = prop(ar, "AspectType").Name
            local dom = prop(ar, "DominantAxis").Name
            if at == "FitWithinMaxSize" then
                if w / ratio <= h then h = w / ratio else w = h * ratio end
            else
                if dom == "Width" then h = w / ratio else w = h * ratio end
            end
        end
    end
    return math.max(w, 0), math.max(h, 0)
end

local function paddingOf(inst, w, h, scale)
    local p = childOfClass(inst, "UIPadding")
    if not p then return 0, 0, 0, 0 end
    local l, r, t, b = prop(p, "PaddingLeft"), prop(p, "PaddingRight"), prop(p, "PaddingTop"), prop(p, "PaddingBottom")
    return l.Scale * w + l.Offset * scale, r.Scale * w + r.Offset * scale, t.Scale * h + t.Offset * scale, b.Scale * h + b.Offset * scale
end

local function textOf(inst)
    local d = D[inst]
    local t = d.props.Text
    if t == nil then t = prop(inst, "Text") end
    if prop(inst, "RichText") then t = Sim.stripRich(t) end
    return t
end

-- ---------------------------------------------------------------------------
-- core layout
-- ---------------------------------------------------------------------------
local layoutNode

local function layoutChildren(inst, rect, scale, clip, visible)
    local d = D[inst]
    local isScroll = d.info.isA.ScrollingFrame
    local pl, pr, pt, pb = paddingOf(inst, rect.w, rect.h, scale)
    local originX, originY = rect.x, rect.y
    local cw, ch = rect.w, rect.h
    local canvasPos = T.v2(0, 0)
    if isScroll then
        local cs = prop(inst, "CanvasSize")
        local canvasW = cs.X.Scale * rect.w + cs.X.Offset * scale
        local canvasH = cs.Y.Scale * rect.h + cs.Y.Offset * scale
        rect.canvasW, rect.canvasH = math.max(canvasW, rect.w), math.max(canvasH, rect.h)
        -- scrollbars reduce the usable width when vertical scrolling is possible
        cw, ch = rect.canvasW, rect.canvasH
        canvasPos = d.props.CanvasPosition or T.v2(0, 0)
        originX, originY = rect.x - canvasPos.X, rect.y - canvasPos.Y
        clip = intersect(clip, rect)
    elseif prop(inst, "ClipsDescendants") then
        clip = intersect(clip, rect)
    end
    local content = { x = originX + pl, y = originY + pt, w = math.max(0, cw - pl - pr), h = math.max(0, ch - pt - pb) }
    local list = childWhichIsA(inst, "UIGridStyleLayout")
    local kids = sortedChildren(inst)
    local extentX, extentY = 0, 0
    if list and D[list].className == "UIListLayout" then
        local sortName = prop(list, "SortOrder").Name == "Name"
        local items = {}
        for _, k in ipairs(kids) do
            if prop(k.c, "Visible") then items[#items + 1] = k end
        end
        table.sort(items, function(a, b)
            if sortName then
                local na, nb = D[a.c].props.Name, D[b.c].props.Name
                if na ~= nb then return na < nb end
                return a.i < b.i
            end
            local la, lb = prop(a.c, "LayoutOrder"), prop(b.c, "LayoutOrder")
            if la ~= lb then return la < lb end
            return a.i < b.i
        end)
        local horizontal = prop(list, "FillDirection").Name == "Horizontal"
        local pad = prop(list, "Padding")
        local gap = (horizontal and pad.Scale * content.w or pad.Scale * content.h) + pad.Offset * scale
        local hAlign = prop(list, "HorizontalAlignment").Name
        local vAlign = prop(list, "VerticalAlignment").Name
        -- first pass: sizes; like Roblox, the list uses an item's automatic size, not only its declared Size
        local sizes, decl, total = {}, {}, 0
        local needTotal = (horizontal and hAlign ~= "Left") or ((not horizontal) and vAlign ~= "Top")
        for i, k in ipairs(items) do
            local w, h = sizeIn(k.c, content.w, content.h, scale)
            decl[i] = { w, h }
            if needTotal and prop(k.c, "AutomaticSize").Name ~= "None" then
                local r = layoutNode(k.c, content.x, content.y, w, h, scale, clip, visible, true)
                w, h = r.w, r.h
            end
            sizes[i] = { w, h }
            total += (horizontal and w or h)
            if i > 1 then total += gap end
        end
        local cursor = 0
        local mainSpace = horizontal and content.w or content.h
        if horizontal then
            if hAlign == "Center" then cursor = (mainSpace - total) / 2 elseif hAlign == "Right" then cursor = mainSpace - total end
        else
            if vAlign == "Center" then cursor = (mainSpace - total) / 2 elseif vAlign == "Bottom" then cursor = mainSpace - total end
        end
        if isScroll then cursor = math.max(cursor, 0) end
        for i, k in ipairs(items) do
            local w, h = sizes[i][1], sizes[i][2]
            local x, y
            if horizontal then
                x = content.x + cursor
                if vAlign == "Center" then y = content.y + (content.h - h) / 2 elseif vAlign == "Bottom" then y = content.y + content.h - h else y = content.y end
            else
                y = content.y + cursor
                if hAlign == "Center" then x = content.x + (content.w - w) / 2 elseif hAlign == "Right" then x = content.x + content.w - w else x = content.x end
            end
            local r = layoutNode(k.c, x, y, decl[i][1], decl[i][2], scale, clip, visible, true)
            if horizontal then cursor += r.w + gap else cursor += r.h + gap end
            extentX = math.max(extentX, (r.x + r.w) - originX + pr)
            extentY = math.max(extentY, (r.y + r.h) - originY + pb)
        end
        for _, k in ipairs(kids) do
            if not prop(k.c, "Visible") then layoutNode(k.c, content.x, content.y, 0, 0, scale, clip, false, true) end
        end
        if horizontal then extentX = math.max(extentX, pl + math.max(total, 0) + pr) else extentY = math.max(extentY, pt + math.max(total, 0) + pb) end
    elseif list and D[list].className == "UIGridLayout" then
        local cell = prop(list, "CellSize")
        local cpad = prop(list, "CellPadding")
        local cellW = cell.X.Scale * content.w + cell.X.Offset * scale
        local cellH = cell.Y.Scale * content.h + cell.Y.Offset * scale
        local gapX = cpad.X.Scale * content.w + cpad.X.Offset * scale
        local gapY = cpad.Y.Scale * content.h + cpad.Y.Offset * scale
        local perRow = math.max(1, math.floor((content.w + gapX) / math.max(cellW + gapX, 1)))
        local maxCells = prop(list, "FillDirectionMaxCells")
        if maxCells > 0 then perRow = math.min(perRow, maxCells) end
        local items = {}
        for _, k in ipairs(kids) do if prop(k.c, "Visible") then items[#items + 1] = k end end
        table.sort(items, function(a, b)
            local la, lb = prop(a.c, "LayoutOrder"), prop(b.c, "LayoutOrder")
            if la ~= lb then return la < lb end
            return a.i < b.i
        end)
        for i, k in ipairs(items) do
            local col = (i - 1) % perRow
            local row = math.floor((i - 1) / perRow)
            local x = content.x + col * (cellW + gapX)
            local y = content.y + row * (cellH + gapY)
            local r = layoutNode(k.c, x, y, cellW, cellH, scale, clip, visible, true)
            extentX = math.max(extentX, (r.x + r.w) - originX + pr)
            extentY = math.max(extentY, (r.y + r.h) - originY + pb)
        end
        for _, k in ipairs(kids) do
            if not prop(k.c, "Visible") then layoutNode(k.c, content.x, content.y, 0, 0, scale, clip, false, true) end
        end
    else
        for _, k in ipairs(kids) do
            local c = k.c
            local w, h = sizeIn(c, content.w, content.h, scale)
            local p = prop(c, "Position")
            local a = prop(c, "AnchorPoint")
            local x = content.x + p.X.Scale * content.w + p.X.Offset * scale - a.X * w
            local y = content.y + p.Y.Scale * content.h + p.Y.Offset * scale - a.Y * h
            local r = layoutNode(c, x, y, w, h, scale, clip, visible, false)
            if prop(c, "Visible") then
                -- only offset-positioned children grow automatic sizes
                local s = prop(c, "Size")
                if s.X.Scale == 0 then extentX = math.max(extentX, (r.x + r.w) - originX + pr) end
                if s.Y.Scale == 0 then extentY = math.max(extentY, (r.y + r.h) - originY + pb) end
            end
        end
    end
    return extentX, extentY
end

function layoutNode(inst, x, y, w, h, scale, clip, visible, inLayout)
    local d = D[inst]
    local selfVisible = prop(inst, "Visible")
    visible = visible and selfVisible
    if not visible and not Sim.layoutHidden then
        -- hidden subtrees are not laid out (nothing reads their geometry while hidden; showing them re-runs layout)
        local rect = { x = x, y = y, w = w, h = h, visible = false, scale = scale, inLayout = inLayout, clip = clip }
        cache[inst] = rect
        paintCounter += 1
        rect.paint = paintCounter
        return rect
    end
    local uiScale = childOfClass(inst, "UIScale")
    local s = scale
    if uiScale then
        local f = prop(uiScale, "Scale")
        -- scale around the anchor point
        local a = prop(inst, "AnchorPoint")
        local ax, ay = x + a.X * w, y + a.Y * h
        w, h = w * f, h * f
        x, y = ax - a.X * w, ay - a.Y * h
        s = scale * f
    end
    local rect = { x = x, y = y, w = w, h = h, visible = visible, scale = s, inLayout = inLayout }
    local isText = d.info.isA.TextLabel or d.info.isA.TextButton or d.info.isA.TextBox
    local auto = prop(inst, "AutomaticSize").Name
    local textSize
    if isText then
        local text = textOf(inst)
        if d.info.isA.TextBox and text == "" then text = prop(inst, "PlaceholderText") end
        textSize = prop(inst, "TextSize") * s
        local pl, pr, pt, pb = paddingOf(inst, w, h, s)
        local availW = math.max(0, w - pl - pr)
        if prop(inst, "TextScaled") then
            -- largest size up to 100 that fits
            local lo, hi = 1, 100 * s
            for _ = 1, 12 do
                local mid = (lo + hi) / 2
                local b = measure(text, mid, prop(inst, "Font"), availW, true)
                if b.X <= availW + 0.5 and b.Y <= h - pt - pb + 0.5 then lo = mid else hi = mid end
            end
            textSize = math.floor(lo)
            local tc = childOfClass(inst, "UITextSizeConstraint")
            if tc then textSize = math.clamp(textSize, prop(tc, "MinTextSize") * s, prop(tc, "MaxTextSize") * s) end
        end
        local wrapW = availW
        if auto == "X" or auto == "XY" then wrapW = math.huge end
        local bounds, lines = measure(text, textSize, prop(inst, "Font"), wrapW, prop(inst, "TextWrapped") or prop(inst, "TextScaled"))
        rect.textBounds = bounds
        rect.lines = lines
        rect.textSize = textSize
        if auto == "X" or auto == "XY" then rect.w = math.max(rect.w, bounds.X + pl + pr) end
        if auto == "Y" or auto == "XY" then
            if auto == "Y" then
                bounds, lines = measure(text, textSize, prop(inst, "Font"), availW, prop(inst, "TextWrapped"))
                rect.textBounds, rect.lines = bounds, lines
            end
            rect.h = math.max(rect.h, bounds.Y + pt + pb)
        end
    end
    rect.clip = clip
    cache[inst] = rect
    local ex, ey = layoutChildren(inst, rect, s, clip, visible)
    if auto ~= "None" and not d.info.isA.ScrollingFrame then
        local nw = (auto == "X" or auto == "XY") and math.max(rect.w, ex) or rect.w
        local nh = (auto == "Y" or auto == "XY") and math.max(rect.h, ey) or rect.h
        if nw ~= rect.w or nh ~= rect.h then
            if not inLayout then
                local a = prop(inst, "AnchorPoint")
                rect.x -= a.X * (nw - rect.w)
                rect.y -= a.Y * (nh - rect.h)
            end
            rect.w, rect.h = nw, nh
            layoutChildren(inst, rect, s, clip, visible)
        end
    end
    if d.info.isA.ScrollingFrame then
        local acs = prop(inst, "AutomaticCanvasSize").Name
        local cs = prop(inst, "CanvasSize")
        local cwBase = cs.X.Scale * rect.w + cs.X.Offset * s
        local chBase = cs.Y.Scale * rect.h + cs.Y.Offset * s
        local cw = (acs == "X" or acs == "XY") and math.max(cwBase, ex) or cwBase
        local chh = (acs == "Y" or acs == "XY") and math.max(chBase, ey) or chBase
        rect.canvasW, rect.canvasH = math.max(cw, rect.w), math.max(chh, rect.h)
        -- keep CanvasPosition in range after the canvas changed
        local cp = d.props.CanvasPosition
        if cp then
            local mx, my = math.max(0, rect.canvasW - rect.w), math.max(0, rect.canvasH - rect.h)
            if cp.X > mx or cp.Y > my then
                d.props.CanvasPosition = T.v2(math.min(cp.X, mx), math.min(cp.Y, my))
                layoutChildren(inst, rect, s, clip, visible)
            end
        end
    end
    paintCounter += 1
    rect.paint = paintCounter
    return rect
end

local function layoutCollector(sg, ox, oy, w, h)
    local rect = { x = ox, y = oy, w = w, h = h, visible = prop(sg, "Enabled") ~= false, scale = 1 }
    cache[sg] = rect
    for _, c in ipairs(D[sg].children) do
        if isGui(c) then
            local cw, ch = sizeIn(c, w, h, 1)
            local p, a = prop(c, "Position"), prop(c, "AnchorPoint")
            local x = ox + p.X.Scale * w + p.X.Offset - a.X * cw
            local y = oy + p.Y.Scale * h + p.Y.Offset - a.Y * ch
            layoutNode(c, x, y, cw, ch, 1, nil, rect.visible, false)
        end
    end
end

local function collectors()
    local out = {}
    local roots = {}
    if Sim.localPlayer then
        local pg = Sim.findChild(Sim.localPlayer, "PlayerGui")
        if pg then roots[#roots + 1] = pg end
    end
    roots[#roots + 1] = Sim.coreGui
    local function walk(inst)
        for _, c in ipairs(D[inst].children) do
            local cd = D[c]
            if cd.info.isA.ScreenGui then out[#out + 1] = c
            elseif cd.info.isA.Folder or cd.info.isA.Configuration then walk(c) end
        end
    end
    for _, r in ipairs(roots) do walk(r) end
    return out
end
Sim.screenGuis = collectors

local absWatch = { "AbsoluteSize", "AbsolutePosition", "AbsoluteCanvasSize", "AbsoluteWindowSize", "TextBounds" }
local function recompute()
    Sim.layoutDirty = false
    local old = {}
    for inst, r in pairs(cache) do old[inst] = r end
    for k in pairs(cache) do cache[k] = nil end
    paintCounter = 0
    local vp = Sim.viewport
    local sgs = collectors()
    table.sort(sgs, function(a, b) return prop(a, "DisplayOrder") < prop(b, "DisplayOrder") end)
    for _, sg in ipairs(sgs) do
        local ignore = prop(sg, "IgnoreGuiInset")
        local oy = ignore and 0 or Sim.guiInset
        layoutCollector(sg, 0, oy, vp.X, vp.Y - oy)
    end
    -- fire AbsoluteSize/AbsolutePosition change signals for watched objects
    for inst, r in pairs(cache) do
        local d = D[inst]
        if d and next(d.propSignals) then
            local o = old[inst]
            if o then
                if (o.w ~= r.w or o.h ~= r.h) and d.propSignals.AbsoluteSize then Sim.fire(d.propSignals.AbsoluteSize) end
                if (o.x ~= r.x or o.y ~= r.y) and d.propSignals.AbsolutePosition then Sim.fire(d.propSignals.AbsolutePosition) end
                if (o.canvasH ~= r.canvasH or o.canvasW ~= r.canvasW) and d.propSignals.AbsoluteCanvasSize then Sim.fire(d.propSignals.AbsoluteCanvasSize) end
            end
        end
    end
end
Sim.recomputeLayout = recompute

-- objects that are not under any ScreenGui get a rect from their own offsets
function Sim.layoutOf(inst)
    if Sim.layoutDirty then recompute() end
    local r = cache[inst]
    if r then return r end
    local d = D[inst]
    local w, h = 0, 0
    if d.info.isA.GuiObject then
        local s = prop(inst, "Size")
        w, h = s.X.Offset, s.Y.Offset
    elseif d.info.isA.BillboardGui or d.info.isA.SurfaceGui then
        local s = prop(inst, "Size")
        w, h = s.X.Offset, s.Y.Offset
    end
    return { x = 0, y = 0, w = w, h = h, visible = false, scale = 1 }
end

-- hit testing: topmost visible object at (x, y) that sinks input (buttons, text boxes, Active frames, scrolling frames)
local function zKey(inst, r)
    return r.paint or 0
end
function Sim.guiObjectsAt(x, y, root)
    if Sim.layoutDirty then recompute() end
    local hits = {}
    for inst, r in pairs(cache) do
        local d = D[inst]
        if d and r.visible and d.info.isA.GuiObject and r.w > 0 and r.h > 0 and x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then
            local c = r.clip
            if not c or (x >= c.x and x < c.x + c.w and y >= c.y and y < c.y + c.h) then
                -- the owning ScreenGui's display order dominates
                local sg = d.screenGuiCache
                hits[#hits + 1] = { inst = inst, z = zKey(inst, r) }
            end
        end
    end
    table.sort(hits, function(a, b) return a.z > b.z end)
    local out = {}
    for i, h in ipairs(hits) do out[i] = h.inst end
    return out
end

-- paint order respecting ZIndex among siblings (ZIndexBehavior.Sibling) for rendering and hit tests
function Sim.paintList()
    if Sim.layoutDirty then recompute() end
    local out = {}
    local order = 0
    local sgs = collectors()
    table.sort(sgs, function(a, b) return prop(a, "DisplayOrder") < prop(b, "DisplayOrder") end)
    local function walk(inst, sg, globalMode)
        local kids = {}
        for i, c in ipairs(D[inst].children) do
            if isGui(c) then kids[#kids + 1] = { c = c, i = i } end
        end
        table.sort(kids, function(a, b)
            local za, zb = prop(a.c, "ZIndex"), prop(b.c, "ZIndex")
            if za ~= zb then return za < zb end
            return a.i < b.i
        end)
        for _, k in ipairs(kids) do
            local r = cache[k.c]
            if r and r.visible then
                order += 1
                out[#out + 1] = { inst = k.c, rect = r, order = order, z = prop(k.c, "ZIndex"), sg = sg }
                walk(k.c, sg, globalMode)
            end
        end
    end
    for _, sg in ipairs(sgs) do
        if prop(sg, "Enabled") then
            local globalMode = prop(sg, "ZIndexBehavior").Name == "Global"
            local start = #out + 1
            walk(sg, sg, globalMode)
            if globalMode then
                local slice = {}
                for i = start, #out do slice[#slice + 1] = out[i] end
                table.sort(slice, function(a, b) if a.z ~= b.z then return a.z < b.z end return a.order < b.order end)
                for i, e in ipairs(slice) do out[start + i - 1] = e end
            end
        end
    end
    return out
end

-- input target at a point: walk the paint list from the top
function Sim.inputTargetAt(x, y)
    local list = Sim.paintList()
    for i = #list, 1, -1 do
        local e = list[i]
        local r = e.rect
        local d = D[e.inst]
        if x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then
            local c = r.clip
            if not c or (x >= c.x and x < c.x + c.w and y >= c.y and y < c.y + c.h) then
                if d.info.isA.GuiButton or d.info.isA.TextBox or d.info.isA.ScrollingFrame or prop(e.inst, "Active") then
                    if prop(e.inst, "Interactable") ~= false then
                        return e.inst, list, i
                    end
                end
            end
        end
    end
    return nil, list, 0
end

return Sim
