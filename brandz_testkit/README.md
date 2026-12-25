# Brandz Hub test kit

A fake Roblox and a fake Blox Fruits server that run the whole hub on a PC (Linux), so changes can be compared with the old version before release.
A passed test here is **not** proof that something works in the real game: the server rules in `world.lua` are guesses (see the top of that file).

## Setup

1. Get Luau: download `luau-ubuntu.zip` from https://github.com/luau-lang/luau/releases/latest and put `luau` and `luau-compile` in `bin/`.
2. Python 3 is the only other need.

## Use

```
./all.sh ../BrandzHub7.lua > new.txt        # every test, farm/quest/gift scenarios with seeds 1-3 (about 15 minutes)
./all.sh ../BrandzHub6.lua > old.txt
python3 compare.py old.txt new.txt          # judged metrics (5% rule), FAIL/OPEN lines, worse metrics
python3 run.py ../BrandzHub7.lua tests/sc_farm.lua --pre "SC='only_m1' SEED=1 VERBOSE=true"   # one test, with the hub log
bin/luau-compile --null -O2 ../BrandzHub7.lua   # compile check (also -O0, -O1)
```

`KEEP=1` keeps the patched temp file; `PROFILE=true` (pre) counts objects the hub walks per hub line (`tests/perf.lua`).

## Files

- `mock.lua`: the fake Roblox (Instances, services, signals, task scheduler, executor functions). It also counts fake taps, waits inside the farm tick, and objects walked.
- `world.lua`: the fake server (mobs, quests, hit rules, pulls, gifts). Switches are `WORLD.cfg` fields set by each test.
- `run.py`: loads the hub into the mock (a few test hooks are inserted into a temp copy, never into the hub file).
- `tests/sc_*.lua`: scenarios with metrics. `bug_*.lua`: the bugs from the handoff (FIXED / OPEN lines). `check_*.lua` and `new_*.lua`: PASS / FAIL checks.
- `BASELINE_6.0.txt`: 6.0 results from before the 7.0 work.
