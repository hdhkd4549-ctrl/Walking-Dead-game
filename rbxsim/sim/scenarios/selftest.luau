-- Conformance checks of the simulator against known Roblox behavior. Each check runs as a script in the client env.
local Sim, phase = ...
if phase == "setup" then return end
local checks = [=[
local results = {}
local function check(name, cond) results[#results + 1] = (cond and "ok   " or "FAIL ") .. name end
local function errs(f) local ok, e = pcall(f) return not ok, e end
local f = Instance.new("Folder")
local p = Instance.new("Part")
p.Parent = f
check("Parent getter", p.Parent == f)
check("ClassName", p.ClassName == "Part" and f.ClassName == "Folder")
check("IsA BasePart", p:IsA("BasePart") and p:IsA("Instance") and not p:IsA("Model"))
check("FindFirstChild", f:FindFirstChild("Part") == p and f:FindFirstChild("Nope") == nil)
check("child index", f.Part == p)
check("missing member errors", errs(function() return f.Nope end))
check("type userdata", type(p) == "userdata" and typeof(p) == "Instance")
check("typeof Vector3", typeof(Vector3.new()) == "Vector3" and type(Vector3.new()) == "userdata")
check("Vector3 immutable", errs(function() local v = Vector3.new(1, 2, 3) v.X = 5 end))
check("Vector3.zero shared stays zero", Vector3.zero.X == 0)
check("pairs on Instance errors", errs(function() for _ in pairs(p) do end end))
check("bool prop type check", errs(function() p.Anchored = "yes" end))
check("number from string coerces", (function() p.Transparency = "0.5" return p.Transparency == 0.5 end)())
check("int truncates", (function() local l = Instance.new("TextLabel") l.LayoutOrder = 2.7 return l.LayoutOrder == 2 end)())
check("enum by name", (function() local l = Instance.new("TextLabel") l.Font = "GothamBold" return l.Font == Enum.Font.GothamBold end)())
check("bad enum errors", errs(function() local l = Instance.new("TextLabel") l.Font = "NoSuchFont" end))
check("UDim2 arithmetic", (UDim2.new(0.5, 10, 0, 5) + UDim2.fromOffset(5, 5)) == UDim2.new(0.5, 15, 0, 10))
local cf = CFrame.new(1, 2, 3) * CFrame.Angles(0, math.pi / 2, 0)
check("CFrame mul point", (cf * Vector3.new(1, 0, 0) - Vector3.new(1, 2, 2)).Magnitude < 1e-6)
check("CFrame inverse", ((cf:Inverse() * cf).Position).Magnitude < 1e-9)
check("lookAt", (CFrame.lookAt(Vector3.new(), Vector3.new(0, 0, -10)).LookVector - Vector3.new(0, 0, -1)).Magnitude < 1e-9)
local changed = {}
p.Changed:Connect(function(k) changed[#changed + 1] = k end)
p.Name = "Other"
check("Changed passes prop name", changed[1] == "Name")
local iv = Instance.new("IntValue")
local got
iv.Changed:Connect(function(v) got = v end)
iv.Value = 7
check("ValueBase Changed passes value", got == 7)
local sigHit = false
local c = p:GetPropertyChangedSignal("Transparency"):Connect(function() sigHit = true end)
p.Transparency = 1
check("GetPropertyChangedSignal", sigHit)
c:Disconnect()
check("Disconnect", not c.Connected)
local t0 = os.clock()
task.wait(0.5)
check("task.wait advances virtual time", os.clock() - t0 >= 0.49)
local child
task.delay(0.2, function() local x = Instance.new("Folder") x.Name = "Late" x.Parent = f end)
child = f:WaitForChild("Late", 2)
check("WaitForChild waits", child and child.Name == "Late")
check("WaitForChild timeout returns nil", f:WaitForChild("Never", 0.3) == nil)
local fr = Instance.new("Frame")
local tw = game:GetService("TweenService"):Create(fr, TweenInfo.new(0.5), { BackgroundTransparency = 1 })
tw:Play()
task.wait(0.6)
check("tween reaches goal", fr.BackgroundTransparency == 1)
check("tween bad prop errors", errs(function() game:GetService("TweenService"):Create(fr, TweenInfo.new(1), { Nope = 1 }) end))
local m = Instance.new("Model")
local a = Instance.new("Part") a.Parent = m a.Position = Vector3.new(0, 0, 0)
local b = Instance.new("Part") b.Parent = m b.Position = Vector3.new(10, 0, 0)
m.PrimaryPart = a
m:PivotTo(CFrame.new(100, 0, 0))
check("PivotTo moves all parts", math.abs(a.Position.X - 100) < 1e-6 and math.abs(b.Position.X - 110) < 1e-6)
check("GetPivot", (m:GetPivot().Position - Vector3.new(100, 0, 0)).Magnitude < 1e-6)
p:Destroy()
check("Destroy locks Parent", errs(function() p.Parent = f end) and p.Parent == nil)
check("JSON roundtrip", game:GetService("HttpService"):JSONDecode(game:GetService("HttpService"):JSONEncode({ a = 1, b = { 1, 2 } })).b[2] == 2)
check("JSON mixed table errors", errs(function() game:GetService("HttpService"):JSONEncode({ 1, 2, x = 3 }) end))
check("GenerateGUID", #game:GetService("HttpService"):GenerateGUID(false) == 36)
local sg = Instance.new("ScreenGui")
sg.IgnoreGuiInset = true
sg.Parent = game:GetService("Players").LocalPlayer.PlayerGui
local box = Instance.new("Frame")
box.Size = UDim2.fromOffset(100, 50)
box.Position = UDim2.new(0.5, 0, 0, 0)
box.AnchorPoint = Vector2.new(0.5, 0)
box.Parent = sg
task.wait()
check("AbsoluteSize", box.AbsoluteSize == Vector2.new(100, 50))
check("AbsolutePosition with IgnoreGuiInset is shifted by the inset", box.AbsolutePosition.X == 590 and box.AbsolutePosition.Y < 0)
local sc = Instance.new("UIScale") sc.Scale = 2 sc.Parent = box
task.wait()
check("UIScale", box.AbsoluteSize == Vector2.new(200, 100))
local list = Instance.new("Frame") list.Size = UDim2.fromOffset(200, 300) list.Parent = sg
local ll = Instance.new("UIListLayout") ll.Padding = UDim.new(0, 5) ll.SortOrder = Enum.SortOrder.LayoutOrder ll.Parent = list
local r1 = Instance.new("Frame") r1.Size = UDim2.new(1, 0, 0, 20) r1.LayoutOrder = 2 r1.Parent = list
local r2 = Instance.new("Frame") r2.Size = UDim2.new(1, 0, 0, 30) r2.LayoutOrder = 1 r2.Parent = list
task.wait()
check("UIListLayout order + padding", r2.AbsolutePosition.Y + 35 == r1.AbsolutePosition.Y)
local lbl = Instance.new("TextLabel") lbl.Text = "hello world" lbl.TextSize = 14 lbl.Parent = sg
task.wait()
check("TextBounds non-zero", lbl.TextBounds.X > 30 and lbl.TextBounds.Y == 14)
check("os.time in event window", os.time() >= 1798174800)
check("Players.LocalPlayer", game:GetService("Players").LocalPlayer.Name == "SimPlayer")
check("GetService bad name errors", errs(function() game:GetService("NoSuchService") end))
check("CoreGui parent ok", pcall(function() local g = Instance.new("ScreenGui") g.Parent = game:GetService("CoreGui") end))
check("Raycast hits ground", workspace:Raycast(Vector3.new(0, 100, 0), Vector3.new(0, -200, 0)) ~= nil)
check("camera viewport", workspace.CurrentCamera.ViewportSize.X > 0)
for _, r in ipairs(results) do print(r) end
]=]
local env = Sim.newScriptEnv()
local fn, err = __host.compile(checks, "=selftest", env)
assert(fn, err)
local co = coroutine.create(fn)
Sim.resume(co)
Sim.run(5)
local fails = 0
for _, l in ipairs(Sim.output) do print(l) if string.sub(l, 1, 4) == "FAIL" then fails += 1 end end
for _, e in ipairs(Sim.errors) do print("ERROR", e.msg, e.trace) end
print(string.format("selftest: %d lines, %d failures", #Sim.output, fails))
