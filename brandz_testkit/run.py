#!/usr/bin/env python3
"""Runs one test against a hub file inside the fake Roblox.

usage: run.py HUB.lua TEST.lua [world] [--pre "LUA"] [--timeout S]
Environment PRE="..." is prepended too (Lua globals for the world, e.g. PRE="SREACH=12 PULL='ignored'").
The hub is loaded unchanged except for small test hooks (anchors below). If an anchor is missing,
the hub changed there: update ANCHORS.
"""
import os, subprocess, sys, tempfile, pathlib, re

KIT = pathlib.Path(__file__).resolve().parent
LUAU = os.environ.get("LUAU", str(KIT / "bin" / "luau"))

# (text that must occur exactly once, text inserted right after it)
ANCHORS = [
    ("local X = {}  -- v1.3 extras", None),  # marker only, hooks are inserted after the line
    ("local Log = { lines = {}, dirty = false }\n", "HLog = Log\n"),
    ("local Loops = {}\n", "HLoops = Loops HState = State\n"),
    ("\nlocal function mobAvailable(mob, count)\n", None),  # HQuestDB goes right before it (QuestDB is defined just above)
    ("local function enemyOk(m)\n", None),
    ("local win = buildUI()\n", "HWin = win\n"),
    ("        function page.Button(name, callback)\n", "            HBtn[tabName .. \"/\" .. name] = callback\n"),
    ("        function page.BigButton(name, sub, callback)\n", "            HBtn[tabName .. \"/\" .. name] = callback\n"),
]


def patch(src: str) -> str:
    # X and Farm hooks go on their own lines
    def once(text):
        n = src.count(text)
        if n != 1:
            sys.exit(f"anchor not found exactly once ({n}x): {text.strip()[:70]}")
    for text, insert in ANCHORS:
        once(text)
    i = src.index("local X = {}  -- v1.3 extras")
    j = src.index("\n", i) + 1
    src = src[:j] + "HX = X\n" + src[j:]
    i = src.index("local function enemyOk(m)\n")
    src = src[:i] + "HFarm = Farm\n" + src[i:]
    i = src.index("\nlocal function mobAvailable(mob, count)\n") + 1
    src = src[:i] + "HQuestDB = QuestDB\n" + src[i:]
    for text, insert in ANCHORS:
        if insert is None or text.startswith("local X"):
            continue
        i = src.index(text) + len(text)
        src = src[:i] + insert + src[i:]
    return src


def long_string(s: str) -> str:
    n = 1
    while ("]" + "=" * n + "]") in s:
        n += 1
    eq = "=" * n
    return "[" + eq + "[\n" + s + "]" + eq + "]"


HARNESS = r'''
HBtn = HBtn or {}
function MOCK.loadHub(src)
    src = src or HUB_SRC
    local fn, err = loadstring(src, "=hub")
    if not fn then error("hub does not compile: " .. tostring(err)) end
    setfenv(fn, getfenv(1))
    local co = coroutine.create(fn)
    MOCK.resume(co)
    MOCK.runDeferred()
    MOCK.hubThread = co
    return co
end
function MOCK.reg(key)
    for _, e in ipairs(HWin.Registry) do if e.key == key then return e.obj end end
    error("control not found: " .. key)
end
function MOCK.set(key, v) MOCK.reg(key).Set(v) end
function MOCK.press(key)
    local fn = HBtn[key]
    if not fn then error("button not found: " .. key) end
    local co = coroutine.create(fn)
    MOCK.resume(co)
end
function MOCK.logHas(pat)
    for _, l in ipairs(HLog.lines) do if string.find(l, pat, 1, true) then return l end end
    return nil
end
function MOCK.dumpLog(n)
    local lines = HLog.lines
    for i = math.max(1, #lines - (n or 25)), #lines do print("   log: " .. lines[i]) end
end
function check(name, ok, detail)
    print((ok and "PASS " or "FAIL ") .. name .. (detail and ("  (" .. tostring(detail) .. ")") or ""))
    return ok
end
function bug(name, fixed, detail)
    print((fixed and "FIXED " or "OPEN ") .. name .. (detail and ("  (" .. tostring(detail) .. ")") or ""))
    return fixed
end
function metric(name, value)
    print(string.format("METRIC %s = %s", name, tostring(value)))
end
'''


def main():
    args = sys.argv[1:]
    pre = os.environ.get("PRE", "")
    timeout = 600
    rest = []
    k = 0
    while k < len(args):
        if args[k] == "--pre":
            pre += "\n" + args[k + 1]
            k += 2
        elif args[k] == "--timeout":
            timeout = int(args[k + 1])
            k += 2
        else:
            rest.append(args[k])
            k += 1
    if len(rest) < 2:
        sys.exit(__doc__)
    hub, test = rest[0], rest[1]
    world = rest[2] if len(rest) > 2 else None
    src = patch(pathlib.Path(hub).read_text())
    parts = [
        "--!nocheck",
        pre,
        f"WORLD_KIND = {world!r}" if world else "WORLD_KIND = nil",
        (KIT / "mock.lua").read_text(),
        (KIT / "world.lua").read_text(),
        "HUB_SRC = " + long_string(src),
        HARNESS,
        "local __test = function()\n" + pathlib.Path(test).read_text() + "\nend\n"
        "local __co = coroutine.create(__test)\n"
        "local __ok, __err = coroutine.resume(__co)\n"
        "if not __ok then print('TEST CRASH: ' .. debug.traceback(__co, tostring(__err))) end\n"
        "if coroutine.status(__co) ~= 'dead' then print('TEST CRASH: the test itself yielded') end\n",
    ]
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
        f.write("\n".join(parts))
        path = f.name
    try:
        r = subprocess.run([LUAU, path], capture_output=True, text=True, timeout=timeout)
        sys.stdout.write(r.stdout)
        if r.returncode != 0 or r.stderr:
            sys.stdout.write(r.stderr)
            sys.exit(r.returncode or 1)
    except subprocess.TimeoutExpired:
        print(f"TEST CRASH: timeout after {timeout}s")
        sys.exit(2)
    finally:
        if os.environ.get("KEEP"):
            print("kept " + path)
        else:
            os.unlink(path)


if __name__ == "__main__":
    main()
