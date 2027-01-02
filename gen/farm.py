"""The whole farm: 4 columns x 7 beds, clock + lever, bone input with its stream, double-chest storage."""
from lib import *
from column import column, PITCH
from nbtlib import Compound, List, String

F = 7
TIMING = ("single", (4, 4, 4, 4, 4))
YB = -53          # output stream level
YC = -51          # clock bus level
# name: (origin x, top mud y, origin z, rotation)
COLS = {"A": (0, 14, 0, 0), "B": (19, 8, 0, 0), "D": (28, 0, 20, 2), "C": (9, -6, 20, 2)}
BRICK, SUP = "polished_blackstone_bricks", "polished_deepslate"

def collection(w, x, top, z, k):
    """Drop tube down to a 7-hopper water lane, 3 tiers of double chests, overflow into lava."""
    f = w.at((x, top, z), k)
    m = -(F - 1) * PITCH
    yb = YB - top
    for y in range(yb + 1, m - 8):
        for a, b in [(5, 4), (5, 6), (6, 5), (4, 5)]:
            f.setdefault(a, y, b, "red_stained_glass")
    f.set(5, yb, 5, "water")
    for px in range(5, -2, -1):
        f.setdefault(px, yb, 4, BRICK)
        f.setdefault(px, yb, 6, BRICK)
        f.set(px, yb - 1, 5, "hopper[facing=down]")
        for t in range(3):
            y = yb - 2 - 2 * t
            f.set(px, y, 5, "chest[facing=west,type=right]")
            f.set(px, y, 6, "chest[facing=west,type=left]")
            if t < 2:
                f.set(px, y - 1, 5, "hopper[facing=down]")
    f.setdefault(6, yb, 5, BRICK)
    # overflow: a sign stops the water, items drift over it and burn
    f.set(-2, yb, 4, BRICK)
    f.set(-2, yb, 5, "crimson_wall_sign[facing=south]")
    for y in (yb - 1, yb - 2):
        for a, b in [(-3, 5), (-2, 4), (-2, 6)]:
            f.setdefault(a, y, b, BRICK)
    f.setdefault(-3, yb, 5, BRICK)
    f.set(-2, yb - 2, 5, "lava")
    f.set(-2, yb - 3, 5, BRICK)

def bone_input(w, paths, heights):
    """paths: list of legs (list of (x,z)); the level falls from heights[i] to heights[i+1] along leg i."""
    water = []
    h = heights[0]
    run = 0                 # water reach carries across legs
    for i, leg in enumerate(paths):
        total = h - heights[i + 1]
        n = len(leg)
        at = {int((j + .5) * n / total) for j in range(total)}
        assert len(at) == total
        for idx, (x, z) in enumerate(leg):
            if idx in at:
                water.append((x, h, z))          # the open cell the water falls through
                h -= 1
                run = 0
            run += 1
            assert run <= 7, ("channel run too long", i, idx)
            water.append((x, h, z))
    return water

def leg(points):
    out = []
    for (x0, z0), (x1, z1) in zip(points, points[1:]):
        dx, dz = (x1 > x0) - (x1 < x0), (z1 > z0) - (z1 < z0)
        x, z = x0, z0
        while (x, z) != (x1, z1):
            x, z = x + dx, z + dz
            out.append((x, z))
    return out

def crafter_tap(name):
    x, top, z, k = COLS[name]
    p = (-3, 3) if k == 0 else (3, -3)
    return (x + p[0], z + p[1]), top + 1

def seal(w, water):
    occ = set(water)
    for x, y, z in water:
        if (x, y - 1, z) not in occ:
            under = w.name((x, y - 1, z))
            assert not any(t in under for t in ("wire", "repeater", "comparator", "torch")), ("washed", x, y, z)
            w.setdefault((x, y - 1, z), BRICK)
        for dx, dz in DIRS.values():
            q = (x + dx, y, z + dz)
            if q not in occ:
                w.setdefault(q, BRICK)

def route(w, points, y, boost=True):
    """Dust line along a polyline with a repeater at least every 12 blocks."""
    cells = [points[0]] + leg(points)
    since = 0
    for i, (x, z) in enumerate(cells):
        since += 1
        st = "redstone_wire"
        if (since >= 10 or (boost and i == 1)) and 0 < i < len(cells) - 1:
            a, b = cells[i - 1], cells[i + 1]
            if a[0] == b[0] or a[1] == b[1]:
                d = (b[0] - x, b[1] - z)
                st = rep(next(n for n, v in DIRS.items() if v == d))
                since = 0
        if w.name((x, y, z)) != "repeater" and not (i == 0 and w.name((x, y, z)) != "air"):
            w.set((x, y, z), st)
        w.setdefault((x, y - 1, z), SUP)

