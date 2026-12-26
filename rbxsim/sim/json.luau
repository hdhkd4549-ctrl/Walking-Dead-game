--!nocheck
-- JSON codec with HttpService semantics (errors for mixed/sparse tables and unsupported values).
local Sim = ...
local fmt = string.format
local J = {}

local escapes = { ['"'] = '\\"', ["\\"] = "\\\\", ["\b"] = "\\b", ["\f"] = "\\f", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
local function encStr(s)
    return '"' .. string.gsub(s, '[%c"\\]', function(c)
        return escapes[c] or fmt("\\u%04x", string.byte(c))
    end) .. '"'
end

local function isArray(t)
    local n = 0
    for k in pairs(t) do
        if type(k) ~= "number" or k < 1 or k % 1 ~= 0 then return false, n end
        n += 1
    end
    for i = 1, n do
        if t[i] == nil then return nil, n end -- sparse
    end
    return true, n
end

local function encode(v, depth, seen)
    depth = depth or 0
    if depth > 200 then error("Can't convert to JSON: nesting too deep", 0) end
    local t = Sim.typeof(v)
    if v == nil then return "null" end
    if t == "boolean" then return v and "true" or "false" end
    if t == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return "null" end
        if v % 1 == 0 and math.abs(v) < 1e15 then return fmt("%d", v) end
        return fmt("%.14g", v)
    end
    if t == "string" then return encStr(v) end
    if t == "table" then
        if seen[v] then error("Can't convert to JSON: cyclic table", 0) end
        seen[v] = true
        local arr, n = isArray(v)
        local out
        if arr == nil then
            error("Can't convert to JSON", 0)
        end
        if arr and n > 0 then
            local parts = table.create(n)
            for i = 1, n do parts[i] = encode(v[i], depth + 1, seen) end
            out = "[" .. table.concat(parts, ",") .. "]"
        elseif next(v) == nil then
            out = "[]"
        else
            local keys = {}
            for k in pairs(v) do
                if type(k) ~= "string" then
                    if type(k) == "number" then
                        error("Can't convert to JSON", 0) -- mixed keys
                    end
                    error("Can't convert to JSON: invalid key type " .. Sim.typeof(k), 0)
                end
                keys[#keys + 1] = k
            end
            table.sort(keys)
            local parts = {}
            for _, k in ipairs(keys) do
                parts[#parts + 1] = encStr(k) .. ":" .. encode(v[k], depth + 1, seen)
            end
            out = "{" .. table.concat(parts, ",") .. "}"
        end
        seen[v] = nil
        return out
    end
    -- Roblox encodes unsupported values as null
    Sim.note("json", "JSONEncode of a " .. t .. " value became null")
    return "null"
end

function J.encode(v)
    return encode(v, 0, {})
end

local function decodeError(msg, pos)
    error(fmt("Can't parse JSON (%s at %d)", msg, pos), 0)
end

function J.decode(s)
    if type(s) ~= "string" then error("Can't parse JSON", 0) end
    local pos = 1
    local len = #s
    local function ws()
        local _, e = string.find(s, "^[ \t\r\n]*", pos)
        pos = e + 1
    end
    local value
    local function str()
        pos += 1
        local buf = {}
        while true do
            local c = string.sub(s, pos, pos)
            if c == "" then decodeError("unterminated string", pos) end
            if c == '"' then pos += 1 break end
            if c == "\\" then
                local e = string.sub(s, pos + 1, pos + 1)
                local map = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }
                if map[e] then
                    buf[#buf + 1] = map[e]
                    pos += 2
                elseif e == "u" then
                    local hex = string.sub(s, pos + 2, pos + 5)
                    local cp = tonumber(hex, 16)
                    if not cp then decodeError("bad unicode escape", pos) end
                    buf[#buf + 1] = utf8.char(cp)
                    pos += 6
                else
                    decodeError("bad escape", pos)
                end
            else
                buf[#buf + 1] = c
                pos += 1
            end
        end
        return table.concat(buf)
    end
    function value()
        ws()
        local c = string.sub(s, pos, pos)
        if c == "{" then
            pos += 1
            local obj = {}
            ws()
            if string.sub(s, pos, pos) == "}" then pos += 1 return obj end
            while true do
                ws()
                if string.sub(s, pos, pos) ~= '"' then decodeError("expected key", pos) end
                local k = str()
                ws()
                if string.sub(s, pos, pos) ~= ":" then decodeError("expected ':'", pos) end
                pos += 1
                obj[k] = value()
                ws()
                local d = string.sub(s, pos, pos)
                pos += 1
                if d == "}" then return obj end
                if d ~= "," then decodeError("expected ',' or '}'", pos) end
            end
        elseif c == "[" then
            pos += 1
            local arr = {}
            ws()
            if string.sub(s, pos, pos) == "]" then pos += 1 return arr end
            local i = 0
            while true do
                i += 1
                arr[i] = value()
                ws()
                local d = string.sub(s, pos, pos)
                pos += 1
                if d == "]" then return arr end
                if d ~= "," then decodeError("expected ',' or ']'", pos) end
            end
        elseif c == '"' then
            return str()
        elseif string.sub(s, pos, pos + 3) == "true" then pos += 4 return true
        elseif string.sub(s, pos, pos + 4) == "false" then pos += 5 return false
        elseif string.sub(s, pos, pos + 3) == "null" then pos += 4 return nil
        else
            local numStr = string.match(s, "^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
            if not numStr or numStr == "" then decodeError("unexpected character", pos) end
            pos += #numStr
            return tonumber(numStr)
        end
    end
    local v = value()
    ws()
    if pos <= len then decodeError("trailing characters", pos) end
    return v
end

Sim.json = J
return J
