#!/usr/bin/env python3
"""Bundle rbxsim + a hub file and run it in the Luau CLI.
usage: python3 rbxsim/run.py BrandzHub10.lua [--luau PATH] [--keep]
Needs the luau binary (https://github.com/luau-lang/luau/releases). Exit code 1 when a test fails."""
import os, subprocess, sys, tempfile

here = os.path.dirname(os.path.abspath(__file__))
args = sys.argv[1:]
luau = os.environ.get("LUAU", "luau")
if "--luau" in args:
    i = args.index("--luau"); luau = args[i + 1]; del args[i:i + 2]
keep = "--keep" in args
args = [a for a in args if a != "--keep"]
hub_path = args[0] if args else os.path.join(here, "..", "BrandzHub10.lua")
hub = open(hub_path, encoding="utf-8").read()

# test access: the hub's own locals, published once its last top-level line ran
hook = "GENV.BFHub = { Unload = unload, Version = VERSION }"
if hub.count(hook) != 1:
    sys.exit("hook line not found once in " + hub_path)
hub = hub.replace(hook, hook + "\nSIM.hubPending = { X = X, State = State, Log = Log, Farm = Farm, Config = Config, UI = UI, win = win, unload = unload, VERSION = VERSION, travelTo = travelTo, clearGoal = clearGoal, setGoal = setGoal, Sea = Sea, Cap = Cap }")
hub = hub.rstrip() + "\nSIM.hub = SIM.hubPending\n"

parts = []
for name in ("runtime.luau", "world.luau"):
    parts.append("do\n" + open(os.path.join(here, name), encoding="utf-8").read() + "\nend\n")
parts.append("SIM.HUB = function(...)\n" + hub + "\nend\n")
extra = sorted(n for n in os.listdir(here) if n.startswith("t_") and n.endswith(".luau"))
for name in ["christmas.luau", "travel.luau", "features.luau"] + extra + ["tests.luau"]:
    path = os.path.join(here, name)
    if os.path.exists(path):
        parts.append("do\n" + open(path, encoding="utf-8").read() + "\nend\n")
parts.append("if SIM.exitCode and SIM.exitCode ~= 0 then error('tests failed', 0) end\n")

fd, out = tempfile.mkstemp(suffix=".luau", prefix="rbxsim_")
with os.fdopen(fd, "w", encoding="utf-8") as f:
    f.write("\n".join(parts))
try:
    r = subprocess.run([luau, out])
finally:
    if keep:
        print("bundle kept at", out)
    else:
        os.remove(out)
sys.exit(r.returncode)
