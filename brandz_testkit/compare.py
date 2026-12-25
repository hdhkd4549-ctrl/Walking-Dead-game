"""Compare two all.sh result files: python3 compare.py old.txt new.txt
Prints metrics side by side, flags kills/quests/opened that got more than 5% worse, and lists FAIL/OPEN lines."""
import re, sys

def load(path):
    metrics, status = {}, {}
    for line in open(path, encoding="utf-8"):
        line = line.rstrip("\n")
        if " | " not in line:
            continue
        test, rest = line.split(" | ", 1)
        base = re.sub(r"#\d+$", "", test)
        m = re.match(r"(?:\d+x )?METRIC (\S+) = (.*)", rest)
        if m:
            key, v = (base, m.group(1)), m.group(2).strip()
            # several seeds of one scenario: numbers are added up ("x/35" too), the rest is kept as text
            old = metrics.get(key)
            nv = re.match(r"^(-?[0-9.]+)(/[0-9]+)?$", v)
            if old is not None and nv and re.match(r"^-?[0-9.]+", old):
                a = float(re.match(r"-?[0-9.]+", old).group(0)) + float(nv.group(1))
                tail = ""
                if nv.group(2):
                    prev = re.search(r"/([0-9]+)$", old)
                    tail = "/" + str(int(prev.group(1)) + int(nv.group(2)[1:])) if prev else nv.group(2)
                metrics[key] = ("%g" % a) + tail
            elif old is not None and v == "not done" or (old == "not done"):
                metrics[key] = "not done"
            else:
                metrics[key] = v
            continue
        m = re.match(r"(?:\d+x )?(PASS|FAIL|FIXED|OPEN|TEST CRASH|\[thread error\])\s*(.*?)(?:\s\s\(.*)?$", rest)
        if m:
            status[(test, m.group(2).strip())] = m.group(1)
    return metrics, status

def num(v):
    m = re.match(r"-?[0-9.]+", v or "")
    return float(m.group(0)) if m else None

old_m, old_s = load(sys.argv[1])
new_m, new_s = load(sys.argv[2])
worse = []
print(f"{'test':28} {'metric':22} {'old':>12} {'new':>12}")
for key in sorted(set(old_m) | set(new_m)):
    o, n = old_m.get(key, "-"), new_m.get(key, "-")
    flag = ""
    a, b = num(o), num(n)
    lower_is_better = key[1] in ("deaths", "done_after_s", "commf_calls", "popups", "farm_tick_waits", "objects_per_s_farming", "objects_per_s_gifts", "inside_box_pct")
    judged = key[1] in ("kills", "quests_done", "level", "opened", "killed", "dmg_per_s", "dmg_per_s_fighting", "deaths", "done_after_s", "oneclick_quests", "popups", "farm_tick_waits", "objects_per_s_farming", "objects_per_s_gifts", "inside_box_pct", "closest_surface")
    if judged and a is not None and b is not None and a > 0:
        if (not lower_is_better and b < a * 0.95) or (lower_is_better and b > a * 1.05 + 1):
            flag = "  <-- worse"
            worse.append(key)
    if o == "not done" and n != "not done":
        flag = "  (now done)"
    if n == "not done" and o != "not done":
        flag = "  <-- worse"
        worse.append(key)
    print(f"{key[0]:28} {key[1]:22} {o:>12} {n:>12}{flag}")
print()
bad = sorted(k for k, v in new_s.items() if v in ("FAIL", "OPEN", "TEST CRASH", "[thread error]"))
print("not passing in new:", len(bad))
for k in bad:
    print("  ", new_s[k], k[0], "|", k[1], "(old: " + old_s.get(k, "-") + ")")
print("worse metrics:", len(worse))
for k in worse:
    print("  ", k[0], k[1])
