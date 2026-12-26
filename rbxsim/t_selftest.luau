--!nocheck
-- Test tab (9.2h): the quick test only reads, the report has every part, the build check reads the published
-- VERSION right (stubbed GitHub copy), the full test hands opts.live to the probes, errors and timeouts are caught.
local SIM = SIM
SIM.extraTests = SIM.extraTests or {}
table.insert(SIM.extraTests, { name = "test tab (self test)", fn = function(H, reg, set, check, arena, threadErrors)
    local say = SIM.realPrint
    local X = H.X
    check("Test tab: runner, build check and bundle exist", type(X.runSelfTest) == "function" and type(X.buildCheck) == "function" and type(X.testBundle) == "function")
    check("version order: 9.2 < 9.2g < 9.2h < 9.3 < 9.10, equal is equal", X.versionCmp("9.2", "9.2g") < 0 and X.versionCmp("9.2g", "9.2h") < 0
        and X.versionCmp("9.2h", "9.3") < 0 and X.versionCmp("9.10", "9.9") > 0 and X.versionCmp("9.2g", "9.2g") == 0)
    local T = X.testState
    local function runUntilDone(budget)
        local t0 = SIM.now
        while (T.running or SIM.now - t0 < 0.2) and SIM.now - t0 < (budget or 200) do SIM.step() end
        return not T.running
    end
    local function logSince(n, pat)
        local out = {}
        for i = n + 1, #SIM.hubLog do if SIM.hubLog[i]:find(pat) then out[#out + 1] = SIM.hubLog[i] end end
        return out
    end

    -- quick test: reads only
    arena(2, 1e6)
    SIM.placePlayer(Vector3.new(0, 20, 0))
    SIM.run(0.5)
    local p0, d0, h0 = SIM.char.HumanoidRootPart.Position, SIM.deaths, SIM.stats.hitCalls
    local log0 = #SIM.hubLog
    SIM.spawnThread(function() X.runSelfTest({ live = false }) end)
    local done = runUntilDone(200)
    local txt = T.text
    say(string.format("  info  quick test: %d report lines, %s", #T.lines, tostring(txt:match("Summary:[^\n]*"))))
    for _, l in ipairs(T.lines) do if l:find("^%[WARN%]") or l:find("^%[FAIL%]") then say("  info    " .. l:sub(1, 160)) end end
    check("quick test finishes", done, T.step)
    check("report header: version, build, executor, features, place, you", txt:find("Brandz Hub " .. H.VERSION, 1, true) ~= nil and txt:find("Build:", 1, true) ~= nil
        and txt:find("Executor:", 1, true) ~= nil and txt:find("Executor features:", 1, true) ~= nil and txt:find("Place:", 1, true) ~= nil and txt:find("You:", 1, true) ~= nil)
    check("report: resolver section", txt:find("== resolver ==", 1, true) ~= nil)
    for _, name in ipairs({ "teleport", "sea", "hitting", "christmas" }) do
        check("report: " .. name .. " section (own probe or generic)", txt:find("== " .. name, 1, true) ~= nil)
    end
    for name in pairs(X.selfTest) do check("report: registered probe " .. name, txt:find("== " .. name, 1, true) ~= nil) end
    check("report: summary line", txt:find("Summary: %d+ pass, %d+ fail, %d+ warn, %d+ info") ~= nil)
    local moved = (SIM.char.HumanoidRootPart.Position - p0).Magnitude
    check("quick test: nothing moved you", moved < 1, string.format("%.2f studs", moved))
    check("quick test: no death", SIM.deaths == d0, (SIM.deaths - d0) .. " deaths")
    check("quick test: no hit calls", SIM.stats.hitCalls == h0, (SIM.stats.hitCalls - h0) .. " hit calls")
    local errs = logSince(log0, "^%[err%]")
    check("quick test: no [err] lines in the hub log", #errs == 0, errs[1])
    check("report lines go to the Console as [test]", #logSince(log0, "^%[test%]") >= #T.lines - 1, #logSince(log0, "^%[test%]") .. " of " .. #T.lines)
    local bundle = X.testBundle()
    local consPart = bundle:match("%-%-%-%- Console, last %d+ lines %-%-%-%-\n(.*)$") or ""
    check("bundle: report, then the Console without the report's own lines", bundle:find(txt, 1, true) == 1 and bundle:find("---- Console, last", 1, true) ~= nil
        and not consPart:find("%[test%]"), string.format("%d chars", #bundle))

    -- build check against a stubbed published copy
    local realGet = SIM.methods.HttpGet
    local asked = {}
    local published
    SIM.methods.HttpGet = function(_, url)
        asked[#asked + 1] = tostring(url)
        if published == nil then error("offline") end
        return "-- stub\nlocal VERSION = \"" .. published .. "\"\nreturn\n"
    end
    local logB = #SIM.hubLog
    local results = {}
    for _, v in ipairs({ "9.1", H.VERSION, "9.9", "9.9" }) do
        published = v
        local st = X.buildCheck(true)
        results[#results + 1] = st
    end
    published = nil
    local stOff = X.buildCheck(true)
    SIM.methods.HttpGet = realGet
    say("  info  build check answers: " .. table.concat(results, ", ") .. ", offline " .. tostring(stOff))
    check("build check: older published copy -> newer here", results[1] == "newer")
    check("build check: same copy -> same", results[2] == "same")
    check("build check: newer published copy -> older here, one notify with the loadstring", results[3] == "older" and results[4] == "older"
        and #logSince(logB, "Old build") == 1 and (logSince(logB, "Old build")[1] or ""):find("?v=", 1, true) ~= nil, logSince(logB, "Old build")[1])
    check("build check: asks with a cache-busting query", asked[1] ~= nil and asked[1]:find(X.testCfg.RawUrl .. "?v=", 1, true) == 1, asked[1])
    check("build check: offline -> unknown, no error", stOff == "unknown" and #logSince(logB, "^%[err%]") == 0)
    X.build.told = false

    -- full test: two taps, probes get opts.live; errors and timeouts are caught
    local realProbes, realTimeout = X.selfTest, X.testCfg.ProbeTimeout
    local got, again
    X.selfTest = {
        zz_again = function() again = X.runSelfTest({ live = false }) end,
        zz_stub = function(report, opts)
            got = opts
            report("pass", "stub probe ran")
            report:info("method style works")
            report.warn("dot style works")
        end,
        zz_err = function() error("boom") end,
        zz_slow = function() task.wait(100) end,
    }
    X.testCfg.ProbeTimeout = 2
    local first = X.testTapFull()
    SIM.run(0.2)
    local startedEarly = T.running
    SIM.run(1)
    local second = X.testTapFull()
    SIM.run(0.2)
    local started = T.running
    local doneF = runUntilDone(200)
    X.selfTest, X.testCfg.ProbeTimeout = realProbes, realTimeout
    local ftxt = T.text
    check("full test: the first tap only arms it", first == false and not startedEarly)
    check("full test: the second tap within 5 s starts it", second == true and started and doneF)
    check("full test: probes get opts.live = true, opts.buy = false", got ~= nil and got.live == true and got.buy == false, got and (tostring(got.live) .. "/" .. tostring(got.buy)) or "probe not called")
    check("full test: report(kind, text), report:info(), report.warn() all land", ftxt:find("[PASS] stub probe ran", 1, true) ~= nil
        and ftxt:find("[INFO] method style works", 1, true) ~= nil and ftxt:find("[WARN] dot style works", 1, true) ~= nil)
    check("full test: a probe error becomes a fail line", ftxt:find("[FAIL] zz_err: error:", 1, true) ~= nil and ftxt:find("boom", 1, true) ~= nil)
    check("full test: a probe without an answer is stopped at the limit", ftxt:find("[FAIL] zz_slow: no answer within 2 s", 1, true) ~= nil)
    check("full test: a second run while one runs is refused", again == false, tostring(again))
end })
