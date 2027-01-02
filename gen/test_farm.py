"""Full farm test: lever on, count what lands in the chests and what overflows."""
import sys, json
sys.path.insert(0, "gen")
from lib import *
from pack import Pack
from farm import farm, COLS, YB, F

w = World()
farm(w, input_blocks=27, fill=False)
w.connect_dust(); w.check_water()
p = Pack("ci/pack")
lo = p.structure("t", "farm", w)
(x0, y0, z0), (x1, y1, z1) = w.bounds()
assert y0 >= -60, y0
p.fn("t", "setup", [f"forceload add {x0-4} {z0-4} {x1+4} {z1+4}", "scoreboard objectives add c dummy",
                    "gamerule random_tick_speed 0"])
p.fn("t", "place", [f"place template t:farm {lo[0]} {lo[1]} {lo[2]}"])
tick, signs = [], []
for name, (x, top, z, k) in COLS.items():
    sx, sy, sz = w.at((x, top, z), k).pos(-2, YB - top, 5)
    tick.append(f"execute as @e[type=item,x={sx},y={sy-1},z={sz},dx=0,dy=0,dz=0] run function t:over")
p.fn("t", "tick", tick, tag="tick")
p.fn("t", "over", ["execute store result score @s c run data get entity @s Item.count",
                   "scoreboard players operation #o c += @s c", "kill @s"])
w.validate(sys.argv[1])
chests = [pos for pos, s in w.b.items() if s.startswith("chest") and YB - 7 <= pos[1] < YB]
lever = next(pos for pos, s in w.b.items() if s.startswith("lever"))
crafters = [pos for pos, s in w.b.items() if s.startswith("crafter")]
json.dump({"warm": 12000, "ticks": 36000, "chests": chests, "lever": lever, "crafters": crafters,
           "diag": [[n, [list(p) for p in chests if abs(p[0]-w.at((x,t_,z),k).pos(2,0,5)[0])<=4 and abs(p[2]-w.at((x,t_,z),k).pos(2,0,5)[2])<=1],
             list(w.at((x,t_,z),k).pos(-3,-1,3)), list(w.at((x,t_,z),k).pos(-3,0,3)),
             [list(w.at((x,t_-6*i,z),k).pos(2,-2,2)) for i in range(7)]] for n,(x,t_,z,k) in COLS.items()],
           "input": [list(p) for p,s_ in w.b.items() if s_.startswith("chest") and p[1]>0],
           "size": [x1 - x0 + 1, y1 - y0 + 1, z1 - z0 + 1]}, open("ci/plan.json", "w"))
print("blocks", len(w.b), w.bounds(), "hoppers", sum(1 for s in w.b.values() if s.startswith("hopper")))
