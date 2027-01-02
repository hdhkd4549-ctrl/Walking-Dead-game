"""Load ci/pack, run it, report counters and selected block data."""
import json, sys
sys.path.insert(0, "ci"); import mc
plan = json.load(open("ci/plan.json"))
s = mc.Server(datapacks=["ci/pack"])
def run(c):
    r = s(c); print(">", c, "->", r[:400]); return r
s("tick freeze"); s("function t:setup"); s("tick step 40"); run("function t:place")
s("scoreboard players set #t c 0"); s("scoreboard players set #v c 0")
s("tick unfreeze"); s.sprint(plan["warm"]); s("tick freeze")
s("scoreboard players set #v c 0")
s("tick unfreeze"); s.sprint(plan["ticks"]); s("tick freeze")
v = int(s("scoreboard players get #v c").split(" has ")[1].split()[0])
print(f"RESULT items/h: {v * 72000 / plan['ticks']:.0f} (total {v})")
for c in plan["dump"]:
    r = s(c)
    print("D", c.replace("data get block ", "").replace(" Items", ""), "->", r.split("data: ")[-1][:200])
out = s("execute as @e[type=item] run data get entity @s Pos")
print("stray item entities:", out.count("has the following"))

run("tick query")
s.stop()
print("\n".join(l for l in s.errors()[-10:] if "offline" not in l.lower()))
