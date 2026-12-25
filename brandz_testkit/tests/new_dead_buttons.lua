-- F: buttons that do nothing at all when pressed (no message, no log line, no copy, no move, no file, no call)
WORLD.build("real")
WORLD.giftSetup()
WORLD.addGift(Vector3.new(620, 5, 30))
MOCK.loadHub()
MOCK.step(5)
local toasts = 0
local orig = HWin.Notify
HWin.Notify = function(...) toasts = toasts + 1 return orig(...) end
local function snap()
    local files = 0
    for k, v in pairs(MOCK.files) do files = files + #k + #v end
    local p = WORLD.alive() and WORLD.root.Position or Vector3.zero
    local toggles = {}
    for _, e in ipairs(HWin.Registry) do if e.kind ~= "button" then toggles[#toggles + 1] = tostring(e.obj.Get()) end end
    local texts = {}
    for _, d in ipairs(HWin.gui:GetDescendants()) do
        if (d:IsA("TextLabel") or d:IsA("TextBox")) and d.Name ~= "BZStateLine" then texts[#texts + 1] = d.Text end
        if d:IsA("ScrollingFrame") or d:IsA("Frame") then texts[#texts + 1] = d.Visible and "v" or "h" end
    end
    local hum = WORLD.hum
    texts[#texts + 1] = hum and tostring(hum.Sit) or ""
    texts[#texts + 1] = tostring(workspace.CurrentCamera and workspace.CurrentCamera.CameraType)
    return { ui = table.concat(texts, "|"), log = #HLog.lines, clip = MOCK.clip, goal = HState.goal, files = files, commf = WORLD.calls.commf, tp = #MOCK.teleports,
        http = #MOCK.http, toasts = toasts, pos = p, hits = WORLD.hitCalls or 0, act = WORLD.activates or 0, toggles = table.concat(toggles, ",") }
end
local names = {}
local skip = { ["Misc/Unload hub"] = true }
for k in pairs(HBtn) do if not skip[k] then names[#names + 1] = k end end
table.sort(names)
local dead = {}
for _, k in ipairs(names) do
    MOCK.press("One Click/STOP EVERYTHING")
    MOCK.step(0.5)
    local a = snap()
    MOCK.press(k)
    MOCK.step(2)
    local b = snap()
    local changed = b.log ~= a.log or b.clip ~= a.clip or b.goal ~= a.goal or b.files ~= a.files or b.commf ~= a.commf or b.tp ~= a.tp
        or b.http ~= a.http or b.toasts ~= a.toasts or (b.pos - a.pos).Magnitude > 1 or b.hits ~= a.hits or b.act ~= a.act or b.toggles ~= a.toggles or b.ui ~= a.ui
    if not changed then dead[#dead + 1] = k end
end
print("buttons pressed: " .. #names)
for _, k in ipairs(dead) do print("  no visible effect: " .. k) end
check("every button does something visible", #dead == 0, #dead .. " silent")
MOCK.report("new_dead_buttons")
