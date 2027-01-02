"""Stream only: crafter taps replaced by brick, so every emitted bone block must reach the end chest."""
import sys, re, json, collections
sys.path.insert(0, "ci")
from mc import Server

plan = json.load(open("ci/plan.json"))
s = Server(datapacks=["ci/pack"])
s("function t:setup"); s("function t:place")
for x, y, z in [(-3, 14, 3), (16, 8, 3), (31, 0, 17), (12, -6, 17)]:
    s(f"setblock {x} {y} {z} minecraft:polished_blackstone_bricks")
s("tick freeze"); s.sprint(5000)
print("RESULT end chest:", s("data get block 11 -6 15 Items")[-200:])
print("RESULT end hopper:", s("data get block 12 -6 15 Items")[-150:])
out = s("execute as @e[type=item] run data get entity @s Pos")
pos = re.findall(r"\[(-?[\d.]+)d, (-?[\d.]+)d, (-?[\d.]+)d\]", out)
c = collections.Counter(tuple(int(float(v) // 1) for v in p) for p in pos)
print("RESULT items lying:", len(pos), c.most_common(12))
s.stop()
