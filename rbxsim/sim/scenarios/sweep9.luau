-- Taps through every tab and every control of the 9.0 interface like a finger on a phone, then checks the window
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
assert(L, "the 9.0 library does not export its internals")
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
    if kind == "PageHeader" or kind == "label" or kind == "log" or kind == "info" then return end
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
            if U.prop(r, "Visible") then note = "a row stayed visible after folding the section" break end
        end
        U.scrollIntoView(row)
        U.tap(row)
        Sim.run(0.2)
        for _, r in ipairs(rows) do
            if not U.prop(r, "Visible") then note = "a row stayed hidden after unfolding the section" break end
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
            local rows = {}
            for i, c in ipairs(U.kids(t.page)) do if D[c].info.isA.GuiObject then rows[#rows + 1] = { c = c, i = i } end end
            table.sort(rows, function(p, q)
                local lp, lq = U.prop(p.c, "LayoutOrder"), U.prop(q.c, "LayoutOrder")
                if lp ~= lq then return lp < lq end
                return p.i < q.i
            end)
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
    local e = regEntry("Misc/Theme")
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
        check("tap outside picks nothing", e.obj.Get() == "Ocean", tostring(e.obj.Get()))
    end
end

-- themes: every palette paints the window
do
    local T = hub.Theme
    for _, nm in ipairs(W.ThemeNames()) do
        W.SetTheme(nm)
        Sim.run(0.1)
        local p = L.themes[nm]
        check("theme " .. nm .. " applies", T.Bg == p.Bg and U.prop(main, "BackgroundColor3") == p.Bg and U.prop(L.side, "BackgroundColor3") == p.Panel)
    end
    W.SetTheme("Ocean")
    Sim.run(0.1)
end

-- sidebar: icons only and back
do
    U.tap(L.sideBtn)
    Sim.run(0.2)
    check("sidebar button makes the sidebar compact", L.mini == true and U.rect(L.side).w < 80, fmt("w=%d", U.rect(L.side).w))
    local e = regEntry("Misc/Sidebar")
    check("Misc sidebar list follows", e and e.obj.Get() == "Icons only", e and tostring(e.obj.Get()))
    U.tap(L.sideBtn)
    Sim.run(0.2)
    check("sidebar button restores the full sidebar", L.mini == false and U.rect(L.side).w > 100, fmt("w=%d", U.rect(L.side).w))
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
    local b0 = U.prop(L.ball, "Position")
    local br = U.rect(L.ball)
    U.drag(br.x + br.w / 2, br.y + br.h / 2, br.x + br.w / 2 + 80, br.y + br.h / 2 + 50, 8, 0.3)
    local b1 = U.prop(L.ball, "Position")
    check("ball drag moves it without toggling", b1 ~= b0 and U.prop(main, "Visible"), tostring(b0) .. " -> " .. tostring(b1))
end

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
    for _, b in ipairs({ L.minBtn, L.sideBtn, L.searchBtn, L.stopBtn }) do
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

-- the status loop only works for the tab on screen
do
    W.SelectTab("Info")
    Sim.run(1)
    check("Showing(Info) while Info is open", W.Showing("Info") and not W.Showing("Farm"))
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
