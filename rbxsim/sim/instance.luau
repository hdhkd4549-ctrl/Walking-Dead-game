--!nocheck
-- Instance system validated against the Roblox API dump: member lookup, typed property assignment,
-- hierarchy with its signals, attributes, tags, Clone/Destroy, namecall emulation for executor hooks.
local Sim = ...
local api = Sim.api
local T = Sim.types
local fmt = string.format
local typeof = Sim.typeof

local D = setmetatable({}, { __mode = "k" }) -- instance -> data
Sim.D = D
local InstanceMT = {}
Sim.InstanceMT = InstanceMT
Sim.getters, Sim.setters, Sim.methods, Sim.onCreate = {}, {}, {}, {}

-- ---------------------------------------------------------------------------
-- class info
-- ---------------------------------------------------------------------------
local infos = {}
local function parseProp(s)
    local t, flags, default = string.match(s, "^([^|]*)|([^|]*)|(.*)$")
    local spec = { type = t }
    for f in string.gmatch(flags, "[^,]+") do spec[f] = true end
    spec.rawDefault = default
    return spec
end

local function classInfo(name)
    local info = infos[name]
    if info then return info end
    local c = api.classes[name]
    if not c then return nil end
    local super = c.s and classInfo(c.s) or nil
    info = { name = name, super = super, isA = {}, props = {}, funcs = {}, events = {}, callbacks = {}, tags = {}, getter = {}, setter = {}, method = {} }
    if super then
        for k, v in pairs(super.isA) do info.isA[k] = v end
        for k, v in pairs(super.props) do info.props[k] = v end
        for k, v in pairs(super.funcs) do info.funcs[k] = v end
        for k, v in pairs(super.events) do info.events[k] = v end
        for k, v in pairs(super.callbacks) do info.callbacks[k] = v end
    end
    info.isA[name] = true
    for k, s in pairs(c.p) do
        local spec = parseProp(s)
        spec.owner = name
        info.props[k] = spec
    end
    for k, s in pairs(c.f) do
        local rt, flags, nparams = string.match(s, "^([^|]*)|([^|]*)|(.*)$")
        info.funcs[k] = { ret = rt, yields = string.find(flags, "y") ~= nil, deprecated = string.find(flags, "dep") ~= nil, n = tonumber(nparams), owner = name }
    end
    for k in pairs(c.e) do info.events[k] = name end
    for k in pairs(c.c) do info.callbacks[k] = name end
    for tag in string.gmatch(c.t or "", "[^,]+") do info.tags[tag] = true end
    info.isService = info.tags.Service == true
    info.creatable = not info.tags.NotCreatable and not info.isService
    -- ancestry list for getter/setter/method lookup (leaf first)
    info.chain = {}
    local cur = info
    while cur do
        table.insert(info.chain, cur.name)
        cur = cur.super
    end
    infos[name] = info
    return info
end
Sim.classInfo = classInfo

-- after replacing entries of Sim.methods/getters/setters at run time (instrumentation), drop the per-class caches
function Sim.flushLookupCaches()
    for _, info in pairs(infos) do
        info.method, info.getter, info.setter = {}, {}, {}
    end
end

local function lookup(registry, info, key, cacheName)
    local cache = info[cacheName]
    local v = cache[key]
    if v ~= nil then return v or nil end
    for _, cls in ipairs(info.chain) do
        local r = registry[cls]
        if r and r[key] then
            cache[key] = r[key]
            return r[key]
        end
    end
    cache[key] = false
    return nil
end

