--!nocheck
-- Parts and assemblies, models, humanoids and animation, tools, prompts, modules, GUI object behaviors.
local Sim = ...
local T = Sim.types
local D = Sim.D
local fmt = string.format
local typeof = Sim.typeof
local methods, getters, setters = Sim.methods, Sim.getters, Sim.setters
local function mt(cls) methods[cls] = methods[cls] or {} return methods[cls] end
local function gt(cls) getters[cls] = getters[cls] or {} return getters[cls] end
local function st(cls) setters[cls] = setters[cls] or {} return setters[cls] end

-- ---------------------------------------------------------------------------
-- part registry and assemblies
-- ---------------------------------------------------------------------------
local parts = setmetatable({}, { __mode = "k" })
Sim.onCreate.BasePart = function(inst, d)
    parts[inst] = true
    d.props.CFrame = T.CFrame.identity
    d.defaulted.CFrame = true
end
function Sim.allParts()
    local out = {}
    for p in pairs(parts) do
        local d = D[p]
        if d and not d.destroyed then out[#out + 1] = p end
    end
    return out
end

-- assembly: { root = part, offsets = { [part] = CFrame offset from root } }
function Sim.weld(root, part)
    local rd = D[root]
    local asm = rd.assembly
    if not asm then
        asm = { root = root, offsets = { [root] = T.CFrame.identity } }
        rd.assembly = asm
    end
    local rootCF = rd.props.CFrame
    asm.offsets[part] = rootCF:Inverse() * D[part].props.CFrame
    D[part].assembly = asm
end

local function moveAssembly(part, newCF)
    local d = D[part]
    local asm = d.assembly
    if not asm then
        local old = d.props.CFrame
        d.props.CFrame = newCF
        d.defaulted.CFrame = true
        if old ~= newCF then
            Sim.firePropChanged(part, "CFrame")
            Sim.firePropChanged(part, "Position")
        end
        return
    end
    local off = asm.offsets[part] or T.CFrame.identity
    local rootCF = newCF * off:Inverse()
    for p, o in pairs(asm.offsets) do
        local pd = D[p]
        if pd and not pd.destroyed then
            local cf = rootCF * o
            local old = pd.props.CFrame
            pd.props.CFrame = cf
            pd.defaulted.CFrame = true
            if old ~= cf then
                Sim.firePropChanged(p, "CFrame")
                Sim.firePropChanged(p, "Position")
            end
        end
    end
end
Sim.moveAssembly = moveAssembly

local bpGet, bpSet = gt("BasePart"), st("BasePart")
bpGet.Position = function(self, d) local c = d.props.CFrame return T.v3(c.X, c.Y, c.Z) end
bpGet.position = bpGet.Position
bpGet.Orientation = function(self, d)
    local x, y, z = d.props.CFrame:ToOrientation()
    return T.v3(math.deg(x), math.deg(y), math.deg(z))
end
bpGet.Rotation = function(self, d)
    local x, y, z = d.props.CFrame:ToEulerAnglesXYZ()
    return T.v3(math.deg(x), math.deg(y), math.deg(z))
end
bpGet.AssemblyRootPart = function(self, d) return d.assembly and d.assembly.root or self end
bpGet.AssemblyMass = function(self, d)
    if not d.assembly then return Sim.methods.BasePart.GetMass(self) end
    local m = 0
    for p in pairs(d.assembly.offsets) do m += Sim.methods.BasePart.GetMass(p) end
    return m
end
bpGet.Mass = function(self) return Sim.methods.BasePart.GetMass(self) end
bpGet.ReceiveAge = function() return 0 end
bpGet.ResizeIncrement = function() return 1 end
bpSet.CFrame = function(self, d, v) moveAssembly(self, v) end
bpSet.Position = function(self, d, v)
    local c = d.props.CFrame
    moveAssembly(self, T.CFrame.new(v.X, v.Y, v.Z) * c.Rotation)
end
bpSet.position = bpSet.Position
bpSet.Orientation = function(self, d, v)
    local c = d.props.CFrame
    moveAssembly(self, T.CFrame.new(c.X, c.Y, c.Z) * T.CFrame.fromOrientation(math.rad(v.X), math.rad(v.Y), math.rad(v.Z)))
end
bpSet.Rotation = function(self, d, v)
    local c = d.props.CFrame
    moveAssembly(self, T.CFrame.new(c.X, c.Y, c.Z) * T.CFrame.Angles(math.rad(v.X), math.rad(v.Y), math.rad(v.Z)))
end
local BPM = mt("BasePart")
function BPM.GetMass(self)
    local s = Sim.getProp(self, "Size")
    if Sim.getProp(self, "Massless") then return 0 end
    return 0.7 * s.X * s.Y * s.Z
end
function BPM.GetConnectedParts(self)
    local d = D[self]
    if not d.assembly then return { self } end
    local out = {}
    for p in pairs(d.assembly.offsets) do out[#out + 1] = p end
    return out
end
function BPM.GetJoints() return {} end
function BPM.GetTouchingParts() return {} end
function BPM.GetRootPart(self) local d = D[self] return d.assembly and d.assembly.root or self end
function BPM.ApplyImpulse(self, v)
    local cur = Sim.getProp(self, "AssemblyLinearVelocity")
    Sim.rawSet(self, "AssemblyLinearVelocity", cur + v / math.max(BPM.GetMass(self), 0.1))
end
function BPM.ApplyAngularImpulse() end
function BPM.ApplyImpulseAtPosition(self, v) BPM.ApplyImpulse(self, v) end
function BPM.GetNetworkOwner() return Sim.localPlayer end
function BPM.CanSetNetworkOwnership() return false, "Cannot change network ownership on the client" end
function BPM.SetNetworkOwner() error("Network Ownership API can only be called from the Server.", 2) end
function BPM.SetNetworkOwnershipAuto() error("Network Ownership API can only be called from the Server.", 2) end
function BPM.BreakJoints(self) local d = D[self] if d.assembly then d.assembly.offsets[self] = nil d.assembly = nil end end
function BPM.Resize() return true end
function BPM.GetVelocityAtPosition(self) return Sim.getProp(self, "AssemblyLinearVelocity") end
function BPM.IntersectAsync() error("IntersectAsync can only be called from the server", 2) end
function BPM.SubtractAsync() error("SubtractAsync can only be called from the server", 2) end
function BPM.UnionAsync() error("UnionAsync can only be called from the server", 2) end
local PVM = mt("PVInstance")
function PVM.GetPivot(self)
    local d = D[self]
    if d.info.isA.BasePart then return d.props.CFrame * (Sim.getProp(self, "PivotOffset") or T.CFrame.identity) end
    if d.info.isA.Model then
        local pp = Sim.getProp(self, "PrimaryPart")
        if pp then return D[pp].props.CFrame end
        local wp = d.props.WorldPivot
        local first
        for _, c in ipairs(Sim.methods.Instance.GetDescendants(self)) do
            if D[c].info.isA.BasePart then first = c break end
        end
        if wp and d.pivotSet then return wp end
        if first then return D[first].props.CFrame end
        return wp or T.CFrame.identity
    end
    return T.CFrame.identity
end
function PVM.PivotTo(self, cf)
    if typeof(cf) ~= "CFrame" then error("Unable to cast " .. typeof(cf) .. " to CoordinateFrame", 2) end
    local d = D[self]
    if d.info.isA.BasePart then
        moveAssembly(self, cf * (Sim.getProp(self, "PivotOffset") or T.CFrame.identity):Inverse())
        return
    end
    local cur = PVM.GetPivot(self)
    local delta = cf * cur:Inverse()
    local moved = {}
    for _, c in ipairs(Sim.methods.Instance.GetDescendants(self)) do
        local cd = D[c]
        if cd.info.isA.BasePart then
            local asm = cd.assembly
            local key = asm or c
            if not moved[key] then
                moved[key] = true
                local target = asm and asm.root or c
                moveAssembly(target, delta * D[target].props.CFrame)
            end
        end
    end
    d.props.WorldPivot = cf
    d.defaulted.WorldPivot = true
    d.pivotSet = true
end
local ModelM = mt("Model")
local function bbox(self)
    local mn, mx
    for _, c in ipairs(Sim.methods.Instance.GetDescendants(self)) do
        if D[c].info.isA.BasePart then
            local p, s = Sim.getProp(c, "Position"), Sim.getProp(c, "Size") / 2
            local lo, hi = p - s, p + s
            mn = mn and mn:Min(lo) or lo
            mx = mx and mx:Max(hi) or hi
        end
    end
    return mn, mx
end
function ModelM.GetBoundingBox(self)
    local mn, mx = bbox(self)
    if not mn then return PVM.GetPivot(self), T.v3(0, 0, 0) end
    local c = (mn + mx) / 2
    return T.CFrame.new(c), mx - mn
end
function ModelM.GetExtentsSize(self)
    local mn, mx = bbox(self)
    if not mn then return T.v3(0, 0, 0) end
    return mx - mn
end
function ModelM.MoveTo(self, pos) PVM.PivotTo(self, T.CFrame.new(pos) * PVM.GetPivot(self).Rotation) end
function ModelM.TranslateBy(self, v) PVM.PivotTo(self, PVM.GetPivot(self) + v) end
function ModelM.SetPrimaryPartCFrame(self, cf)
    local pp = Sim.getProp(self, "PrimaryPart")
    if not pp then error("Model:SetPrimaryPartCFrame() failed because no PrimaryPart has been set, or the PrimaryPart no longer exists. Please set Model.PrimaryPart before using this.", 2) end
    PVM.PivotTo(self, cf)
end
function ModelM.GetPrimaryPartCFrame(self)
    local pp = Sim.getProp(self, "PrimaryPart")
    if not pp then error("Model:GetPrimaryPartCFrame() failed because no PrimaryPart has been set", 2) end
    return D[pp].props.CFrame
end
function ModelM.GetScale() return 1 end
function ModelM.ScaleTo() end
function ModelM.BreakJoints() end
function ModelM.MakeJoints() end
function ModelM.GetModelCFrame(self) return PVM.GetPivot(self) end
function ModelM.GetModelSize(self) return ModelM.GetExtentsSize(self) end

-- ---------------------------------------------------------------------------
-- Humanoid
-- ---------------------------------------------------------------------------
local humGet, humSet = gt("Humanoid"), st("Humanoid")
Sim.onCreate.Humanoid = function(inst, d)
    d.state = Sim.Enum.HumanoidStateType.Running
    d.stateEnabled = {}
end
humGet.RootPart = function(self, d)
    local model = d.parent
    return model and Sim.findChild(model, "HumanoidRootPart") or nil
end
humGet.SeatPart = function(self, d) return d.seat end
humGet.MoveDirection = function(self, d) return d.moveDir or T.v3(0, 0, 0) end
humGet.FloorMaterial = function(self, d) return d.airborne and Sim.Enum.Material.Air or Sim.Enum.Material.Plastic end
humSet.Health = function(self, d, v)
    local maxH = Sim.getProp(self, "MaxHealth")
    local old = Sim.getProp(self, "Health")
    if d.dead then
        d.props.Health = math.min(v, 0)
        return
    end
    v = math.clamp(v, 0, maxH)
    d.props.Health = v
    d.defaulted.Health = true
    if v ~= old then
        Sim.firePropChanged(self, "Health")
        Sim.fireEvent(self, "HealthChanged", v)
    end
    if v <= 0 and not d.dead then
        d.dead = true
        local prev = d.state
        d.state = Sim.Enum.HumanoidStateType.Dead
        Sim.fireEvent(self, "StateChanged", prev, d.state)
        Sim.fireEvent(self, "Died")
        if Sim.onHumanoidDied then Sim.onHumanoidDied(self) end
    end
end
humSet.MaxHealth = function(self, d, v)
    d.props.MaxHealth = v
    d.defaulted.MaxHealth = true
    Sim.firePropChanged(self, "MaxHealth")
    if Sim.getProp(self, "Health") > v then humSet.Health(self, d, v) end
end
humSet.Sit = function(self, d, v)
    local old = Sim.getProp(self, "Sit")
    d.props.Sit = v
    d.defaulted.Sit = true
    if not v and d.seat then
        Sim.rawSet(d.seat, "Occupant", nil)
        d.seat = nil
    end
    if old ~= v then Sim.firePropChanged(self, "Sit") end
end
humSet.Jump = function(self, d, v)
    d.props.Jump = v
    d.defaulted.Jump = true
    if v and not d.dead then
        local prev = d.state
        d.state = Sim.Enum.HumanoidStateType.Jumping
        Sim.fireEvent(self, "StateChanged", prev, d.state)
        Sim.fireEvent(self, "Jumping", true)
        if d.seat then humSet.Sit(self, d, false) end
        Sim.task.delay(0.1, function() if D[self] then D[self].props.Jump = false end end)
    end
    Sim.firePropChanged(self, "Jump")
end
local HM = mt("Humanoid")
function HM.ChangeState(self, state)
    local d = D[self]
    if typeof(state) ~= "EnumItem" then error("Unable to cast value to Enum.HumanoidStateType", 2) end
    if d.dead then return end
    if d.stateEnabled[state.Name] == false then return end
    local prev = d.state
    d.state = state
    Sim.fireEvent(self, "StateChanged", prev, state)
    if state.Name == "Dead" then humSet.Health(self, d, 0) end
    if state.Name == "Jumping" then Sim.fireEvent(self, "Jumping", true) end
end
function HM.GetState(self) return D[self].state end
function HM.SetStateEnabled(self, state, on) D[self].stateEnabled[state.Name] = on and true or false end
function HM.GetStateEnabled(self, state) return D[self].stateEnabled[state.Name] ~= false end
function HM.MoveTo(self, pos, part)
    if typeof(pos) ~= "Vector3" then error("Unable to cast value to Vector3", 2) end
    D[self].moveTarget = { pos = pos, part = part, t = Sim.now }
end
function HM.Move(self, dir, relative) D[self].moveDir = dir end
function HM.TakeDamage(self, n)
    local d = D[self]
    local model = d.parent
    if model and Sim.methods.Instance.FindFirstChildOfClass(model, "ForceField") then return end
    humSet.Health(self, d, Sim.getProp(self, "Health") - n)
end
function HM.EquipTool(self, tool)
    if not Sim.isInstance(tool) or not D[tool].info.isA.Tool then
        error("Humanoid:EquipTool() argument must be a Tool", 2)
    end
    local d = D[self]
    local model = d.parent
    if not model then return end
    HM.UnequipTools(self)
    Sim.setParent(tool, model)
    Sim.fireEvent(tool, "Equipped", Sim.methods.Player.GetMouse(Sim.localPlayer))
end
function HM.UnequipTools(self)
    local d = D[self]
    local model = d.parent
    if not model then return end
    local player = Sim.methods.Players.GetPlayerFromCharacter(Sim.services.Players, model)
    local backpack = player and Sim.findChild(player, "Backpack")
    for _, c in ipairs(table.clone(D[model].children)) do
        if D[c].info.isA.Tool then
            if backpack then Sim.setParent(c, backpack) else Sim.setParent(c, nil) end
            Sim.fireEvent(c, "Unequipped")
        end
    end
end
local function newTrack(anim, owner)
    if not Sim.isInstance(anim) or not D[anim].info.isA.Animation then
        error("Unable to cast value to Object", 3)
    end
    local track = Sim.create("AnimationTrack", { Name = Sim.getProp(anim, "Name") })
    local td = D[track]
    td.anim = anim
    td.owner = owner
    td.playing = false
    return track
end
function HM.LoadAnimation(self, anim) return newTrack(anim, self) end
function HM.GetPlayingAnimationTracks(self)
    local out = {}
    for _, t in ipairs(D[self].tracks or {}) do if D[t].playing then out[#out + 1] = t end end
    return out
end
function HM.GetAccessories() return {} end
function HM.AddAccessory() end
function HM.RemoveAccessories() end
function HM.GetAppliedDescription() return Sim.create("HumanoidDescription") end
function HM.ApplyDescription() error("ApplyDescription can only be called by the backend server", 2) end
function HM.GetLimb() return Sim.Enum.Limb.Unknown end
function HM.BuildRigFromAttachments() end
function HM.GetBodyPartR15() return Sim.Enum.BodyPartR15.Unknown end
function HM.GetMoveVelocity() return T.v3(0, 0, 0) end
function HM.UnequipTools2() end
local AnimM = mt("Animator")
function AnimM.LoadAnimation(self, anim) return newTrack(anim, self) end
function AnimM.GetPlayingAnimationTracks() return {} end
function AnimM.StepAnimations() end
function AnimM.ApplyJointVelocities() end
local ATM = mt("AnimationTrack")
function ATM.Play(self, fade, weight, speed)
    local d = D[self]
    d.playing = true
    Sim.rawSet(self, "IsPlaying", true, true)
    if speed then Sim.rawSet(self, "Speed", speed, true) end
    local length = 1
    Sim.task.delay(length / math.max(speed or 1, 0.01), function()
        if D[self] and D[self].playing and not Sim.getProp(self, "Looped") then
            D[self].playing = false
            Sim.rawSet(self, "IsPlaying", false, true)
            Sim.fireEvent(self, "Stopped")
            Sim.fireEvent(self, "Ended")
        end
    end)
end
function ATM.Stop(self)
    local d = D[self]
    if d.playing then
        d.playing = false
        Sim.rawSet(self, "IsPlaying", false, true)
        Sim.fireEvent(self, "Stopped")
    end
end
function ATM.AdjustSpeed(self, s) Sim.rawSet(self, "Speed", s, true) end
function ATM.AdjustWeight() end
function ATM.GetMarkerReachedSignal(self, name) return Sim.getSignal(self, "KeyframeReached") end
function ATM.GetTimeOfKeyframe() return 0 end
gt("AnimationTrack").Length = function() return 1 end
gt("AnimationTrack").IsPlaying = function(self) return D[self].playing == true end
gt("AnimationTrack").Animation = function(self) return D[self].anim end

-- ---------------------------------------------------------------------------
-- Seats
-- ---------------------------------------------------------------------------
local SeatM = mt("Seat")
function SeatM.Sit(self, hum)
    if not Sim.isInstance(hum) or not D[hum].info.isA.Humanoid then error("Seat:Sit() argument must be a Humanoid", 2) end
    local hd = D[hum]
    hd.seat = self
    Sim.rawSet(self, "Occupant", hum)
    Sim.rawSet(hum, "Sit", true)
end
local VSM = mt("VehicleSeat")
VSM.Sit = SeatM.Sit

-- ---------------------------------------------------------------------------
-- Tools, prompts, click detectors, touch
-- ---------------------------------------------------------------------------
local ToolM = mt("Tool")
function ToolM.Activate(self)
    local d = D[self]
    if not Sim.getProp(self, "Enabled") then return end
    Sim.fireEvent(self, "Activated")
    if Sim.onToolActivated then Sim.onToolActivated(self) end
end
function ToolM.Deactivate(self) Sim.fireEvent(self, "Deactivated") end

local PPM = mt("ProximityPrompt")
function PPM.InputHoldBegin(self)
    local hold = Sim.getProp(self, "HoldDuration")
    Sim.fireEvent(self, "PromptButtonHoldBegan", Sim.localPlayer)
    D[self].holdToken = {}
    local token = D[self].holdToken
    Sim.task.delay(hold, function()
        if D[self].holdToken == token then Sim.firePrompt(self) end
    end)
end
function PPM.InputHoldEnd(self)
    D[self].holdToken = nil
    Sim.fireEvent(self, "PromptButtonHoldEnded", Sim.localPlayer)
end
function Sim.firePrompt(prompt)
    if not Sim.getProp(prompt, "Enabled") then return false end
    Sim.fireEvent(prompt, "Triggered", Sim.localPlayer)
    Sim.fireEvent(prompt, "TriggerEnded", Sim.localPlayer)
    local handler = Sim.serverHandlers[prompt]
    if handler then
        Sim.task.delay(0.05, function()
            local ok, err = pcall(handler, Sim.localPlayer)
            if not ok then Sim.reportError("prompt handler failed: " .. tostring(err), "", "server") end
        end)
    end
    return true
end

-- ---------------------------------------------------------------------------
-- modules and scripts
-- ---------------------------------------------------------------------------
function Sim.require(m)
    if type(m) == "number" then error("require(assetId) cannot be called from a client LocalScript", 2) end
    if not Sim.isInstance(m) or not D[m].info.isA.ModuleScript then
        error("Attempted to call require with invalid argument(s).", 2)
    end
    local d = D[m]
    if d.moduleFactory and d.module == nil then
        local ok, res = pcall(d.moduleFactory)
        if not ok then error("Requested module experienced an error while loading: " .. tostring(res), 2) end
        d.module = res
    end
    if d.module == nil then error("Requested module experienced an error while loading", 2) end
    return d.module
end

-- ---------------------------------------------------------------------------
-- GUI objects
-- ---------------------------------------------------------------------------
local g2d = gt("GuiBase2d")
-- AbsolutePosition lives in the inset space (top bar excluded), like InputObject.Position
g2d.AbsolutePosition = function(self) local a = Sim.readLayout(self) return T.v2(a.x, a.y - Sim.guiInset) end
g2d.AbsoluteSize = function(self) local a = Sim.readLayout(self) return T.v2(a.w, a.h) end
g2d.AbsoluteRotation = function(self) return Sim.getProp(self, "Rotation") or 0 end
local lcGet = gt("LayerCollector")
lcGet.AbsolutePosition = function(self)
    local d = D[self]
    if d.info.isA.ScreenGui and Sim.getProp(self, "IgnoreGuiInset") then return T.v2(0, -Sim.guiInset) end
    if d.info.isA.ScreenGui then return T.v2(0, 0) end
    local a = Sim.layoutOf(self)
    return T.v2(a.x, a.y - Sim.guiInset)
end
lcGet.AbsoluteSize = function(self)
    local d = D[self]
    if d.info.isA.ScreenGui then
        local vp = Sim.viewport
        if Sim.getProp(self, "IgnoreGuiInset") then return vp end
        return T.v2(vp.X, vp.Y - Sim.guiInset)
    end
    local a = Sim.layoutOf(self)
    return T.v2(a.w, a.h)
end
local textGet = { "TextLabel", "TextButton", "TextBox" }
for _, cls in ipairs(textGet) do
    local g = gt(cls)
    g.TextBounds = function(self)
        local a = Sim.layoutOf(self)
        return a.textBounds or T.v2(0, 0)
    end
    g.TextFits = function(self)
        local a = Sim.layoutOf(self)
        local tb = a.textBounds or T.v2(0, 0)
        return tb.X <= a.w + 0.5 and tb.Y <= a.h + 0.5
    end
    g.ContentText = function(self, d)
        local t = d.props.Text or (cls == "TextLabel" and "Label" or cls == "TextButton" and "Button" or "TextBox")
        if Sim.getProp(self, "RichText") then t = string.gsub(t, "<[^>]+>", "") end
        return t
    end
end
local sfGet, sfSet = gt("ScrollingFrame"), st("ScrollingFrame")
sfGet.AbsoluteCanvasSize = function(self) local a = Sim.readLayout(self) return T.v2(a.canvasW or a.w, a.canvasH or a.h) end
sfGet.AbsoluteWindowSize = function(self) local a = Sim.readLayout(self) return T.v2(a.w, a.h) end
sfSet.CanvasPosition = function(self, d, v)
    local a = Sim.readLayout(self)
    local unit = Sim.canvasUnit(a.scale)
    local maxX = math.max(0, (a.canvasW or a.w) - a.w) / unit
    local maxY = math.max(0, (a.canvasH or a.h) - a.h) / unit
    local clamped = T.v2(math.clamp(v.X, 0, maxX), math.clamp(v.Y, 0, maxY))
    local old = d.props.CanvasPosition
    d.props.CanvasPosition = clamped
    d.defaulted.CanvasPosition = true
    if old ~= clamped then
        Sim.layoutDirty = true
        Sim.firePropChanged(self, "CanvasPosition")
    end
end

local TBM = mt("TextBox")
function TBM.CaptureFocus(self)
    if Sim.focusedTextBox and Sim.focusedTextBox ~= self then TBM.ReleaseFocus(Sim.focusedTextBox, false) end
    Sim.focusedTextBox = self
    if Sim.getProp(self, "ClearTextOnFocus") then Sim.set(self, "Text", "") end
    Sim.fireEvent(self, "Focused")
    Sim.fireEvent(Sim.services.UserInputService, "TextBoxFocused", self)
end
function TBM.ReleaseFocus(self, submitted)
    if Sim.focusedTextBox ~= self then return end
    Sim.focusedTextBox = nil
    Sim.fireEvent(self, "FocusLost", submitted and true or false, nil)
    Sim.fireEvent(Sim.services.UserInputService, "TextBoxFocusReleased", self)
end
function TBM.IsFocused(self) return Sim.focusedTextBox == self end

local GOM = mt("GuiObject")
local function tweenGui(self, props, dir, style, time, override, cb)
    local info = T.TweenInfo.new(time or 1, style or Sim.Enum.EasingStyle.Quad, dir or Sim.Enum.EasingDirection.Out)
    local tw = Sim.methods.TweenService.Create(Sim.services.TweenService, self, info, props)
    tw:Play()
    if cb then
        tw.Completed:Connect(function(state) cb(state) end)
    end
    return true
end
function GOM.TweenPosition(self, pos, dir, style, time, override, cb) return tweenGui(self, { Position = pos }, dir, style, time, override, cb) end
function GOM.TweenSize(self, size, dir, style, time, override, cb) return tweenGui(self, { Size = size }, dir, style, time, override, cb) end
function GOM.TweenSizeAndPosition(self, size, pos, dir, style, time, override, cb) return tweenGui(self, { Size = size, Position = pos }, dir, style, time, override, cb) end
local BPG = mt("BasePlayerGui")
function BPG.GetGuiObjectsAtPosition(self, x, y) return Sim.guiObjectsAt and Sim.guiObjectsAt(x, y, self) or {} end
local PGM = mt("PlayerGui")
function PGM.GetTopbarTransparency() return 0 end
function PGM.SetTopbarTransparency() end
local CGM = mt("CoreGui")
function CGM.SetUserGuiRendering() end
function CGM.TakeScreenshot() end
function CGM.ToggleRecording() end
mt("StarterGui").GetGuiObjectsAtPosition = function() return {} end

return Sim
