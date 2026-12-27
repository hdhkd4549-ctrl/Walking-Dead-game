--!nocheck
-- 9.2h PvP silent aim: the call redirect (what the namecall hook does to the game's skill and gun calls) and the
-- no-hook camera fallback. rbxsim has no hookmetamethod, so the hook's function is called directly and the toggle
-- itself runs the fallback, as on Solara.
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}

-- an [err] line this test makes on purpose: check it reached the Console, then take it out of the run-wide error check
local function takeErr(pattern)
    local log = SIM.hubLog or {}
    for i = #log, 1, -1 do
        if string.find(log[i], pattern) then
            table.remove(log, i)
            return true
        end
    end
    return false
end
local function angle(a, b)
    local d = math.clamp(a.Unit:Dot(b.Unit), -1, 1)
    return math.deg(math.acos(d))
end
local function key(code, down)
    local input = { KeyCode = code, UserInputType = Enum.UserInputType.Keyboard, UserInputState = down and Enum.UserInputState.Begin or Enum.UserInputState.End }
    SIM.sig(game:GetService("UserInputService"), down and "InputBegan" or "InputEnded"):Fire(input, false)
end
local function click(down, processed)
    local input = { KeyCode = Enum.KeyCode.Unknown, UserInputType = Enum.UserInputType.MouseButton1 }
    SIM.sig(game:GetService("UserInputService"), down and "InputBegan" or "InputEnded"):Fire(input, processed == true)
end