-- ---------------------------------------------------------------------------
-- defaults
-- ---------------------------------------------------------------------------
local rgb = function(r, g, b) return T.c3(r / 255, g / 255, b / 255) end
local defaults = {
    GuiObject = { BackgroundColor3 = rgb(163, 162, 165), BorderColor3 = rgb(27, 42, 53), BorderSizePixel = 1, Visible = true, ZIndex = 1,
        Size = T.udim2(0, 100, 0, 100), Interactable = true, BackgroundTransparency = 0, AnchorPoint = T.v2(0, 0) },
    GuiButton = { AutoButtonColor = true, Selectable = true, Active = true },
    TextLabel = { Text = "Label", Size = T.udim2(0, 200, 0, 50) },
    TextButton = { Text = "Button", Size = T.udim2(0, 200, 0, 50) },
    TextBox = { Text = "TextBox", Size = T.udim2(0, 200, 0, 50), ClearTextOnFocus = true, TextEditable = true, PlaceholderColor3 = rgb(178, 178, 178), Active = true, Selectable = true },
    ImageLabel = { ImageColor3 = rgb(255, 255, 255) },
    ImageButton = { ImageColor3 = rgb(255, 255, 255) },
    ScrollingFrame = { CanvasSize = T.udim2(0, 0, 2, 0), ScrollBarThickness = 12, ScrollingEnabled = true, ScrollBarImageColor3 = rgb(255, 255, 255),
        ScrollBarImageTransparency = 0, Active = true, ElasticBehavior = "WhenScrollable", ScrollingDirection = "XY", VerticalScrollBarPosition = "Right" },
    LayerCollector = { Enabled = true, ResetOnSpawn = true, ZIndexBehavior = "Sibling" },
    ScreenGui = { ClipToDeviceSafeArea = true },
    BillboardGui = { MaxDistance = math.huge, LightInfluence = 1, Active = false },
    UICorner = { CornerRadius = T.udim(0, 8) },
    UIStroke = { Color = rgb(0, 0, 0), Thickness = 1, Enabled = true, ApplyStrokeMode = "Contextual", LineJoinMode = "Round" },
    UIGradient = { Enabled = true },
    UIListLayout = { SortOrder = "LayoutOrder", FillDirection = "Vertical", HorizontalAlignment = "Left", VerticalAlignment = "Top" },
    UIGridLayout = { CellSize = T.udim2(0, 100, 0, 100), CellPadding = T.udim2(0, 5, 0, 5), SortOrder = "LayoutOrder", FillDirection = "Horizontal" },
    UIScale = { Scale = 1 },
    UISizeConstraint = { MaxSize = T.v2(math.huge, math.huge) },
    UIAspectRatioConstraint = { AspectRatio = 1 },
    UITextSizeConstraint = { MinTextSize = 1, MaxTextSize = 100 },
    BasePart = { Size = T.v3(4, 1, 2), CanCollide = true, CanTouch = true, CanQuery = true, Color = rgb(163, 162, 165), CastShadow = true, Material = "Plastic" },
    Humanoid = { Health = 100, MaxHealth = 100, WalkSpeed = 16, JumpPower = 50, JumpHeight = 7.2, UseJumpPower = true, HipHeight = 2, AutoRotate = true,
        NameDisplayDistance = 100, HealthDisplayDistance = 100, MaxSlopeAngle = 89, EvaluateStateMachine = true, BreakJointsOnDeath = true, RequiresNeck = true, AutoJumpEnabled = true },
    Camera = { FieldOfView = 70, CameraType = "Custom" },
    Lighting = { Brightness = 3, ClockTime = 14, FogEnd = 100000, FogColor = rgb(192, 192, 192), GlobalShadows = true, OutdoorAmbient = rgb(128, 128, 128), Ambient = rgb(70, 70, 70), ShadowSoftness = 0.2, EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1 },
    Sound = { Volume = 0.5, PlaybackSpeed = 1, RollOffMaxDistance = 10000, RollOffMinDistance = 10 },
    Highlight = { FillColor = rgb(255, 0, 0), OutlineColor = rgb(255, 255, 255), FillTransparency = 0.5, Enabled = true, DepthMode = "AlwaysOnTop" },
    ProximityPrompt = { MaxActivationDistance = 10, Enabled = true, ActionText = "Interact", KeyboardKeyCode = "E", RequiresLineOfSight = true },
    ClickDetector = { MaxActivationDistance = 32 },
    Tool = { RequiresHandle = true, CanBeDropped = true, Enabled = true },
    BlurEffect = { Size = 24, Enabled = true },
    PostEffect = { Enabled = true },
    ColorCorrectionEffect = { TintColor = rgb(255, 255, 255) },
    Sky = { CelestialBodiesShown = true, StarCount = 3000, MoonTextureId = "rbxasset://sky/moon.jpg", SunTextureId = "rbxasset://sky/sun.jpg", MoonAngularSize = 11, SunAngularSize = 21 },
    Atmosphere = { Density = 0.395, Offset = 0, Color = rgb(199, 170, 107), Decay = rgb(92, 60, 13), Glare = 0, Haze = 0 },
    ParticleEmitter = { Enabled = true, Rate = 20 },
    Fire = { Enabled = true },
    Smoke = { Enabled = true },
    Sparkles = { Enabled = true },
    Trail = { Enabled = true },
    Beam = { Enabled = true },
    Workspace = { Gravity = 196.2, FallenPartsDestroyHeight = -500 },
    Players = { RespawnTime = 5, MaxPlayers = 12 },
    VehicleSeat = { MaxSpeed = 25, Torque = 10, TurnSpeed = 1, HeadsUpDisplay = true },
    BodyVelocity = { Velocity = T.v3(0, 2, 0), MaxForce = T.v3(4000, 4000, 4000), P = 1250 },
    BodyGyro = { MaxTorque = T.v3(400000, 0, 400000), P = 3000, D = 500 },
    BodyPosition = { MaxForce = T.v3(4000, 4000, 4000), P = 10000, D = 1250 },
    Animation = {},
    Attachment = {},
    Model = {},
    Explosion = { BlastRadius = 4, BlastPressure = 500000, DestroyJointRadiusPercent = 1, Visible = true },
}
local function defaultValue(info, key, spec)
    for _, cls in ipairs(info.chain) do
        local dd = defaults[cls]
        if dd and dd[key] ~= nil then
            local v = dd[key]
            if type(v) == "string" and string.sub(spec.type, 1, 5) == "Enum:" then
                local ok, item = pcall(Sim.coerceEnum, string.sub(spec.type, 6), v, key)
                if ok then return item end
            end
            return v
        end
    end
    if spec.rawDefault and spec.rawDefault ~= "" then
        local t = spec.type
        if string.sub(t, 1, 5) == "Enum:" then
            local ok, item = pcall(Sim.coerceEnum, string.sub(t, 6), spec.rawDefault, key)
            if ok then return item end
        else
            local v = T.parseDefault(t, spec.rawDefault)
            if v ~= nil then return v end
        end
    end
    local t = spec.type
    if string.sub(t, 1, 5) == "Enum:" then return Sim.enumDefault(string.sub(t, 6)) end
    if string.sub(t, 1, 6) == "Class:" then return nil end
    return T.defaultFor(t)
