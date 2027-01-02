"""Block world model: placement with rotation, dust connections, structure NBT export, validation."""
import json, os, gzip
import nbtlib
from nbtlib import Compound, List, Int, String, Byte, IntArray

DATA_VERSION = 4671
DIRS = {"north": (0, -1), "east": (1, 0), "south": (0, 1), "west": (-1, 0)}
ORDER = ["north", "east", "south", "west"]
OPP = {"north": "south", "south": "north", "east": "west", "west": "east", "up": "down", "down": "up"}

def rot_dir(d, k):
    return ORDER[(ORDER.index(d) + k) % 4] if d in ORDER else d

def parse(s):
    if "[" in s:
        name, props = s[:-1].split("[", 1)
        props = dict(p.split("=") for p in props.split(",") if p)
    else:
        name, props = s, {}
    return name.replace("minecraft:", ""), props

def fmt(name, props):
    return name + ("[" + ",".join(f"{k}={v}" for k, v in sorted(props.items())) + "]" if props else "")

def rotate_state(s, k):
    name, p = parse(s)
    k %= 4
    if not k:
        return s
    out = {}
    for key, val in p.items():
        if key in ORDER:
            out[rot_dir(key, k)] = val
        elif key == "facing":
            out[key] = rot_dir(val, k)
        elif key == "axis" and val in "xz":
            out[key] = val if k % 2 == 0 else ("z" if val == "x" else "x")
        elif key == "orientation":
            out[key] = "_".join(rot_dir(v, k) for v in val.split("_"))
        elif key == "rotation":
            out[key] = str((int(val) + 4 * k) % 16)
        else:
            out[key] = val
    return fmt(name, out)

# ---- block state helpers (direction arguments are the direction of OUTPUT) ----
def rep(out, delay=1):
    return f"repeater[delay={delay},facing={OPP[out]}]"

def comp(out, mode="compare"):
    return f"comparator[facing={OPP[out]},mode={mode}]"

def observer(looks):
    return f"observer[facing={looks}]"

