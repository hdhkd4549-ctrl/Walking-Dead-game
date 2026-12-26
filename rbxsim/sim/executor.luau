--!nocheck
-- Delta-style executor API (UNC names). Capabilities are switchable so both "has it" and "lacks it" paths get run.
local Sim = ...
local T = Sim.types
local D = Sim.D
local fmt = string.format
local typeof = Sim.typeof

local X = {}
Sim.executor = X
Sim.caps = Sim.caps or {
    hook = true, checkcaller = true, gethui = true, files = true, hiddenprop = true, touch = true, prompt = true, click = true,
    clipboard = "setclipboard", http = "request", queue = true, isnetworkowner = false, fpscap = true, upvalues = true,
    newcclosure = true, identify = true, customasset = true,
}

-- virtual file system
Sim.vfs = Sim.vfs or {}
Sim.folders = Sim.folders or {}
Sim.fileOps = {}
local function normPath(p)
    if type(p) ~= "string" then error("bad argument #1 (string expected, got " .. typeof(p) .. ")", 3) end
    p = string.gsub(p, "\\", "/")
    if string.find(p, "%.%.") then error("attempt to escape the workspace folder", 3) end
    return p
end
local blocked = { exe = true, dll = true, bat = true, com = true, scr = true, vbs = true, ps1 = true, cmd = true }
local function checkExt(p)
    local ext = string.match(p, "%.([%w]+)$")
    if ext and blocked[string.lower(ext)] then error("this file extension is not allowed", 3) end
