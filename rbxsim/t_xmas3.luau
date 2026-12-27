--!nocheck
-- 9.2l Santa the way a person talks to him. The user's 9.2k report: "it interacts too fast", "it says you're talking too
-- fast with the NPC", "it didn't show the question mark with the interact button", "it's a green button". Invented here
-- (not the game's real rules): the game's talk control is a "?" button that shows on your screen while you stand within
-- 12 studs of Santa; pressing it makes the game's own script send OnTalkToNPC; the server opens his dialogue 1.5 s later
-- with a green "Sure, I'll help!" and a red "No thanks", and the green one gives 2 gifts; a talk sooner than srv.window s
-- after the last one gets "You're talking too fast!" on screen and nothing else. rbxsim has no getconnections: a stand-in
-- over the sim's own signals runs for these checks.
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}

local function part(name, size, pos, parent)
    local p = Instance.new("Part")
    p.Name = name
    p.Size = size
    p.CFrame = CFrame.new(pos)
    p.Anchored = true
    p.Parent = parent
    return p
end
local function logFrom(i0, pat)
    for i = i0 + 1, #SIM.hubLog do if SIM.hubLog[i]:find(pat, 1, true) then return SIM.hubLog[i] end end
    return nil
end
local function callsTo(remote, since)
    local out = {}
    for _, c in ipairs(SIM.calls) do
        if c.remote == remote and c.t >= since then out[#out + 1] = c end
    end
    return out
end

table.insert(SIM.extraTests, { name = "christmas santa talk (9.2l)", fn = function(H, reg, set, check, arena, threadErrors)
    getfenv()
    local X = H.X
    local C = X.xmasC
    local lp = game:GetService("Players").LocalPlayer
    local RS = game:GetService("ReplicatedStorage")
    local pg = lp:FindFirstChild("PlayerGui")
    SIM.rules.mobsAttack = false
    arena(0)
    set("Christmas/Auto chimney delivery", false)
    SIM.run(0.5)
    for _, n in ipairs(workspace.NPCs:GetChildren()) do
        if n.Name:lower():find("santa", 1, true) then n:Destroy() end
    end
    check("santa talk: the new talk exists", type(C.v2talkSanta) == "function" and type(C.v2) == "table")
    if type(C.v2talkSanta) ~= "function" then return end

    -- getconnections over the sim's signals (each connection's function, called as the executor's Fire does)
    getconnections = function(signal)
        local out = {}
        for _, c in ipairs(rawget(signal, "_conns") or {}) do
            if rawget(c, "_on") then
                local fn = rawget(c, "_fn")
                out[#out + 1] = { Function = fn, Fire = function(_, ...) return fn(...) end }
            end
        end
        return out
    end

    -- the village: one open delivery chimney (the server never takes you in here: these checks are about Santa)
    local village = Instance.new("Model")
    village.Name = "CandyCane"
    village.Parent = workspace.Map
    local ev = Instance.new("Folder")
    ev.Name = "ChristmasEvent"
    ev.Parent = village
    local ch = Instance.new("Model")
    ch.Name = "ChristmasChimney"
    ch:SetAttribute("House", "House1")
    ch.Parent = ev
    local mouth = part("Mouth", Vector3.new(4, 1, 4), Vector3.new(-1950, 40, 2950), ch)
    mouth:SetAttribute("Open", true)
    local santa = Instance.new("Model")
    santa.Name = "Santa Claus"
    local sroot = part("HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.new(-1990, 10, 2990), santa)
    Instance.new("Humanoid").Parent = santa
    santa.Parent = workspace.NPCs

    local remotes = RS:FindFirstChild("Remotes")
    local jumpRE = Instance.new("RemoteEvent")
    jumpRE.Name = "ChristmasEvent"
    jumpRE.Parent = remotes
    local santaRF = Instance.new("RemoteFunction")
    santaRF.Name = "ChristmasSanta"
    santaRF.Parent = remotes
    local talkRE = Instance.new("RemoteEvent")
    talkRE.Name = "OnTalkToNPC"
    talkRE.Parent = remotes
    lp:SetAttribute("GiftCount", 0)
    lp:SetAttribute("NewGiftCount", 0)
    lp:SetAttribute("ChristmasDeliveriesAvailable", true)

    -- the game's GUI: the "?" talk button, his dialogue, a notification
    local talkGui = Instance.new("ScreenGui")
    talkGui.Name = "NPCInteract"
    talkGui.Parent = pg
    local qBtn = Instance.new("TextButton")
    qBtn.Name = "Interact"
    qBtn.Text = "?"
    qBtn.Visible = false
    qBtn.Parent = talkGui
    local dlg = Instance.new("ScreenGui")
    dlg.Name = "Dialogue"
    dlg.Enabled = false
    dlg.Parent = pg
    local list = Instance.new("Frame")
    list.Name = "List"
    list.Parent = dlg
    local function option(name, text, color)
        local b = Instance.new("ImageButton")
        b.Name = name
        b.BackgroundTransparency = 1
        b.Parent = list
        local back = Instance.new("Frame")
        back.Name = "Backdrop"
        back.BackgroundColor3 = color
        back.BackgroundTransparency = 0
        back.Parent = b
        local q = Instance.new("TextLabel")
        q.Name = "Question"
        q.Text = text
        q.BackgroundTransparency = 1
        q.Parent = back
        return b
    end
    local yesB = option("Option1", "Sure, I'll help!", Color3.fromRGB(70, 200, 90))
    local noB = option("Option2", "No thanks", Color3.fromRGB(210, 60, 60))
    local note = Instance.new("ScreenGui")
    note.Name = "Notifications"
    note.Parent = pg
    local noteL = Instance.new("TextLabel")
    noteL.Name = "Text"
    noteL.Text = ""
    noteL.Visible = false
    noteL.Parent = note

    local srv = { window = 5, lastTalk = -1e9, talks = 0, viaButton = 0, tooFast = 0, gave = 0, no = 0 }
    local function root() return SIM.char and SIM.char:FindFirstChild("HumanoidRootPart") end
    SIM.D(santaRF).server = function(what)
        if what == "Status" then return { Limit = 8, Left = 8, Round = true } end
        return nil
    end
    SIM.D(talkRE).server = function(npc)
        if npc ~= santa then return end
        local r = root()
        if not (r and (r.Position - sroot.Position).Magnitude < 15) then return end
        if SIM.now - srv.lastTalk < srv.window then
            srv.tooFast = srv.tooFast + 1
            noteL.Text, noteL.Visible = "You're talking too fast!", true
            task.delay(3, function() noteL.Visible = false end)
            return
        end
        srv.lastTalk, srv.talks = SIM.now, srv.talks + 1
        task.delay(1.5, function() dlg.Enabled = true end)
    end
    SIM.D(jumpRE).server = function() end
    qBtn.MouseButton1Click:Connect(function()
        srv.viaButton = srv.viaButton + 1
        talkRE:FireServer(santa)
    end)
    yesB.Activated:Connect(function()
        if dlg.Enabled then
            srv.gave = srv.gave + 1
            lp:SetAttribute("GiftCount", 2)
            dlg.Enabled = false
        end
    end)
    noB.Activated:Connect(function()
        srv.no = srv.no + 1
        dlg.Enabled = false
    end)
    -- the game shows "?" while you stand within 12 studs of him
    local hb = game:GetService("RunService").Heartbeat:Connect(function()
        local r = root()
        qBtn.Visible = (talkGui.Parent ~= nil) and r ~= nil and (r.Position - sroot.Position).Magnitude < 12
    end)

    local function round(maxT)
        local mark, t0 = #SIM.hubLog, SIM.now
        C.nextBatch, C.waitGifts = 0, false
        C.v2.failed, C.v2.noGive = {}, 0
        lp:SetAttribute("GiftCount", 0)
        set("Christmas/Auto chimney delivery", true)
        while SIM.now - t0 < maxT and not logFrom(mark, "deliveries: gifts:") do SIM.run(0.1) end
        local line = logFrom(mark, "deliveries: gifts:")
        set("Christmas/Auto chimney delivery", false)
        SIM.run(0.5)
        dlg.Enabled = false
        return line, mark, t0
    end

    -- 1. the "?" shows up: the hub presses it once, waits for his dialogue and presses the green option
    local line1, _, t1 = round(60)
    SIM.realPrint("  info  " .. tostring(line1))
    check("santa talk: the hub pressed the game's \"?\" button once and sent no talk call of its own", srv.viaButton == 1 and srv.talks == 1
        and #callsTo(talkRE, t1) == 1 and srv.tooFast == 0, string.format("button %d, talks %d, calls %d, too fast %d", srv.viaButton, srv.talks, #callsTo(talkRE, t1), srv.tooFast))
    check("santa talk: the green option was pressed, never the red one, and gave the gifts", srv.gave == 1 and srv.no == 0 and line1 ~= nil
        and line1:find("gifts: 2", 1, true) ~= nil and line1:find("pressed \"Sure, I'll help!\" [green]", 1, true) ~= nil, tostring(line1))
    check("santa talk: his Status asked once at most, not right before the talk", #callsTo(santaRF, t1) <= 1)
    check("santa talk: the Test tab notes his dialogue's buttons", table.concat(C.v2.dialog, " | "):find("Sure, I'll help! [green]", 1, true) ~= nil,
        table.concat(C.v2.dialog, " | "))

    -- 2. the game says "too fast": nothing more is sent this visit and the gap doubles
    srv.window = 60
    local gap0 = C.v2.talkGap
    local talks0, button0 = srv.talks, srv.viaButton
    local line2 = round(60)
    SIM.realPrint("  info  " .. tostring(line2))
    check("santa talk: one talk a visit, at least the gap after the last one", srv.viaButton == button0 + 1 and srv.tooFast == 1 and srv.talks == talks0,
        string.format("button %d, too fast %d, talks %d", srv.viaButton - button0, srv.tooFast, srv.talks - talks0))
    check("santa talk: after \"too fast\" the gap between talks doubles", C.v2.talkGap == math.min(gap0 * 2, H.Config.ChristmasEvent.V2.TalkGapMax)
        and line2 ~= nil and line2:find("talking too fast", 1, true) ~= nil, string.format("gap %s -> %s | %s", tostring(gap0), tostring(C.v2.talkGap), tostring(line2)))
    srv.window, srv.lastTalk = 5, -1e9
    C.v2.talkGap = H.Config.ChristmasEvent.V2.TalkGap
    C.v2.lastTalk = nil

    -- 3. no talk button at all: OnTalkToNPC once, then the green option of the dialogue the server opened
    talkGui.Parent = nil
    local calls0, gave0 = #callsTo(talkRE, 0), srv.gave
    local line3 = round(60)
    SIM.realPrint("  info  " .. tostring(line3))
    check("santa talk: without a talk button it sends OnTalkToNPC once and presses the green option", #callsTo(talkRE, 0) == calls0 + 1
        and srv.gave == gave0 + 1 and line3 ~= nil and line3:find("sent OnTalkToNPC once", 1, true) ~= nil, tostring(line3))

    -- 4. Answer Santa's dialogue off: nothing is pressed
    set("Christmas/Answer Santa's dialogue", false)
    C.v2.lastTalk = nil
    local gave1, no1 = srv.gave, srv.no
    local line4 = round(60)
    check("santa talk: with Answer Santa's dialogue off no option is pressed", srv.gave == gave1 and srv.no == no1 and line4 ~= nil
        and line4:find("Answer Santa's dialogue is off", 1, true) ~= nil, tostring(line4))
    set("Christmas/Answer Santa's dialogue", true)

    hb:Disconnect()
    getconnections = nil
    talkGui:Destroy()
    dlg:Destroy()
    note:Destroy()
    village:Destroy()
    santa:Destroy()
    jumpRE:Destroy()
    santaRF:Destroy()
    talkRE:Destroy()
    lp:SetAttribute("GiftCount", nil)
    lp:SetAttribute("NewGiftCount", nil)
    lp:SetAttribute("ChristmasDeliveriesAvailable", nil)
    C.v2.lastTalk, C.v2.talkGap = nil, H.Config.ChristmasEvent.V2.TalkGap
end })
