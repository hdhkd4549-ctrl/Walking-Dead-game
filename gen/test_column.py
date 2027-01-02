"""Module test: one column of 7 beds fed only by its crafter and bone stream."""
import sys, json
sys.path.insert(0, "gen")
from lib import *
from pack import Pack
from column import column

F, TOP = 7, -14
m = TOP - (F - 1) * 6
w = World()
column(w, (0, TOP, 0), 0, F, ("single", (4, 4, 4, 4, 4)))
base = m - 9
w.set((2, base, -4), rep("south"))
w.set((2, base - 1, -4), "polished_deepslate")
w.connect_dust()
p = Pack("ci/pack")
lo = p.structure("t", "col", w)
(x0, y0, z0), (x1, y1, z1) = w.bounds()
assert y0 >= -60, y0
p.fn("t", "setup", [f"forceload add {x0-8} {z0-8} {x1+8} {z1+8}", "scoreboard objectives add c dummy",
                    "gamerule random_tick_speed 0"])
p.fn("t", "place", [f"place template t:col {lo[0]} {lo[1]} {lo[2]}"])
p.fn("t", "tick", ["scoreboard players add #t c 1",
                   f"execute if score #t c matches 42 run setblock 2 {base} -5 redstone_block",
                   f"execute if score #t c matches 84.. run setblock 2 {base} -5 air",
                   "execute if score #t c matches 84.. run scoreboard players set #t c 0",
                   f"execute if score #t c matches 7 run item replace block -3 {TOP-1} 3 container.0 with bone_block 64",
                   f"execute as @e[type=item,x=5,y={m-8},z=5,dx=0,dy=4,dz=0] run function t:count"], tag="tick")
p.fn("t", "count", ["execute store result score @s c run data get entity @s Item.count",
                    "scoreboard players operation #v c += @s c", "kill @s"])
w.validate(sys.argv[1])
dump = [f"data get block -3 {TOP-1} 3", f"data get block 2 {TOP-2} 3 Items", f"data get block 2 {m-2} 3 Items",
        f"data get block 2 {m-2} 2 Items", f"data get block 2 {m-1} 2 Items", f"data get block 2 {TOP-1} 2 Items",
        f"data get block -3 {m-8} 3 Items", f"data get block 2 {TOP-42-1} 2 Items", f"data get block 2 {TOP-18-2} 3 Items", f"data get block 2 {TOP-18-1} 2 Items"]
json.dump({"warm": 4200, "ticks": 84 * 100, "dump": dump}, open("ci/plan.json", "w"))
print("blocks", len(w.b), w.bounds())
