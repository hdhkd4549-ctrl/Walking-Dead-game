--!nocheck
-- 9.2j Misc > "Remote logger: other scripts' calls too": the calls another executor script sends are logged, marked
-- [another script]; the learners never see them. rbxsim has no hookmetamethod: the stand-in namecall hook of
-- t_christmas.luau again (checkcaller is false only while SIM.gameScript is set, the game's own scripts).
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}

table.insert(SIM.extraTests, { name = "remote logger: other scripts' calls (9.2j)", fn = function(H, reg, set, check, arena, threadErrors)
    getfenv()
    local X, Cap, State = H.X, H.Cap, H.State
    local HS = getgenv().BFHub_HookState
    local M = SIM.methods
    local fire0, invoke0 = M.FireServer, M.InvokeServer
    local saved = { hook = Cap.hook, cc = Cap.checkcaller, installed = HS.installed }
    local hookFn, cur
    hookmetamethod = function(_, name, fn)
        if name ~= "__namecall" then return nil end
        hookFn = fn
        return function(self, ...)
            if cur == "InvokeServer" then return invoke0(self, ...) end
            return fire0(self, ...)
        end
    end
    getnamecallmethod = function() return cur end
    checkcaller = function() return not SIM.gameScript end
    local function via(method, orig)
        return function(self, ...)
            if not hookFn then return orig(self, ...) end
            local prev = cur
            cur = method
            local r = table.pack(pcall(hookFn, self, ...))
            cur = prev
            if not r[1] then error(r[2], 2) end
            return table.unpack(r, 2, r.n)
        end
    end
    M.FireServer, M.InvokeServer = via("FireServer", fire0), via("InvokeServer", invoke0)
    Cap.hook, Cap.checkcaller, HS.installed = true, true, false

    local re = Instance.new("RemoteEvent")
    re.Name = "SimOtherHub"
    re.Parent = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
    local function count(i0, text)
        local n = 0
        for i = i0 + 1, #SIM.hubLog do if SIM.hubLog[i]:find(text, 1, true) then n = n + 1 end end
        return n
    end
    set("Misc/Remote logger", true)
    -- the toggle off: another script's call is not logged, the game's is
    local i0 = #SIM.hubLog
    re:FireServer("OtherScript", 1)
    SIM.gameScript = true
    re:FireServer("GameScript", 2)
    SIM.gameScript = false
    SIM.run(0.3)
    check("remote logger: without the switch only the game's own calls are logged", count(i0, "\"OtherScript\"") == 0 and count(i0, "\"GameScript\"") == 1,
        string.format("other %d, game %d", count(i0, "\"OtherScript\""), count(i0, "\"GameScript\"")))
    set("Misc/Remote logger: other scripts' calls too", true)
    local i1 = #SIM.hubLog
    re:FireServer("OtherScript", 3)
    X.own = true
    re:FireServer("HubOwn", 4)
    X.own = false
    SIM.run(0.3)
    local line
    for i = i1 + 1, #SIM.hubLog do if SIM.hubLog[i]:find("[another script]", 1, true) then line = SIM.hubLog[i] end end
    check("remote logger: with the switch another script's call is logged with its path, marked", line ~= nil
        and line:find("[another script] ReplicatedStorage.Remotes.SimOtherHub:FireServer(\"OtherScript\", 3)", 1, true) ~= nil, tostring(line))
    check("remote logger: the hub's own calls stay out", count(i1, "\"HubOwn\"") == 0)
    set("Misc/Remote logger: other scripts' calls too", false)
    set("Misc/Remote logger", false)
    check("remote logger: off again", State.remoteLog == false and State.remoteLogExec == false and HS.logExec == false)

    re:Destroy()
    M.FireServer, M.InvokeServer = fire0, invoke0
    Cap.hook, Cap.checkcaller, HS.installed = saved.hook, saved.cc, saved.installed
    hookmetamethod, getnamecallmethod, checkcaller = nil, nil, nil
end })