def clock_and_lever(w):
    cx, cz = 13, 9
    # subtract-mode comparator loop: 2 gt + 5 x 8 gt = 42 gt on, 42 gt off
    w.set((cx, YC, cz), comp("east", "subtract"))
    w.set((cx + 1, YC, cz), "redstone_wire")
    for dx, dz, st in [(1, 1, rep("south", 4)), (1, 2, rep("south", 4)), (1, 3, rep("south", 4)),
                       (1, 4, "redstone_wire"), (0, 4, rep("west", 4)), (-1, 4, "redstone_wire"),
                       (-1, 3, "redstone_wire"), (-1, 2, "redstone_wire"), (0, 2, "redstone_wire"),
                       (0, 1, rep("north", 4))]:
        w.set((cx + dx, YC, cz + dz), st)
    for dx in (-1, 0, 1):
        for dz in range(0, 5):
            w.setdefault((cx + dx, YC - 1, cz + dz), SUP)
    # lever at the entrance, torch ladder up (even number of inversions)
    lx, base = cx - 1, -59
    for y in range(base, YC + 1):
        w.set((lx, y, cz), "polished_blackstone" if (y - base) % 2 == 0 else "redstone_torch")
    w.set((lx - 1, base, cz), "lever[face=wall,facing=west,powered=false]")
    sign = Compound({"front_text": Compound({"messages": List[String]([String(t) for t in
        ("Crimson Farm", "LEVER DOWN", "= farm ON", "")])})})
    w.set((lx - 1, base + 1, cz), "crimson_wall_sign[facing=west]", sign)
    # bus: a trunk along z=7, then down each column's x line to its torch tower
    route(w, [(cx + 1, cz), (cx + 1, 7)], YC, boost=False)
    route(w, [(cx + 1, 7), (19, 7)], YC)
    route(w, [(cx + 1, 7), (0, 7)], YC)
    route(w, [(19, 7), (28, 7)], YC)
    for name, (x, top, z, k) in COLS.items():
        f = w.at((x, top, z), k)
        gx = f.pos(0, 0, 0)[0]
        far = f.pos(0, 0, -5)[2]
        route(w, [(gx, 7), (gx, far), (f.pos(2, 0, -5)[0], far)], YC)
        d = "south" if k == 0 else "north"
        p = f.pos(2, YC - top, -4)
        w.set(p, rep(d))
        w.setdefault((p[0], p[1] - 1, p[2]), SUP)
        # torch tower from the bus level up to the column's own tower
        m = -(F - 1) * PITCH
        for y in range(YC - top, m - 9):
            f.set(2, y, -3, "polished_blackstone" if (y + 1) % 2 == 0 else "redstone_torch")

def prefill(w):
    """Bone meal already in every bed, bone blocks in each crafter and the hopper feeding it."""
    def full(pos, item, slots, disabled=False):
        nbt = items(*[(i, item, 64) for i in range(slots)])
        w.nbt[pos] = nbt
    for name, (x, top, z, k) in COLS.items():
        f = w.at((x, top, z), k)
        for i in range(F):
            y = -PITCH * i
            for p, kind, n in [((2, y - 1, 2), "dispenser", 9), ((2, y - 2, 2), "dropper", 9), ((2, y - 2, 3), "hopper", 5)]:
                q = f.pos(*p)
                assert w.b[q].startswith(kind), (name, i, kind, w.b.get(q))
                full(q, "bone_meal", n)
        tap, h = crafter_tap(name)
        q = (tap[0], h - 1, tap[1])
        assert w.b[q].startswith("hopper"), (name, q)
        full(q, "bone_block", 5)

def farm(w, boneblocks=64, input_blocks=0, fill=True):
    for name, (x, top, z, k) in COLS.items():
        column(w, (x, top, z), k, F, TIMING, boneblocks=boneblocks)
        collection(w, x, top, z, k)
    clock_and_lever(w)
    # ---- one bone block input, stream past the four crafter taps ----
    (a, ha), (b, hb), (d, hd), (c, hc) = (crafter_tap(n) for n in "ABDC")
    start = (a[0] - 1, a[1])
    legs = [[start, a], leg([a, (a[0], 9), (b[0], 9), b]),
            leg([b, (b[0], -8), (d[0], -8), d]),
            leg([d, (d[0], 28), (c[0], 28), c]), [(c[0], c[1] - 1)]]
    water = bone_input(w, legs, [ha, ha, hb, hd, hc, hc])
    for tap, h in [(a, ha), (b, hb), (d, hd), (c, hc)]:
        w.set((tap[0], h - 1, tap[1]), "hopper[facing=down]")
    end = (c[0], c[1] - 2)
    w.set((end[0], hc - 1, end[1]), "hopper[facing=west]")
    w.set((end[0] - 1, hc - 1, end[1]), "chest[facing=north]")
    water.append((end[0], hc, end[1]))
    seal(w, water)
    if fill:
        prefill(w)
    w.set((start[0], ha, start[1]), "water")
    for p in [start, a, (a[0], a[1] + 1)]:
        w.setdefault((p[0], ha + 1, p[1]), BRICK)
    # emitter: chest -> hopper -> dropper, clocked at 24 gt
    sx, sz = start[0] - 1, start[1]
    w.set((sx, ha, sz), "dropper[facing=east]")
    stock = items(*[(i, "bone_block", 64) for i in range(input_blocks)]) if input_blocks else None
    w.set((sx, ha + 1, sz), "hopper[facing=down]")
    w.set((sx, ha + 2, sz), "chest[facing=north]", stock)
    for (x, z), st in {(sx - 1, sz): rep("east"), (sx - 2, sz): "redstone_wire", (sx - 3, sz): comp("east", "subtract"),
                       (sx - 4, sz): "redstone_block", (sx - 2, sz - 1): rep("north", 1),
                       (sx - 2, sz - 2): "redstone_wire", (sx - 3, sz - 2): "redstone_wire",
                       (sx - 3, sz - 1): rep("south", 4)}.items():
        w.set((x, ha, z), st)
        w.setdefault((x, ha - 1, z), SUP)