end
Sim.defaults = defaults

-- ---------------------------------------------------------------------------
-- helpers
-- ---------------------------------------------------------------------------
local function isInstance(v) return D[v] ~= nil end
Sim.isInstance = isInstance

local function fullName(inst)
    local parts = {}
    local cur = inst
    local guard = 0
    while cur and D[cur] do
        local d = D[cur]
        if d.className == "DataModel" then break end
        table.insert(parts, 1, d.props.Name)
        cur = d.parent
        guard += 1
        if guard > 200 then break end
    end
    return table.concat(parts, ".")
end
Sim.fullName = fullName

local function nameOf(inst) local d = D[inst] return d and d.props.Name or "NULL" end

local guiLike = { GuiBase2d = true, UIBase = true, UIComponent = true }
local function touchesLayout(info)
    return info.isA.GuiBase2d or info.isA.UIComponent or info.isA.UIBase or info.isA.UIStroke or info.isA.UICorner
end

local function getSignal(inst, d, name)
    local s = d.signals[name]
    if not s then
        s = Sim.newSignal(d.className .. "." .. name)
        d.signals[name] = s
    end
    return s
end
Sim.getSignal = function(inst, name)
    local d = D[inst]
    return getSignal(inst, d, name)
end

function Sim.fireEvent(inst, name, ...)
    local d = D[inst]
    if not d then return end
    local s = d.signals[name]
    if s then Sim.fire(s, ...) end
end

local function valueEquals(a, b)
    if a == b then return true end
    return false
end

-- properties whose change can move or resize something on screen
local layoutProps = {}
for _, k in ipairs({ "Size", "Position", "AnchorPoint", "Visible", "Parent", "Text", "TextSize", "Font", "FontFace", "TextWrapped", "TextScaled",
    "AutomaticSize", "LayoutOrder", "Padding", "FillDirection", "HorizontalAlignment", "VerticalAlignment", "CanvasSize", "CanvasPosition",
    "AutomaticCanvasSize", "Scale", "ZIndex", "ClipsDescendants", "Enabled", "IgnoreGuiInset", "DisplayOrder", "PaddingLeft", "PaddingRight",
    "PaddingTop", "PaddingBottom", "CellSize", "CellPadding", "MinSize", "MaxSize", "AspectRatio", "AspectType", "DominantAxis", "RichText",
    "SortOrder", "Name", "ScrollingDirection", "PlaceholderText", "FillDirectionMaxCells", "MinTextSize", "MaxTextSize", "SizeConstraint",
    "ScrollingEnabled", "ZIndexBehavior", "Interactable", "Active", "Wraps", "HorizontalFlex", "VerticalFlex" }) do
    layoutProps[k] = true
end
local function firePropChanged(inst, d, key, newValue)
    if d.trackLayout and layoutProps[key] then Sim.layoutDirty = true end
    local ps = d.propSignals[key]
    if ps then Sim.fire(ps) end
    local ch = d.signals.Changed
    if ch then
        if d.info.isA.ValueBase and key == "Value" then
            Sim.fire(ch, newValue)
        elseif not d.info.isA.ValueBase then
            Sim.fire(ch, key)
        end
    end
end
Sim.firePropChanged = function(inst, key)
    local d = D[inst]
    if d then firePropChanged(inst, d, key, d.props[key]) end
end

-- raw property access used by the simulator itself (no validation, fires change signals)
function Sim.rawGet(inst, key)
    local d = D[inst]
    local v = d.props[key]
    if v == nil and d.props[key] == nil then
        local spec = d.info.props[key]
        if spec and d.defaulted[key] == nil then
            v = defaultValue(d.info, key, spec)
            d.props[key] = v
            d.defaulted[key] = true
        end
    end
    return v
end
function Sim.rawSet(inst, key, value, silent)
    local d = D[inst]
    local old = Sim.rawGet(inst, key)
    d.props[key] = value
    d.defaulted[key] = true
    if not silent and not valueEquals(old, value) then firePropChanged(inst, d, key, value) end
end

-- ---------------------------------------------------------------------------
-- creation
-- ---------------------------------------------------------------------------
local creating = 0
local function construct(className)
    local info = classInfo(className)
    local inst = setmetatable({}, InstanceMT)
    local d = {
        info = info, className = className, props = { Name = className }, defaulted = { Name = true },
        children = {}, parent = nil, signals = {}, propSignals = {}, attrs = {}, attrSignals = {}, tags = {},
        id = Sim.nextId(), trackLayout = touchesLayout(info) and true or false,
    }
    D[inst] = d
    Sim.register(inst, "Instance")
    for _, cls in ipairs(info.chain) do
        local hook = Sim.onCreate[cls]
        if hook then hook(inst, d) end
    end
    return inst, d