end
local function op(kind, p, n) table.insert(Sim.fileOps, { kind = kind, path = p, bytes = n, t = Sim.now }) end
function X.writefile(p, data)
    p = normPath(p)
    checkExt(p)
    if type(data) ~= "string" then
        if type(data) == "number" then data = tostring(data) else error("bad argument #2 to 'writefile' (string expected, got " .. typeof(data) .. ")", 2) end
    end
    Sim.vfs[p] = data
    op("write", p, #data)
end
function X.appendfile(p, data)
    p = normPath(p)
    if type(data) ~= "string" then error("bad argument #2 to 'appendfile' (string expected)", 2) end
    Sim.vfs[p] = (Sim.vfs[p] or "") .. data
    op("append", p, #data)
end
function X.readfile(p)
    p = normPath(p)
    local v = Sim.vfs[p]
    if v == nil then error("file does not exist: " .. p, 2) end
    op("read", p, #v)
    return v
end
function X.isfile(p)
    p = normPath(p)
    return Sim.vfs[p] ~= nil
end
function X.delfile(p)
    p = normPath(p)
    if Sim.vfs[p] == nil then error("file does not exist: " .. p, 2) end
    Sim.vfs[p] = nil
    op("delete", p, 0)
end
function X.listfiles(dir)
    dir = normPath(dir or "")
    local out = {}
    for p in pairs(Sim.vfs) do
        local parent = string.match(p, "^(.*)/[^/]*$") or ""
        if parent == dir then out[#out + 1] = p end
    end
    table.sort(out)
    return out
end
function X.makefolder(p) Sim.folders[normPath(p)] = true end
function X.isfolder(p) return Sim.folders[normPath(p)] == true end
function X.delfolder(p) Sim.folders[normPath(p)] = nil end

-- a workspace file as a content id the engine can load (files that do not exist raise, as on Delta)
function X.getcustomasset(p)
    p = normPath(p)
    if Sim.vfs[p] == nil then error("file does not exist: " .. p, 2) end
    op("asset", p, #Sim.vfs[p])
    return "rbxasset://custom/" .. p
end

-- hooks
function X.hookmetamethod(obj, name, fn)
    if not Sim.isInstance(obj) and not Sim.typeRegistry[obj] then error("bad argument #1 to 'hookmetamethod' (Instance expected)", 2) end
    if type(name) ~= "string" then error("bad argument #2 to 'hookmetamethod' (string expected)", 2) end
    if type(fn) ~= "function" then error("bad argument #3 to 'hookmetamethod' (function expected)", 2) end
    local mt = Sim.InstanceMT
    if not Sim.isInstance(obj) then
        error("hookmetamethod on non-Instance values is not modeled by the simulator", 2)
    end
    local old = rawget(mt, name)
    if old == nil then error("metamethod '" .. name .. "' does not exist on this object", 2) end
    rawset(mt, name, fn)
    table.insert(Sim.hooks, { name = name, fn = fn, old = old })
    return old
end
Sim.hooks = Sim.hooks or {}
function X.getnamecallmethod() return Sim.namecallMethod end
function X.setnamecallmethod(m) Sim.namecallMethod = m end
function X.checkcaller() return not Sim.inGameScript end
function X.newcclosure(f)
    if type(f) ~= "function" then error("bad argument #1 to 'newcclosure' (function expected)", 2) end
    return function(...) return f(...) end
end
function X.islclosure(f) return type(f) == "function" end
function X.iscclosure(f) return false end
function X.hookfunction(target, repl)
    error("hookfunction is not modeled by the simulator", 2)
end

-- ui / instances
function X.gethui() return Sim.hiddenUI end
function X.cloneref(i) return i end
function X.compareinstances(a, b) return a == b end
function X.getinstances()
    local out = {}
    for inst in pairs(D) do out[#out + 1] = inst end
    return out
end
function X.getnilinstances()
    local out = {}
    for inst, d in pairs(D) do if d.parent == nil and d.className ~= "DataModel" then out[#out + 1] = inst end end
    return out
end
function X.sethiddenproperty(inst, prop, value)
    if not Sim.isInstance(inst) then error("bad argument #1 to 'sethiddenproperty' (Instance expected)", 2) end
    local d = D[inst]
    local spec = d.info.props[prop]
    if not spec then error(fmt("%s is not a valid member of %s", tostring(prop), d.className), 2) end
    Sim.allowHidden = true
    local ok, err = pcall(Sim.originalNewindex, inst, prop, value)
    Sim.allowHidden = false
    if not ok then error(err, 2) end
    table.insert(Sim.hiddenWrites, { inst = Sim.fullName(inst), prop = prop, value = tostring(value) })
    return true
end
Sim.hiddenWrites = {}
function X.gethiddenproperty(inst, prop)
    Sim.allowHidden = true
    local ok, v = pcall(Sim.originalIndex, inst, prop)
    Sim.allowHidden = false
    if not ok then error(v, 2) end
    return v, true
end

-- interaction helpers
Sim.touchLog = {}
function X.firetouchinterest(part, other, toggle)
    if not Sim.isInstance(part) or not D[part].info.isA.BasePart then error("bad argument #1 to 'firetouchinterest' (BasePart expected)", 2) end
    if not Sim.isInstance(other) or not D[other].info.isA.BasePart then error("bad argument #2 to 'firetouchinterest' (BasePart expected)", 2) end
    if type(toggle) == "boolean" then toggle = toggle and 1 or 0 end
    if toggle ~= 0 and toggle ~= 1 then error("bad argument #3 to 'firetouchinterest' (0 or 1 expected)", 2) end
    table.insert(Sim.touchLog, { a = Sim.fullName(part), b = Sim.fullName(other), toggle = toggle, t = Sim.now })
    if toggle == 0 then
        Sim.fireEvent(part, "Touched", other)
        Sim.fireEvent(other, "Touched", part)
        local h = Sim.serverHandlers[other] or Sim.serverHandlers[part]
        if h then
            local touched = Sim.serverHandlers[other] and other or part
            local by = touched == other and part or other
            Sim.task.delay(0.05, function()
                local ok, err = pcall(h, Sim.localPlayer, by, touched)
                if not ok then Sim.reportError("touch handler failed: " .. tostring(err), "", "server") end
            end)
        end
    else
        Sim.fireEvent(part, "TouchEnded", other)
        Sim.fireEvent(other, "TouchEnded", part)
    end
end
function X.fireproximityprompt(prompt, amount, skip)
    if not Sim.isInstance(prompt) or D[prompt].className ~= "ProximityPrompt" then error("bad argument #1 to 'fireproximityprompt' (ProximityPrompt expected)", 2) end
    Sim.firePrompt(prompt)
end
function X.fireclickdetector(cd, distance, event)
    if not Sim.isInstance(cd) or D[cd].className ~= "ClickDetector" then error("bad argument #1 to 'fireclickdetector' (ClickDetector expected)", 2) end
    Sim.fireEvent(cd, event == "MouseHoverEnter" and "MouseHoverEnter" or "MouseClick", Sim.localPlayer)
    local h = Sim.serverHandlers[cd]
    if h then
        Sim.task.delay(0.05, function()
            local ok, err = pcall(h, Sim.localPlayer)
            if not ok then Sim.reportError("click handler failed: " .. tostring(err), "", "server") end
        end)
    end
end

-- clipboard, http, teleport queue, misc
Sim.clipboard = nil
function X.setclipboard(s)
    if type(s) ~= "string" then
        if type(s) == "number" then s = tostring(s) else error("bad argument #1 to 'setclipboard' (string expected, got " .. typeof(s) .. ")", 2) end
    end
    Sim.clipboard = s
end
Sim.httpLog = {}
function X.request(opts)
    if type(opts) ~= "table" then error("bad argument #1 to 'request' (table expected)", 2) end
    local url = opts.Url or opts.url
    if type(url) ~= "string" then error("request: Url must be a string", 2) end
    local method = string.upper(opts.Method or opts.method or "GET")
    local body = opts.Body or opts.body
    if body ~= nil and type(body) ~= "string" then error("request: Body must be a string", 2) end
    local headers = opts.Headers or opts.headers or {}
    if type(headers) ~= "table" then error("request: Headers must be a table", 2) end
    Sim.task.wait(0.2)
    local resBody, code, resHeaders = Sim.httpResponder(method, url, body, headers)
    table.insert(Sim.httpLog, { method = method, url = url, body = body, code = code, t = Sim.now })
    code = code or 200
    return { StatusCode = code, StatusMessage = code < 400 and "OK" or "Error", Success = code >= 200 and code < 300, Headers = resHeaders or { ["content-type"] = "application/json" }, Body = resBody or "" }
end
Sim.queued = {}
function X.queue_on_teleport(src)
    if type(src) ~= "string" then error("bad argument #1 to 'queue_on_teleport' (string expected)", 2) end
    table.insert(Sim.queued, src)
end
function X.identifyexecutor() return "Delta", "2.687.1" end
function X.isnetworkowner(part)
    if not Sim.isInstance(part) or not D[part].info.isA.BasePart then error("bad argument #1 to 'isnetworkowner' (BasePart expected)", 2) end
    return Sim.networkOwned and Sim.networkOwned(part) or false
end
Sim.fpsCap = 60
function X.setfpscap(n)
    if type(n) ~= "number" then error("bad argument #1 to 'setfpscap' (number expected)", 2) end
    Sim.fpsCap = n
end
function X.getfpscap() return Sim.fpsCap end
function X.getupvalues(f)
    if type(f) ~= "function" then error("bad argument #1 to 'getupvalues' (function expected, got " .. typeof(f) .. ")", 2) end
    return __host.getupvalues(f)
end
function X.getupvalue(f, i) return X.getupvalues(f)[i] end

-- build the table the script sees for its executor globals, honoring Sim.caps
function Sim.executorGlobals(genv)
    local c = Sim.caps
    local g = {}
    g.getgenv = function() return genv end
    g.getrenv = function() return Sim.renv end
    if c.identify then g.identifyexecutor = X.identifyexecutor g.getexecutorname = X.identifyexecutor end
    if c.hook then g.hookmetamethod = X.hookmetamethod g.getnamecallmethod = X.getnamecallmethod g.setnamecallmethod = X.setnamecallmethod end
    if c.checkcaller then g.checkcaller = X.checkcaller end
    if c.newcclosure then g.newcclosure = X.newcclosure g.islclosure = X.islclosure g.iscclosure = X.iscclosure end
    if c.gethui then g.gethui = X.gethui end
    if c.files then
        g.writefile, g.readfile, g.isfile, g.delfile, g.appendfile = X.writefile, X.readfile, X.isfile, X.delfile, X.appendfile
        g.listfiles, g.makefolder, g.isfolder, g.delfolder = X.listfiles, X.makefolder, X.isfolder, X.delfolder
    end
    if c.customasset then g.getcustomasset = X.getcustomasset end
    if c.hiddenprop then g.sethiddenproperty = X.sethiddenproperty g.gethiddenproperty = X.gethiddenproperty end
    if c.touch then g.firetouchinterest = X.firetouchinterest end
    if c.prompt then g.fireproximityprompt = X.fireproximityprompt end
    if c.click then g.fireclickdetector = X.fireclickdetector end
    if c.clipboard == "setclipboard" then g.setclipboard = X.setclipboard elseif c.clipboard == "toclipboard" then g.toclipboard = X.setclipboard end
    if c.http == "request" then g.request = X.request elseif c.http == "http_request" then g.http_request = X.request end
    if c.queue then g.queue_on_teleport = X.queue_on_teleport end
    if c.isnetworkowner then g.isnetworkowner = X.isnetworkowner end
    if c.fpscap then g.setfpscap = X.setfpscap g.getfpscap = X.getfpscap end
    g.cloneref = X.cloneref
    g.compareinstances = X.compareinstances
    g.getinstances = X.getinstances
    g.getnilinstances = X.getnilinstances
    return g, c.upvalues and X.getupvalues or nil
end

return Sim
