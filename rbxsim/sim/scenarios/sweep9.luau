-- Taps through every tab and every control of the 9.x interface like a finger on a phone, then checks the window
-- itself (search, pop-up lists, themes, ball, drag, resize, toasts, STOP), and records what breaks.
local Sim, phase = ...
if phase == "setup" then
    Sim.world.cfg.level = tonumber(Sim.options.level or "120")
    return
end
Sim.loadModule("report.luau", Sim)
Sim.loadModule("ui.luau", Sim)
local U = Sim.ui
local D = Sim.D
local fmt = string.format

local path = Sim.options.hub or "../BrandzHub9.lua"
local src = __host.readfile(path)
Sim.hubSource = src
local patched, n = string.gsub(src, "\nGENV%.BFHub = {", "\nGENV.__BZ_TEST = { win = win, State = State, Log = Log, X = X, Farm = Farm, QuestDB = QuestDB, UI = UI, Theme = Theme }\nGENV.BFHub = {", 1)
assert(n == 1, "test hook not applied")
Sim.execute(patched, "@" .. (string.match(path, "[^/]+$") or "hub.lua"))
Sim.hub = Sim.genv.__BZ_TEST
Sim.run(4)

local hub = Sim.hub
local W = hub.win
local L = W.U
assert(L, "the 9.x library does not export its internals")
local main = L.main

local function name(i) return U.prop(i, "Name") end
local function named(parent, nm)
    for _, c in ipairs(U.kids(parent)) do if name(c) == nm then return c end end
    return nil