table.insert(SIM.extraTests, { name = "pvp silent aim", fn = function(H, reg, set, check, arena, threadErrors)
    local X, State = H.X, H.State
    local HS = getgenv().BFHub_HookState
    arena(0)
    local cam = workspace.CurrentCamera
    cam.CFrame = CFrame.new(0, 20, 20)
    set("PvP/Wall check", false) -- the sim's ground ray answers for every ray near Home, it is no wall
    set("PvP/Also target NPC enemies", true)
    local rival = SIM.spawnMob("Rival", Vector3.new(6, 18, -40), 1e6, { moves = false, respawn = false })
    local rroot = rival.HumanoidRootPart
    SIM.run(0.2)

    -- 1. the redirect, as the namecall hook runs it
    local sPart, sPos = HS.silentPart, HS.silentPos
    HS.silentPart, HS.silentPos = rroot, rroot.Position
    local want = rroot.Position
    local tool = SIM.tools.combat
    SIM.equip(tool)
    local skill = Instance.new("RemoteEvent")
    skill.Name = "SkillRemote"
    skill.Parent = tool
    local a = table.pack(Vector3.new(9, 9, 9), "Z")
    check("silent aim: the held tool's skill call gets the target's position", X.pvpAimArgs(skill, "FireServer", a) and a[1] == want and a[2] == "Z", tostring(a[1]))
    local tap = table.pack("TAP", Vector3.new(9, 9, 9))
    check("silent aim: a \"TAP\" call gets it in the second place", X.pvpAimArgs(skill, "FireServer", tap) and tap[2] == want)
    local cfa = table.pack(CFrame.new(9, 9, 9))
    check("silent aim: a CFrame aim point becomes the target's", X.pvpAimArgs(skill, "FireServer", cfa) and typeof(cfa[1]) == "CFrame" and (cfa[1].Position - want).Magnitude < 0.01)
    local b = table.pack(true)
    check("silent aim: a call without a position is left alone", not X.pvpAimArgs(skill, "FireServer", b) and b[1] == true)
    local rf = Instance.new("RemoteFunction")
    rf.Name = "SkillFunction"
    rf.Parent = tool
    local fa = table.pack(Vector3.new(9, 9, 9))
    check("silent aim: the held tool's InvokeServer gets it too", X.pvpAimArgs(rf, "InvokeServer", fa) and fa[1] == want)
    -- a tool in the backpack is not the one you fire
    local bagTool = SIM.tools.katana
    local bagRemote = Instance.new("RemoteEvent")
    bagRemote.Name = "SkillRemote"
    bagRemote.Parent = bagTool
    local ba = table.pack(Vector3.new(9, 9, 9))
    check("silent aim: a tool in the backpack is left alone", bagTool.Parent ~= SIM.char and not X.pvpAimArgs(bagRemote, "FireServer", ba) and ba[1] == Vector3.new(9, 9, 9))
    local named = Instance.new("RemoteEvent")
    named.Name = "RemoteEvent"
    local na = table.pack(Vector3.new(9, 9, 9))
    check("silent aim: a remote named RemoteEvent (vihieufarm's rule) gets it", X.pvpAimArgs(named, "FireServer", na) and na[1] == want)
    local gun = Instance.new("RemoteEvent")
    gun.Name = "RE/ShootGunEvent"
    gun.Parent = game:GetService("ReplicatedStorage").Modules.Net
    local ga = table.pack(Vector3.new(9, 9, 9), {})
    check("silent aim: a gun shot goes to the target (position and hit list)", X.pvpAimArgs(gun, "FireServer", ga) and ga[1] == want and ga[2][1] == rroot)
    set("PvP/Silent aim: gun shots too", false)
    local gb = table.pack(Vector3.new(9, 9, 9), {})
    check("silent aim: gun shots are left alone with the gun option off", not X.pvpAimArgs(gun, "FireServer", gb) and gb[1] == Vector3.new(9, 9, 9))
    set("PvP/Silent aim: gun shots too", true)
    local other = Instance.new("RemoteEvent")
    other.Name = "Move"
    other.Parent = game:GetService("ReplicatedStorage")
    local oa = table.pack(Vector3.new(9, 9, 9))
    check("silent aim: other remotes are left alone by default", not X.pvpAimArgs(other, "FireServer", oa) and oa[1] == Vector3.new(9, 9, 9))
    set("PvP/Silent aim: every call that starts with a position", true)
    local wa = table.pack(Vector3.new(9, 9, 9))
    check("silent aim: the wide option redirects any call that starts with a position", X.pvpAimArgs(other, "FireServer", wa) and wa[1] == want)
    set("PvP/Silent aim: every call that starts with a position", false)
    HS.silentPart = nil
    local nt = table.pack(Vector3.new(9, 9, 9))
    check("silent aim: nothing is redirected without a target", not X.pvpAimArgs(skill, "FireServer", nt) and nt[1] == Vector3.new(9, 9, 9))
    HS.silentPart, HS.silentPos = sPart, sPos
    for _, r in ipairs({ skill, rf, bagRemote, named, gun, other }) do r:Destroy() end

    -- 2. the toggle on an executor without hookmetamethod
    check("no hook here: Auto picks the camera fallback", X.silentWay() == "camera", X.silentWay())
    set("PvP/Silent aim way", "Hook")
    set("PvP/Silent aim", true)
    check("Hook picked without a hook: silent aim refuses to switch on", State.silentAim == false)
    check("Hook picked without a hook: the Console says why", takeErr("^%[err%] Silent aim: This executor has no hookmetamethod"))
    set("PvP/Silent aim way", "Auto")
    set("PvP/Silent aim", true)
    check("silent aim switches on with the camera fallback", State.silentAim == true and X.silentWay() == "camera")
    SIM.run(0.3)
    check("the target in the circle is picked", X.pvp.target == rival, tostring(X.pvp.target and X.pvp.target.Name))
    check("camera fallback: the hook redirect stays off", HS.silent == false)
    check("camera fallback: nothing turns before a press", angle(cam.CFrame.LookVector, Vector3.new(0, 0, -1)) < 0.01)

    -- 3. a press of Z turns the camera and the mouse to the target, the release hands both back
    SIM.trackMouse, SIM.mouseAt = true, Vector2.new(700, 380)
    SIM.mouseMoves = {}
    SIM.run(0.1)
    local look0 = cam.CFrame.LookVector
    key(Enum.KeyCode.Z, true)
    SIM.run(0.05)
    local toTarget = rroot.Position - cam.CFrame.Position
    check("camera fallback: Z turns the camera to the target", angle(cam.CFrame.LookVector, toTarget) < 1, string.format("%.2f degrees off", angle(cam.CFrame.LookVector, toTarget)))
    local mv = SIM.mouseMoves[#SIM.mouseMoves]
    local sp = cam:WorldToViewportPoint(rroot.Position)
    check("camera fallback: the mouse goes to the target's screen point", mv ~= nil and math.abs(mv.x - sp.X) < 2 and math.abs(mv.y - sp.Y) < 2,
        mv and string.format("mouse %.0f,%.0f target %.0f,%.0f", mv.x, mv.y, sp.X, sp.Y) or "no mouse move")
    -- the target walks while the key is held: the camera follows it
    rroot.CFrame = CFrame.new(-10, 18, -45)
    SIM.run(0.3)
    toTarget = rroot.Position - cam.CFrame.Position
    check("camera fallback: the camera stays on the target while the key is held", angle(cam.CFrame.LookVector, toTarget) < 1)
    key(Enum.KeyCode.Z, false)
    SIM.run(0.1)
    check("camera fallback: still on the target just after the release (linger)", angle(cam.CFrame.LookVector, toTarget) < 1)
    SIM.run(0.4)
    check("camera fallback: the camera is handed back after the release", angle(cam.CFrame.LookVector, look0) < 0.5, string.format("%.2f degrees from before", angle(cam.CFrame.LookVector, look0)))
    check("camera fallback: the mouse goes back where it was", SIM.mouseAt and math.abs(SIM.mouseAt.X - 700) < 1 and math.abs(SIM.mouseAt.Y - 380) < 1,
        SIM.mouseAt and string.format("%.0f,%.0f", SIM.mouseAt.X, SIM.mouseAt.Y))

    -- 4. a click on a button (processed input) does nothing, a click in the world turns
    rroot.CFrame = CFrame.new(6, 18, -40)
    SIM.run(0.1)
    look0 = cam.CFrame.LookVector
    click(true, true)
    SIM.run(0.05)
    check("camera fallback: a click on a button does not turn the camera", angle(cam.CFrame.LookVector, look0) < 0.01)
    click(false, true)
    click(true, false)
    SIM.run(0.05)
    toTarget = rroot.Position - cam.CFrame.Position
    check("camera fallback: a click in the world turns the camera", angle(cam.CFrame.LookVector, toTarget) < 1)
    -- 5. losing the window hands the camera back at once
    SIM.sig(game:GetService("UserInputService"), "WindowFocusReleased"):Fire()
    SIM.run(0.05)
    check("camera fallback: the camera comes back when the window loses focus", angle(cam.CFrame.LookVector, look0) < 0.5)
    click(false, false)
    SIM.run(0.5)
    -- 6. the target dies while the key is held: the camera comes back, nothing aims at a body
    key(Enum.KeyCode.X, true)
    SIM.run(0.05)
    check("camera fallback: X turns the camera too", angle(cam.CFrame.LookVector, rroot.Position - cam.CFrame.Position) < 1)
    rival.Humanoid.Health = 0
    SIM.run(0.2)
    check("camera fallback: the camera is handed back when the target dies", angle(cam.CFrame.LookVector, look0) < 0.5)
    key(Enum.KeyCode.X, false)
    SIM.run(0.5)
    -- 7. switching silent aim off while a key is held hands the camera back
    local rival2 = SIM.spawnMob("Rival2", Vector3.new(4, 18, -40), 1e6, { moves = false, respawn = false })
    SIM.run(0.2)
    key(Enum.KeyCode.C, true)
    SIM.run(0.05)
    local turned = angle(cam.CFrame.LookVector, rival2.HumanoidRootPart.Position - cam.CFrame.Position) < 1
    set("PvP/Silent aim", false)
    SIM.run(0.1)
    check("silent aim off during a press: the camera is handed back", turned and angle(cam.CFrame.LookVector, look0) < 0.5)
    key(Enum.KeyCode.C, false)
    check("silent aim status names the way it works", string.find(X.silentStatus(), "camera fallback", 1, true) ~= nil, X.silentStatus())
    -- 8. the area's own self test (the Test tab runs the same function)
    local fails, passes = {}, 0
    X.selfTest["pvp"](function(kind, text)
        if kind == "fail" then fails[#fails + 1] = text elseif kind == "pass" then passes = passes + 1 end
    end, { live = true })
    check("PvP self test passes in the sim", #fails == 0 and passes >= 5, #fails > 0 and fails[1] or (passes .. " passes"))
    SIM.trackMouse, SIM.mouseAt = false, nil
    set("PvP/Also target NPC enemies", false)
    set("PvP/Wall check", true)
    SIM.clearMobs()
    SIM.run(0.2)
end })
