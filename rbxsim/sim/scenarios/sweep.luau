-- Taps through every tab and every control of the hub like a finger on a phone, and records what breaks.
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

local path = Sim.options.hub or "../BrandzHub8.lua"
local src = __host.readfile(path)
Sim.hubSource = src
local patched, n = string.gsub(src, "\nGENV%.BFHub = {", "\nGENV.__BZ_TEST = { win = win, State = State, Log = Log, X = X, Farm = Farm, QuestDB = QuestDB, UI = UI }\nGENV.BFHub = {", 1)
assert(n == 1, "test hook not applied")
Sim.execute(patched, "@" .. (string.match(path, "[^/]+$") or "hub.lua"))
Sim.hub = Sim.genv.__BZ_TEST
Sim.run(4)

local hub = Sim.hub
local gui = hub.X.hubGui
local function hubErrCount()
    local k = 0
    for _, l in ipairs(hub.Log.lines) do if string.sub(l, 1, 5) == "[err]" then k += 1 end end
    return k
end
-- the hub log keeps only 150 lines, so errors are also caught as they are added
local errLines = {}
do
    local add = hub.Log.add
    hub.Log.add = function(kind, msg)
        if kind == "err" then errLines[#errLines + 1] = { t = Sim.now, msg = tostring(msg), ctx = Sim.ctx } end
        return add(kind, msg)
    end
end

-- find the window parts
local main, tabList, content
for _, c in ipairs(U.kids(gui)) do
    if U.cls(c) == "Frame" then
        for _, cc in ipairs(U.kids(c)) do
            if U.cls(cc) == "UIScale" then main = c end
        end
    end
end
assert(main, "main window not found")
for _, c in ipairs(U.kids(main)) do
    if U.cls(c) == "ScrollingFrame" then tabList = c end
    if U.cls(c) == "Frame" then
        local pages = 0
        for _, cc in ipairs(U.kids(c)) do if U.cls(cc) == "ScrollingFrame" then pages += 1 end end
        if pages > 3 then content = c end
    end
end
assert(tabList and content, "sidebar/content not found")
local tabs, pages = {}, {}
for _, c in ipairs(U.kids(tabList)) do if U.cls(c) == "TextButton" then tabs[#tabs + 1] = c end end
table.sort(tabs, function(a, b) return U.prop(a, "LayoutOrder") < U.prop(b, "LayoutOrder") end)
for _, c in ipairs(U.kids(content)) do if U.cls(c) == "ScrollingFrame" then pages[#pages + 1] = c end end
print(fmt("tabs %d, pages %d, viewport %s", #tabs, #pages, tostring(Sim.viewport)))

local function classify(row)
    if U.cls(row) == "TextLabel" then return "section" end
    if U.cls(row) ~= "Frame" then return "other" end
    local hasTB, hasSF, hasGrad, textBtn, blankBtn, track, sliderHit = false, false, false, nil, nil, nil, nil
    for _, c in ipairs(U.kids(row)) do
        local k = U.cls(c)
        if k == "TextBox" then hasTB = c end
        if k == "ScrollingFrame" then hasSF = c end
        if k == "UIGradient" then hasGrad = true end
        if k == "TextButton" then
            if U.text(c) ~= "" then textBtn = textBtn or c else
                if U.prop(c, "Position").Y.Offset == 26 then sliderHit = c else blankBtn = blankBtn or c end
            end
        end
        if k == "Frame" then
            for _, cc in ipairs(U.kids(c)) do if U.cls(cc) == "Frame" then track = c end end
        end
    end
    if hasTB then return "textbox", hasTB end
    if hasSF then return "dropdown", blankBtn, hasSF, textBtn end
    if sliderHit then return "slider", sliderHit, track end
    if track and blankBtn then return "toggle", blankBtn, track end
    if hasGrad and blankBtn then return "bigbutton", blankBtn end
    if textBtn then return "button", textBtn end
    if #U.kids(row) > 0 then
        for _, c in ipairs(U.kids(row)) do if U.cls(c) == "TextLabel" then return "label", c end end
    end
    return "other"
end
local function nameOf(row, kind, a)
    if kind == "button" then return U.text(a) end
    for _, c in ipairs(U.kids(row)) do if U.cls(c) == "TextLabel" and U.text(c) ~= "" and U.text(c) ~= "v" then return U.text(c) end end
    return "?"
end

local skip = { unload = true }
-- registry values before the sweep, so every slider/dropdown goes back to its default after its test
local function regEntry(key)
    for _, e in ipairs(hub.win.Registry) do if e.key == key then return e end end
    return nil
end
local function isRealError(msg)
    return string.find(msg, "%.lua:%d+:") ~= nil or string.find(msg, "attempt to ") ~= nil or string.find(msg, "invalid argument") ~= nil
        or string.find(msg, "is not a valid member") ~= nil or string.find(msg, "Unable to ") ~= nil
end
local toasts = {}
do
    local n = hub.win.Notify
    hub.win.Notify = function(title, text, kind)
        toasts[#toasts + 1] = { t = Sim.now, title = tostring(title), text = tostring(text), kind = kind, ctx = Sim.ctx }
        return n(title, text, kind)
    end
end
local results = {}
local stats = { tapped = 0, unreachable = 0, kinds = {} }
local function guessText(tb)
    local ph = string.lower(U.prop(tb, "PlaceholderText") or "")
    if string.find(ph, "http") or string.find(ph, "webhook") then return "https://discord.com/api/webhooks/1/test" end
    if string.find(ph, "name") or string.find(ph, "user") or string.find(ph, "player") then return "Player_Alpha" end
    if string.find(ph, "code") then return "SUB2GAMERROBOT_EXP1" end
    if string.find(ph, "%d") or string.find(ph, "number") or string.find(ph, "seconds") or string.find(ph, "level") then return "5" end
    if string.find(ph, "job") or string.find(ph, "server") then return "00001001-0000-4000-8000-000000001eef" end
    return "test"
end

local function act(tabName, row)
    local kind, a, b, c = classify(row)
    stats.kinds[kind] = (stats.kinds[kind] or 0) + 1
    if kind == "section" or kind == "label" or kind == "other" then return end
    local name = nameOf(row, kind, a)
    local key = tabName .. "/" .. tostring(name)
    local lname = string.lower(tostring(name))
    if skip[lname] or string.find(lname, "unload", 1, true) then return end
    Sim.ctx = key
    local e0, h0 = #Sim.errors, #errLines
    if not U.scrollIntoView(row) then
        results[#results + 1] = { key = key, kind = kind, note = "could not scroll into view" }
        stats.unreachable += 1
        return
    end
    local target = a
    if kind == "textbox" then target = a end
    local ok, why = U.reachable(target)
    if not ok then
        results[#results + 1] = { key = key, kind = kind, note = "not tappable: " .. tostring(why) }
        stats.unreachable += 1
        return
    end
    local note = ""
    local entry = regEntry(tabName .. "/" .. tostring(name))
    local original = entry and entry.obj.Get()
    if kind == "button" or kind == "bigbutton" then
        U.tap(target)
        Sim.run(1.0)
    elseif kind == "toggle" then
        local before = U.prop(b, "BackgroundColor3")
        U.tap(target)
        Sim.run(1.2)
        local mid = U.prop(b, "BackgroundColor3")
        if mid == before then note = "toggle did not change on tap" end
        if U.reachable(target) then U.tap(target) else U.scrollIntoView(row) U.tap(target) end
        Sim.run(0.6)
    elseif kind == "slider" then
        local track = b
        local r = U.rect(track)
        local label
        for _, cc in ipairs(U.kids(row)) do if U.cls(cc) == "TextLabel" then label = cc end end
        local before = label and U.text(label)
        local y = r.y + r.h / 2
        U.drag(r.x + r.w * 0.2, y, r.x + r.w * 0.7, y, 8, 0.3)
        Sim.run(0.5)
        if label and U.text(label) == before then note = "slider value did not change on drag" end
    elseif kind == "dropdown" then
        local head, list = a, b
        local titleLbl
        for _, cc in ipairs(U.kids(row)) do if U.cls(cc) == "TextLabel" then titleLbl = titleLbl or cc end end
        local before = titleLbl and U.text(titleLbl)
        local okh, whyh = U.reachable(head)
        local hr0 = U.rect(row).h
        U.tap(head)
        Sim.run(0.7)
        local hr1 = U.rect(row).h
        U.scrollIntoView(row)
        local hr2 = U.rect(row).h
        local dbg = string.format(" [head reachable=%s %s, row h %d -> %d -> %d]", tostring(okh), tostring(whyh), hr0, hr1, hr2)
        local opts = {}
        for _, cc in ipairs(U.kids(list)) do if U.cls(cc) == "TextButton" then opts[#opts + 1] = cc end end
        table.sort(opts, function(p, q) return U.prop(p, "LayoutOrder") < U.prop(q, "LayoutOrder") end)
        if #opts == 0 then
            note = "dropdown has no options"
            U.tap(head)
        else
            local pick = opts[math.min(2, #opts)]
            U.scrollIntoView(row)
            U.scrollIntoView(pick)
            local okp, whyp = U.reachable(pick)
            if okp then
                U.tap(pick)
                Sim.run(0.6)
                if titleLbl and U.text(titleLbl) == before and #opts > 1 then note = "dropdown title did not change" end
            else
                local pr, rr, lr, sr = U.rect(pick), U.rect(row), U.rect(list), U.rect(U.scrollerOf(row))
                note = "option not tappable: " .. tostring(whyp) .. dbg .. string.format(" | opt %d,%d %dx%d vis=%s clip=%s | row %d,%d %dx%d | list %d,%d %dx%d vis=%s | page %d,%d %dx%d",
                    pr.x, pr.y, pr.w, pr.h, tostring(pr.visible), pr.clip and string.format("%d,%d %dx%d", pr.clip.x, pr.clip.y, pr.clip.w, pr.clip.h) or "-",
                    rr.x, rr.y, rr.w, rr.h, lr.x, lr.y, lr.w, lr.h, tostring(lr.visible), sr.x, sr.y, sr.w, sr.h)
                U.tap(head)
            end
        end
        if c then
            -- refresh button
            if U.reachable(c) then U.tap(c) Sim.run(0.4) end
        end
    elseif kind == "textbox" then
        U.tap(a)
        Sim.run(0.1)
        local typed = guessText(a)
        if Sim.focusedTextBox == a then
            Sim.input.typeText(nil, typed, true)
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
    if note ~= "" or #newErr > 0 then results[#results + 1] = { key = key, kind = kind, note = note, errs = newErr } end
    Sim.ctx = nil
end

local onlyTab
if Sim.options.tab then
    onlyTab = {}
    for name in string.gmatch(Sim.options.tab, "[^,]+") do onlyTab[name] = true end
end
for idx, tabBtn in ipairs(tabs) do
    local tabName = U.text(tabBtn)
    if not onlyTab or onlyTab[tabName] then
        Sim.ctx = "tab " .. tabName
        if not U.prop(main, "Visible") then hub.win.SetVisible(true) Sim.run(0.3) end
        U.scrollIntoView(tabBtn)
        local okT, whyT = U.reachable(tabBtn)
        if not okT then
            local mr, lr, tr = U.rect(main), U.rect(tabList), U.rect(tabBtn)
            print("TAB NOT TAPPABLE: " .. tabName .. " " .. tostring(whyT))
            print(string.format("   main vis=%s %d,%d %dx%d scale=%s | list %d,%d %dx%d pos=%s | tab %d,%d %dx%d vis=%s | gui enabled=%s parent=%s",
                tostring(U.prop(main, "Visible")), mr.x, mr.y, mr.w, mr.h, tostring(mr.scale), lr.x, lr.y, lr.w, lr.h, tostring(U.prop(tabList, "CanvasPosition")),
                tr.x, tr.y, tr.w, tr.h, tostring(tr.visible), tostring(U.prop(gui, "Enabled")), tostring(D[gui].parent and Sim.fullName(D[gui].parent))))
        end
        U.tap(tabBtn)
        Sim.run(0.3)
        local page = pages[idx]
        if not U.prop(page, "Visible") then print("TAB DID NOT OPEN ITS PAGE: " .. tabName) end
        local rows = {}
        for i, c in ipairs(U.kids(page)) do if D[c].info.isA.GuiObject then rows[#rows + 1] = { c = c, i = i } end end
        table.sort(rows, function(p, q)
            local lp, lq = U.prop(p.c, "LayoutOrder"), U.prop(q.c, "LayoutOrder")
            if lp ~= lq then return lp < lq end
            return p.i < q.i
        end)
        local t0 = __host.clock()
        for _, r in ipairs(rows) do
            if D[r.c] and not D[r.c].destroyed then act(tabName, r.c) end
            -- a control may have closed the window or switched tab: bring this page back
            local okv = U.visibleChain(page)
            if not okv then
                if not U.prop(main, "Visible") then hub.win.SetVisible(true) Sim.run(0.2) end
                if not U.prop(page, "Visible") then U.scrollIntoView(tabBtn) U.tap(tabBtn) Sim.run(0.3) end
            end
        end
        print(fmt("tab %-20s rows %3d  (%.1fs real, t=%.0f)", tabName, #rows, __host.clock() - t0, Sim.now))
    end
end

print("")
print(fmt("== controls exercised: %d, unreachable: %d", stats.tapped, stats.unreachable))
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
print(string.format("== %d toasts shown; error toasts by control:", #toasts))
local seenT = {}
for _, t in ipairs(toasts) do
    if t.kind == "err" then
        local k = t.title .. ": " .. t.text
        if not seenT[k] then
            seenT[k] = true
            print(string.format("  [%s] %s", tostring(t.ctx), string.sub(k, 1, 220)))
        end
    end
end
Sim.report.errors(60)
Sim.report.globals()
Sim.report.notes()
