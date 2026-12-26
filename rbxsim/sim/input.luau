--!nocheck
-- Input simulation: touch (Delta on a phone), mouse and keyboard. Coordinates passed in are full-screen
-- pixels (origin at the very top-left, top bar included), like UserInputService:GetMouseLocation().
-- InputObject.Position and GuiObject.AbsolutePosition use the inset space (top bar excluded), as in Roblox.
local Sim = ...
local T = Sim.types
local D = Sim.D
local E = Sim.Enum
local input = {}
Sim.input = input

local UIS = Sim.services.UserInputService
local touchIds = 0

local function newInput(kind, state, x, y, key)
    local io = Sim.create("InputObject", { Name = "InputObject" })
    Sim.rawSet(io, "UserInputType", kind, true)
    Sim.rawSet(io, "UserInputState", state, true)
    Sim.rawSet(io, "Position", T.v3(x, y - Sim.guiInset, 0), true)
    Sim.rawSet(io, "Delta", T.v3(0, 0, 0), true)
    Sim.rawSet(io, "KeyCode", key or E.KeyCode.None, true)
    return io
end

-- objects under the point from the top of the paint order down, stopping after the first one that sinks input
local function hitChain(x, y)
    local list = Sim.paintList()
    local chain = {}
    local sinker
    for i = #list, 1, -1 do
        local e = list[i]
        local r = e.rect
        if x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then
            local c = r.clip
            if not c or (x >= c.x and x < c.x + c.w and y >= c.y and y < c.y + c.h) then
                local inst = e.inst
                local d = D[inst]
                chain[#chain + 1] = inst
                local active = Sim.getProp(inst, "Active") or d.info.isA.GuiButton or d.info.isA.TextBox
                if active and Sim.getProp(inst, "Interactable") ~= false then
                    sinker = inst
                    break
                end
            end
        end
    end
    return chain, sinker
end
input.hitChain = hitChain

local function scrollerOf(inst)
    local cur = inst
    while cur and D[cur] do
        local d = D[cur]
        if d.info.isA.ScrollingFrame and Sim.getProp(cur, "ScrollingEnabled") then
            local r = Sim.layoutOf(cur)
            if (r.canvasH or 0) > r.h + 0.5 or (r.canvasW or 0) > r.w + 0.5 then return cur end
        end
        cur = d.parent
    end
    return nil
end

local function fireGui(chain, name, io)
    for _, inst in ipairs(chain) do Sim.fireEvent(inst, name, io) end
end

local function setPos(io, x, y)
    local old = Sim.rawGet(io, "Position")
    local p = T.v3(x, y - Sim.guiInset, 0)
    Sim.rawSet(io, "Delta", p - old)
    Sim.rawSet(io, "Position", p)
end

local hover = {}
local function updateHover(x, y)
    local chain = hitChain(x, y)
    local now = {}
    for _, inst in ipairs(chain) do now[inst] = true end
    for inst in pairs(hover) do
        if not now[inst] and D[inst] then Sim.fireEvent(inst, "MouseLeave", x, y - Sim.guiInset) end
    end
    for inst in pairs(now) do
        if not hover[inst] then Sim.fireEvent(inst, "MouseEnter", x, y - Sim.guiInset) end
    end
    hover = now
end

local function processedFor(sinker) return sinker ~= nil end

-- A touch: begin, optional moves, end. Returns a handle with :move(x, y) and :release().
function input.touchBegin(x, y)
    touchIds += 1
    local io = newInput(E.UserInputType.Touch, E.UserInputState.Begin, x, y)
    local chain, sinker = hitChain(x, y)
    local scroller = sinker and scrollerOf(sinker) or nil
    local h = { io = io, chain = chain, sinker = sinker, scroller = scroller, startX = x, startY = y, x = x, y = y,
        startCanvas = scroller and Sim.getProp(scroller, "CanvasPosition") or nil, scrolled = false, t0 = Sim.now }
    Sim.mousePos = T.v2(x, y)
    if Sim.focusedTextBox and sinker ~= Sim.focusedTextBox then Sim.methods.TextBox.ReleaseFocus(Sim.focusedTextBox, false) end
    local gp = processedFor(sinker)
    Sim.fireEvent(UIS, "TouchStarted", io, gp)
    Sim.fireEvent(UIS, "InputBegan", io, gp)
    fireGui(chain, "InputBegan", io)
    if sinker and D[sinker].info.isA.GuiButton then
        Sim.fireEvent(sinker, "MouseButton1Down", x, y - Sim.guiInset)
    end
    return h
end

function input.touchMove(h, x, y)
    local io = h.io
    local dx, dy = x - h.x, y - h.y
    h.x, h.y = x, y
    Sim.rawSet(io, "UserInputState", E.UserInputState.Change)
    setPos(io, x, y)
    Sim.mousePos = T.v2(x, y)
    if h.scroller and D[h.scroller] and Sim.getProp(h.scroller, "ScrollingEnabled") then
        local cp = Sim.getProp(h.scroller, "CanvasPosition")
        local dir = Sim.getProp(h.scroller, "ScrollingDirection").Name
        local unit = Sim.canvasUnit(Sim.layoutOf(h.scroller).scale)
        local nx = (dir == "Y") and cp.X or cp.X - dx / unit
        local ny = (dir == "X") and cp.Y or cp.Y - dy / unit
        Sim.set(h.scroller, "CanvasPosition", T.v2(nx, ny))
        if (Sim.getProp(h.scroller, "CanvasPosition") - h.startCanvas).Magnitude > 4 then h.scrolled = true end
    end
    local gp = processedFor(h.sinker)
    Sim.fireEvent(UIS, "TouchMoved", io, gp)
    Sim.fireEvent(UIS, "InputChanged", io, gp)
    local chain = hitChain(x, y)
    fireGui(chain, "InputChanged", io)
end

function input.touchEnd(h, cancel)
    local io = h.io
    local x, y = h.x, h.y
    Sim.rawSet(io, "UserInputState", cancel and E.UserInputState.Cancel or E.UserInputState.End)
    local gp = processedFor(h.sinker)
    local chain, sinker = hitChain(x, y)
    fireGui(chain, "InputEnded", io)
    Sim.fireEvent(UIS, "TouchEnded", io, gp)
    Sim.fireEvent(UIS, "InputEnded", io, gp)
    if not cancel and h.sinker and sinker == h.sinker and D[sinker] and D[sinker].info.isA.GuiButton then
        Sim.fireEvent(sinker, "MouseButton1Up", x, y - Sim.guiInset)
        -- a drag that scrolled its list does not click (Roblox cancels the press once the list moves)
        if not h.scrolled then
            Sim.fireEvent(sinker, "MouseButton1Click")
            Sim.fireEvent(sinker, "Activated", io, 1)
        end
    end
    if not cancel and not h.scrolled and (x - h.startX) ^ 2 + (y - h.startY) ^ 2 < 100 then
        Sim.fireEvent(UIS, "TouchTap", { T.v2(x, y - Sim.guiInset) }, gp)
    end
    if h.sinker and D[h.sinker] and D[h.sinker].info.isA.TextBox and not cancel and Sim.getProp(h.sinker, "TextEditable") then
        Sim.methods.TextBox.CaptureFocus(h.sinker)
    end
end

-- mouse (PC mode)
function input.mouseMove(x, y)
    local old = Sim.mousePos
    Sim.mousePos = T.v2(x, y)
    local io = newInput(E.UserInputType.MouseMovement, E.UserInputState.Change, x, y)
    Sim.rawSet(io, "Delta", T.v3(x - old.X, y - old.Y, 0), true)
    local _, sinker = hitChain(x, y)
    Sim.fireEvent(UIS, "InputChanged", io, sinker ~= nil)
    updateHover(x, y)
    if input.mouseHeld and input.mouseHeld.scroller and Sim.getProp(input.mouseHeld.scroller, "ScrollingEnabled") then
        -- mouse drags do not scroll in Roblox; only the wheel does
    end
end
function input.mouseDown(x, y, button)
    button = button or 1
    input.mouseMove(x, y)
    local kind = button == 1 and E.UserInputType.MouseButton1 or E.UserInputType.MouseButton2
    Sim.mouseButtons[kind.Name] = true
    local io = newInput(kind, E.UserInputState.Begin, x, y)
    local chain, sinker = hitChain(x, y)
    if Sim.focusedTextBox and sinker ~= Sim.focusedTextBox then Sim.methods.TextBox.ReleaseFocus(Sim.focusedTextBox, false) end
    input.mouseHeld = { io = io, sinker = sinker, x = x, y = y, button = button }
    Sim.fireEvent(UIS, "InputBegan", io, sinker ~= nil)
    fireGui(chain, "InputBegan", io)
    if sinker and D[sinker].info.isA.GuiButton then
        Sim.fireEvent(sinker, button == 1 and "MouseButton1Down" or "MouseButton2Down", x, y - Sim.guiInset)
    end
    if button == 1 and not sinker then
        local mouse = Sim.localPlayer and D[Sim.localPlayer].mouse
        if mouse then Sim.fireEvent(mouse, "Button1Down") end
    end
end
function input.mouseUp(x, y, button)
    button = button or 1
    local held = input.mouseHeld
    local kind = button == 1 and E.UserInputType.MouseButton1 or E.UserInputType.MouseButton2
    Sim.mouseButtons[kind.Name] = nil
    local io = held and held.io or newInput(kind, E.UserInputState.End, x, y)
    Sim.rawSet(io, "UserInputState", E.UserInputState.End)
    setPos(io, x, y)
    local chain, sinker = hitChain(x, y)
    fireGui(chain, "InputEnded", io)
    Sim.fireEvent(UIS, "InputEnded", io, sinker ~= nil)
    if held and held.sinker and held.sinker == sinker and D[sinker] and D[sinker].info.isA.GuiButton then
        Sim.fireEvent(sinker, button == 1 and "MouseButton1Up" or "MouseButton2Up", x, y - Sim.guiInset)
        Sim.fireEvent(sinker, button == 1 and "MouseButton1Click" or "MouseButton2Click")
        if button == 1 then Sim.fireEvent(sinker, "Activated", io, 1) end
    end
    if sinker and D[sinker].info.isA.TextBox and Sim.getProp(sinker, "TextEditable") then
        Sim.methods.TextBox.CaptureFocus(sinker)
    end
    if button == 1 and not (held and held.sinker) then
        local mouse = Sim.localPlayer and D[Sim.localPlayer].mouse
        if mouse then
            Sim.fireEvent(mouse, "Button1Up")
        end
    end
    input.mouseHeld = nil
end
function input.wheel(x, y, up)
    local io = newInput(E.UserInputType.MouseWheel, E.UserInputState.Change, x, y)
    Sim.rawSet(io, "Position", T.v3(x, y - Sim.guiInset, up and 1 or -1), true)
    local chain, sinker = hitChain(x, y)
    Sim.fireEvent(UIS, "InputChanged", io, sinker ~= nil)
    local sc = sinker and scrollerOf(sinker)
    if sc then
        local cp = Sim.getProp(sc, "CanvasPosition")
        Sim.set(sc, "CanvasPosition", T.v2(cp.X, cp.Y + (up and -60 or 60)))
    end
end

function input.keyDown(key)
    if type(key) == "string" then key = E.KeyCode[key] end
    Sim.keysDown[key.Name] = true
    local io = newInput(E.UserInputType.Keyboard, E.UserInputState.Begin, Sim.mousePos.X, Sim.mousePos.Y, key)
    local processed = Sim.focusedTextBox ~= nil
    Sim.fireEvent(UIS, "InputBegan", io, processed)
    for name, a in pairs(Sim.boundActions or {}) do
        for _, k in ipairs(a.inputs) do
            if k == key then pcall(a.fn, name, E.UserInputState.Begin, io) end
        end
    end
    return io
end
function input.keyUp(key, io)
    if type(key) == "string" then key = E.KeyCode[key] end
    Sim.keysDown[key.Name] = nil
    io = io or newInput(E.UserInputType.Keyboard, E.UserInputState.End, Sim.mousePos.X, Sim.mousePos.Y, key)
    Sim.rawSet(io, "UserInputState", E.UserInputState.End)
    Sim.fireEvent(UIS, "InputEnded", io, Sim.focusedTextBox ~= nil)
end

-- type into the focused box (or the given one) and press enter
function input.typeText(box, text, enter)
    if box then Sim.methods.TextBox.CaptureFocus(box) end
    local b = Sim.focusedTextBox
    if not b then return false end
    Sim.set(b, "Text", text)
    Sim.methods.TextBox.ReleaseFocus(b, enter ~= false)
    return true
end

-- Roblox resumes deferred threads right after it has processed input, before the next layout pass
for _, name in ipairs({ "touchBegin", "touchMove", "touchEnd", "mouseMove", "mouseDown", "mouseUp", "wheel", "keyDown", "keyUp" }) do
    local f = input[name]
    input[name] = function(...)
        local r = f(...)
        if Sim.idle() then Sim.runDeferred() end
        return r
    end
end

-- synthetic events from VirtualUser / VirtualInputManager
function input.syntheticClick(pos)
    local x, y = pos and pos.X or Sim.mousePos.X, pos and pos.Y or Sim.mousePos.Y
    input.mouseDown(x, y + Sim.guiInset, 1)
    input.mouseUp(x, y + Sim.guiInset, 1)
end
function input.syntheticKey(down, key)
    if typeof(key) ~= "EnumItem" then return end
    if down then input.keyDown(key) else input.keyUp(key) end
end
function input.syntheticMouse(x, y, button, down)
    if down then input.mouseDown(x, y, (button or 0) + 1) else input.mouseUp(x, y, (button or 0) + 1) end
end

return Sim
