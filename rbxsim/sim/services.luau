--!nocheck
-- Service and class behaviors: DataModel, Workspace, Camera, Players/Player/Mouse, RunService, TweenService,
-- UserInputService, GuiService, HttpService, TeleportService, VirtualUser/VirtualInputManager, StarterGui,
-- CollectionService, Stats, Lighting, TextService, misc. Parts/characters/GUI behaviors live in parts.luau.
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
-- DataModel
-- ---------------------------------------------------------------------------
local game = Sim.create("DataModel", { Name = "Game" })
Sim.game = game
local services = {}
Sim.services = services

local function getService(name, create)
    local s = services[name]
    if s then return s end
    local info = Sim.classInfo(name)
    if not info or not info.isService then return nil end
    if not create then return nil end
    s = Sim.create(name, { Name = name })
    services[name] = s
    Sim.setParent(s, game)
    return s
end
Sim.getService = function(name) return getService(name, true) end

local DM = mt("DataModel")
function DM.GetService(self, name)
    Sim.checkSelf(self, "GetService")
    if type(name) ~= "string" then error("invalid argument #1 to 'GetService' (string expected, got " .. typeof(name) .. ")", 2) end
    local s = getService(name, true)
    if not s then error(fmt("'%s' is not a valid Service name", name), 2) end
    return s
end
DM.getService = DM.GetService
DM.service = DM.GetService
function DM.FindService(self, name) return getService(name, false) end
function DM.IsLoaded(self) return true end
function DM.BindToClose() error("BindToClose can only be called on the server", 2) end
function DM.HttpGet(self, url, nocache)
    if type(url) ~= "string" then error("invalid argument #1 to 'HttpGet' (string expected)", 2) end
    Sim.task.wait(0.15)
    local body, code = Sim.httpResponder("GET", url, nil, nil)
    if code and code >= 400 then error(fmt("HTTP %d (%s)", code, url), 2) end
    return body
end
DM.HttpGetAsync = DM.HttpGet
function DM.GetObjects() return {} end
function DM.Shutdown() end
local dmGet = gt("DataModel")
dmGet.PlaceId = function() return Sim.placeId end
dmGet.GameId = function() return Sim.gameId end
dmGet.JobId = function() return Sim.jobId end
dmGet.PlaceVersion = function() return 3842 end
dmGet.CreatorId = function() return 4372130 end
dmGet.CreatorType = function() return Sim.Enum.CreatorType.Group end
dmGet.PrivateServerId = function() return "" end
dmGet.PrivateServerOwnerId = function() return 0 end
dmGet.Workspace = function() return services.Workspace end

-- ---------------------------------------------------------------------------
-- Workspace and Camera
-- ---------------------------------------------------------------------------
local Workspace = getService("Workspace", true)
local Terrain = Sim.create("Terrain", { Name = "Terrain" }, Workspace)
local Camera = Sim.create("Camera", { Name = "Camera" }, Workspace)
Sim.camera = Camera
Sim.viewport = T.v2(1280, 720)
local wsGet = gt("Workspace")
wsGet.CurrentCamera = function() return Sim.camera end
wsGet.DistributedGameTime = function() return Sim.now end
wsGet.Terrain = function() return Terrain end
local wsSet = st("Workspace")
wsSet.CurrentCamera = function(self, d, v)
    Sim.camera = v
    Sim.firePropChanged(self, "CurrentCamera")
end

local camGet = gt("Camera")
camGet.ViewportSize = function(self)
    if self == Sim.camera then return Sim.viewport end
    return T.v2(0, 0)
end
camGet.NearPlaneZ = function() return -0.1 end
function Sim.setViewport(x, y)
    Sim.viewport = T.v2(x, y)
    Sim.firePropChanged(Sim.camera, "ViewportSize")
    Sim.layoutDirty = true
end

local function camCF() return Sim.getProp(Sim.camera, "CFrame") end
local function worldToViewport(cam, p, inset)
    local cf = Sim.getProp(cam, "CFrame")
    local fov = math.rad(Sim.getProp(cam, "FieldOfView"))
    local vp = Sim.viewport
    local rel = cf:PointToObjectSpace(p)
    local depth = -rel.Z
    local tanHalf = math.tan(fov / 2)
    local aspect = vp.X / vp.Y
    local x, y
    if math.abs(depth) < 1e-6 then depth = 1e-6 end
    x = (rel.X / (depth * tanHalf * aspect)) * 0.5 + 0.5
    y = (-rel.Y / (depth * tanHalf)) * 0.5 + 0.5
    local sx, sy = x * vp.X, y * vp.Y - (inset or 0)
    local onScreen = depth > 0 and x >= 0 and x <= 1 and y >= 0 and y <= 1
    return T.v3(sx, sy, depth), onScreen
end
Sim.worldToViewport = worldToViewport
local CamM = mt("Camera")
function CamM.WorldToViewportPoint(self, p)
    if typeof(p) ~= "Vector3" then error("Unable to cast " .. typeof(p) .. " to Vector3", 2) end
    return worldToViewport(self, p, 0)
end
function CamM.WorldToScreenPoint(self, p)
    if typeof(p) ~= "Vector3" then error("Unable to cast " .. typeof(p) .. " to Vector3", 2) end
    return worldToViewport(self, p, Sim.guiInset)
end
local function viewportRay(cam, x, y, depth, inset)
    local cf = Sim.getProp(cam, "CFrame")
    local fov = math.rad(Sim.getProp(cam, "FieldOfView"))
    local vp = Sim.viewport
    local tanHalf = math.tan(fov / 2)
    local aspect = vp.X / vp.Y
    local nx = ((x / vp.X) - 0.5) * 2 * tanHalf * aspect
    local ny = -(((y + (inset or 0)) / vp.Y) - 0.5) * 2 * tanHalf
    local dir = cf:VectorToWorldSpace(T.v3(nx, ny, -1)).Unit
    return T.Ray.new(cf.Position, dir * (depth or 1))
end
function CamM.ViewportPointToRay(self, x, y, depth) return viewportRay(self, x, y, depth, 0) end
function CamM.ScreenPointToRay(self, x, y, depth) return viewportRay(self, x, y, depth, Sim.guiInset) end
function CamM.GetPartsObscuringTarget() return {} end
function CamM.Interpolate() end
function CamM.ZoomToExtents() end
Sim.guiInset = 58

