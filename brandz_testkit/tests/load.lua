WORLD.build("plain")
MOCK.loadHub()
MOCK.step(5)
check("hub loaded", HX ~= nil and HWin ~= nil)
print("registry", #HWin.Registry)
local n = 0 for _ in pairs(HBtn) do n = n + 1 end
print("buttons", n)
MOCK.dumpLog(30)
MOCK.report("load")
local keys = {}
for k, v in pairs(MOCK.unknownProps) do keys[#keys+1] = k .. "=" .. v end
table.sort(keys)
print("unknown props: " .. table.concat(keys, " "))
