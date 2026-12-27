--!nocheck
-- 9.2j One Click > "Get every fighting style (up to Godhuman)". The server here is invented: a Buy call gives the style's
-- tool (ToolTip Melee, a Level IntValue child for its mastery) when the invented needs are met (the sea, Beli), a style
-- bought before is given again for free, anything else gets a refusal text; getInventory answers invented entries.
-- None of these rules is the real game's: they only drive the hub's plan, back-off, mastery reading and weapon switch.
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}

table.insert(SIM.extraTests, { name = "fighting styles (9.2j)", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State = H.X, H.State
    local FS = X.fs
    local lp = game:GetService("Players").LocalPlayer
    local data = lp.Data
    SIM.rules.mobsAttack = false
    arena(0)
    local place0, beli0, weapon0 = game.PlaceId, data.Beli.Value, State.weaponType
    local combat = SIM.tools.combat
    game.PlaceId = 2753915549 -- Sea 1
    data.Beli.Value = 1000000
    set("Farm/Weapon", "Sword")

    local owned, mastery, calls = {}, {}, {}
    local held
    local function give(name)
        if held then held:Destroy() end
        combat.Parent = nil -- you hold one fighting style at a time
        local t = Instance.new("Tool")
        t.Name = name
        t.ToolTip = "Melee"
        t:SetAttribute("WeaponType", "Melee")
        local hd = Instance.new("Part")
        hd.Name = "Handle"
        hd.Size = Vector3.new(1, 1, 1)
        hd.Parent = t
        local lv = Instance.new("IntValue")
        lv.Name = "Level"
        lv.Value = mastery[name] or 0
        lv.Parent = t
        t.Parent = lp.Backpack
        held = t
        return t
    end
    local rules = {
        BuyBlackLeg = { name = "Black Leg", beli = 150000, sea = 1 },
        BuyElectro = { name = "Electro", beli = 550000, sea = 1 },
        BuyFishmanKarate = { name = "Fishman Karate", beli = 750000, sea = 1 },
    }
    local seaOf = { [2753915549] = 1, [4442272183] = 2, [7449423635] = 3 }
    local prevCommF = SIM.commF
    SIM.commF = function(cmd, ...)
        local r = rules[cmd]
        if r then
            calls[#calls + 1] = cmd
            if r.refuse then return r.refuse end
            if owned[r.name] then give(r.name) return 1 end
            if (seaOf[game.PlaceId] or 0) < r.sea then return "You need to be in the right sea." end
            if data.Beli.Value < r.beli then return "Not enough Beli." end
            data.Beli.Value = data.Beli.Value - r.beli
            owned[r.name] = true
            give(r.name)
            return 1
        end
        if cmd == "getInventory" then
            return { { Type = "Sword", Name = "Katana", Mastery = 12 }, { Type = "Material", Name = "Fish Tail", Count = 3 } }
        end
        if prevCommF then return prevCommF(cmd, ...) end
        return nil
    end
    local function waitFor(cond, maxT)
        local t0 = SIM.now
        while SIM.now - t0 < maxT do
            if cond() then return true end
            SIM.run(0.25)
        end
        return cond()
    end
    local function logHas(i0, text)
        for i = i0 + 1, #SIM.hubLog do if SIM.hubLog[i]:find(text, 1, true) then return SIM.hubLog[i] end end
        return nil
    end

    -- 1. Black Leg is bought first, then trained with Melee
    local mark = #SIM.hubLog
    set("One Click/Get every fighting style (up to Godhuman)", true)
    local gotBL = waitFor(function() return held and held.Name == "Black Leg" end, 8)
    check("styles: the first style of the plan is bought (Black Leg, CommF_ BuyBlackLeg)", gotBL and calls[1] == "BuyBlackLeg" and FS.styles["Black Leg"].owned == true,
        string.format("calls %s | %s", table.concat(calls, ","), FS.step))
    local training = waitFor(function() return FS.step:find("training Black Leg", 1, true) ~= nil end, 8)
    check("styles: the mastery is read from the tool and the style is trained with the Melee weapon", training and State.weaponType == "Melee"
        and FS.styles["Black Leg"].from == "tool child Level", string.format("%s | weapon %s", FS.step, tostring(State.weaponType)))

    -- 2. at the target the next style is bought (Electro), and trained
    mastery["Black Leg"] = 400
    held.Level.Value = 400
    local gotEl = waitFor(function() return held and held.Name == "Electro" end, 12)
    check("styles: Black Leg at 400, so Electro is bought next", gotEl and calls[#calls] == "BuyElectro" and FS.styles["Black Leg"].mastery == 400,
        string.format("calls %s | %s", table.concat(calls, ","), FS.step))

    -- 3. not enough Beli for Fishman Karate: waits and says how much
    mastery["Electro"] = 400
    held.Level.Value = 400
    data.Beli.Value = 100000
    local waits = waitFor(function() return FS.step:find("next Fishman Karate: waiting for 750,000 Beli (you have 100,000)", 1, true) ~= nil end, 12)
    check("styles: not enough Beli: no call, the status says what it waits for", waits and calls[#calls] == "BuyElectro", FS.step)
    -- the weapon goes back to the user's choice while nothing is trained
    check("styles: nothing to train: Farm > Weapon is back to the user's choice", State.weaponType == "Sword", tostring(State.weaponType))

    -- 4. the server refuses: the answer is logged and the style waits 60 s
    data.Beli.Value = 1000000
    rules.BuyFishmanKarate.refuse = "Come back later."
    local n0 = #calls
    local refused = waitFor(function() return logHas(mark, "fighting styles: buying Fishman Karate: no Fishman Karate tool after 3 s") ~= nil end, 15)
    local line = logHas(mark, "fighting styles: buying Fishman Karate")
    check("styles: a refusal is logged with the server's answer and backed off 60 s", refused and line:find("CommF_(\"BuyFishmanKarate\") -> \"Come back later.\"", 1, true) ~= nil
        and line:find("again in 60 s", 1, true) ~= nil, tostring(line))
    SIM.run(12)
    check("styles: no second call during the back-off", #calls == n0 + 1, string.format("%d call(s) since", #calls - n0))

    -- 5. an owned style below the target is switched to and trained first
    FS.styles["Black Leg"].mastery = 200
    mastery["Black Leg"] = 200
    local switched = waitFor(function() return held and held.Name == "Black Leg" end, 12)
    check("styles: an owned style below the target is switched to (its buy call again) and trained", switched and calls[#calls] == "BuyBlackLeg"
        and waitFor(function() return FS.step:find("training Black Leg: mastery 200 of 400", 1, true) ~= nil end, 8), FS.step)

    -- 6. the Test tab
    local lines, done = {}, false
    task.spawn(function()
        X.selfTest["styles"](function(kind, text) lines[#lines + 1] = text end, {})
        done = true
    end)
    waitFor(function() return done end, 15)
    local function has(p) for _, l in ipairs(lines) do if l:find(p, 1, true) then return l end end return nil end
    check("styles self-test: the tool, where its mastery comes from, getInventory's Types", done and has("melee tool: Black Leg | in the plan | mastery 200 from tool child Level") ~= nil
        and has("CommF_(\"getInventory\"): 2 entries; Types: Material 1, Sword 1") ~= nil, table.concat(lines, " || "))
    check("styles self-test: the plan with needs and the last answers", has("Fishman Karate: not known as owned") ~= nil and has("last answer: CommF_(\"BuyFishmanKarate\") -> \"Come back later.\"") ~= nil
        and has("Superhuman: not known as owned") ~= nil and has("Sea 2") ~= nil and has("Godhuman: not known as owned") ~= nil and has("20 Fish Tails") ~= nil,
        tostring(has("Superhuman")))

    -- 7. off: the user's weapon choice comes back
    set("One Click/Get every fighting style (up to Godhuman)", false)
    SIM.run(1)
    check("styles: off puts Farm > Weapon back to the user's choice", State.weaponType == "Sword" and FS.on == false, tostring(State.weaponType))
    local nOff = #calls
    SIM.run(8)
    check("styles: off sends nothing more", #calls == nOff)

    -- back as it was
    SIM.commF = prevCommF
    if held then held:Destroy() end
    combat.Parent = lp.Backpack
    for _, k in pairs(FS.styles) do k.owned, k.mastery, k.from, k.tries, k.fails, k.nextT, k.answer = false, nil, nil, 0, 0, 0, nil end
    FS.target = H.Config.FightingStyles.Target
    pcall(delfile, FS.file)
    data.Beli.Value = beli0
    game.PlaceId = place0
    set("Farm/Weapon", weapon0)
    SIM.run(0.3)
end })