class World:
    def __init__(self):
        self.b = {}      # pos -> state string
        self.nbt = {}    # pos -> Compound (block entity)

    def set(self, pos, state, nbt=None):
        pos = tuple(pos)
        if state in (None, "air"):
            self.b.pop(pos, None)
            self.nbt.pop(pos, None)
            return
        self.b[pos] = state
        if nbt is not None:
            self.nbt[pos] = nbt
        else:
            self.nbt.pop(pos, None)

    def setdefault(self, pos, state):
        if tuple(pos) not in self.b:
            self.set(pos, state)

    def name(self, pos):
        s = self.b.get(tuple(pos))
        return parse(s)[0] if s else "air"

    def at(self, origin, k=0):
        return Frame(self, origin, k)

    # ---- redstone dust connection shapes ----
    def connect_dust(self):
        def solid(p):
            n = self.name(p)
            return n != "air" and not any(t in n for t in (
                "glass", "slab", "stairs", "chain", "water", "lava", "torch", "wire", "repeater", "comparator",
                "hopper", "lantern", "trapdoor", "fence", "sign", "carpet", "lever", "rail", "door", "piston_head",
                "pressure_plate", "button", "pane", "bars", "ladder", "chest", "pot", "banner", "campfire"))
        def joins(p, d):
            s = self.b.get(p)
            if not s:
                return False
            n, pr = parse(s)
            if n in ("redstone_wire", "redstone_torch", "redstone_wall_torch", "comparator", "redstone_block", "lever"):
                return True
            if n == "repeater":
                return pr["facing"] in (d, OPP[d])
            if n == "observer":
                return pr["facing"] == d  # its back touches us
            return False
        for (x, y, z), s in list(self.b.items()):
            if parse(s)[0] != "redstone_wire":
                continue
            c = {}
            for d, (dx, dz) in DIRS.items():
                q = (x + dx, y, z + dz)
                if joins(q, d):
                    c[d] = "side"
                elif not solid(q) and self.name((q[0], y - 1, q[2])) == "redstone_wire":
                    c[d] = "side"
                elif self.name((q[0], y + 1, q[2])) == "redstone_wire" and not solid((x, y + 1, z)):
                    c[d] = "up"
            if not c:
                c = {d: "side" for d in ORDER}
            elif len(c) == 1:
                only = next(iter(c))
                c[OPP[only]] = "side"
            self.b[(x, y, z)] = fmt("redstone_wire", {d: c.get(d, "none") for d in ORDER})

    def check_water(self):
        """Every water block must stand on something water cannot wash away."""
        weak = ("wire", "repeater", "comparator", "torch", "lever")
        bad = [(p, self.name((p[0], p[1] - 1, p[2]))) for p, s in self.b.items()
               if parse(s)[0] == "water" and any(t in self.name((p[0], p[1] - 1, p[2])) for t in weak)]
        assert not bad, bad

    # ---- export ----
    def bounds(self):
        xs, ys, zs = zip(*self.b)
        return (min(xs), min(ys), min(zs)), (max(xs), max(ys), max(zs))

    def validate(self, report):
        blocks = json.load(open(report))
        bad = []
        for s in set(self.b.values()):
            name, props = parse(s)
            d = blocks.get("minecraft:" + name)
            if not d:
                bad.append((s, "unknown block"))
                continue
            allowed = d.get("properties", {})
            for k, v in props.items():
                if v not in allowed.get(k, []):
                    bad.append((s, f"bad property {k}={v}"))
        if bad:
            raise ValueError(bad)

    def full_state(self, s, report_cache={}):
        return parse(s)

    def save_structure(self, path, lo=None, size=None):
        (x0, y0, z0), (x1, y1, z1) = self.bounds()
        if lo:
            x0, y0, z0 = lo
        if not size:
            size = (x1 - x0 + 1, y1 - y0 + 1, z1 - z0 + 1)
        palette, index, blocks = [], {}, []
        for pos in sorted(self.b, key=lambda p: (p[1], p[2], p[0])):
            s = self.b[pos]
            if s not in index:
                name, props = parse(s)
                e = Compound({"Name": String("minecraft:" + name)})
                if props:
                    e["Properties"] = Compound({k: String(v) for k, v in props.items()})
                index[s] = len(palette)
                palette.append(e)
            entry = Compound({"pos": List[Int]([Int(pos[0] - x0), Int(pos[1] - y0), Int(pos[2] - z0)]),
                              "state": Int(index[s])})
            if pos in self.nbt:
                entry["nbt"] = self.nbt[pos]
            blocks.append(entry)
        root = Compound({"DataVersion": Int(DATA_VERSION), "size": List[Int]([Int(v) for v in size]),
                         "palette": List[Compound](palette), "blocks": List[Compound](blocks),
                         "entities": List[Compound]([])})
        os.makedirs(os.path.dirname(path), exist_ok=True)
        nbtlib.File(root, gzipped=True).save(path)
        return (x0, y0, z0)

class Frame:
    """Local coordinates rotated k*90 degrees clockwise about the frame origin."""
    def __init__(self, world, origin, k):
        self.w, self.o, self.k = world, origin, k % 4

    def pos(self, x, y, z):
        for _ in range(self.k):
            x, z = -z, x
        return (self.o[0] + x, self.o[1] + y, self.o[2] + z)

    def set(self, x, y, z, state, nbt=None):
        self.w.set(self.pos(x, y, z), None if state in (None, "air") else rotate_state(state, self.k), nbt)

    def setdefault(self, x, y, z, state):
        self.w.setdefault(self.pos(x, y, z), rotate_state(state, self.k))

def items(*stacks):
    """stacks: (slot, id, count)"""
    return Compound({"Items": List[Compound]([
        Compound({"Slot": Byte(s), "id": String("minecraft:" + i), "count": Int(n)}) for s, i, n in stacks])})
