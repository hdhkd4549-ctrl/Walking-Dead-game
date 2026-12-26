--!nocheck
-- Shared reporting for scenarios.
local Sim = ...
local R = {}
Sim.report = R
local function short(s, n)
    s = tostring(s)
    if #s > n then return string.sub(s, 1, n) .. "..." end
    return s
end
function R.errors(maxN)
    local seen, order = {}, {}
    for _, e in ipairs(Sim.errors) do
        local key = e.msg
        if not seen[key] then
            seen[key] = { e = e, n = 0 }
            order[#order + 1] = key
        end
        seen[key].n += 1
    end
    print(string.format("== %d uncaught errors (%d distinct)", #Sim.errors, #order))
    for i, key in ipairs(order) do
        if i > (maxN or 40) then print("  ...") break end
        local s = seen[key]
        print(string.format("  [%dx t=%.1f %s] %s", s.n, s.e.t, s.e.where, short(s.e.msg, 400)))
        local tb = s.e.trace or ""
        local lines = 0
        for l in string.gmatch(tb, "[^\n]+") do
            if not string.find(l, "sim/core.luau") and lines < 6 then print("      " .. short(l, 200)) lines += 1 end
        end
    end
end
function R.notes(filter)
    local list = {}
    for _, n in pairs(Sim.unimplemented) do
        if not filter or n.kind == filter then list[#list + 1] = n end
    end
    table.sort(list, function(a, b) return a.count > b.count end)
    print(string.format("== %d simulator notes", #list))
    for _, n in ipairs(list) do print(string.format("  %5d  %s: %s", n.count, n.kind, short(n.msg, 160))) end
end
function R.globals()
    local r, w = {}, {}
    for k, n in pairs(Sim.globalReads) do r[#r + 1] = k .. "(" .. n .. ")" end
    for k, n in pairs(Sim.globalWrites) do w[#w + 1] = k .. "(" .. n .. ")" end
    table.sort(r) table.sort(w)
    print("== undefined global reads: " .. (#r > 0 and table.concat(r, ", ") or "none"))
    print("== global writes: " .. (#w > 0 and table.concat(w, ", ") or "none"))
end
function R.output(n)
    print(string.format("== script output (%d lines, last %d)", #Sim.output, n or 30))
    for i = math.max(1, #Sim.output - (n or 30) + 1), #Sim.output do print("  " .. short(Sim.output[i], 300)) end
    print(string.format("== warnings (%d)", #Sim.warnings))
    for i = 1, math.min(#Sim.warnings, 30) do print("  " .. short(Sim.warnings[i], 300)) end
end
-- the hub keeps its log in a TextLabel inside the Console tab and in Log.lines; the test hook exposes Log
function R.hubLog(n, kinds)
    local T = Sim.hub
    if not (T and T.Log) then print("== hub log: not reachable") return end
    local lines = T.Log.lines
    print(string.format("== hub log (%d lines, last %d)", #lines, n or 40))
    for i = math.max(1, #lines - (n or 40) + 1), #lines do
        local l = lines[i]
        if not kinds or string.find(l, kinds) then print("  " .. short(l, 300)) end
    end
end
function R.hubErrors()
    local T = Sim.hub
    if not (T and T.Log) then return 0 end
    local n = 0
    for _, l in ipairs(T.Log.lines) do
        if string.sub(l, 1, 5) == "[err]" then
            n += 1
            print("  HUB ERR: " .. short(l, 400))
        end
    end
    return n
end
return R
