"""One 5x5 mud bed with its own catch trough. Local frame: bed cells x0..4 z0..4, mud at y=0.
z increases toward the chain edge; water source and redstone input are at negative z."""
from lib import *

def bed(f, delays=("single", (4, 4, 4, 4, 4)), bonemeal=None, trough=True, wall="red_stained_glass"):
    for x in range(5):
        for z in range(5):
            f.set(x, 0, z, "mud")
    f.set(2, 0, 2, "crimson_nylium")
    # plant level: 2-high walls so nothing can rest on a ledge, water source, chain edge
    for x in range(-1, 6):
        for y in (0, 1, 2):
            f.set(x, y, -1, wall)
    for x in range(-1, 5):       # x=5 is the drop tube: keep it clear
        f.set(x, 2, 5, wall)
    f.set(2, 1, -2, wall)
    f.set(2, 1, -1, "water")
    for z in range(0, 5):
        for y in (1, 2):
            f.set(-1, y, z, wall)
            f.set(5, y, z, wall)
        f.set(5, 0, z, wall)
    for x in range(5):
        f.set(x, 1, 5, "iron_chain[axis=y]")
    # drop slot behind the chains and the catch trough one block below; column x=5,z=5 is the drop tube
    for x in range(-1, 7):
        for y in (-1, 0, 1, 2):
            f.set(x, y, 6, wall)
        if x != 5:
            f.setdefault(x, -1, 4, "polished_blackstone_bricks")
    for y in (0, 1, 2):
        f.set(-1, y, 5, wall)
        f.set(6, y, 5, wall)
    f.set(-1, -1, 5, wall)
    # a wall sign keeps the trough water out of the drop tube; items pass through it
    f.set(5, -1, 4, wall)
    f.set(5, -1, 5, "crimson_wall_sign[facing=south]")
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
    mode, d = delays
    dust = "redstone_wire"
    line = {(1, -2, -2): rep("west", d[0]), (0, -2, -2): dust, (0, -2, -1): rep("south", d[1])}
    if mode == "single":   # one bone meal per cycle, 5 repeaters
        line.update({(0, -2, 0): rep("south", d[2]), (0, -2, 1): rep("south", d[3]), (0, -2, 2): dust,
                     (1, -2, 2): rep("east", d[4])})
    else:                  # two observer pulses d3 and d4 behind the common part
        line.update({(0, -2, 0): dust, (1, -2, 0): rep("east", d[2]), (2, -2, 0): dust,
                     (2, -2, 1): observer("north"), (0, -2, 1): rep("south", d[3]), (0, -2, 2): dust,
                     (1, -2, 2): observer("west")})
    for (x, y, z), st in line.items():
        f.set(x, y, z, st)
        f.set(x, y - 1, z, "polished_deepslate")
    f.set(2, -1, 2, "dispenser[facing=up]", items(*[(i, "bone_meal", bonemeal) for i in range(9)]) if bonemeal else None)
    f.set(2, -2, 2, "dropper[facing=up]")
    f.set(2, -2, 3, "hopper[facing=north]")
    f.set(2, -3, 3, "polished_deepslate")
