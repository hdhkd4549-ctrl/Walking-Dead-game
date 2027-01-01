"""One 5x5 mud bed with its own catch trough. Local frame: bed cells x0..4 z0..4, mud at y=0.
z increases toward the chain edge; water source and redstone input are at negative z."""
from lib import *

def bed(f, delays=(4, 4, 4, 4), bonemeal=None, trough=True, wall="red_stained_glass"):
    for x in range(5):
        for z in range(5):
            f.set(x, 0, z, "mud")
    f.set(2, 0, 2, "crimson_nylium")
    # plant level: walls, water source, chain edge
    for x in range(-1, 6):
        f.set(x, 1, -1, wall)
        f.set(x, 0, -1, wall)
    f.set(2, 1, -2, wall)
    f.set(2, 1, -1, "water")
    for z in range(0, 6):
        f.set(-1, 1, z, wall)
        f.set(5, 1, z, wall)
    for x in range(5):
        f.set(x, 1, 5, "iron_chain[axis=y]")
    # drop slot behind the chains and the catch trough one block below
    for x in range(-1, 6):
        f.set(x, 0, 6, wall)
        f.set(x, -1, 6, wall)
        f.setdefault(x, -1, 4, "polished_blackstone_bricks")
    f.set(-1, 0, 5, wall)
    f.set(5, 0, 5, wall)
    f.set(-1, -1, 5, wall)
    if trough:
        f.set(0, -1, 5, "water")
        for x in range(0, 5):
            f.set(x, -2, 5, "polished_blackstone_bricks")
    # gate
    f.set(2, -1, 0, "sticky_piston[facing=up]")
    f.set(2, -1, -1, rep("south"))
    for p in [(2, -3, -1), (2, -2, -1), (2, -2, -2), (2, -2, -3)]:
        f.set(p[0], p[1], p[2], "polished_deepslate")
    f.set(2, -1, -2, "redstone_wire")
    # delayed line one level down into the dropper (which powers the dispenser above it)
    d1, d2, d3, d4 = delays
    line = {(1, -2, -2): rep("west", d1), (0, -2, -2): "redstone_wire", (0, -2, -1): rep("south", d2),
            (0, -2, 0): "redstone_wire", (1, -2, 0): rep("east", d3), (2, -2, 0): "redstone_wire",
            (2, -2, 1): rep("south", d4)}
    for (x, y, z), s in line.items():
        f.set(x, y, z, s)
        f.set(x, y - 1, z, "polished_deepslate")
    f.set(2, -1, 2, "dispenser[facing=up]", items(*[(i, "bone_meal", bonemeal) for i in range(9)]) if bonemeal else None)
    f.set(2, -2, 2, "dropper[facing=up]")
    f.set(2, -2, 3, "hopper[facing=north]")
    f.set(2, -3, 3, "polished_deepslate")
