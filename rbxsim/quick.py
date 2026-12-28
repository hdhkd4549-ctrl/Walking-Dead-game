#!/usr/bin/env python3
"""Quick rbxsim run: the hub, the sim and only the named t_*.luau files (run.py runs everything, about 30 min).
usage: python3 rbxsim/quick.py t_sea3.luau t_xmas3.luau [--luau PATH] [--hub PATH]
The harness is tests.luau's loading part, the SIM.extraTests loop and the summary. Exit code 1 when a test fails.
Needs the luau binary (https://github.com/luau-lang/luau/releases, luau-ubuntu.zip); LUAU=path works too."""
import os, subprocess, sys, tempfile

here = os.path.dirname(os.path.abspath(__file__))
args = sys.argv[1:]
luau = os.environ.get("LUAU", "luau")
if "--luau" in args:
    i = args.index("--luau"); luau = args[i + 1]; del args[i:i + 2]
hub_path = os.path.join(here, "..", "BrandzHub10.lua")
if "--hub" in args:
    i = args.index("--hub"); hub_path = args[i + 1]; del args[i:i + 2]
files = args
if not files:
    sys.exit(__doc__)
hub = open(hub_path, encoding="utf-8").read()
hook = "GENV.BFHub = { Unload = unload, Version = VERSION }"
if hub.count(hook) != 1:
    sys.exit("hook line not found once in " + hub_path)
hub = hub.replace(hook, hook + "\nSIM.hubPending = { X = X, State = State, Log = Log, Farm = Farm, Config = Config, UI = UI, win = win, unload = unload, VERSION = VERSION, travelTo = travelTo, clearGoal = clearGoal, setGoal = setGoal, Sea = Sea, Cap = Cap }")
hub = hub.rstrip() + "\nSIM.hub = SIM.hubPending\n"
parts = []
for name in ("runtime.luau", "world.luau"):
    parts.append("do\n" + open(os.path.join(here, name), encoding="utf-8").read() + "\nend\n")
parts.append("SIM.HUB = function(...)\n" + hub + "\nend\n")
if "t_hit9n_lib.luau" not in files and any("SIM.hit9n" in open(os.path.join(here, n), encoding="utf-8").read() for n in files):
    files = ["t_hit9n_lib.luau"] + files  # the fake server that t_hitting9n and t_oneclick9n share
for name in ["christmas.luau", "travel.luau", "features.luau"] + files:
    parts.append("do\n" + open(os.path.join(here, name), encoding="utf-8").read() + "\nend\n")
t = open(os.path.join(here, "tests.luau"), encoding="utf-8").read().split("\n")
def find(prefix):
    for i, l in enumerate(t):
        if l.startswith(prefix):
            return i
    sys.exit("tests.luau changed: line not found: " + prefix)
a = find("-- ============================================================================ hit storm")
b = find("for _, t in ipairs(SIM.extraTests")
c = find("-- God mode = hit storm")
s = find("-- ============================================================================ summary")
parts.append("do\n" + "\n".join(t[:a] + t[b:c] + t[s:]) + "\nend\n")
parts.append("if SIM.exitCode and SIM.exitCode ~= 0 then error('tests failed', 0) end\n")
fd, out = tempfile.mkstemp(suffix=".luau", prefix="rbxsim_quick_")
with os.fdopen(fd, "w", encoding="utf-8") as f:
    f.write("\n".join(parts))
try:
    r = subprocess.run([luau, out])
finally:
    os.remove(out)
sys.exit(r.returncode)
