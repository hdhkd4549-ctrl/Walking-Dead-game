"""Module test: single beds with different bone-meal delays, and a 4-high stack sharing one drop tube."""
import sys, json
sys.path.insert(0, "gen")
from lib import *
from pack import Pack
from bed import bed

PITCH = 6
variants = [("sum17", 1, ("single", (4, 4, 4, 4, 1))), ("sum18", 1, ("single", (4, 4, 4, 4, 2))),
            ("sum20", 1, ("single", (4, 4, 4, 4, 4))), ("dbl_14_17", 1, ("double", (4, 4, 4, 4))),
            ("dbl_10_13", 1, ("double", (3, 3, 1, 4))),
            ("stack1", 1, ("single", (4, 4, 4, 4, 2))), ("stack4", 4, ("single", (4, 4, 4, 4, 2)))]
MUD0 = -50

def build(w, x, floors, delays):
    f = w.at((x, MUD0, 0))
    for i in range(floors):
        bed(w.at((x, MUD0 + i * PITCH, 0)), delays, bonemeal=64)
    top = (floors - 1) * PITCH + 1
    for y in range(-8, top):
        walls = [(5, 4), (5, 6), (6, 5)]
        if y % PITCH not in (PITCH - 1, 0, 1) or y < -1:
            walls.append((4, 5))
        for a, b in walls:
            f.setdefault(a, y, b, "glass")
    f.set(5, -8, 5, "polished_deepslate")

w = World()
sources, setup, tick, report = [], [], [], {}
for i, (name, floors, delays) in enumerate(variants):
    x = i * 12
    build(w, x, floors, delays)
    for fl in range(floors):
        sources.append((x + 2, MUD0 + fl * PITCH - 1, -3))
w.connect_dust()
p = Pack("ci/pack")
lo = p.structure("t", "beds", w)
(x0, y0, z0), (x1, y1, z1) = w.bounds()
setup = [f"forceload add {x0-8} {z0-8} {x1+8} {z1+8}", "scoreboard objectives add c dummy",
         "gamerule random_tick_speed 0"]
p.fn("t", "setup", setup)
p.fn("t", "place", [f"place template t:beds {lo[0]} {lo[1]} {lo[2]}"])
tick = ["scoreboard players add #t c 1",
        "execute if score #t c matches 42 run function t:on",
        "execute if score #t c matches 84.. run function t:off",
        "execute if score #t c matches 84.. run scoreboard players set #t c 0"]
p.fn("t", "on", [f"setblock {a} {b} {c} redstone_block" for a, b, c in sources])
p.fn("t", "off", [f"setblock {a} {b} {c} air" for a, b, c in sources])
for i, (name, floors, delays) in enumerate(variants):
    x = i * 12
    tick.append(f"execute as @e[type=item,x={x+5},y={MUD0-8},z=5,dx=0,dy=5,dz=0] run function t:count{i}")
    p.fn("t", f"count{i}", ["execute store result score @s c run data get entity @s Item.count",
                           f"scoreboard players operation #v{i} c += @s c",
                           f"execute if items entity @s contents crimson_roots run scoreboard players operation #r{i} c += @s c",
                           "kill @s"])
p.fn("t", "tick", tick, tag="tick")
json.dump({"names": [v[0] for v in variants], "beds": [v[1] for v in variants]}, open("ci/plan.json", "w"))
w.validate(sys.argv[1])
print("blocks", len(w.b), w.bounds())
