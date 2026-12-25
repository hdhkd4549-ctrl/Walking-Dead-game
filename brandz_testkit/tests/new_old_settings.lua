-- 8.0: settings saved by 7.0 (with the removed Attack method / screen taps controls and an old hit speed name) still load
local HttpService = game:GetService("HttpService")
WORLD.build("plain")
writefile("BFHub_settings.json", HttpService:JSONEncode({ autoload = true, values = {
    ["Farm/Attack method"] = "VirtualUser click",
    ["Farm/Allow screen taps for attacks"] = true,
    ["Farm/Hit speed"] = "Max (3x every frame)",
    ["Farm/Multi-target hits"] = 8,
} }))
MOCK.loadHub()
MOCK.step(5)
check("old settings load without errors", #(MOCK.threadErrors or {}) == 0)
check("old hit speed name still means the same speed", HX.forcedSpeed() == 9, tostring(HX.forcedSpeed()))
check("removed tap controls stay gone and no taps are sent", MOCK.taps == 0, MOCK.taps)
check("other values applied", HState.fastMulti == 8, tostring(HState.fastMulti))
MOCK.report("new_old_settings")
