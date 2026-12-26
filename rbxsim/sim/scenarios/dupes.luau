-- lists controls whose tab/name key is used twice (settings and search would mix them up)
local Sim, phase = ...
if phase == "setup" then return end
Sim.loadModule("report.luau", Sim)
local src = __host.readfile(Sim.options.hub or "../BrandzHub9.lua")
local patched = string.gsub(src, "\nGENV%.BFHub = {", "\nGENV.__BZ_TEST = { win = win }\nGENV.BFHub = {", 1)
Sim.execute(patched, "@BrandzHub9.lua")
Sim.run(4)
local W = Sim.genv.__BZ_TEST.win
local seen, n = {}, 0
for _, e in ipairs(W.Registry) do
    if seen[e.key] then print("duplicate registry key: " .. e.key .. " (" .. seen[e.key] .. " and " .. e.kind .. ")") n += 1 end
    seen[e.key] = e.kind
end
local idx = {}
for _, e in ipairs(W.U.index) do
    local k = e.tab.name .. "/" .. e.kind .. "/" .. e.name
    if idx[k] then print("duplicate control: " .. k) n += 1 end
    idx[k] = true
end
print("registry " .. #W.Registry .. ", index " .. #W.U.index .. ", duplicates " .. n)
Sim.report.errors(10)