end
Sim.construct = construct
local idCounter = 0
function Sim.nextId() idCounter += 1 return idCounter end

-- service/internal creation (bypasses creatable checks)
function Sim.create(className, props, parent)
    local inst, d = construct(className)
    if props then
        for k, v in pairs(props) do
            if k ~= "Parent" then
                d.props[k] = v
                d.defaulted[k] = true
            end
        end
    end
    if parent then Sim.setParent(inst, parent) end
    return inst
end

-- ---------------------------------------------------------------------------
-- hierarchy
-- ---------------------------------------------------------------------------
local function isDescendantOf(inst, ancestor)
    local cur = D[inst].parent
    local guard = 0
    while cur do
        if cur == ancestor then return true end
        cur = D[cur].parent
        guard += 1
        if guard > 500 then break end
    end
    return false
end
Sim.isDescendantOf = isDescendantOf

local function forEachDescendant(inst, fn)
    for _, c in ipairs(table.clone(D[inst].children)) do
        fn(c)
        forEachDescendant(c, fn)
    end
end
Sim.forEachDescendant = forEachDescendant

local function fireUpward(start, signalName, arg)
    local cur = start
    local guard = 0
    while cur do
        local d = D[cur]
        local s = d.signals[signalName]
        if s then Sim.fire(s, arg) end
        cur = d.parent
        guard += 1
        if guard > 500 then break end
    end
end

function Sim.setParent(inst, newParent, level)
    local d = D[inst]
    level = level or 3
    if d.locked then
        error(fmt("The Parent property of %s is locked, current parent: %s, new parent %s", d.props.Name, d.parent and nameOf(d.parent) or "NULL", newParent and nameOf(newParent) or "NULL"), level)
    end
    if newParent ~= nil then
        if not D[newParent] then
            error(fmt("Unable to assign property Parent. Object expected, got %s", typeof(newParent)), level)
        end
        if newParent == inst or isDescendantOf(newParent, inst) then
            error(fmt("Attempt to set parent of %s to %s would result in circular reference", fullName(inst), fullName(newParent)), level)
        end
    end
    local old = d.parent
    if old == newParent then return end
    if d.info.isService and old ~= nil then
        error(fmt("Unable to change the parent of %s", d.className), level)
    end
    if old then
        -- DescendantRemoving fires before the change
        fireUpward(old, "DescendantRemoving", inst)
        forEachDescendant(inst, function(c) fireUpward(old, "DescendantRemoving", c) end)
        local list = D[old].children
        for i = #list, 1, -1 do
            if list[i] == inst then table.remove(list, i) break end
        end
    end
    d.parent = newParent
    if newParent then table.insert(D[newParent].children, inst) end
    if d.trackLayout or (old and D[old].trackLayout) or (newParent and D[newParent].trackLayout) then Sim.layoutDirty = true end
    firePropChanged(inst, d, "Parent", newParent)
    local anc = d.signals.AncestryChanged
    if anc then Sim.fire(anc, inst, newParent) end
    forEachDescendant(inst, function(c)
        local cs = D[c].signals.AncestryChanged
        if cs then Sim.fire(cs, inst, newParent) end
    end)
    if old then
        local s = D[old].signals.ChildRemoved
        if s then Sim.fire(s, inst) end
    end
    if newParent then
        local s = D[newParent].signals.ChildAdded
        if s then Sim.fire(s, inst) end
        fireUpward(newParent, "DescendantAdded", inst)
        forEachDescendant(inst, function(c) fireUpward(newParent, "DescendantAdded", c) end)
    end
    if Sim.onReparent then Sim.onReparent(inst, old, newParent) end
end

-- ---------------------------------------------------------------------------
-- property coercion
-- ---------------------------------------------------------------------------
local numericTypes = { int = "int", int64 = "int64", float = "float", double = "double" }
local stringTypes = { string = true, Content = true, ContentId = true, ProtectedString = true, BinaryString = true }
local function badType(key, expected, v, level)
    error(fmt("Unable to assign property %s. %s expected, got %s", key, expected, typeof(v)), level)
end

local function hasNaN(v, t)
    if t == "Vector3" then return v.X ~= v.X or v.Y ~= v.Y or v.Z ~= v.Z or math.abs(v.X) == math.huge or math.abs(v.Y) == math.huge or math.abs(v.Z) == math.huge end
    if t == "CFrame" then return v.X ~= v.X or v.Y ~= v.Y or v.Z ~= v.Z or math.abs(v.X) == math.huge end
    if t == "Vector2" then return v.X ~= v.X or v.Y ~= v.Y end
    if t == "UDim2" then return v.X.Scale ~= v.X.Scale or v.Y.Scale ~= v.Y.Scale end
    return false
end

