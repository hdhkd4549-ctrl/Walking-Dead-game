-- Quest scenarios: QS = fresh | tease | wrong | boss | limit
local qs = QS or "fresh"
local cfg = WORLD.cfg
local kind = ({ fresh = "quests", tease = "real", wrong = "real", boss = "quests_boss", limit = "real" })[qs] or "real"
if qs == "limit" then cfg.callLimit = 3 end
if qs == "tease" then cfg.questHold = 1.2 end
WORLD.build(kind)
if qs == "wrong" then
    -- a quest from an earlier session is still open, for the wrong mob
    WORLD.active = { def = WORLD.findQuest("SnowQuest", 1), progress = 0 }
    WORLD.showQuest()
end
MOCK.loadHub()
MOCK.step(4)
local toasts = {}
do
    local orig = HWin.Notify
    HWin.Notify = function(title, text, kind) toasts[#toasts + 1] = title .. ": " .. text return orig(title, text, kind) end
end
MOCK.set("Farm/Auto farm by level", true)
local T = DURATION or 300
MOCK.step(T)
metric("quests_done", WORLD.questsDone)
metric("level", WORLD.data.Level.Value)
metric("kills", WORLD.kills)
metric("commf_calls", WORLD.calls.commf)
metric("deaths", WORLD.deaths)
print("quest: " .. tostring(HQuestDB.last) .. " | asked " .. HQuestDB.asked .. " accepted " .. HQuestDB.accepted)
if VERBOSE then MOCK.dumpLog(40) end
metric("popups", #toasts)
if VERBOSE then for _, t in ipairs(toasts) do print("  toast: " .. t) end end
MOCK.report("sc_quests " .. qs)
