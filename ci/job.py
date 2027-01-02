"""Place the farm, switch it on, measure chest intake over a long sprint."""
import json, sys, re, time
sys.path.insert(0, "ci"); import mc
plan = json.load(open("ci/plan.json"))
s = mc.Server(datapacks=["ci/pack"])
def run(c):
    r = s(c); print(">", c, "->", r[:300]); return r
s("tick freeze"); s("function t:setup"); s("tick step 60"); time.sleep(5); run("function t:place")
x, y, z = plan["lever"]
run(f"setblock {x} {y} {z} minecraft:lever[face=wall,facing=west,powered=true]")
def score(k):
    return int(s(f"scoreboard players get {k} c").split(" has ")[1].split()[0])
def stored():
    total = []
    for c in plan["chests"]:
        m = re.search(r"Count: (\d+)", s("execute if items block %d %d %d container.* *" % tuple(c)))
        total.append(int(m.group(1)) if m else 0)
    return sum(total)
def bone():
    n = 0
    for c in plan["crafters"]:
        out = s("data get block %d %d %d Items" % tuple(c))
        n += sum(int(v) for v in re.findall(r"count: (\d+)", out))
    return n
def sprint(t):
    s("tick unfreeze"); s.sprint(t); s("tick freeze")
s("scoreboard players set #o c 0")
sprint(plan["warm"])
before, b0 = stored(), s("scoreboard players get #o c")
s("scoreboard players set #o c 0")
sprint(plan["ticks"])
after = stored()
print(f"RESULT stored items/h: {(after - before) * 72000 / plan['ticks']:.0f} (from {before} to {after})")
print("RESULT overflow burned during measurement:", score("#o"), "| during warm-up:", b0)
print("RESULT bone blocks held by crafters now:", bone())
def items_at(p):
    return sum(int(v) for v in re.findall(r"count: (\d+)", s("data get block %d %d %d Items" % tuple(p))))
def count(p):
    m = re.search(r"Count: (\d+)", s("execute if items block %d %d %d container.* *" % tuple(p)))
    return int(m.group(1)) if m else 0
for n, ch, crafter, tap, drops in plan["diag"]:
    print(f"RESULT col {n}: chests {sum(count(c) for c in ch)} crafter {items_at(crafter)} tap {items_at(tap)} droppers {[items_at(d) for d in drops]}")
print("RESULT input/end chests:", [(p, count(p)) for p in plan["input"]])
run("tick query")
out = s("execute as @e[type=item] run data get entity @s Item.id")
print("RESULT item entities right now (in transit):", out.count("has the following"))
s.stop()
print("\n".join(l for l in s.errors()[-12:] if "offline" not in l.lower()))
