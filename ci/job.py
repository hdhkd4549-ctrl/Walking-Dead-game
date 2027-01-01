"""Bed module test."""
import json, sys, shutil
sys.path.insert(0, "ci"); import mc
plan = json.load(open("ci/plan.json"))
n = len(plan["names"])
s = mc.Server(datapacks=["ci/pack"])
def run(c):
    r = s(c); print(">", c, "->", r[:300]); return r
s("tick freeze")
run("reload")
s("function t:setup")
s("tick step 40")
run("function t:place")
for i in range(n):
    for k in (f"#v{i}", f"#r{i}"):
        s(f"scoreboard players set {k} c 0")
s("scoreboard players set #t c 0")
s("tick unfreeze")
s.sprint(2000)
s("tick freeze")
for i in range(n):
    s(f"scoreboard players set #v{i} c 0"); s(f"scoreboard players set #r{i} c 0")
TICKS = 84 * 200
s("tick unfreeze")
s.sprint(TICKS)
s("tick freeze")
def score(k):
    return int(s(f"scoreboard players get {k} c").split(" has ")[1].split()[0])
for i, (name, beds) in enumerate(zip(plan["names"], plan["beds"])):
    v, r = score(f"#v{i}"), score(f"#r{i}")
    # ticks counted by the datapack timer, not wall clock
    print(f"RESULT {name}: {v*72000/TICKS/beds:.0f} items/h per bed, roots {100*r/max(v,1):.0f}%, total {v}")
run("tick query")
out = s("execute as @e[type=item] run data get entity @s Pos")
print("stray item entities:", out.count("has the following"))
print(out[:1500])
s.stop()
print("\n".join(s.errors()[-10:]))