local function coerce(spec, v, key, level)
    local t = spec.type
    local nt = numericTypes[t]
    if t == "bool" then
        if type(v) ~= "boolean" then badType(key, "bool", v, level) end
        return v
    elseif nt then
        local n = (type(v) == "number" and v) or (type(v) == "string" and tonumber(v)) or nil
        if n == nil then badType(key, nt, v, level) end
        if n ~= n then Sim.note("nan", "NaN assigned to " .. spec.owner .. "." .. key) end
        if nt == "int" or nt == "int64" then
            if n ~= n or n == math.huge or n == -math.huge then return 0 end
            if n >= 0 then n = math.floor(n) else n = -math.floor(-n) end
        end
        return n
    elseif stringTypes[t] then
        if type(v) == "number" then return tostring(v) end
        if type(v) ~= "string" then badType(key, "string", v, level) end
        return v
    elseif string.sub(t, 1, 5) == "Enum:" then
        return Sim.coerceEnum(string.sub(t, 6), v, key, level)
    elseif string.sub(t, 1, 6) == "Class:" then
        if v == nil then return nil end
        if not isInstance(v) then badType(key, "Object", v, level) end
        local want = string.sub(t, 7)
        if want ~= "Instance" and not D[v].info.isA[want] then
            error(fmt("Unable to assign property %s. %s expected, got %s", key, want, D[v].className), level)
        end
        return v
    elseif t == "OptionalCoordinateFrame" then
        if v == nil then return nil end
        if typeof(v) ~= "CFrame" then badType(key, "CFrame", v, level) end
        return v
    elseif t == "PhysicalProperties" then
        if v == nil then return nil end
        if typeof(v) ~= "PhysicalProperties" then badType(key, "PhysicalProperties", v, level) end
        return v
    else
        local vt = typeof(v)
        if vt ~= t then badType(key, t, v, level) end
        if hasNaN(v, t) then
            Sim.note("nan", "non-finite " .. t .. " assigned to " .. spec.owner .. "." .. key)
        end
        return v
    end
end
Sim.coerce = coerce

-- ---------------------------------------------------------------------------
-- namecall emulation
-- ---------------------------------------------------------------------------
local trampolines = {}
Sim.namecallMethod = nil
local function trampoline(name)
    local f = trampolines[name]
    if not f then
        f = function(self, ...)
            Sim.namecallMethod = name
            local nc = InstanceMT.__namecall
            return nc(self, ...)
        end
        trampolines[name] = f
    end
    return f
end

local stubWarned = {}
local function resolveMethod(info, name)
    local m = lookup(Sim.methods, info, name, "method")
    if m then return m end
    local f = info.funcs[name]
    if f then
        return function(self, ...)
            local key = info.name .. ":" .. name
            Sim.note("unimplemented", key)
            local rt = f.ret
            if rt == "void" or rt == "null" then return end
            if rt == "bool" then return false end
            if numericTypes[rt] then return 0 end
            if rt == "string" then return "" end
            if rt == "Objects" or rt == "Array" or rt == "Dictionary" or rt == "Instances" or rt == "Tuple" then return {} end
            if string.sub(rt, 1, 6) == "Class:" then return nil end
            return T.defaultFor(rt)
        end
    end
    return nil
end
Sim.resolveMethod = resolveMethod

local function dispatch(self, name, ...)
    local d = D[self]
    if not d then
        error(fmt("Expected ':' not '.' calling member function %s", tostring(name)), 3)
    end
    local m = resolveMethod(d.info, name)
    if not m then
        error(fmt("%s is not a valid member of %s \"%s\"", tostring(name), d.className, fullName(self)), 3)
    end
    return m(self, ...)
end

-- ---------------------------------------------------------------------------
-- metatable
-- ---------------------------------------------------------------------------
local function findChild(d, name)
    for _, c in ipairs(d.children) do
        if D[c].props.Name == name then return c end
    end
    return nil
end
Sim.findChild = function(inst, name) return findChild(D[inst], name) end

local function getProp(self, d, key, spec)
    local g = lookup(Sim.getters, d.info, key, "getter")
    if g then return g(self, d) end
    local v = d.props[key]
    if v == nil and not d.defaulted[key] then
        v = defaultValue(d.info, key, spec)
        d.props[key] = v
        d.defaulted[key] = true
    end
    return v
end
Sim.getProp = function(inst, key)
    local d = D[inst]
    local spec = d.info.props[key]
    if not spec then return nil end
    return getProp(inst, d, key, spec)
end

local function originalIndex(self, key)
    local d = D[self]
    if not d then error("attempt to index a destroyed simulator object", 2) end
    if type(key) ~= "string" then
        error(fmt("invalid argument #2 (string expected, got %s)", typeof(key)), 2)
    end
    local info = d.info
    local spec = info.props[key]
    if spec then
        if spec.ns and not Sim.allowHidden then
            error(fmt("%s is not a valid member of %s \"%s\"", key, d.className, fullName(self)), 2)
        end
        return getProp(self, d, key, spec)
    end
    if info.funcs[key] or lookup(Sim.methods, info, key, "method") then
        return trampoline(key)
    end
    if info.events[key] then return getSignal(self, d, key) end
    local c = findChild(d, key)
    if c then return c end
    if info.callbacks[key] then
        error(fmt("%s is a callback member of %s; you can only set the callback value, get is not available", key, d.className), 2)
    end
    error(fmt("%s is not a valid member of %s \"%s\"", key, d.className, fullName(self)), 2)