end
local function namedAll(parent, nm)
    local out = {}
    for _, c in ipairs(U.kids(parent)) do if name(c) == nm then out[#out + 1] = c end end
    table.sort(out, function(a, b) return U.prop(a, "LayoutOrder") < U.prop(b, "LayoutOrder") end)
    return out
end
local function firstOfClass(parent, cls)
    for _, c in ipairs(U.kids(parent)) do if U.cls(c) == cls then return c end end
    return nil
end
local function descOfClass(parent, cls)
    for _, c in ipairs(U.descendants(parent)) do if U.cls(c) == cls then return c end end
    return nil
end
local function labelText(btn)
    local l = firstOfClass(btn, "TextLabel")
    return l and U.text(l)
end

local errLines = {}
do
    local add = hub.Log.add
    hub.Log.add = function(kind, msg)
        if kind == "err" then errLines[#errLines + 1] = { t = Sim.now, msg = tostring(msg), ctx = Sim.ctx } end
        return add(kind, msg)
    end
end
local toasts = {}
do
    local nfy = W.Notify
    W.Notify = function(title, text, kind)
        toasts[#toasts + 1] = { t = Sim.now, title = tostring(title), text = tostring(text), kind = kind, ctx = Sim.ctx }
        return nfy(title, text, kind)
    end
end
local function regEntry(key)
    for _, e in ipairs(W.Registry) do if e.key == key then return e end end
    return nil
end
local function isRealError(msg)
    return string.find(msg, "%.lua:%d+:") ~= nil or string.find(msg, "attempt to ") ~= nil or string.find(msg, "invalid argument") ~= nil
        or string.find(msg, "is not a valid member") ~= nil or string.find(msg, "Unable to ") ~= nil
end
local function guessText(tb)
    local ph = string.lower(U.prop(tb, "PlaceholderText") or "")
    if string.find(ph, "http") or string.find(ph, "webhook") then return "https://discord.com/api/webhooks/1/test" end
    if string.find(ph, "name") or string.find(ph, "user") or string.find(ph, "player") then return "Player_Alpha" end
    if string.find(ph, "code") then return "SUB2GAMERROBOT_EXP1" end
    if string.find(ph, "%d") or string.find(ph, "number") or string.find(ph, "seconds") or string.find(ph, "level") then return "5" end
    if string.find(ph, "job") or string.find(ph, "server") then return "00001001-0000-4000-8000-000000001eef" end
    return "test"
end

local results = {}
local stats = { tapped = 0, unreachable = 0, kinds = {}, sectionsFolded = 0, typedSliders = 0, popupSearches = 0 }
local function problem(key, kind, note, errs) results[#results + 1] = { key = key, kind = kind, note = note, errs = errs } end

local function act(t, row)
    local rname = name(row)
    local kind, cname = string.match(rname, "^(%w+):(.*)$")
    kind = kind or rname
    stats.kinds[kind] = (stats.kinds[kind] or 0) + 1
    if kind == "label" or kind == "log" or kind == "info" or kind == "banner" or kind == "tiles" then return end
    local key = t.name .. "/" .. tostring(cname)
    local lname = string.lower(tostring(cname))
    if string.find(lname, "unload", 1, true) then return end
    Sim.ctx = key
    local e0, h0 = #Sim.errors, #errLines
    if not U.scrollIntoView(row) then
        problem(key, kind, "could not scroll into view")
        stats.unreachable += 1
        return
    end
    local note = ""
    local entry = regEntry(key)
    local original = entry and entry.obj.Get()
    if kind == "section" then
        local sec
        for _, e in ipairs(L.index) do if e.row == row then sec = e end end
        local rows = {}
        for _, e in ipairs(L.index) do
            if e.sec and e.sec.name == cname and e.tab == t and e.row.Parent then rows[#rows + 1] = e.row end
        end
        local ok = U.reachable(row)
        if not ok then
            problem(key, kind, "section title not tappable")
            stats.unreachable += 1
            return
        end
        U.tap(row)
        Sim.run(0.2)
        for _, r in ipairs(rows) do
            if U.visibleChain(r) then note = "a row stayed visible after folding the section" break end
        end
        U.scrollIntoView(row)
        U.tap(row)
        Sim.run(0.2)
        for _, r in ipairs(rows) do
            if not U.visibleChain(r) then note = "a row stayed hidden after unfolding the section" break end
        end
        stats.sectionsFolded += 1
        if note ~= "" then problem(key, kind, note) end
        return
    end
    local target
    if kind == "button" or kind == "bigbutton" or kind == "toggle" then target = firstOfClass(row, "TextButton")
    elseif kind == "slider" then target = named(row, "Track")
    elseif kind == "dropdown" then target = named(row, "Open")
    elseif kind == "textbox" then target = descOfClass(row, "TextBox") end
    if not target then
        problem(key, kind, "no control inside the row")
        return
    end
    local ok, why = U.reachable(target)
    if not ok then
        problem(key, kind, "not tappable: " .. tostring(why))
        stats.unreachable += 1
        return
    end
    if kind == "button" or kind == "bigbutton" then
        U.tap(target)
        Sim.run(1.0)
    elseif kind == "toggle" then
        local before = entry and entry.obj.Get()
        U.tap(target)
        Sim.run(1.2)
        if entry and entry.obj.Get() == before then note = "toggle did not change on tap" end
        if not U.visibleChain(row) then
            if not U.prop(main, "Visible") then W.SetVisible(true) Sim.run(0.3) end
            if not U.prop(t.page, "Visible") then L.select(t) Sim.run(0.3) end
        end
        U.scrollIntoView(row)
        if U.reachable(target) then U.tap(target) Sim.run(0.6) end
        if entry and entry.obj.Get() ~= before then
            note = note .. (note ~= "" and "; " or "") .. "second tap did not switch it back"
            pcall(entry.obj.Set, before)
        end
    elseif kind == "slider" then
        local r = U.rect(target)
        local before = entry and entry.obj.Get()
        local y = r.y + r.h / 2
        U.drag(r.x + r.w * 0.25, y, r.x + r.w * 0.7, y, 8, 0.3)
        Sim.run(0.4)
        if entry and entry.obj.Get() == before then note = "value did not change on a sideways drag" end
        -- a vertical swipe that starts on the slider scrolls the page and leaves the value alone
        if entry then
            local v1 = entry.obj.Get()
            U.scrollIntoView(row)
            r = U.rect(target)
            U.drag(r.x + r.w * 0.5, r.y + r.h / 2, r.x + r.w * 0.5 + 3, r.y + r.h / 2 - 60, 6, 0.2)
            Sim.run(0.3)
            if entry.obj.Get() ~= v1 then note = note .. (note ~= "" and "; " or "") .. "an up/down swipe changed the value" end
        end
        -- - and + buttons, then a typed value
        U.scrollIntoView(row)
        local plus, minus, pill = named(row, "Plus"), named(row, "Minus"), named(row, "Value")
        if entry and plus and minus then
            pcall(entry.obj.Set, original, true)
            local v0 = entry.obj.Get()
            if U.reachable(plus) then U.tap(plus) Sim.run(0.2) end
            local v1 = entry.obj.Get()
            if U.reachable(minus) then U.tap(minus) Sim.run(0.2) end
            local v2 = entry.obj.Get()
            local lo, hi = nil, nil
            if v1 == v0 and v2 == v0 then note = note .. (note ~= "" and "; " or "") .. "- and + did nothing" end
        end
        if pill and entry and U.reachable(pill) then
            U.tap(pill)
            Sim.run(0.1)
            local box = named(pill, "Type")
            if box and Sim.focusedTextBox == box then
                Sim.input.typeText(nil, tostring(original), true)
                Sim.run(0.3)
                stats.typedSliders += 1
                if entry.obj.Get() ~= original then note = note .. (note ~= "" and "; " or "") .. "typed value " .. tostring(original) .. " gave " .. tostring(entry.obj.Get()) end
                if U.prop(box, "Visible") then note = note .. (note ~= "" and "; " or "") .. "type box stayed open" end
            else
                note = note .. (note ~= "" and "; " or "") .. "tapping the value did not open the type box"
            end
        end
    elseif kind == "dropdown" then
        local before = entry and entry.obj.Get()
        U.tap(target)
        Sim.run(0.4)
        local pop = L.pop
        if not (pop and U.prop(L.overlay, "Visible")) then
            note = "tap did not open the list"
        else
            local panel = pop.panel
            local list = named(panel, "List")
            local opts = namedAll(list, "Option")
            local search = named(panel, "Search")
            if search and #opts > 2 then
                -- type a piece of the third option's text: the list keeps only matches
                local want = labelText(opts[3]) or ""
                local piece = string.sub(want, 1, math.min(#want, 4))
                U.tap(search)
                Sim.run(0.1)
                if Sim.focusedTextBox == search then
                    Sim.input.typeText(nil, piece, false)
                    Sim.run(0.2)
                    local after = namedAll(list, "Option")
                    local bad = #after == 0
                    for _, o in ipairs(after) do
                        if not string.find(string.lower(labelText(o) or ""), string.lower(piece), 1, true) then bad = true end
                    end
                    if bad then note = "search in the list kept a wrong option or none" end
                    stats.popupSearches += 1
                    Sim.input.typeText(search, "", false)
                    Sim.run(0.2)
                    opts = namedAll(list, "Option")
                else
                    note = "list search did not take focus"
                end
            end
            if #opts == 0 then
                local close = named(panel, "Close")
                if close then U.tap(close) Sim.run(0.2) end
                if U.prop(L.overlay, "Visible") then note = note .. "; close button did not close an empty list" end
            else
                local pick = opts[math.min(2, #opts)]
                local pickText = labelText(pick)
                U.scrollIntoView(pick)
                local okp, whyp = U.reachable(pick)
                if okp then
                    U.tap(pick)
                    Sim.run(0.5)
                    if U.prop(L.overlay, "Visible") then note = note .. (note ~= "" and "; " or "") .. "list stayed open after picking" end
                    if entry and tostring(entry.obj.Get()) ~= tostring(pickText) then
                        note = note .. (note ~= "" and "; " or "") .. "picked " .. tostring(pickText) .. " but the value is " .. tostring(entry.obj.Get())
                    end
                else
                    note = note .. (note ~= "" and "; " or "") .. "option not tappable: " .. tostring(whyp)
                    L.closePop()
                end
            end
        end
        if L.pop then L.closePop() end
        local rb = named(row, "Refresh")
        if rb and U.visibleChain(row) then
            U.scrollIntoView(row)
            if U.reachable(rb) then U.tap(rb) Sim.run(0.4) end
            if L.pop then note = note .. (note ~= "" and "; " or "") .. "refresh opened the list" L.closePop() end
        end
        if entry and before ~= nil and entry.obj.Get() ~= before then pcall(entry.obj.Set, before) end
    elseif kind == "textbox" then
        U.tap(target)
        Sim.run(0.1)
        if Sim.focusedTextBox == target then
            Sim.input.typeText(nil, guessText(target), true)
        else
            note = "textbox did not take focus on tap"
        end
        Sim.run(0.5)
    end
    stats.tapped += 1
    if entry and (kind == "slider" or kind == "dropdown") and entry.obj.Get() ~= original then
        pcall(entry.obj.Set, original)
        Sim.run(0.2)
    end
    local newErr = {}
    for i = e0 + 1, #Sim.errors do newErr[#newErr + 1] = "uncaught: " .. Sim.errors[i].msg end
    for i = h0 + 1, #errLines do
        if isRealError(errLines[i].msg) then newErr[#newErr + 1] = "hub: " .. errLines[i].msg end
    end
    if note ~= "" or #newErr > 0 then problem(key, kind, note, newErr) end
    Sim.ctx = nil
end

local onlyTab
if Sim.options.tab then
    onlyTab = {}
    for nm in string.gmatch(Sim.options.tab, "[^,]+") do onlyTab[nm] = true end
end
print(fmt("tabs %d, controls indexed %d, viewport %s, window %s", #L.tabs, #L.index, tostring(Sim.viewport), tostring(U.prop(main, "Size"))))
if Sim.options.controls ~= "0" then
    for _, t in ipairs(L.tabs) do
        if not onlyTab or onlyTab[t.name] then
            Sim.ctx = "tab " .. t.name
            if not U.prop(main, "Visible") then W.SetVisible(true) Sim.run(0.3) end
            U.scrollIntoView(t.btn)
            local okT, whyT = U.reachable(t.btn)
            if not okT then print("TAB NOT TAPPABLE: " .. t.name .. " " .. tostring(whyT)) end
            U.tap(t.btn)
            Sim.run(0.3)
            if L.current ~= t or not U.prop(t.page, "Visible") then print("TAB DID NOT OPEN ITS PAGE: " .. t.name) L.select(t) Sim.run(0.2) end
            local function ordered(parent)
                local list = {}
                for i, c in ipairs(U.kids(parent)) do if D[c].info.isA.GuiObject then list[#list + 1] = { c = c, i = i } end end
                table.sort(list, function(p, q)
                    local lp, lq = U.prop(p.c, "LayoutOrder"), U.prop(q.c, "LayoutOrder")
                    if lp ~= lq then return lp < lq end
                    return p.i < q.i
                end)
                return list
            end
            -- rows sit in shared panels ("group")
            local rows = {}
            for _, r in ipairs(ordered(t.page)) do
                if name(r.c) == "group" then
                    for _, x in ipairs(ordered(r.c)) do rows[#rows + 1] = x end
                else
                    rows[#rows + 1] = r
                end
            end
            local t0 = __host.clock()
            for _, r in ipairs(rows) do
                if D[r.c] and not D[r.c].destroyed then act(t, r.c) end
                if L.pop then L.closePop() end
                if L.searching then L.closeSearch() end
                if not U.visibleChain(t.page) then
                    if not U.prop(main, "Visible") then W.SetVisible(true) Sim.run(0.2) end
                    if not U.prop(t.page, "Visible") then L.select(t) Sim.run(0.3) end
                end
            end
            print(fmt("tab %-20s rows %3d  (%.1fs real, t=%.0f)", t.name, #rows, __host.clock() - t0, Sim.now))
        end
    end
end

-- ---------------------------------------------------------------------------
-- the window itself
-- ---------------------------------------------------------------------------
local checks = {}
local function check(label, ok, detail)
    checks[#checks + 1] = { label = label, ok = ok and true or false, detail = detail }
end
if Sim.options.only ~= "controls" then -- only=controls: the window checks run on their own
Sim.ctx = "window"
if not U.prop(main, "Visible") then W.SetVisible(true) Sim.run(0.3) end
L.select(L.tabs[1])
Sim.run(0.3)

-- search: open, type, tap a result, land on the control
do
    U.tap(L.searchBtn)
    Sim.run(0.2)
    check("search opens", L.searching and U.prop(L.searchBar, "Visible") and U.prop(L.results, "Visible"))
    check("search box takes focus", Sim.focusedTextBox == L.searchBox)
    Sim.input.typeText(L.searchBox, "walk speed", false)
    Sim.run(0.4)
    local res = namedAll(L.results, "Result")
    check("search finds 'walk speed'", #res > 0, #res .. " results")
    if #res > 0 then
        local want
        for _, e in ipairs(L.index) do
            if string.find(string.lower(e.name), "walk speed", 1, true) then want = e break end
        end
        U.tap(res[1])
        Sim.run(0.6)
        check("tapping a result closes the search", not L.searching and not U.prop(L.results, "Visible"))
        if want then
            check("result opens its tab", L.current == want.tab, L.current and L.current.name)
            local r, pr = U.rect(want.row), U.rect(want.tab.page)
            check("result scrolls its row into view", r.y >= pr.y - 1 and r.y + r.h <= pr.y + pr.h + 1, fmt("row y %d..%d page %d..%d", r.y, r.y + r.h, pr.y, pr.y + pr.h))
        end
    end
    -- the last control of a long page that has not been open yet: the jump has to scroll all the way
    local deep
    for _, e in ipairs(L.index) do
        if e.tab.name == "Farm" and e.kind ~= "section" then deep = e end
    end
    U.tap(L.searchBtn)
    Sim.run(0.2)
    Sim.input.typeText(L.searchBox, deep.name, false)
    Sim.run(0.4)
    local hit
    for _, r in ipairs(namedAll(L.results, "Result")) do
        for _, c in ipairs(U.descendants(r)) do
            if not hit and D[c].className == "TextLabel" and U.prop(c, "Text") == deep.name then hit = r end
        end
    end
    check("search finds the last control of the Farm page", hit ~= nil, deep.name)
    if hit then
        U.scrollIntoView(hit)
        U.tap(hit)
        Sim.run(0.6)
        local r, pr = U.rect(deep.row), U.rect(deep.tab.page)
        check("and scrolls all the way to it", L.current == deep.tab and r.y >= pr.y - 1 and r.y + r.h <= pr.y + pr.h + 1,
            fmt("row y %d..%d page %d..%d", r.y, r.y + r.h, pr.y, pr.y + pr.h))
        local b, sr = U.rect(deep.tab.btn), U.rect(L.side)
        check("and shows its tab in the sidebar", b.y >= sr.y - 1 and b.y + b.h <= sr.y + sr.h + 1, fmt("button y %d..%d sidebar %d..%d", b.y, b.y + b.h, sr.y, sr.y + sr.h))
    end
    if hit and deep.sec then
        deep.sec.set(true)
        L.select(L.tabs[1])
        Sim.run(0.2)
        U.tap(L.searchBtn)
        Sim.run(0.2)
        Sim.input.typeText(L.searchBox, deep.name, false)
        Sim.run(0.4)
        local again
        for _, r in ipairs(namedAll(L.results, "Result")) do
            for _, c in ipairs(U.descendants(r)) do
                if not again and D[c].className == "TextLabel" and U.prop(c, "Text") == deep.name then again = r end
            end
        end
        U.scrollIntoView(again)
        U.tap(again)
        Sim.run(0.6)
        local r, pr = U.rect(deep.row), U.rect(deep.tab.page)
        check("a hit in a folded section unfolds it", not deep.sec.collapsed and r.h > 0 and r.y >= pr.y - 1 and r.y + r.h <= pr.y + pr.h + 1,
            fmt("row y %d..%d page %d..%d", r.y, r.y + r.h, pr.y, pr.y + pr.h))
    end
    U.tap(L.searchBtn)
    Sim.run(0.2)
    Sim.input.typeText(L.searchBox, "zzqqxx", false)
    Sim.run(0.4)
    check("search with no match shows no results", #namedAll(L.results, "Result") == 0)
    Sim.input.typeText(L.searchBox, "farm", false)
    Sim.run(0.4)
    local nres = #namedAll(L.results, "Result")
    check("search 'farm' lists many", nres >= 10, nres .. " results")
    U.tap(L.searchBtn)
    Sim.run(0.2)
    check("search button closes the search", not L.searching and U.prop(L.current.page, "Visible"))
end

-- pop-up list: a tap outside the panel closes it without picking
do
    local e = regEntry("Misc/Colour theme")
    check("theme list exists", e ~= nil)
    if e then
        W.SelectTab("Misc")
        Sim.run(0.3)
        local row
        for _, x in ipairs(L.index) do if x.obj == e.obj then row = x.row end end
        U.scrollIntoView(row)
        U.tap(named(row, "Open"))
        Sim.run(0.3)
        check("theme list opens", L.pop ~= nil and U.prop(L.overlay, "Visible"))
        local mr = U.rect(main)
        U.tapAt(mr.x + 6, mr.y + mr.h - 6)
        Sim.run(0.3)
        check("tap outside closes the list", L.pop == nil and not U.prop(L.overlay, "Visible"))
        check("tap outside picks nothing", e.obj.Get() == "Crimson", tostring(e.obj.Get()))
    end
end

-- themes: every palette paints the window
do
    local T = hub.Theme
    for _, nm in ipairs(W.ThemeNames()) do
        W.SetTheme(nm)
        Sim.run(0.1)
        local p = L.themes[nm]
        check("theme " .. nm .. " applies", T.Bg == p.Bg and U.prop(L.body, "BackgroundColor3") == p.Bg and U.prop(L.tools, "BackgroundColor3") == p.Element)
    end
    W.SetTheme("Crimson")
    Sim.run(0.1)
end

-- sidebar: icons only and back, from Misc
do
    local e = regEntry("Misc/Sidebar")
    local wide = Sim.viewport.X >= 700
    e.obj.Set("Icons only")
    Sim.run(0.2)
    check("Misc sidebar list makes the sidebar compact", L.mini == true and U.rect(L.side).w < 80 * L.scale.Scale, fmt("w=%d", U.rect(L.side).w))
    U.scrollIntoView(L.tabs[1].btn)
    U.tap(L.tabs[1].btn)
    Sim.run(0.3)
    check("a compact tab button opens its tab", L.current == L.tabs[1])
    e.obj.Set("Full")
    Sim.run(0.2)
    check("and gives the names back", wide == false or (L.mini == false and U.rect(L.side).w > 100), fmt("w=%d", U.rect(L.side).w))
end

-- looks: every icon is in the image, every text of every tab fits its box, the window leaves Roblox's buttons free
do
    local missing, seen = {}, 0
    for _, d in ipairs(U.descendants(L.main.Parent)) do
        local ic = string.match(name(d), "^icon:(.+)$")
        if ic then
            seen += 1
            if not L.art.index[ic] then missing[#missing + 1] = ic end
        end
    end
    check("every icon exists", #missing == 0, #missing == 0 and seen .. " icons" or table.concat(missing, ", "))
    local bad = {}
    for _, t in ipairs(L.tabs) do
        L.select(t)
        Sim.run(0.6)
        for _, p in ipairs(U.textProblems(main)) do bad[#bad + 1] = fmt("%s: %s '%s' (%d of %d)", t.name, p[3], string.sub(p[2], 1, 40), p[4], p[5]) end
    end
    check("every text fits its box", #bad == 0, #bad == 0 and "28 tabs" or table.concat(bad, "; "))
    local m = U.rect(main)
    check("the window is on screen", m.x >= 0 and m.y >= 0 and m.x + m.w <= Sim.viewport.X + 1 and m.y + m.h <= Sim.viewport.Y + 1, fmt("%d,%d %dx%d", m.x, m.y, m.w, m.h))
    check("the window leaves Roblox's top left buttons free", m.x >= 104 or m.y >= 56, fmt("%d,%d", m.x, m.y))
end

-- heights: the hub counts them itself. Each panel must be as high as its rows, each page's canvas as long as its content
do
    local k = L.scale.Scale
    local function longest(t)
        local worst, where = 0, ""
        local pr = U.rect(t.page)
        t.page.CanvasPosition = Sim.genv.Vector2.new(0, 0)
        Sim.run(0.05)
        local last = 0
        for _, b in ipairs(U.kids(t.page)) do
            if D[b].info.isA.GuiObject and U.prop(b, "Visible") then
                local r = U.rect(b)
                last = math.max(last, (r.y + r.h - pr.y) / k)
                if name(b) == "group" then
                    local inner = 0
                    for _, x in ipairs(U.kids(b)) do
                        if D[x].info.isA.GuiObject then inner = math.max(inner, (U.rect(x).y + U.rect(x).h - r.y) / k) end
                    end
                    if math.abs(inner - r.h / k) > math.abs(worst) then worst, where = r.h / k - inner, "panel" end
                end
            end
        end
        local off = U.prop(t.page, "CanvasSize").Y.Offset - (last + 26)
        if math.abs(off) > math.abs(worst) then worst, where = off, "page" end
        return worst, where
    end
    local bad = {}
    local function measure(tag)
        for _, t in ipairs(L.tabs) do
            L.select(t)
            Sim.run(0.3)
            local off, where = longest(t)
            if math.abs(off) > 1 then bad[#bad + 1] = fmt("%s %s: %s off by %.1f", tag, t.name, where, off) end
        end
    end
    measure("open")
    local folded = {}
    for _, e in ipairs(L.index) do if e.kind == "section" then folded[#folded + 1] = e end end
    local function tapThird()
        for i, e in ipairs(folded) do
            if i % 3 == 1 then
                L.select(e.tab)
                Sim.run(0.1)
                U.scrollIntoView(e.row)
                U.tap(e.row)
            end
        end
    end
    tapThird()
    measure("folded")
    tapThird()
    measure("unfolded")
    check("every counted height is right", #bad == 0, #bad == 0 and fmt("%d tabs, scale %.2f", #L.tabs, k) or table.concat(bad, "; "))
    L.select(L.tabs[1])
    Sim.run(0.2)
end

-- console: the preview shows the newest line and lets the page scroll; a tap opens the whole log
do
    W.SelectTab("Console")
    Sim.run(0.7)
    local function lines(n, what)
        for i = 1, n do hub.Log.add("info", what .. " " .. i) end
        Sim.run(1.2)
    end
    lines(40, "line")
    local well
    for _, d in ipairs(U.descendants(L.current.page)) do if name(d) == "Log" then well = d end end
    local text
    for _, c in ipairs(U.kids(well)) do if D[c].className == "TextLabel" then text = c end end
    local wr, tr = U.rect(well), U.rect(text)
    check("the log preview ends with the newest line", string.find(U.prop(text, "Text"), "line 40[^\n]*$") ~= nil
        and tr.y + tr.h <= wr.y + wr.h + 0.5 and tr.y + tr.h >= wr.y + wr.h - 12 * L.scale.Scale, fmt("text ends at %.0f, panel at %.0f", tr.y + tr.h, wr.y + wr.h))
    local page = L.current.page
    page.CanvasPosition = Sim.genv.Vector2.new(0, 0)
    Sim.run(0.1)
    local cx, cy = U.center(well)
    if U.mouse then
        Sim.input.wheel(cx, cy, false)
        Sim.run(0.1)
    else
        U.drag(cx, cy, cx, cy - 50, 6, 0.2)
    end
    check("a swipe (or the wheel) over the log scrolls the page", U.prop(page, "CanvasPosition").Y > 20 and L.pop == nil, tostring(U.prop(page, "CanvasPosition").Y))
    page.CanvasPosition = Sim.genv.Vector2.new(0, 0)
    Sim.run(0.1)
    U.tap(well)
    Sim.run(0.4)
    check("a tap opens the whole log", L.pop ~= nil and L.pop.log ~= nil and U.prop(L.overlay, "Visible"))
    if L.pop and L.pop.box then
        local box = L.pop.box
        local function left() -- how far the end of the text is below the visible part
            local l
            for _, c in ipairs(U.kids(box)) do if D[c].className == "TextLabel" then l = c end end
            return U.rect(l).y + U.rect(l).h - U.rect(box).y - U.rect(box).h
        end
        check("the open log shows the newest line", math.abs(left()) <= 2, fmt("%.0f px left", left()))
        lines(12, "more")
        check("and follows it", math.abs(left()) <= 2, fmt("%.0f px left", left()))
        local bx, by = U.center(box)
        if U.mouse then
            for _ = 1, 2 do Sim.input.wheel(bx, by, true) end
            Sim.run(0.1)
        else
            U.drag(bx, by - 40, bx, by + 60, 8, 0.25)
        end
        local before = U.prop(box, "CanvasPosition").Y
        lines(5, "later")
        check("scrolled up, the log stays where you read", U.prop(box, "CanvasPosition").Y == before and left() > 40, fmt("%.0f -> %.0f", before, U.prop(box, "CanvasPosition").Y))
        local texts = U.textProblems(L.pop.holder)
        check("the open log's texts fit", #texts == 0, #texts > 0 and string.sub(texts[1][2], 1, 60) or nil)
        U.tap(named(L.pop.panel, "Close"))
        Sim.run(0.3)
        check("its close button closes it", L.pop == nil and not U.prop(L.overlay, "Visible"))
    end
    -- far more text than a label can draw (16384 characters), in letters of two bytes
    local shown = hub.State.logLines
    hub.State.logLines = 150
    for i = 1, 150 do hub.Log.add("info", "long " .. i .. " " .. string.rep("\u{E9}", 130) .. " end " .. i) end
    Sim.run(1.2)
    local small = Sim.stripRich(U.prop(text, "Text"))
    check("a very long log: the preview stays short and ends with the newest line", #small <= 2500 and utf8.len(small) ~= nil and string.find(small, "end 150$") ~= nil, fmt("%d bytes", #small))
    U.tap(well)
    Sim.run(0.5)
    if L.pop and L.pop.box then
        local l
        for _, c in ipairs(U.kids(L.pop.box)) do if D[c].className == "TextLabel" then l = c end end
        local all = Sim.stripRich(U.prop(l, "Text"))
        local lr, br = U.rect(l), U.rect(L.pop.box)
        check("a very long log: the whole view fits a label and shows the newest line", #all <= 16384 and #all > 8000 and utf8.len(all) ~= nil and string.find(all, "end 150$") ~= nil
            and math.abs(lr.y + lr.h - br.y - br.h) <= 2, fmt("%d bytes, %.0f px left", #all, lr.y + lr.h - br.y - br.h))
        U.tap(named(L.pop.panel, "Close"))
        Sim.run(0.3)
    end
    hub.State.logLines = shown
    L.select(L.tabs[1])
    Sim.run(0.3)
end

-- a long list opens at the option that is chosen, however far down it is
do
    local best
    for _, e in ipairs(L.index) do
        if e.kind == "dropdown" and e.tab.name == "Farm" and e.name == "Mob" then best = e end
    end
    local function open()
        W.SelectTab(best.tab.name)
        Sim.run(0.4)
        U.scrollIntoView(best.row)
        U.tap(named(best.row, "Open"))
        Sim.run(0.5)
    end
    open()
    local before, original, opts = best.obj.Get(), L.pop.spec.opts, {}
    L.closePop()
    for i = 1, 40 do opts[i] = "Option number " .. i end
    best.obj.SetOptions(opts)
    for _, n in ipairs({ 40, 20, 1 }) do
        best.obj.Set(opts[n], true)
        open()
        local list, row = named(L.pop.panel, "List"), nil
        for _, o in ipairs(namedAll(list, "Option")) do
            for _, c in ipairs(U.kids(o)) do if D[c].className == "TextLabel" and U.prop(c, "Text") == opts[n] then row = o end end
        end
        local r, lr = U.rect(row), U.rect(list)
        check("a list of 40 opens at the chosen option, number " .. n, r.y >= lr.y - 1 and r.y + r.h <= lr.y + lr.h + 1, fmt("row y %.0f..%.0f list %.0f..%.0f", r.y, r.y + r.h, lr.y, lr.y + lr.h))
        L.closePop()
        Sim.run(0.2)
    end
    open()
    best.obj.SetOptions({ "One", "Two", "Three" })
    Sim.run(0.1)
    check("an open list takes new options", #namedAll(named(L.pop.panel, "List"), "Option") == 3)
    L.closePop()
    best.obj.SetOptions(original)
    best.obj.Set(before, true)
    L.select(L.tabs[1])
    Sim.run(0.3)
end

-- drag the window by its header, then resize it from the corner
do
    local p0 = U.prop(main, "Position")
    local hr = U.rect(L.header)
    local x, y = hr.x + hr.w * 0.35, hr.y + hr.h / 2
    U.drag(x, y, x - 40, y + 25, 8, 0.3)
    local p1 = U.prop(main, "Position")
    check("header drag moves the window", p1.X.Offset ~= p0.X.Offset or p1.Y.Offset ~= p0.Y.Offset, tostring(p0) .. " -> " .. tostring(p1))
    local s0 = U.prop(main, "Size")
    local gr = U.rect(L.grip)
    local gx, gy = gr.x + gr.w / 2, gr.y + gr.h / 2
    U.drag(gx, gy, gx - 120, gy - 40, 8, 0.3)
    local s1 = U.prop(main, "Size")
    check("corner drag resizes the window", s1.X.Offset < s0.X.Offset and s1.Y.Offset < s0.Y.Offset, tostring(s0) .. " -> " .. tostring(s1))
    check("window size saved", type(L.prefs.size) == "table" and L.prefs.size[1] == s1.X.Offset)
    W.ResetLayout()
    Sim.run(0.2)
    local s2 = U.prop(main, "Size")
    check("reset restores the fitted size", s2.X.Offset >= s0.X.Offset - 1, tostring(s2))
end

-- ball: tap hides, tap shows
do
    check("ball is visible and clear of the open window", U.prop(main, "Visible") and U.prop(L.ball, "Visible") and (function()
        local b, m = U.rect(L.ball), U.rect(main)
        return not (b.x < m.x + m.w and b.x + b.w > m.x and b.y < m.y + m.h and b.y + b.h > m.y)
    end)())
    U.tap(L.ball)
    Sim.run(0.3)
    check("ball tap hides the window", not U.prop(main, "Visible") and U.prop(L.ball, "Visible"))
    check("hidden window reports no tab showing", not W.Showing(L.current.name))
    U.tap(L.ball)
    Sim.run(0.4)
    check("ball tap shows the window", U.prop(main, "Visible"))
    -- hidden and shown again faster than the opening animation: the window must not creep away from its place
    local at = U.prop(main, "Position")
    for _ = 1, 6 do
        W.SetVisible(false)
        W.SetVisible(true)
        Sim.run(0.05)
    end
    Sim.run(0.4)
    check("hiding and showing it quickly leaves the window in its place", U.prop(main, "Position") == at, tostring(at) .. " -> " .. tostring(U.prop(main, "Position")))
    local b0 = U.prop(L.ball, "Position")
    local br = U.rect(L.ball)
    U.drag(br.x + br.w / 2, br.y + br.h / 2, br.x + br.w / 2 + 80, br.y + br.h / 2 + 50, 8, 0.3)
    local b1 = U.prop(L.ball, "Position")
    check("ball drag moves it without toggling", b1 ~= b0 and U.prop(main, "Visible"), tostring(b0) .. " -> " .. tostring(b1))
end

-- the minus button hides the window and ends an open search; the RightShift key brings it back
do
    U.tap(L.searchBtn)
    Sim.run(0.3)
    U.tap(L.minBtn)
    Sim.run(0.3)
    check("the minus button hides the window and ends the search", not U.prop(main, "Visible") and not L.searching)
    Sim.input.keyDown("RightShift")
    Sim.input.keyUp("RightShift")
    Sim.run(0.4)
    check("RightShift shows it again, with its page", U.prop(main, "Visible") and U.prop(L.current.page, "Visible"))
end

-- another screen size (a turned phone, a resized game window): the window and the ball stay on it, also when you had
-- moved and resized the window yourself
do
    local vp = Sim.viewport
    local function inside(i)
        local r = U.rect(i)
        return r.x >= -0.5 and r.y >= -0.5 and r.x + r.w <= Sim.viewport.X + 0.5 and r.y + r.h <= Sim.viewport.Y + 0.5, fmt("%.0f,%.0f %.0fx%.0f", r.x, r.y, r.w, r.h)
    end
    for _, mode in ipairs({ "fitted", "moved and resized" }) do
        if mode ~= "fitted" then
            local g = U.rect(L.grip)
            U.drag(g.x + g.w / 2, g.y + g.h / 2, g.x + g.w / 2 - 60, g.y + g.h / 2 - 30, 6, 0.2)
            local hr = U.rect(L.header)
            U.drag(hr.x + hr.w * 0.35, hr.y + hr.h / 2, hr.x + hr.w * 0.35 + 900, hr.y + hr.h / 2 + 600, 8, 0.3)
        end
        for _, v in ipairs({ { vp.Y, vp.X }, { 640, 330 }, { 1600, 900 }, { vp.X, vp.Y } }) do
            Sim.setViewport(v[1], v[2])
            Sim.run(0.3)
            local a, da = inside(main)
            local b, db = inside(L.ball)
            local texts = U.textProblems(L.header)
            check(fmt("%s, on a %dx%d screen: window and ball stay on it", mode, v[1], v[2]), a and b and #texts == 0, da .. "; ball " .. db .. (#texts > 0 and "; text " .. texts[1][2] or ""))
        end
    end
    W.ResetLayout()
    Sim.run(0.2)
end

-- toasts lie beside the window where there is room and get another width when it hides; their texts must still fit
do
    while #L.toasts > 0 do L.dropToast(L.toasts[1]) end
    W.Notify("A long message", "This text is long enough to need several lines in a narrow toast, and fewer when there is more room for it.", "err")
    Sim.run(0.4)
    local w0, p0 = L.toastWidth, U.textProblems(L.toastHolder)
    W.SetVisible(false)
    Sim.run(0.3)
    local w1, p1 = L.toastWidth, U.textProblems(L.toastHolder)
    W.SetVisible(true)
    Sim.run(0.3)
    check("a toast's text fits with the window open and hidden", #p0 == 0 and #p1 == 0 and #U.textProblems(L.toastHolder) == 0, fmt("width %d and %d", w0, w1))
    L.dropToast(L.toasts[1])
end

-- an error in a feature behind a button is shown and logged, not swallowed
do
    local b = Sim.genv.Instance.new("TextButton")
    b.Size = Sim.genv.UDim2.fromOffset(120, 40)
    b.Position = Sim.genv.UDim2.fromOffset(20, 20)
    b.ZIndex = 90
    b.Parent = main
    L.tap(b, nil):Connect(function() error("test error", 0) end)
    U.tap(b)
    Sim.run(0.3)
    local last = L.toasts[#L.toasts]
    local logged = false
    for i = math.max(1, #hub.Log.lines - 5), #hub.Log.lines do logged = logged or hub.Log.lines[i] == "[err] test error" end
    check("an error behind a button is shown and logged", last and string.find(last.text, "test error", 1, true) ~= nil and logged, last and last.text)
    b:Destroy()
    while #L.toasts > 0 do L.dropToast(L.toasts[1]) end
end

-- the pointer of a PC lights up what it is on
if U.mouse then
    W.SelectTab("Player")
    Sim.run(0.4)
    local row
    for _, e in ipairs(L.index) do if e.tab.name == "Player" and e.kind == "toggle" and not row then row = e.row end end
    U.scrollIntoView(row)
    local function lit(i) local h = named(i, "hl") return h ~= nil and U.prop(h, "BackgroundTransparency") < 0.99 end
    local x, y = U.center(row)
    Sim.input.mouseMove(x, y)
    Sim.run(0.3)
    local on = lit(row)
    Sim.input.mouseMove(2, 2)
    Sim.run(0.3)
    check("a row lights up under the pointer and goes dark again", on and not lit(row))
    local tab
    for _, o in ipairs(L.tabs) do
        local r, sr = U.rect(o.btn), U.rect(L.side)
        if o ~= L.current and r.y >= sr.y and r.y + r.h <= sr.y + sr.h then tab = o end
    end
    Sim.input.mouseMove(U.center(tab.btn))
    Sim.run(0.1)
    on = U.prop(tab.btn, "BackgroundTransparency") < 0.99
    Sim.input.mouseMove(U.center(L.minBtn))
    Sim.run(0.1)
    local face = named(L.minBtn, "face")
    check("so do the tabs and the header's buttons", on and U.prop(tab.btn, "BackgroundTransparency") == 1 and U.prop(face, "BackgroundTransparency") < 0.99)
    Sim.input.mouseMove(2, 2)
    Sim.run(0.1)
    check("and they go dark too", U.prop(face, "BackgroundTransparency") == 1)
    L.select(L.tabs[1])
    Sim.run(0.2)
end

-- a tab as a search result; a tab picked in the sidebar while a search is open
do
    local function find(q)
        U.tap(L.searchBtn)
        Sim.run(0.2)
        Sim.input.typeText(L.searchBox, q, false)
        Sim.run(0.4)
        return namedAll(L.results, "Result")[1]
    end
    U.tap(find("server finder"))
    Sim.run(0.4)
    check("a tab found by the search opens", not L.searching and L.current.name == "Server Finder" and U.prop(L.current.page, "Visible"), L.current.name)
    find("speed")
    local tab = L.tabs[1]
    U.scrollIntoView(tab.btn)
    U.tap(tab.btn)
    Sim.run(0.4)
    check("a tab picked during a search ends the search", not L.searching and L.current == tab and U.prop(tab.page, "Visible") and not U.prop(L.results, "Visible"), L.current.name)
end

-- the Info page while you have no character (just died, still loading)
do
    W.SelectTab("Info")
    local errs = #Sim.errors
    local char = Sim.world.character
    char.Humanoid.Health = 0
    Sim.run(1.5)
    local hasNone = Sim.genv.game:GetService("Players").LocalPlayer.Character
    Sim.genv.game:GetService("Players").LocalPlayer.Character = nil
    Sim.run(1.5)
    local text = ""
    for _, c in ipairs(U.descendants(L.current.page)) do
        if D[c].className == "TextLabel" then text = text .. "|" .. tostring(U.prop(c, "Text")) end
    end
    check("Info without a character says so", string.find(text, "no character", 1, true) ~= nil and #Sim.errors == errs, (#Sim.errors - errs) .. " errors")
    Sim.genv.game:GetService("Players").LocalPlayer.Character = hasNone
    Sim.run(7)
    check("and goes on after the respawn", Sim.world.character.Humanoid.Health > 0 and #Sim.errors == errs, (#Sim.errors - errs) .. " errors")
end

-- small helpers
check("unknown names are refused", W.SetTheme("nope") == false and W.SelectTab("nope") == false and W.CurrentTab() == L.current.name)
check("big numbers are short", L.short(950) == "950" and L.short(1234567) == "1.23M" and L.short(12345678) == "12.3M" and L.short(123456789) == "123M" and L.short(2.5e9) == "2.50B",
    L.short(1234567) .. " " .. L.short(12345678) .. " " .. L.short(123456789) .. " " .. L.short(2.5e9))

-- toasts: four at most, repeats count up, a finger goes through them, none covers a header button
do
    while #L.toasts > 0 do L.dropToast(L.toasts[1]) end
    for i = 1, 6 do W.Notify("Test " .. i, "message " .. i, i % 2 == 0 and "warn" or "info") end
    Sim.run(0.3)
    local cap = L.maxToasts or 4
    check("toast stack stops at its cap", #L.toasts == cap, #L.toasts .. " shown, cap " .. cap)
    local fits = true
    for _, tt in ipairs(L.toasts) do
        local tr = U.rect(tt.frame)
        if tr.y + tr.h > Sim.viewport.Y then fits = false end
    end
    check("every toast is on screen", fits)
    W.Notify("Test 6", "message 6", "warn")
    Sim.run(0.3)
    local last = L.toasts[#L.toasts]
    check("a repeat counts up instead of stacking", #L.toasts == cap and last.count == 2, last and ("count " .. tostring(last.count)))
    local through = true
    for _, tt in ipairs(L.toasts) do
        local x, y = U.center(tt.frame)
        local _, sinker = Sim.input.hitChain(x, y)
        if sinker and (sinker == L.toastHolder or Sim.isDescendantOf(sinker, L.toastHolder)) then through = false end
    end
    check("a tap on a toast reaches what is under it", through)
    local covered = 0
    for _, b in ipairs({ L.minBtn, L.searchBtn, L.stopBtn }) do
        local br = U.rect(b)
        for _, tt in ipairs(L.toasts) do
            local tr = U.rect(tt.frame)
            if br.x < tr.x + tr.w and br.x + br.w > tr.x and br.y < tr.y + tr.h and br.y + br.h > tr.y then covered += 1 break end
        end
    end
    check("no toast covers a header button", covered == 0, covered .. " covered")
    Sim.run(7)
    check("toasts expire", #L.toasts == 0, #L.toasts .. " left")
end

-- STOP: one tap arms it, the second within 2.5 s calls panic
do
    local calls = 0
    local orig = hub.X.panic
    hub.X.panic = function(...) calls += 1 return orig(...) end
    U.tap(L.stopBtn)
    Sim.run(0.3)
    check("one STOP tap only arms", calls == 0)
    U.tap(L.stopBtn)
    Sim.run(0.3)
    check("second STOP tap stops everything", calls == 1)
    Sim.run(3)
    U.tap(L.stopBtn)
    Sim.run(3)
    check("an armed STOP expires", calls == 1 and L.stopArmed == nil)
    hub.X.panic = orig
end

-- fly buttons (phones have no Space key): hold to rise, also when the thumb slides off the button; letting go stops it
if Sim.device.touch then
    local fly, ui = regEntry("Player/Fly"), hub.UI
    local function height() return Sim.world.character.HumanoidRootPart.Position.Y end
    fly.obj.Set(true)
    Sim.run(0.8)
    check("the fly buttons come with Fly", U.prop(ui.flyUp, "Visible") and U.prop(ui.flyDown, "Visible"))
    for _, spec in ipairs({ { ui.flyUp, 1, "up" }, { ui.flyDown, -1, "down" } }) do
        local y0 = height()
        local x, y = U.center(spec[1])
        local h = Sim.input.touchBegin(x, y)
        Sim.run(0.3)
        Sim.input.touchMove(h, x - 120, y)
        Sim.run(0.3)
        Sim.input.touchEnd(h)
        Sim.run(0.2)
        local y1 = height()
        Sim.run(0.5)
        check("holding " .. spec[3] .. " flies " .. spec[3], (y1 - y0) * spec[2] > 5, fmt("%.0f -> %.0f", y0, y1))
        check("letting go beside the button stops it", math.abs(height() - y1) < 1, fmt("%.1f -> %.1f", y1, height()))
    end
    fly.obj.Set(false)
    Sim.run(0.8)
    check("and leave with it", not U.prop(ui.flyUp, "Visible") and not U.prop(ui.flyDown, "Visible"))
end

-- a refresh button whose list cannot be read says so and keeps the old list; a text field can be filled by the hub
do
    local page = W.Tab("Test tab")
    local list = page.Dropdown("Test list", { "One", "Two" }, "One", nil, function() error("test refresh", 0) end)
    local box = page.TextBox("Test field", "nothing yet", nil)
    W.SelectTab("Test tab")
    Sim.run(0.4)
    while #L.toasts > 0 do L.dropToast(L.toasts[1]) end
    local tab = L.current
    local rb
    for _, c in ipairs(U.descendants(tab.page)) do if name(c) == "Refresh" then rb = c end end
    U.tap(rb)
    Sim.run(0.3)
    check("a failing refresh is reported, the list stays", #L.toasts == 1 and string.find(L.toasts[1].text, "could not be read again", 1, true) ~= nil and list.Get() == "One", #L.toasts .. " toasts")
    box.Set("filled in")
    check("a text field takes a value from the hub", box.Get() == "filled in")
    while #L.toasts > 0 do L.dropToast(L.toasts[1]) end
end

-- the status loop only works for the tab on screen
do
    W.SelectTab("Info")
    Sim.run(1)
    check("Showing(Info) while Info is open", W.Showing("Info") and not W.Showing("Farm"))
end
end

print("")
print(fmt("== controls exercised: %d, unreachable: %d, sections folded: %d, slider values typed: %d, list searches: %d",
    stats.tapped, stats.unreachable, stats.sectionsFolded, stats.typedSliders, stats.popupSearches))
local kinds = {}
for k, v in pairs(stats.kinds) do kinds[#kinds + 1] = k .. "=" .. v end
table.sort(kinds)
print("   kinds: " .. table.concat(kinds, " "))
print(fmt("== %d controls with problems", #results))
for _, r in ipairs(results) do
    print(fmt("-- %s [%s] %s", r.key, r.kind, r.note or ""))
    local seen = {}
    for _, e in ipairs(r.errs or {}) do
        if not seen[e] then seen[e] = true print("     " .. string.sub(e, 1, 300)) end
    end
end
local failed = 0
for _, c in ipairs(checks) do if not c.ok then failed += 1 end end
print(fmt("== window checks: %d, failed: %d", #checks, failed))
for _, c in ipairs(checks) do
    print(fmt("  %s  %s%s", c.ok and "ok  " or "FAIL", c.label, c.detail and ("  (" .. tostring(c.detail) .. ")") or ""))
end
print(string.format("== %d toasts shown; error toasts by control:", #toasts))
local seenT = {}
for _, tt in ipairs(toasts) do
    if tt.kind == "err" then
        local k = tt.title .. ": " .. tt.text
        if not seenT[k] then
            seenT[k] = true
            print(string.format("  [%s] %s", tostring(tt.ctx), string.sub(k, 1, 220)))
        end
    end
end
Sim.report.errors(60)
Sim.report.globals()
Sim.report.notes()