-- Raycasting against simulated parts (axis-aligned boxes in each part's local frame)
local function rayBox(origin, dir, part)
    local cf = Sim.getProp(part, "CFrame")
    local size = Sim.getProp(part, "Size")
    local o = cf:PointToObjectSpace(origin)
    local d = cf:VectorToObjectSpace(dir)
    local tmin, tmax = 0, 1
    local half = { size.X / 2, size.Y / 2, size.Z / 2 }
    local oc = { o.X, o.Y, o.Z }
    local dc = { d.X, d.Y, d.Z }
    local normalAxis, normalSign = nil, 0
    for i = 1, 3 do
        if math.abs(dc[i]) < 1e-12 then
            if oc[i] < -half[i] or oc[i] > half[i] then return nil end
        else
            local t1 = (-half[i] - oc[i]) / dc[i]
            local t2 = (half[i] - oc[i]) / dc[i]
            local sign = -1
            if t1 > t2 then t1, t2 = t2, t1 sign = 1 end
            if t1 > tmin then tmin = t1 normalAxis = i normalSign = sign end
            if t2 < tmax then tmax = t2 end
            if tmin > tmax then return nil end
        end
    end
    local n = T.v3(normalAxis == 1 and normalSign or 0, normalAxis == 2 and normalSign or 0, normalAxis == 3 and normalSign or 0)
    return tmin, cf:VectorToWorldSpace(n)
end
local function filtered(params, part)
    if not params then return false end
    local list = params.FilterDescendantsInstances
    local inList = false
    for _, f in ipairs(list) do
        if part == f or Sim.isDescendantOf(part, f) then inList = true break end
    end
    local ft = params.FilterType
    local include = ft == Sim.Enum.RaycastFilterType.Include or ft.Name == "Include" or ft.Name == "Whitelist"
    if include then return not inList end
    return inList
end
function Sim.raycast(origin, dir, params)
    local best, bestT, bestN
    local respect = params and params.RespectCanCollide
    local len = dir.Magnitude
    local ox, oy, oz = origin.X, origin.Y, origin.Z
    local dx, dy, dz = dir.X, dir.Y, dir.Z
    for _, part in ipairs(Sim.allParts()) do
        local pd = D[part]
        if pd and not pd.destroyed then
            -- bounding-sphere rejection before anything else
            local c = pd.props.CFrame
            local sz = pd.props.Size or Sim.getProp(part, "Size")
            local r = 0.5 * math.sqrt(sz.X * sz.X + sz.Y * sz.Y + sz.Z * sz.Z)
            local px, py, pz = c.X - ox, c.Y - oy, c.Z - oz
            local tproj = len > 0 and (px * dx + py * dy + pz * dz) / (len * len) or 0
            if tproj < 0 then tproj = 0 elseif tproj > 1 then tproj = 1 end
            local qx, qy, qz = px - dx * tproj, py - dy * tproj, pz - dz * tproj
            if qx * qx + qy * qy + qz * qz <= r * r + 1e-6 then
                if Sim.isDescendantOf(part, Workspace) and Sim.getProp(part, "CanQuery") ~= false
                    and (not respect or Sim.getProp(part, "CanCollide")) and not filtered(params, part) then
                    local t, n = rayBox(origin, dir, part)
                    if t and (not bestT or t < bestT) then best, bestT, bestN = part, t, n end
                end
            end
        end
    end
    if not best then return nil end
    local pos = origin + dir * bestT
    local result = setmetatable({}, { __index = function(_, k)
        if k == "Instance" then return best end
        if k == "Position" then return pos end
        if k == "Normal" then return bestN end
        if k == "Distance" then return (dir * bestT).Magnitude end
        if k == "Material" then return Sim.getProp(best, "Material") end
        error(tostring(k) .. " is not a valid member of RaycastResult", 2)
    end, __newindex = function() error("RaycastResult is read only", 2) end, __metatable = "The metatable is locked" })
    return Sim.register(result, "RaycastResult")
end
local WsM = mt("WorldRoot")
function WsM.Raycast(self, origin, dir, params)
    if typeof(origin) ~= "Vector3" then error("Unable to cast " .. typeof(origin) .. " to Vector3", 2) end
    if typeof(dir) ~= "Vector3" then error("Unable to cast " .. typeof(dir) .. " to Vector3", 2) end
    if params ~= nil and typeof(params) ~= "RaycastParams" then error("Unable to cast " .. typeof(params) .. " to RaycastParams", 2) end
    if dir.Magnitude > 15000 then Sim.note("raycast", "Raycast direction longer than 15000 studs is clamped by Roblox") end
    return Sim.raycast(origin, dir, params)
end
function WsM.Spherecast(self, origin, radius, dir, params) return Sim.raycast(origin, dir, params) end
function WsM.Blockcast(self, cf, size, dir, params) return Sim.raycast(cf.Position, dir, params) end
function WsM.GetPartBoundsInRadius(self, pos, radius, params)
    local out = {}
    for _, part in ipairs(Sim.allParts()) do
        if Sim.isDescendantOf(part, Workspace) and (Sim.getProp(part, "Position") - pos).Magnitude <= radius + Sim.getProp(part, "Size").Magnitude / 2 then
            out[#out + 1] = part
        end
    end
    return out
end
function WsM.GetPartBoundsInBox(self, cf, size, params)
    local out = {}
    for _, part in ipairs(Sim.allParts()) do
        if Sim.isDescendantOf(part, Workspace) then
            local rel = cf:PointToObjectSpace(Sim.getProp(part, "Position"))
            if math.abs(rel.X) <= size.X / 2 and math.abs(rel.Y) <= size.Y / 2 and math.abs(rel.Z) <= size.Z / 2 then out[#out + 1] = part end
        end
    end
    return out
end
function WsM.GetPartsInPart(self, part, params) return WsM.GetPartBoundsInBox(self, Sim.getProp(part, "CFrame"), Sim.getProp(part, "Size"), params) end
function WsM.FindPartOnRay(self, ray, ignore)
    local params = T.RaycastParams()
    if ignore then params.FilterDescendantsInstances = { ignore } end
    local r = Sim.raycast(ray.Origin, ray.Direction, params)
    if r then return r.Instance, r.Position, r.Normal, r.Material end
    return nil, ray.Origin + ray.Direction, T.v3(0, 0, 0), Sim.Enum.Material.Air
end
function WsM.FindPartOnRayWithIgnoreList(self, ray, list)
    local params = T.RaycastParams()
    params.FilterDescendantsInstances = list or {}
    local r = Sim.raycast(ray.Origin, ray.Direction, params)
    if r then return r.Instance, r.Position, r.Normal, r.Material end
    return nil, ray.Origin + ray.Direction, T.v3(0, 0, 0), Sim.Enum.Material.Air
end
local WsM2 = mt("Workspace")
function WsM2.GetServerTimeNow() return Sim.epoch + Sim.now + 0.04 end
function WsM2.GetRealPhysicsFPS() return 60 end
function WsM2.GetNumAwakeParts() return 10 end

T.RaycastParams = T.paramsType("RaycastParams", { FilterDescendantsInstances = "list", FilterType = "Enum:RaycastFilterType", IgnoreWater = "bool", CollisionGroup = "string", RespectCanCollide = "bool", BruteForceAllSlow = "bool" })
local rpNew = T.RaycastParams
T.RaycastParams = function()
    return rpNew(function() return { FilterDescendantsInstances = {}, FilterType = Sim.Enum.RaycastFilterType.Exclude, IgnoreWater = false, CollisionGroup = "Default", RespectCanCollide = false, BruteForceAllSlow = false } end)
end
local opNew = T.paramsType("OverlapParams", { FilterDescendantsInstances = "list", FilterType = "Enum:RaycastFilterType", MaxParts = "number", CollisionGroup = "string", RespectCanCollide = "bool", BruteForceAllSlow = "bool" })
T.OverlapParams = function()
    return opNew(function() return { FilterDescendantsInstances = {}, FilterType = Sim.Enum.RaycastFilterType.Exclude, MaxParts = 0, CollisionGroup = "Default", RespectCanCollide = false, BruteForceAllSlow = false } end)
end

-- ---------------------------------------------------------------------------
-- RunService
-- ---------------------------------------------------------------------------
local RunService = getService("RunService", true)
local RS = mt("RunService")
function RS.IsClient() return true end
function RS.IsServer() return false end
function RS.IsStudio() return false end
function RS.IsRunning() return true end
function RS.IsRunMode() return false end
function RS.IsEdit() return false end
local renderBinds = {}
Sim.renderBinds = renderBinds
function RS.BindToRenderStep(self, name, priority, fn)
    if type(name) ~= "string" then error("invalid argument #1 to 'BindToRenderStep' (string expected)", 2) end
    if type(fn) ~= "function" then error("invalid argument #3 to 'BindToRenderStep' (function expected)", 2) end
    for i = #renderBinds, 1, -1 do if renderBinds[i].name == name then table.remove(renderBinds, i) end end
    table.insert(renderBinds, { name = name, priority = tonumber(priority) or 0, fn = fn })
    table.sort(renderBinds, function(a, b) return a.priority < b.priority end)
end
function RS.UnbindFromRenderStep(self, name)
    for i = #renderBinds, 1, -1 do if renderBinds[i].name == name then table.remove(renderBinds, i) end end
end
function RS.Set3dRenderingEnabled(self, v) Sim.rendering3d = v and true or false end
function RS.Pause() end
function RS.Run() end
function RS.Stop() end

-- ---------------------------------------------------------------------------
-- TweenService
-- ---------------------------------------------------------------------------
local TweenService = getService("TweenService", true)
local activeTweens = {}
Sim.activeTweens = activeTweens
local tweenable = { float = true, double = true, int = true, int64 = true, bool = true, Vector3 = true, Vector2 = true, CFrame = true, Color3 = true,
    UDim = true, UDim2 = true, Rect = true, NumberRange = true }

local function ease(style, dir, t)
    local s = style.Name
    local function inF(x)
        if s == "Linear" then return x
        elseif s == "Quad" then return x * x
        elseif s == "Cubic" then return x * x * x
        elseif s == "Quart" then return x ^ 4
        elseif s == "Quint" then return x ^ 5
        elseif s == "Sine" then return 1 - math.cos(x * math.pi / 2)
        elseif s == "Exponential" then return x == 0 and 0 or 2 ^ (10 * x - 10)
        elseif s == "Circular" then return 1 - math.sqrt(1 - x * x)
        elseif s == "Back" then local c = 1.70158 return (c + 1) * x ^ 3 - c * x * x
        elseif s == "Elastic" then
            if x == 0 or x == 1 then return x end
            return -(2 ^ (10 * x - 10)) * math.sin((x * 10 - 10.75) * (2 * math.pi) / 3)
        elseif s == "Bounce" then
            local function out(y)
                local n1, d1 = 7.5625, 2.75
                if y < 1 / d1 then return n1 * y * y
                elseif y < 2 / d1 then y -= 1.5 / d1 return n1 * y * y + 0.75
                elseif y < 2.5 / d1 then y -= 2.25 / d1 return n1 * y * y + 0.9375
                else y -= 2.625 / d1 return n1 * y * y + 0.984375 end
            end
            return 1 - out(1 - x)
        end
        return x
    end
    local d = dir.Name
    if d == "In" then return inF(t) end
    if d == "Out" then return 1 - inF(1 - t) end
    if t < 0.5 then return inF(t * 2) / 2 end
    return 1 - inF((1 - t) * 2) / 2
end
Sim.ease = ease

local function lerpValue(a, b, t, ty)
    if ty == "number" then return a + (b - a) * t end
    if ty == "boolean" then return t >= 1 and b or a end
    if ty == "Vector3" or ty == "Vector2" or ty == "Color3" or ty == "CFrame" or ty == "UDim2" then return a:Lerp(b, t) end
    if ty == "UDim" then return T.UDim.new(a.Scale + (b.Scale - a.Scale) * t, a.Offset + (b.Offset - a.Offset) * t) end
    if ty == "Rect" then return T.Rect.new(a.Min:Lerp(b.Min, t), a.Max:Lerp(b.Max, t)) end
    if ty == "NumberRange" then return T.NumberRange.new(a.Min + (b.Min - a.Min) * t, a.Max + (b.Max - a.Max) * t) end
    return b
end

local TweenMT = {}
local function newTween(inst, info, goals)
    local tw = Sim.create("Tween", { Name = "Tween" })
    local d = D[tw]
    d.tween = { inst = inst, info = info, goals = goals, state = Sim.Enum.PlaybackState.Begin, elapsed = 0, from = nil }
    return tw
end
local TS = mt("TweenService")
function TS.Create(self, inst, info, goals)
    if not Sim.isInstance(inst) then error("Unable to cast value to Object", 2) end
    if typeof(info) ~= "TweenInfo" then error("Unable to cast value to TweenInfo", 2) end
    if type(goals) ~= "table" then error("Unable to cast to Dictionary", 2) end
    local di = D[inst]
    local clean = {}
    for k, v in pairs(goals) do
        local spec = di.info.props[k]
        if not spec then error(fmt("%s is not a valid member of %s \"%s\"", tostring(k), di.className, Sim.fullName(inst)), 2) end
        if spec.ro then error(fmt("TweenService:Create property named '%s' cannot be tweened due to type mismatch (property is read only)", k), 2) end
        local base = spec.type
        if string.sub(base, 1, 5) == "Enum:" or string.sub(base, 1, 6) == "Class:" or not tweenable[base] then
            error(fmt("TweenService:Create property named '%s' cannot be tweened due to type mismatch (property is a '%s', but given type is '%s')", k, base, typeof(v)), 2)
        end
        local want = (base == "float" or base == "double" or base == "int" or base == "int64") and "number" or (base == "bool" and "boolean" or base)
        if typeof(v) ~= want then
            error(fmt("TweenService:Create property named '%s' cannot be tweened due to type mismatch (property is a '%s', but given type is '%s')", k, base, typeof(v)), 2)
        end
        clean[k] = v
    end
    return newTween(inst, info, clean)
end
function TS.GetValue(self, alpha, style, dir) return ease(style, dir, math.clamp(alpha, 0, 1)) end
function TS.SmoothDamp(self, cur, target, vel, smooth, maxSpeed, dt)
    return cur + (target - cur) * math.min(1, (dt or Sim.dt) / math.max(smooth, 1e-3)), vel
end

local TwM = mt("Tween")
function TwM.Play(self)
    local d = D[self]
    local tw = d.tween
    if tw.state == Sim.Enum.PlaybackState.Playing then return end
    if tw.state ~= Sim.Enum.PlaybackState.Paused then
        tw.elapsed = 0
        tw.from = {}
        for k in pairs(tw.goals) do tw.from[k] = Sim.getProp(tw.inst, k) end
        tw.repeats = 0
        tw.reversing = false
    end
    -- newer tweens take over the same properties
    for other in pairs(activeTweens) do
        local ot = D[other].tween
        if other ~= self and ot.inst == tw.inst then
            for k in pairs(tw.goals) do
                if ot.goals[k] ~= nil then
                    ot.claimed = ot.claimed or {}
                    ot.claimed[k] = true
                end
            end
        end
    end
    tw.claimed = nil
    tw.state = Sim.Enum.PlaybackState.Playing
    Sim.rawSet(self, "PlaybackState", tw.state)
    activeTweens[self] = true
end
function TwM.Pause(self)
    local tw = D[self].tween
    if tw.state == Sim.Enum.PlaybackState.Playing then
        tw.state = Sim.Enum.PlaybackState.Paused
        activeTweens[self] = nil
        Sim.rawSet(self, "PlaybackState", tw.state)
    end
end
function TwM.Cancel(self)
    local tw = D[self].tween
    if activeTweens[self] or tw.state == Sim.Enum.PlaybackState.Paused then
        activeTweens[self] = nil
        tw.state = Sim.Enum.PlaybackState.Cancelled
        Sim.rawSet(self, "PlaybackState", tw.state)
        Sim.fireEvent(self, "Completed", tw.state)
    end
end
local twGet = gt("Tween")
twGet.Instance = function(self) return D[self].tween.inst end
twGet.TweenInfo = function(self) return D[self].tween.info end
twGet.PlaybackState = function(self) return D[self].tween.state end

function Sim.stepTweens(dt)
    for tw in pairs(table.clone(activeTweens)) do
        local d = D[tw]
        local t = d.tween
        local inst = t.inst
        if not D[inst] or D[inst].destroyed then
            activeTweens[tw] = nil
        else
            t.elapsed += dt
            local info = t.info
            local active = t.elapsed - info.DelayTime
            if active >= 0 then
                local dur = math.max(info.Time, 0)
                local alpha = dur > 0 and math.clamp(active / dur, 0, 1) or 1
                local a = t.reversing and (1 - alpha) or alpha
                local e = ease(info.EasingStyle, info.EasingDirection, a)
                for k, goal in pairs(t.goals) do
                    if not (t.claimed and t.claimed[k]) then
                        local from = t.from[k]
                        local ok, err = pcall(Sim.set, inst, k, lerpValue(from, goal, e, typeof(goal)))
                        if not ok then Sim.reportError("Tween write failed: " .. tostring(err), "", "tween") activeTweens[tw] = nil end
                    end
                end
                if alpha >= 1 then
                    if info.Reverses and not t.reversing then
                        t.reversing = true
                        t.elapsed = info.DelayTime
                    elseif info.RepeatCount < 0 or t.repeats < info.RepeatCount then
                        t.repeats += 1
                        t.reversing = false
                        t.elapsed = info.DelayTime
                    else
                        activeTweens[tw] = nil
                        t.state = Sim.Enum.PlaybackState.Completed
                        Sim.rawSet(tw, "PlaybackState", t.state)
                        Sim.fireEvent(tw, "Completed", t.state)
                    end
                end
            end
        end
    end
end

-- ---------------------------------------------------------------------------
-- Players / Player / Mouse
-- ---------------------------------------------------------------------------
local Players = getService("Players", true)
local plGet = gt("Players")
plGet.LocalPlayer = function() return Sim.localPlayer end
plGet.MaxPlayers = function() return 12 end
plGet.NumPlayers = function() local n = 0 for _, c in ipairs(D[Players].children) do if D[c].className == "Player" then n += 1 end end return n end
local PlM = mt("Players")
function PlM.GetPlayers(self)
    local out = {}
    for _, c in ipairs(D[Players].children) do
        if D[c].className == "Player" then out[#out + 1] = c end
    end
    return out
end
PlM.getPlayers = PlM.GetPlayers
function PlM.GetPlayerFromCharacter(self, char)
    if char == nil then return nil end
    for _, p in ipairs(PlM.GetPlayers(self)) do
        if Sim.getProp(p, "Character") == char then return p end
    end
    return nil
end
PlM.playerFromCharacter = PlM.GetPlayerFromCharacter
function PlM.GetPlayerByUserId(self, id)
    for _, p in ipairs(PlM.GetPlayers(self)) do
        if Sim.getProp(p, "UserId") == id then return p end
    end
    return nil
end
function PlM.GetUserIdFromNameAsync(self, name)
    Sim.task.wait(0.2)
    for _, p in ipairs(PlM.GetPlayers(self)) do if string.lower(D[p].props.Name) == string.lower(name) then return Sim.getProp(p, "UserId") end end
    if Sim.knownUsers and Sim.knownUsers[string.lower(name)] then return Sim.knownUsers[string.lower(name)] end
    error("Failed to get UserId for " .. tostring(name), 2)
end
function PlM.GetNameFromUserIdAsync(self, id)
    Sim.task.wait(0.2)
    for _, p in ipairs(PlM.GetPlayers(self)) do if Sim.getProp(p, "UserId") == id then return D[p].props.Name end end
    return "User" .. tostring(id)
end
function PlM.GetUserThumbnailAsync(self, id) return "rbxthumb://type=AvatarHeadShot&id=" .. tostring(id) .. "&w=150&h=150", true end
function PlM.GetFriendsAsync() return nil end
function PlM.GetHumanoidDescriptionFromUserId() return Sim.create("HumanoidDescription") end

local PM = mt("Player")
function PM.GetMouse(self)
    local d = D[self]
    if not d.mouse then
        d.mouse = Sim.create("PlayerMouse", { Name = "Instance" })
    end
    return d.mouse
end
function PM.Kick(self, msg)
    Sim.kicked = tostring(msg or "")
    Sim.reportError("Player was kicked: " .. Sim.kicked, debug.traceback(), "kick")
end
function PM.DistanceFromCharacter(self, p)
    local c = Sim.getProp(self, "Character")
    local hrp = c and Sim.findChild(c, "HumanoidRootPart")
    if not hrp then return 0 end
    return (Sim.getProp(hrp, "Position") - p).Magnitude
end
function PM.GetNetworkPing() return 0.085 end
function PM.IsFriendsWith(self, id) return false end
function PM.GetRankInGroup() return 0 end
function PM.GetRoleInGroup() return "Guest" end
function PM.IsInGroup() return false end
function PM.GetJoinData() return { SourcePlaceId = 0, TeleportData = nil, LaunchData = "" } end
function PM.LoadCharacter() error("LoadCharacter can only be called by the backend server", 2) end
function PM.HasAppearanceLoaded() return true end
function PM.ClearCharacterAppearance() end
function PM.RequestStreamAroundAsync() end
function PM.GetFriendsOnline() return {} end
local pGet = gt("Player")
pGet.AccountAge = function() return 900 end
pGet.MembershipType = function() return Sim.Enum.MembershipType.None end
pGet.LocaleId = function() return "en-us" end
pGet.FollowUserId = function() return 0 end

local mouseGet = gt("PlayerMouse")
mouseGet.Hit = function()
    local c = camCF()
    local r = viewportRay(Sim.camera, Sim.mousePos.X, Sim.mousePos.Y, 1000, 0)
    local hit = Sim.raycast(r.Origin, r.Direction, nil)
    local p = hit and hit.Position or (r.Origin + r.Direction)
    return T.CFrame.new(p, p + r.Direction.Unit)
end
mouseGet.Target = function()
    local r = viewportRay(Sim.camera, Sim.mousePos.X, Sim.mousePos.Y, 1000, 0)
    local hit = Sim.raycast(r.Origin, r.Direction, nil)
    return hit and hit.Instance or nil
end
mouseGet.X = function() return math.floor(Sim.mousePos.X) end
mouseGet.Y = function() return math.floor(Sim.mousePos.Y - Sim.guiInset) end
mouseGet.UnitRay = function() return viewportRay(Sim.camera, Sim.mousePos.X, Sim.mousePos.Y, 1, 0) end
mouseGet.ViewSizeX = function() return Sim.viewport.X end
mouseGet.ViewSizeY = function() return Sim.viewport.Y end
mouseGet.Origin = function() return camCF() end
Sim.mousePos = T.v2(640, 360)

-- ---------------------------------------------------------------------------
-- UserInputService
-- ---------------------------------------------------------------------------
local UIS = getService("UserInputService", true)
-- a phone or tablet; input=mouse makes it a PC without a touch screen
Sim.device = { touch = true, keyboard = false, mouse = false, gamepad = false }
if Sim.options.input == "mouse" then Sim.device = { touch = false, keyboard = true, mouse = true, gamepad = false } end
local uisGet = gt("UserInputService")
uisGet.TouchEnabled = function() return Sim.device.touch end
uisGet.KeyboardEnabled = function() return Sim.device.keyboard end
uisGet.MouseEnabled = function() return Sim.device.mouse end
uisGet.GamepadEnabled = function() return Sim.device.gamepad end
uisGet.VREnabled = function() return false end
uisGet.AccelerometerEnabled = function() return Sim.device.touch end
uisGet.GyroscopeEnabled = function() return Sim.device.touch end
uisGet.OnScreenKeyboardVisible = function() return Sim.focusedTextBox ~= nil and Sim.device.touch end
Sim.keysDown = {}
Sim.mouseButtons = {}
local UISM = mt("UserInputService")
function UISM.IsKeyDown(self, key)
    if typeof(key) ~= "EnumItem" then error("Unable to cast value to Enum.KeyCode", 2) end
    return Sim.keysDown[key.Name] == true
end
function UISM.IsMouseButtonPressed(self, b)
    if typeof(b) ~= "EnumItem" then error("Unable to cast value to Enum.UserInputType", 2) end
    return Sim.mouseButtons[b.Name] == true
end
function UISM.GetMouseLocation() return Sim.mousePos end
function UISM.GetMouseDelta() return T.v2(0, 0) end
function UISM.GetKeysPressed() return {} end
function UISM.GetMouseButtonsPressed() return {} end
function UISM.GetFocusedTextBox() return Sim.focusedTextBox end
function UISM.GetLastInputType() return Sim.device.touch and Sim.Enum.UserInputType.Touch or Sim.Enum.UserInputType.MouseMovement end
function UISM.GetConnectedGamepads() return {} end
function UISM.GetNavigationGamepads() return {} end
function UISM.GetGamepadConnected() return false end
function UISM.GetStringForKeyCode(self, k) return k.Name end
function UISM.GetPlatform() return Sim.device.touch and Sim.Enum.Platform.Android or Sim.Enum.Platform.Windows end
function UISM.GetDeviceAcceleration() return Sim.create("InputObject") end
function UISM.GetDeviceGravity() return Sim.create("InputObject") end
function UISM.GetDeviceRotation() return Sim.create("InputObject"), T.CFrame.identity end

-- ---------------------------------------------------------------------------
-- GuiService, StarterGui, CoreGui
-- ---------------------------------------------------------------------------
local GuiService = getService("GuiService", true)
local GSM = mt("GuiService")
function GSM.GetGuiInset() return T.v2(0, Sim.guiInset), T.v2(0, 0) end
function GSM.IsTenFootInterface() return false end
function GSM.CloseInspectMenu() end
function GSM.InspectPlayerFromUserId() end
function GSM.GetEmotesMenuOpen() return false end
function GSM.SetEmotesMenuOpen() end
function GSM.GetInspectMenuEnabled() return false end
local gsGet = gt("GuiService")
gsGet.MenuIsOpen = function() return false end
gsGet.TopbarInset = function() return T.Rect.new(math.min(110, Sim.viewport.X), 0, Sim.viewport.X, Sim.guiInset) end -- after the menu and chat buttons

local StarterGui = getService("StarterGui", true)
local SGM = mt("StarterGui")
Sim.coreNotifications = {}
function SGM.SetCore(self, name, value)
    if name == "SendNotification" then
        if type(value) ~= "table" then error("SetCore: SendNotification argument must be a table", 2) end
        if type(value.Title) ~= "string" or type(value.Text) ~= "string" then error("SetCore: SendNotification requires Title and Text strings", 2) end
        table.insert(Sim.coreNotifications, value)
        return
    end
    Sim.note("setcore", "StarterGui:SetCore(" .. tostring(name) .. ")")
end
function SGM.GetCore(self, name) return nil end
function SGM.SetCoreGuiEnabled() end
function SGM.GetCoreGuiEnabled() return true end

local CoreGui = getService("CoreGui", true)
Sim.coreGui = CoreGui
local robloxGui = Sim.create("ScreenGui", { Name = "RobloxGui" }, CoreGui)
local promptGui = Sim.create("ScreenGui", { Name = "RobloxPromptGui" }, CoreGui)
Sim.promptOverlay = Sim.create("Frame", { Name = "promptOverlay", Size = T.udim2(1, 0, 1, 0), BackgroundTransparency = 1 }, promptGui)
Sim.hiddenUI = Sim.create("Folder", { Name = "HiddenUI" })
Sim.setParent(Sim.hiddenUI, CoreGui)

-- ---------------------------------------------------------------------------
-- HttpService
-- ---------------------------------------------------------------------------
local HttpService = getService("HttpService", true)
local HSM = mt("HttpService")
function HSM.JSONEncode(self, v)
    local ok, res = pcall(Sim.json.encode, v)
    if not ok then error(res, 2) end
    return res
end
function HSM.JSONDecode(self, s)
    if type(s) ~= "string" then error("Can't parse JSON", 2) end
    local ok, res = pcall(Sim.json.decode, s)
    if not ok then error(res, 2) end
    return res
end
local guidCounter = 0
function HSM.GenerateGUID(self, wrap)
    guidCounter += 1
    local hex = "0123456789ABCDEF"
    local function h(n)
        local s = {}
        for i = 1, n do
            local x = (guidCounter * 7919 + i * 104729 + math.floor(Sim.now * 1000)) % 16 + 1
            s[i] = string.sub(hex, x, x)
        end
        return table.concat(s)
    end
    local g = h(8) .. "-" .. h(4) .. "-4" .. h(3) .. "-A" .. h(3) .. "-" .. h(12)
    if wrap == nil or wrap then return "{" .. g .. "}" end
    return g
end
function HSM.UrlEncode(self, s)
    return (string.gsub(tostring(s), "[^%w%-_%.~]", function(c) return fmt("%%%02X", string.byte(c)) end))
end
function HSM.GetAsync() error("Http requests can only be executed by game server", 2) end
function HSM.PostAsync() error("Http requests can only be executed by game server", 2) end
function HSM.RequestAsync() error("Http requests can only be executed by game server", 2) end
function HSM.GetSecret() error("Secrets are only available on the server", 2) end
gt("HttpService").HttpEnabled = function() return false end

-- ---------------------------------------------------------------------------
-- TeleportService
-- ---------------------------------------------------------------------------
local TeleportService = getService("TeleportService", true)
local TPM = mt("TeleportService")
Sim.teleports = {}
local function recordTeleport(kind, placeId, jobId)
    table.insert(Sim.teleports, { kind = kind, placeId = placeId, jobId = jobId, t = Sim.now })
    if Sim.onTeleport then Sim.onTeleport(kind, placeId, jobId) end
end
function TPM.Teleport(self, placeId, player, data, gui)
    if type(placeId) ~= "number" then error("Unable to cast value to int64", 2) end
    recordTeleport("Teleport", placeId, nil)
end
function TPM.TeleportToPlaceInstance(self, placeId, jobId, player)
    if type(placeId) ~= "number" then error("Unable to cast value to int64", 2) end
    if type(jobId) ~= "string" then error("Unable to cast value to std::string", 2) end
    if player ~= nil and player ~= Sim.localPlayer then error("TeleportToPlaceInstance: player must be the local player on the client", 2) end
    recordTeleport("TeleportToPlaceInstance", placeId, jobId)
end
function TPM.TeleportAsync() error("TeleportAsync can only be called from the server", 2) end
function TPM.GetLocalPlayerTeleportData() return nil end
function TPM.SetTeleportGui() end
function TPM.GetTeleportSetting() return nil end
function TPM.SetTeleportSetting() end

-- ---------------------------------------------------------------------------
-- VirtualUser / VirtualInputManager (synthetic input routes through the input simulator)
-- ---------------------------------------------------------------------------
local VU = mt("VirtualUser")
Sim.syntheticInput = {}
local function synth(kind, ...)
    table.insert(Sim.syntheticInput, { kind = kind, args = { ... }, t = Sim.now })
end
function VU.CaptureController() synth("VirtualUser:CaptureController") end
function VU.ClickButton1(self, pos, cam) synth("VirtualUser:ClickButton1", pos) if Sim.input then Sim.input.syntheticClick(pos) end end
function VU.ClickButton2(self, pos) synth("VirtualUser:ClickButton2", pos) end
function VU.Button1Down(self, pos) synth("VirtualUser:Button1Down", pos) end
function VU.Button1Up(self, pos) synth("VirtualUser:Button1Up", pos) end
function VU.Button2Down(self, pos) synth("VirtualUser:Button2Down", pos) end
function VU.Button2Up(self, pos) synth("VirtualUser:Button2Up", pos) end
function VU.TypeKey(self, k) synth("VirtualUser:TypeKey", k) end
function VU.SetKeyDown(self, k) synth("VirtualUser:SetKeyDown", k) end
function VU.SetKeyUp(self, k) synth("VirtualUser:SetKeyUp", k) end
function VU.MoveMouse(self, pos) synth("VirtualUser:MoveMouse", pos) end
local VIM = mt("VirtualInputManager")
function VIM.SendKeyEvent(self, down, key, rep, layer)
    synth("VIM:SendKeyEvent", down, key)
    if Sim.input then Sim.input.syntheticKey(down, key) end
end
function VIM.SendMouseButtonEvent(self, x, y, button, down, layer, rep)
    synth("VIM:SendMouseButtonEvent", x, y, button, down)
    if Sim.input then Sim.input.syntheticMouse(x, y, button, down) end
end
function VIM.SendMouseMoveEvent(self, x, y) synth("VIM:SendMouseMoveEvent", x, y) Sim.mousePos = T.v2(x, y) end
function VIM.SendMouseWheelEvent(self, x, y, up) synth("VIM:SendMouseWheelEvent", x, y, up) end
function VIM.SendTouchEvent(self, id, state, x, y) synth("VIM:SendTouchEvent", id, state, x, y) end
function VIM.SendTextInputCharacterEvent(self, s) synth("VIM:SendTextInputCharacterEvent", s) end

-- ---------------------------------------------------------------------------
-- CollectionService
-- ---------------------------------------------------------------------------
local CollectionService = getService("CollectionService", true)
local tagged = {}
local tagSignals = {}
local function tagSignal(kind, tag)
    local key = kind .. ":" .. tag
    local s = tagSignals[key]
    if not s then s = Sim.newSignal(key) tagSignals[key] = s end
    return s
end
Sim.onTagAdded = function(inst, tag)
    tagged[tag] = tagged[tag] or setmetatable({}, { __mode = "k" })
    tagged[tag][inst] = true
    Sim.fire(tagSignal("added", tag), inst)
end
Sim.onTagRemoved = function(inst, tag)
    if tagged[tag] then tagged[tag][inst] = nil end
    Sim.fire(tagSignal("removed", tag), inst)
end
local CSM = mt("CollectionService")
function CSM.GetTagged(self, tag)
    local out = {}
    for inst in pairs(tagged[tag] or {}) do
        if D[inst] and not D[inst].destroyed then out[#out + 1] = inst end
    end
    return out
end
function CSM.AddTag(self, inst, tag) Sim.methods.Instance.AddTag(inst, tag) end
function CSM.RemoveTag(self, inst, tag) Sim.methods.Instance.RemoveTag(inst, tag) end
function CSM.HasTag(self, inst, tag) return Sim.methods.Instance.HasTag(inst, tag) end
function CSM.GetTags(self, inst) return Sim.methods.Instance.GetTags(inst) end
function CSM.GetAllTags() local out = {} for t in pairs(tagged) do out[#out + 1] = t end return out end
function CSM.GetInstanceAddedSignal(self, tag) return tagSignal("added", tag) end
function CSM.GetInstanceRemovedSignal(self, tag) return tagSignal("removed", tag) end

-- ---------------------------------------------------------------------------
-- Stats (with the Network.ServerStatsItem["Data Ping"] chain public scripts read)
-- ---------------------------------------------------------------------------
local Stats = getService("Stats", true)
local function statsItem(name, parent, getValue)
    local item = Sim.create("StatsItem", { Name = name }, parent)
    D[item].statValue = getValue
    return item
end
-- Stats.Network is a StatsItem tree in the real client
local netItem = statsItem("Network", Stats, function() return 0 end)
local ssi = statsItem("ServerStatsItem", netItem, function() return 0 end)
statsItem("Data Ping", ssi, function() return Sim.pingMs or 85 end)
statsItem("Data Send Kbps", ssi, function() return 12.5 end)
local SIM = mt("StatsItem")
function SIM.GetValue(self) local f = D[self].statValue return f and f() or 0 end
function SIM.GetValueString(self) local f = D[self].statValue return fmt("%.2f", f and f() or 0) end
local StatsM = mt("Stats")
function StatsM.GetTotalMemoryUsageMb() return 912.4 end
function StatsM.GetMemoryUsageMbForTag() return 12.0 end
local statsGet = gt("Stats")
statsGet.HeartbeatTimeMs = function() return 4.2 end
statsGet.RenderCPUFrameTime = function() return 8.1 end
statsGet.DataReceiveKbps = function() return 40 end
statsGet.DataSendKbps = function() return 12 end
statsGet.PhysicsStepTimeMs = function() return 1.1 end
statsGet.FrameTime = function() return Sim.dt end

-- ---------------------------------------------------------------------------
-- Lighting, SoundService, TextService, ContentProvider, Marketplace, Debris, misc
-- ---------------------------------------------------------------------------
local Lighting = getService("Lighting", true)
local LM = mt("Lighting")
function LM.GetMinutesAfterMidnight(self) return Sim.getProp(self, "ClockTime") * 60 end
function LM.SetMinutesAfterMidnight(self, m) Sim.set(self, "ClockTime", (m / 60) % 24) end
function LM.GetMoonDirection() return T.v3(0, 1, 0) end
function LM.GetSunDirection() return T.v3(0.3, 0.8, 0.2).Unit end
function LM.GetMoonPhase() return 0.5 end
local lightSet = st("Lighting")
lightSet.ClockTime = function(self, d, v)
    local old = d.props.ClockTime
    v = v % 24
    d.props.ClockTime = v
    d.defaulted.ClockTime = true
    local h = math.floor(v)
    local m = math.floor((v - h) * 60)
    local s = math.floor(((v - h) * 60 - m) * 60)
    d.props.TimeOfDay = fmt("%02d:%02d:%02d", h, m, s)
    d.defaulted.TimeOfDay = true
    if old ~= v then Sim.firePropChanged(self, "ClockTime") Sim.firePropChanged(self, "TimeOfDay") end
end
lightSet.TimeOfDay = function(self, d, v)
    local h, m, s = string.match(v, "^(%d+):(%d+):?(%d*)$")
    if not h then error("Unable to assign property TimeOfDay. Invalid time format", 3) end
    lightSet.ClockTime(self, d, tonumber(h) + tonumber(m) / 60 + (tonumber(s) or 0) / 3600)
end

getService("SoundService", true)
local SSM = mt("SoundService")
function SSM.PlayLocalSound(self, s) end
function SSM.GetListener() return Sim.Enum.ListenerType.Camera, nil end
function SSM.SetListener() end

local TextService = getService("TextService", true)
local TXM = mt("TextService")
function TXM.GetTextSize(self, text, size, font, frame)
    if type(text) ~= "string" then error("invalid argument #1 to 'GetTextSize' (string expected)", 2) end
    return Sim.measureText(text, size, font, frame and frame.X or math.huge, frame ~= nil and frame.X < 1e6)
end
function TXM.GetTextBoundsAsync(self, params)
    return Sim.measureText(params.Text, params.Size, nil, params.Width or math.huge, false)
end
function TXM.FilterStringAsync() error("FilterStringAsync can only be called from the server", 2) end

-- images: a content id resolves when it names a workspace file that is a PNG (getcustomasset) or a Roblox-hosted asset;
-- it counts as loaded a moment after it was set. art=fail makes custom files never load, art=slow takes 3 s.
function Sim.imageFile(content)
    local p = string.match(tostring(content or ""), "^rbxasset://custom/(.+)$")
    local data = p and Sim.vfs[p]
    if data and string.sub(data, 1, 8) == "\137PNG\r\n\26\n" then return data, p end
    return nil
end
function Sim.imageLoaded(self)
    local d = D[self]
    local img = tostring(Sim.getProp(self, "Image") or "")
    if img == "" then return false end
    if d.imgSeen ~= img then d.imgSeen, d.imgSince = img, Sim.now end
    local need = 0.2
    if string.find(img, "rbxasset://custom/", 1, true) then
        if Sim.options.art == "fail" or not Sim.imageFile(img) then return false end
        if Sim.options.art == "slow" then need = 3 end
    end
    return Sim.now - d.imgSince >= need
end
for _, c in ipairs({ "ImageLabel", "ImageButton" }) do gt(c).IsLoaded = function(self) return Sim.imageLoaded(self) end end

getService("ContentProvider", true)
local CPM = mt("ContentProvider")
function CPM.PreloadAsync(self, list, cb)
    local pending = {}
    for _, a in ipairs(list or {}) do pending[#pending + 1] = a end
    local t0 = Sim.now
    while #pending > 0 and Sim.now - t0 < 30 do
        for i = #pending, 1, -1 do
            local a = pending[i]
            local isImg = Sim.isInstance(a) and (D[a].info.isA.ImageLabel or D[a].info.isA.ImageButton)
            local bad = isImg and string.find(tostring(Sim.getProp(a, "Image")), "rbxasset://custom/", 1, true) and (Sim.options.art == "fail" or not Sim.imageFile(Sim.getProp(a, "Image")))
            if not isImg or bad or Sim.imageLoaded(a) then
                table.remove(pending, i)
                if cb then pcall(cb, isImg and Sim.getProp(a, "Image") or tostring(a), bad and Sim.Enum.AssetFetchStatus.Failure or Sim.Enum.AssetFetchStatus.Success) end
            end
        end
        Sim.task.wait(0.05)
    end
end
gt("ContentProvider").RequestQueueSize = function() return 0 end

getService("MarketplaceService", true)
local MPM = mt("MarketplaceService")
function MPM.GetProductInfo(self, id) Sim.task.wait(0.1) return { Name = "Asset " .. tostring(id), AssetId = id, PriceInRobux = 0, IsForSale = false, Creator = { Name = "Roblox" } } end
function MPM.UserOwnsGamePassAsync() Sim.task.wait(0.1) return false end
function MPM.PlayerOwnsAsset() Sim.task.wait(0.1) return false end
function MPM.PromptPurchase() end
function MPM.PromptGamePassPurchase() end
function MPM.PromptProductPurchase() end

getService("Debris", true)
mt("Debris").AddItem = function(self, inst, t)
    Sim.task.delay(tonumber(t) or 10, function() if D[inst] and not D[inst].destroyed then Sim.methods.Instance.Destroy(inst) end end)
end

getService("Teams", true)
mt("Teams").GetTeams = function(self) local out = {} for _, c in ipairs(D[self].children) do if D[c].className == "Team" then out[#out + 1] = c end end return out end
mt("Team").GetPlayers = function(self)
    local out = {}
    for _, p in ipairs(PlM.GetPlayers(Players)) do if Sim.getProp(p, "Team") == self then out[#out + 1] = p end end
    return out
end

getService("PathfindingService", true)
mt("PathfindingService").CreatePath = function(self, params)
    local path = Sim.create("Path", { Name = "Path" })
    D[path].waypoints = {}
    return path
end
mt("Path").ComputeAsync = function(self, a, b)
    Sim.task.wait(0.05)
    local wp = {}
    for i = 0, 4 do
        local p = a:Lerp(b, i / 4)
        local w = setmetatable({}, { __index = function(_, k)
            if k == "Position" then return p end
            if k == "Action" then return Sim.Enum.PathWaypointAction.Walk end
            if k == "Label" then return "" end
            error(tostring(k) .. " is not a valid member of PathWaypoint", 2)
        end, __metatable = "The metatable is locked" })
        Sim.register(w, "PathWaypoint")
        wp[#wp + 1] = w
    end
    D[self].waypoints = wp
    Sim.rawSet(self, "Status", Sim.Enum.PathStatus.Success, true)
end
mt("Path").GetWaypoints = function(self) return table.clone(D[self].waypoints) end

for _, name in ipairs({ "ReplicatedStorage", "ReplicatedFirst", "StarterPlayer", "StarterPack", "SoundService", "Chat", "TextChatService",
    "ProximityPromptService", "LocalizationService", "LogService", "PolicyService", "SocialService", "VRService", "HapticService", "GamepadService",
    "ContextActionService", "PhysicsService", "BadgeService", "GroupService", "AnalyticsService", "AvatarEditorService", "KeyframeSequenceProvider",
    "VirtualUser", "VirtualInputManager", "MaterialService", "TestService", "NetworkClient", "Selection", "InsertService", "AssetService",
    "ServerStorage", "ServerScriptService", "Players" }) do
    getService(name, true)
end
local LogM = mt("LogService")
function LogM.GetLogHistory() local out = {} for _, l in ipairs(Sim.output) do out[#out + 1] = { message = l, messageType = Sim.Enum.MessageType.MessageOutput, timestamp = 0 } end return out end
local CAS = mt("ContextActionService")
Sim.boundActions = {}
function CAS.BindAction(self, name, fn, touchButton, ...) Sim.boundActions[name] = { fn = fn, inputs = { ... } } end
function CAS.BindActionAtPriority(self, name, fn, touchButton, prio, ...) Sim.boundActions[name] = { fn = fn, inputs = { ... } } end
function CAS.UnbindAction(self, name) Sim.boundActions[name] = nil end
function CAS.UnbindAllActions() Sim.boundActions = {} end
function CAS.GetButton() return nil end
function CAS.SetTitle() end
function CAS.SetImage() end
function CAS.SetPosition() end
function CAS.GetBoundActionInfo() return {} end
function CAS.GetAllBoundActionInfo() return {} end
local PS = mt("PolicyService")
function PS.GetPolicyInfoForPlayerAsync() return { AreAdsAllowed = true, ArePaidRandomItemsRestricted = false, AllowedExternalLinkReferences = {}, IsSubjectToChinaPolicies = false } end
local LS = mt("LocalizationService")
gt("LocalizationService").RobloxLocaleId = function() return "en-us" end
gt("LocalizationService").SystemLocaleId = function() return "en-us" end
function LS.GetCountryRegionForPlayerAsync() return "US" end

-- settings() / UserSettings()
local globalSettings = Sim.create("GlobalSettings", { Name = "Settings" })
local rendering = Sim.create("RenderSettings", { Name = "Rendering" }, globalSettings)
Sim.create("NetworkSettings", { Name = "Network" }, globalSettings)
Sim.create("PhysicsSettings", { Name = "Physics" }, globalSettings)
Sim.create("GameSettings", { Name = "Game Options" }, globalSettings)
local gsM = mt("GlobalSettings")
function gsM.GetFFlag() return false end
function gsM.GetFVariable() return "" end
gt("GlobalSettings").Rendering = function() return rendering end
Sim.globalSettings = globalSettings
local userSettings = Sim.create("UserSettings", { Name = "UserSettings" })
local userGameSettings = Sim.create("UserGameSettings", { Name = "UserGameSettings" }, userSettings)
mt("UserSettings").GetService = function(self, name)
    if name == "UserGameSettings" then return userGameSettings end
    error(fmt("'%s' is not a valid Service name", tostring(name)), 2)
end
mt("UserSettings").IsUserFeatureEnabled = function() return false end
mt("UserGameSettings").GetCameraYInvertValue = function() return 1 end
mt("UserGameSettings").GetTutorialState = function() return false end
mt("UserGameSettings").InFullScreen = function() return true end
mt("UserGameSettings").InStudioMode = function() return false end
Sim.userSettings = userSettings

-- generic GuiService-independent: Sound
local SoM = mt("Sound")
function SoM.Play(self) Sim.rawSet(self, "Playing", true) Sim.rawSet(self, "IsPlaying", true) Sim.fireEvent(self, "Played", Sim.getProp(self, "SoundId")) end
function SoM.Stop(self) Sim.rawSet(self, "Playing", false) Sim.rawSet(self, "IsPlaying", false) Sim.fireEvent(self, "Stopped", Sim.getProp(self, "SoundId")) end
function SoM.Pause(self) Sim.rawSet(self, "Playing", false) Sim.rawSet(self, "IsPlaying", false) Sim.fireEvent(self, "Paused", Sim.getProp(self, "SoundId")) end
function SoM.Resume(self) Sim.rawSet(self, "Playing", true) Sim.rawSet(self, "IsPlaying", true) Sim.fireEvent(self, "Resumed", Sim.getProp(self, "SoundId")) end
gt("Sound").TimeLength = function() return 2.5 end
gt("Sound").IsLoaded = function() return true end

-- Bindables and remotes
local BE = mt("BindableEvent")
function BE.Fire(self, ...) Sim.fireEvent(self, "Event", ...) end
local BF = mt("BindableFunction")
function BF.Invoke(self, ...)
    local cb = D[self].callbacks and D[self].callbacks.OnInvoke
    if not cb then
        -- Roblox yields until a callback is set; report instead of hanging the run
        error("BindableFunction:Invoke: no OnInvoke callback set (would yield forever)", 2)
    end
    return cb(...)
end

local RF = mt("RemoteFunction")
function RF.InvokeServer(self, ...)
    Sim.remoteLog(self, "InvokeServer", ...)
    local args = table.pack(...)
    -- one round trip of simulated latency
    Sim.task.wait((Sim.pingMs or 85) / 1000)
    local handler = Sim.serverHandlers[self]
    if not handler then return nil end
    local res = table.pack(pcall(handler, Sim.localPlayer, table.unpack(args, 1, args.n)))
    if not res[1] then
        Sim.reportError("server handler for " .. Sim.fullName(self) .. " failed: " .. tostring(res[2]), "", "server")
        error("Server Error", 2)
    end
    return table.unpack(res, 2, res.n)
end
function RF.InvokeClient() error("InvokeClient can only be called from the server", 2) end
local RE = mt("RemoteEvent")
function RE.FireServer(self, ...)
    Sim.remoteLog(self, "FireServer", ...)
    local handler = Sim.serverHandlers[self]
    if handler then
        local args = table.pack(...)
        Sim.task.delay((Sim.pingMs or 85) / 2000, function()
            local ok, err = pcall(handler, Sim.localPlayer, table.unpack(args, 1, args.n))
            if not ok then Sim.reportError("server handler for " .. Sim.fullName(self) .. " failed: " .. tostring(err), "", "server") end
        end)
    end
end
function RE.FireClient() error("FireClient can only be called from the server", 2) end
function RE.FireAllClients() error("FireAllClients can only be called from the server", 2) end
local URE = mt("UnreliableRemoteEvent")
URE.FireServer = RE.FireServer
Sim.serverHandlers = setmetatable({}, { __mode = "k" })
Sim.remoteCalls = {}
Sim.remoteCounts = {}
function Sim.remoteLog(remote, method, ...)
    local key = Sim.fullName(remote) .. ":" .. method
    Sim.remoteCounts[key] = (Sim.remoteCounts[key] or 0) + 1
    local calls = Sim.remoteCalls
    if #calls >= 6000 then
        -- keep the most recent calls
        table.move(calls, 2001, #calls, 1)
        for i = #calls, #calls - 1999, -1 do calls[i] = nil end
    end
    local args = table.pack(...)
    local parts = {}
    for i = 1, math.min(args.n, 6) do
        local a = args[i]
        if typeof(a) == "string" then parts[i] = '"' .. a .. '"'
        elseif Sim.typeof(a) == "table" then
            local inner = {}
            for j = 1, math.min(#a, 4) do
                local e = a[j]
                if Sim.typeof(e) == "table" then
                    inner[j] = "{" .. tostring(e[1] and (Sim.isInstance(e[1]) and Sim.fullName(e[1]) or tostring(e[1]))) .. ", " .. tostring(e[2]) .. "}"
                else inner[j] = Sim.isInstance(e) and Sim.fullName(e) or tostring(e) end
            end
            parts[i] = "{" .. table.concat(inner, ", ") .. (#a > 4 and ", ..." or "") .. "} n=" .. #a
        elseif Sim.isInstance(a) then parts[i] = Sim.fullName(a)
        else parts[i] = tostring(a) end
    end
    calls[#calls + 1] = { t = Sim.now, key = key, args = table.concat(parts, ", "), game = Sim.inGameScript }
end

-- ValueBase.Value typing comes from the dump; Changed fires with the value (handled in instance.luau)

return Sim