end

local function originalNewindex(self, key, value)
    local d = D[self]
    if not d then error("attempt to index a destroyed simulator object", 2) end
    if type(key) ~= "string" then
        error(fmt("invalid argument #2 (string expected, got %s)", typeof(key)), 2)
    end
    local info = d.info
    local spec = info.props[key]
    if not spec then
        if info.callbacks[key] then
            if value ~= nil and type(value) ~= "function" then
                error(fmt("%s must be a function", key), 2)
            end
            d.callbacks = d.callbacks or {}
            d.callbacks[key] = value
            return
        end
        error(fmt("%s is not a valid member of %s \"%s\"", key, d.className, fullName(self)), 2)
    end
    if spec.ro then
        error(fmt("Unable to assign property %s. Property is read only", key), 2)
    end
    if spec.ns and not Sim.allowHidden then
        error(fmt("%s is not a valid member of %s \"%s\"", key, d.className, fullName(self)), 2)
    end
    if key == "Parent" then
        Sim.setParent(self, coerce(spec, value, key, 3), 3)
        return
    end
    local v = coerce(spec, value, key, 3)
    local setter = lookup(Sim.setters, info, key, "setter")
    if setter then
        setter(self, d, v)
        return
    end
    local old = getProp(self, d, key, spec)
    d.props[key] = v
    d.defaulted[key] = true
    if not valueEquals(old, v) then firePropChanged(self, d, key, v) end
end

InstanceMT.__index = originalIndex
InstanceMT.__newindex = originalNewindex
InstanceMT.__namecall = function(self, ...)
    return dispatch(self, Sim.namecallMethod, ...)
end
InstanceMT.__tostring = function(self)
    local d = D[self]
    return d and d.props.Name or "Instance"
end
InstanceMT.__metatable = "The metatable is locked"
InstanceMT.__iter = function() error("attempt to iterate over a userdata value", 2) end
InstanceMT.__len = function() error("attempt to get length of a userdata value", 2) end
InstanceMT.__concat = function(a, b)
    error(fmt("attempt to concatenate %s with %s", typeof(a), typeof(b)), 2)
end
Sim.originalIndex = originalIndex
Sim.originalNewindex = originalNewindex
Sim.dispatch = dispatch

-- simulator-side property write that still validates the type (used by world logic)
function Sim.set(inst, key, value)
    originalNewindex(inst, key, value)
end
function Sim.get(inst, key)
    return originalIndex(inst, key)
end

-- ---------------------------------------------------------------------------
-- generic Instance methods
-- ---------------------------------------------------------------------------
local M = {}
Sim.methods.Instance = M
Sim.methods.Object = Sim.methods.Object or {}

local function checkSelf(self, name)
    if not D[self] then error(fmt("Expected ':' not '.' calling member function %s", name), 3) end
    return D[self]
end
Sim.checkSelf = checkSelf

local function argString(v, i, fname)
    if type(v) == "number" then return tostring(v) end
    if type(v) ~= "string" then
        error(fmt("invalid argument #%d to '%s' (string expected, got %s)", i, fname, typeof(v)), 3)
    end
    return v
end

function M.FindFirstChild(self, name, recursive)
    local d = checkSelf(self, "FindFirstChild")
    name = argString(name, 1, "FindFirstChild")
    for _, c in ipairs(d.children) do
        if D[c].props.Name == name then return c end
    end
    if recursive then
        for _, c in ipairs(d.children) do
            local r = M.FindFirstChild(c, name, true)
            if r then return r end
        end
    end
    return nil
end
function M.FindFirstChildOfClass(self, className)
    local d = checkSelf(self, "FindFirstChildOfClass")
    className = argString(className, 1, "FindFirstChildOfClass")
    for _, c in ipairs(d.children) do
        if D[c].className == className then return c end
    end
    return nil
end
function M.FindFirstChildWhichIsA(self, className, recursive)
    local d = checkSelf(self, "FindFirstChildWhichIsA")
    className = argString(className, 1, "FindFirstChildWhichIsA")
    for _, c in ipairs(d.children) do
        if D[c].info.isA[className] then return c end
    end
    if recursive then
        for _, c in ipairs(d.children) do
            local r = M.FindFirstChildWhichIsA(c, className, true)
            if r then return r end
        end
    end
    return nil
end
function M.FindFirstAncestor(self, name)
    local d = checkSelf(self, "FindFirstAncestor")
    local cur = d.parent
    while cur do
        if D[cur].props.Name == name then return cur end
        cur = D[cur].parent
    end
    return nil
end
function M.FindFirstAncestorOfClass(self, className)
    local d = checkSelf(self, "FindFirstAncestorOfClass")
    local cur = d.parent
    while cur do
        if D[cur].className == className then return cur end
        cur = D[cur].parent
    end
    return nil
end
function M.FindFirstAncestorWhichIsA(self, className)
    local d = checkSelf(self, "FindFirstAncestorWhichIsA")
    local cur = d.parent
    while cur do
        if D[cur].info.isA[className] then return cur end
        cur = D[cur].parent
    end
    return nil
