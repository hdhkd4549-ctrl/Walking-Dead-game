"""A column of stacked beds: drop tube, clock torch tower and the bone-meal spiral stream."""
from lib import *
from bed import bed
from nbtlib import IntArray

PITCH = 6
# one loop of the bone stream in bed-local x,z; it starts where it enters under the bed
LOOP = ([(x, 3) for x in range(-2, 8)] + [(7, z) for z in range(2, -6, -1)] +
        [(x, -5) for x in range(6, -3, -1)] + [(-2, z) for z in range(-4, 3)])
DROPS = [6, 12, 17, 23, 29]          # loop index where the channel steps down one block
assert len(LOOP) == 34

def height(i):
    """Channel height of loop index i relative to the bed's stream level (y=-1 under the bed)."""
    return -sum(1 for d in DROPS + [33] if i >= d)

def column(w, origin, k, floors, delays, bonemeal=None, tower=True, stream=True, boneblocks=64):
    """origin = mud corner of the TOP bed; floor i sits i*PITCH lower."""
    ox, oy, oz = origin
    for fl in range(floors):
        f = w.at((ox, oy - fl * PITCH, oz), k)
        bed(f, delays, bonemeal=bonemeal)
    bottom = -(floors - 1) * PITCH - 8
    f = w.at(origin, k)
    # drop tube
    for y in range(bottom, 3):
        level = y % PITCH
        walls = [(5, 4), (5, 6), (6, 5)]
        if level not in (PITCH - 1, 0, 1):
            walls.append((4, 5))
        for a, b in walls:
            f.setdefault(a, y, b, "red_stained_glass")
    if tower:
        # torch tower: solid block at every bed input level (y=-1 mod 2), torch above it
        for y in range(bottom - 1, 0):
            if (y + 1) % 2 == 0:
                f.set(2, y, -3, "polished_blackstone")
            else:
                f.set(2, y, -3, "redstone_torch")
    if stream:
        bone_stream(f, floors, boneblocks)

def bone_stream(f, floors, boneblocks=64):
    """Spiral channel under all beds of one column, its crafter on top, full-lock ladder and end catch."""
    water, floor_under = [], []
    for fl in range(floors):
        base = -1 - fl * PITCH
        for i, (x, z) in enumerate(LOOP):
            y = base + height(i)
            water.append((x, y, z))
            if i in DROPS or i == 33:          # the step: the upper cell stays open, water falls
                water.append((x, y + 1, z))
    m = -(floors - 1) * PITCH                    # mud level of the bottom bed
    water.append((-2, m - 7, 3))                 # last step into the end catch
    water.append((-2, m - 6 + 1 - 1, 3))
    occ = set(water)
    for x, y, z in water:
        if (x, y - 1, z) not in occ:
            f.setdefault(x, y - 1, z, "polished_blackstone_bricks")
        for dx, dz in DIRS.values():
            if (x + dx, y, z + dz) not in occ:
                f.setdefault(x + dx, y, z + dz, "polished_blackstone_bricks")
    # lid over the channel outside the bed footprint, so thrown items cannot land on a ledge
    for x, y, z in water:
        if x in (-2, 7) or z == -5 or (x == -1 and z == 3):
            for dx, dz in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
                q = (x + dx, y + 1, z + dz)
                if q not in occ and (q[0] in (-3, -2, 7, 8) or q[2] in (-6, -5) or (q[0] == -1 and q[2] in (2, 3, 4))):
                    f.setdefault(*q, "polished_blackstone_bricks")
    for x, y, z in water:
        if (x, y - 1, z) not in occ:
            under = f.w.name(f.pos(x, y - 1, z))
            assert not any(t in under for t in ("wire", "repeater", "comparator", "torch")), (x, y, z, under)
    f.set(-2, -1, 3, "water")
    # end catch
    f.set(-2, m - 8, 3, "hopper[facing=west]")
    f.set(-3, m - 8, 3, "chest[facing=west]")
    # crafter on top: bone blocks -> bone meal, thrown into the channel
    slots = IntArray([1, 2, 3, 4, 5, 6, 7, 8])
    nbt = items((0, "bone_block", boneblocks)) if boneblocks else items()
    nbt["disabled_slots"] = slots
    f.set(-3, -1, 3, "crafter[orientation=east_up]", nbt)
    # Crafter clock: subtract-mode comparator loop (~16 gt), fed by ENABLE from the bottom of the column.
    # ENABLE = the bottom bed's tap hopper is empty, carried up by a torch ladder (valid for 7 floors).
    assert floors % 2 == 1
    bottom = {(2, m - 2, 4): comp("south"), (2, m - 2, 6): "redstone_wall_torch[facing=south]"}
    for x in range(1, -10, -1):
        bottom[(x, m - 2, 6)] = "redstone_wire"
    for z in (5, 4, 3):
        bottom[(-9, m - 2, z)] = "redstone_wire"
    bottom[(-8, m - 2, 3)] = rep("east")
    for (x, y, z), st in bottom.items():
        f.set(x, y, z, st)
        if "wall_torch" not in st:
            f.setdefault(x, y - 1, z, "polished_deepslate")
    for y in range(m - 2, -1):
        f.set(-7, y, 3, "polished_blackstone" if (y - (m - 2)) % 2 == 0 else "redstone_torch")
    top = {(-7, -1, 3): "redstone_wire", (-6, -1, 3): comp("east", "subtract"), (-5, -1, 3): "redstone_wire",
           (-4, -1, 3): rep("east"), (-5, -1, 2): "redstone_wire", (-5, -1, 1): "redstone_wire",
           (-6, -1, 1): "redstone_wire", (-6, -1, 2): rep("south", 4)}
    for (x, y, z), st in top.items():
        f.set(x, y, z, st)
        if x > -7:
            f.setdefault(x, y - 1, z, "polished_deepslate")
    for x, y, z in water:
        if (x, y - 1, z) not in occ:
            under = f.w.name(f.pos(x, y - 1, z))
            assert not any(t in under for t in ("wire", "repeater", "comparator", "torch")), ("washed", x, y, z, under)
