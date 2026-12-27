--!nocheck
-- Travel tests: flying at 375 studs/s with lag spikes, against the invented server movement check in world.luau.
local SIM = SIM
SIM.travelTests = function(H, reg, set, check, arena, threadErrors)
    local say = SIM.realPrint
    say("\n== travel (anti snap-back)")
    arena(0)
    SIM.rules.mobsAttack = false
    set("Farm/Travel speed (uncalibrated)", 375)
    SIM.rules.moveCheck = true
    SIM.move.pulls = 0
    local m0 = #SIM.errors + 1
    local function fly(to, lagEvery)
        SIM.placePlayer(Vector3.new(0, 50, 0))
        SIM.step()
        SIM.move.good = nil
        SIM.step()
        local pulls0 = SIM.move.pulls
        local target = CFrame.new(to)
        local arrived = false
        H.travelTo(target, function() arrived = true end)
        local t0, frames = SIM.now, 0
        while not arrived and SIM.now - t0 < 60 do
            frames = frames + 1
            if lagEvery and frames % lagEvery == 0 then SIM.step(0.3) else SIM.step() end
        end
        H.clearGoal()
        return arrived, SIM.now - t0, SIM.move.pulls - pulls0
    end
    -- 3000 studs at 375 = 8 s; a lag spike of 0.3 s every 2 s
    local ok1, t1, p1 = fly(Vector3.new(3000, 50, 0), 120)
    say(string.format("  info  3000 studs with lag spikes: arrived %s in %.1f s, %d pull-backs, speed after: %s", tostring(ok1), t1, p1, tostring(H.State.speed)))
    check("arrives through lag spikes", ok1, string.format("%.1f s", t1))
    check("lag spikes cause no pull-back (step capped at 1/30 s)", p1 == 0, p1 .. " pull-backs")
    check("travel speed stays at 375", H.State.speed == 375, tostring(H.State.speed))
    check("no more than 15% slower than lag-free 375 studs/s", t1 < 3000 / 375 * 1.15 + 1, string.format("%.1f s, ideal %.1f s", t1, 3000 / 375))
    -- a server that allows only 300 studs/s: pull-backs happen, the hub must still arrive and keep your slider at 375
    SIM.rules.maxSpeed = 300
    local ok2, t2, p2 = fly(Vector3.new(0, 50, 2500))
    say(string.format("  info  2500 studs vs a 300 st/s server: arrived %s in %.1f s, %d pull-backs, cap %s", tostring(ok2), t2, p2, tostring(H.X.rb.cap)))
    check("arrives even when the server limit is below the slider", ok2, string.format("%.1f s, %d pull-backs", t2, p2))
    check("slider value kept at 375 after pull-backs", H.State.speed == 375, tostring(H.State.speed))
    SIM.rules.maxSpeed = 420
    SIM.run(21)
    check("temporary speed cap ends after 20 s", H.X.rb.cap == nil or os.clock() > H.X.rb.capUntil)
    SIM.rules.moveCheck = false
    H.X.rb.learned = nil -- 9.2i keeps the speed that held for the session: later checks fly at the slider again
    check("travel raised no thread errors", #threadErrors(m0) == 0, threadErrors(m0)[1])
end