end
function M.FindFirstDescendant(self, name)
    checkSelf(self, "FindFirstDescendant")
    return M.FindFirstChild(self, name, true)
end
function M.GetChildren(self)
    local d = checkSelf(self, "GetChildren")
    return table.clone(d.children)
end
M.getChildren = M.GetChildren
M.children = M.GetChildren
function M.GetDescendants(self)
    checkSelf(self, "GetDescendants")
    local out = {}
    local function walk(inst)
        for _, c in ipairs(D[inst].children) do
            out[#out + 1] = c
            walk(c)
        end
    end
    walk(self)
    return out
end
function M.IsA(self, className)
    local d = checkSelf(self, "IsA")
    return d.info.isA[className] == true
end
M.isA = M.IsA
function M.IsDescendantOf(self, ancestor)
    checkSelf(self, "IsDescendantOf")
    if ancestor == nil then return false end
    if not D[ancestor] then error("invalid argument #1 to 'IsDescendantOf' (Instance expected)", 2) end
    return isDescendantOf(self, ancestor)
end
function M.IsAncestorOf(self, descendant)
    checkSelf(self, "IsAncestorOf")
    if descendant == nil then return false end
    return isDescendantOf(descendant, self)
end
function M.GetFullName(self)
    checkSelf(self, "GetFullName")
    return fullName(self)
end
function M.ClearAllChildren(self)
    local d = checkSelf(self, "ClearAllChildren")
    for _, c in ipairs(table.clone(d.children)) do
        if not D[c].locked then M.Destroy(c) end
    end
end

local function disconnectAll(d)
    for _, s in pairs(d.signals) do
        for _, c in ipairs(table.clone(Sim.signalConnections(s))) do c:Disconnect() end
    end
    for _, s in pairs(d.propSignals) do
        for _, c in ipairs(table.clone(Sim.signalConnections(s))) do c:Disconnect() end
    end
    for _, s in pairs(d.attrSignals) do
        for _, c in ipairs(table.clone(Sim.signalConnections(s))) do c:Disconnect() end
    end
end

function M.Destroy(self)
    local d = checkSelf(self, "Destroy")
    if d.destroyed then return end
    if d.info.isService then error("Unable to destroy service " .. d.className, 2) end
    d.destroying = true
    local s = d.signals.Destroying
    if s then Sim.fire(s) end
    for _, c in ipairs(table.clone(d.children)) do
        M.Destroy(c)
    end
    if d.parent then
        d.locked = false
        Sim.setParent(self, nil)
    end
    d.locked = true
    d.destroyed = true
    disconnectAll(d)
    if Sim.onDestroy then Sim.onDestroy(self, d) end
end
M.destroy = M.Destroy
M.Remove = function(self)
    Sim.setParent(self, nil)
end

function M.Clone(self)
    local d = checkSelf(self, "Clone")
    if Sim.getProp(self, "Archivable") == false then return nil end
    local copy, cd = construct(d.className)
    for k, v in pairs(d.props) do cd.props[k] = v end
    for k, v in pairs(d.defaulted) do cd.defaulted[k] = v end
    for k, v in pairs(d.attrs) do cd.attrs[k] = v end
    for k, v in pairs(d.tags) do cd.tags[k] = v end
    if d.module ~= nil then cd.module = d.module end
    if d.cloneHook then d.cloneHook(self, copy) end
    for _, c in ipairs(d.children) do
        local cc = M.Clone(c)
        if cc then Sim.setParent(cc, copy) end
    end
    return copy
end
M.clone = M.Clone

local function waitChildImpl(self, name, timeout)
    local d = D[self]
    local c = findChild(d, name)
    if c then return c end
    local co, token = Sim.park("WaitForChild")
    local conn
    local warned = false
    conn = getSignal(self, d, "ChildAdded"):Connect(function(child)
        if D[child].props.Name == name and Sim.isParkedOn(co, token) then
            conn:Disconnect()
            Sim.resumeParked(token, child)
        end
    end)
    -- watch renames as well
    local start = Sim.now
    local poll
    poll = function()
        if not Sim.isParkedOn(co, token) then return end
        local found = findChild(d, name)
        if found then
            conn:Disconnect()
            Sim.resumeParked(token, found)
            return
        end
        if timeout and Sim.now - start >= timeout then
            conn:Disconnect()
            Sim.resumeParked(token, nil)
            return
        end
        if not timeout and not warned and Sim.now - start >= 5 then
            warned = true
            Sim.warn(fmt("Infinite yield possible on '%s:WaitForChild(\"%s\")'", fullName(self), name))
        end
        Sim.task.delay(0.1, poll)
    end
    Sim.task.delay(0.1, poll)
    return coroutine.yield()
end
function M.WaitForChild(self, name, timeout)
    checkSelf(self, "WaitForChild")
    name = argString(name, 1, "WaitForChild")
    if timeout ~= nil and type(timeout) ~= "number" then
        error("invalid argument #2 to 'WaitForChild' (number expected, got " .. typeof(timeout) .. ")", 2)
    end
    return waitChildImpl(self, name, timeout)
end
M.waitForChild = M.WaitForChild

function M.GetPropertyChangedSignal(self, prop)
    local d = checkSelf(self, "GetPropertyChangedSignal")
    if type(prop) ~= "string" or not d.info.props[prop] then
        error(fmt("%s is not a valid property name.", tostring(prop)), 2)
    end
    local s = d.propSignals[prop]
    if not s then
        s = Sim.newSignal(d.className .. "." .. prop .. "Changed")
        d.propSignals[prop] = s
    end
    return s
end

local attrTypes = { ["nil"] = true, boolean = true, number = true, string = true, UDim = true, UDim2 = true, BrickColor = true, Color3 = true,
    Vector2 = true, Vector3 = true, CFrame = true, NumberSequence = true, ColorSequence = true, NumberRange = true, Rect = true, Font = true, EnumItem = true }
function M.SetAttribute(self, name, value)
    local d = checkSelf(self, "SetAttribute")
    if type(name) ~= "string" then error("invalid argument #1 to 'SetAttribute' (string expected)", 2) end
    if #name > 100 or not string.match(name, "^[%w_]+$") or string.sub(name, 1, 3) == "RBX" then
        error("Attribute name '" .. name .. "' is invalid", 2)
    end
    local t = typeof(value)
    if not attrTypes[t] then error("Type '" .. t .. "' is not supported for attributes", 2) end
    local old = d.attrs[name]
    d.attrs[name] = value
    if old ~= value then
        local s = d.attrSignals[name]
        if s then Sim.fire(s) end
        local ac = d.signals.AttributeChanged
        if ac then Sim.fire(ac, name) end
    end
end
function M.GetAttribute(self, name)
    local d = checkSelf(self, "GetAttribute")
    if type(name) ~= "string" then error("invalid argument #1 to 'GetAttribute' (string expected)", 2) end
    return d.attrs[name]
end
function M.GetAttributes(self)
    local d = checkSelf(self, "GetAttributes")
    return table.clone(d.attrs)
end
function M.GetAttributeChangedSignal(self, name)
    local d = checkSelf(self, "GetAttributeChangedSignal")
    local s = d.attrSignals[name]
    if not s then
        s = Sim.newSignal("AttributeChanged:" .. tostring(name))
        d.attrSignals[name] = s
    end
    return s
end
function M.AddTag(self, tag)
    local d = checkSelf(self, "AddTag")
    if not d.tags[tag] then
        d.tags[tag] = true
        if Sim.onTagAdded then Sim.onTagAdded(self, tag) end
    end
end
function M.RemoveTag(self, tag)
    local d = checkSelf(self, "RemoveTag")
    if d.tags[tag] then
        d.tags[tag] = nil
        if Sim.onTagRemoved then Sim.onTagRemoved(self, tag) end
    end
end
function M.HasTag(self, tag)
    local d = checkSelf(self, "HasTag")
    return d.tags[tag] == true
end
function M.GetTags(self)
    local d = checkSelf(self, "GetTags")
    local out = {}
    for t in pairs(d.tags) do out[#out + 1] = t end
    return out
end
function M.GetActor(self) return nil end
function M.GetDebugId(self) return "SIM_" .. D[self].id end
function M.GetStyled(self, name) return Sim.getProp(self, name) end
function M.QueryDescendants(self, selector)
    -- minimal selector support: ClassName or .Tag or #Name
    local out = {}
    for _, c in ipairs(M.GetDescendants(self)) do
        local cd = D[c]
        if (string.sub(selector, 1, 1) == "#" and cd.props.Name == string.sub(selector, 2))
            or (string.sub(selector, 1, 1) == "." and cd.tags[string.sub(selector, 2)])
            or cd.info.isA[selector] then
            out[#out + 1] = c
        end
    end
    return out
end

-- properties that live outside d.props
Sim.getters.Instance = Sim.getters.Instance or {}
Sim.getters.Instance.Parent = function(self, d) return d.parent end
Sim.getters.Object = Sim.getters.Object or {}
Sim.getters.Object.ClassName = function(self, d) return d.className end
Sim.getters.Object.className = Sim.getters.Object.ClassName

Sim.methods.Object.IsA = M.IsA
Sim.methods.Object.GetPropertyChangedSignal = M.GetPropertyChangedSignal

-- Instance.new
local InstanceGlobal = {}
function InstanceGlobal.new(className, parent)
    if type(className) ~= "string" then
        error("invalid argument #1 to 'new' (string expected, got " .. typeof(className) .. ")", 2)
    end
    local info = classInfo(className)
    if not info then error(fmt("Unable to create an Instance of type \"%s\"", className), 2) end
    if not info.creatable then error(fmt("Unable to create an Instance of type \"%s\"", className), 2) end
    local inst = construct(className)
    if parent ~= nil then
        if not D[parent] then error("invalid argument #2 to 'new' (Instance expected, got " .. typeof(parent) .. ")", 2) end
        Sim.setParent(inst, parent, 3)
    end
    return inst
end
function InstanceGlobal.fromExisting(other)
    return M.Clone(other)
end
Sim.InstanceGlobal = table.freeze(InstanceGlobal)

return Sim
