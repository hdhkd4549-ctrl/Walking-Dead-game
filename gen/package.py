"""Build dist/Crimson_Farm-1.21.11.jar: datapack + litematic on top of pkg_base (class and nested mods)."""
import sys, json, os, shutil, zipfile, io, collections, time
sys.path.insert(0, "gen")
import nbtlib
from nbtlib import Compound, List, String, Int, Long, LongArray
from lib import *
from farm import farm

w = World()
farm(w)
w.connect_dust(); w.check_water()
(x0, y0, z0), (x1, y1, z1) = w.bounds()
sx, sy, sz = x1 - x0 + 1, y1 - y0 + 1, z1 - z0 + 1
shutil.rmtree("build", ignore_errors=True)
shutil.copytree("pkg_base", "build")
w.save_structure("build/data/citadel/structure/farm.nbt")

lever = next(p for p, s in w.b.items() if s.startswith("lever"))
free = lambda p: w.b.get(p) in (None, "air")
stand = next((lever[0] - d, lever[1], lever[2]) for d in (2, 1, 3, 4)
             if free((lever[0] - d, lever[1], lever[2])) and free((lever[0] - d, lever[1] + 1, lever[2])))
rel = [stand[0] - x0 + 0.5, stand[1] - y0, stand[2] - z0 + 0.5]

fn = "build/data/citadel/function"
def put(name, lines):
    open(f"{fn}/{name}.mcfunction", "w").write("\n".join(lines) + "\n")
top = sy + 2
clear = [f"fill ~-2 ~{a} ~-2 ~{sx+1} ~{min(a+7, top)} ~{sz+1} minecraft:air" for a in range(0, top + 1, 8)]
put("internal/build", [
    "tag @s add citadel_origin", f"forceload add ~-2 ~-2 ~{sx+1} ~{sz+1}", *clear,
    "place template citadel:farm ~ ~ ~",
    'data modify storage citadel:data spawn.dim set value "minecraft:overworld"',
    'execute if dimension minecraft:the_nether run data modify storage citadel:data spawn.dim set value "minecraft:the_nether"',
    'execute if dimension minecraft:the_end run data modify storage citadel:data spawn.dim set value "minecraft:the_end"',
    f"execute positioned ~{rel[0]} ~{rel[1]} ~{rel[2]} summon marker run function citadel:internal/save_spawn",
    f"execute positioned ~{rel[0]} ~{rel[1]} ~{rel[2]} run tp @p ~ ~ ~ -90 10",
    'tellraw @a {"text":"[Crimson Farm] Built. Flip the lever in front of you to start it.","color":"gold"}',
    f"forceload remove ~-2 ~-2 ~{sx+1} ~{sz+1}", "kill @s"])
for f in os.listdir(fn) + ["internal/" + f for f in os.listdir(fn + "/internal")]:
    p = f"{fn}/{f}"
    if os.path.isfile(p):
        t = open(p).read().replace("Crimson Citadel", "Crimson Farm").replace("-33.2", "10").replace("tp @s $(x) $(y) $(z) 0 ", "tp @s $(x) $(y) $(z) -90 ").replace("~4 ~ ~", "~12 ~ ~").replace("4 blocks east", "12 blocks east")
        open(p, "w").write(t)
m = json.load(open("build/fabric.mod.json"))
m.update(version="2.0.0-preview+1.21.11", name="Crimson Farm (preview)",
         description="PREVIEW crimson fungus farm for 1.21.11. Auto-builds once in a Superflat world; /function citadel:place, citadel:tp. Bundles Fabric API, MaLiLib, Litematica.")
json.dump(m, open("build/fabric.mod.json", "w"), indent=2)

# litematic
pal, idx = ["air"], {"air": 0}
cells = [0] * (sx * sy * sz)
for (x, y, z), s in w.b.items():
    if s not in idx:
        idx[s] = len(pal); pal.append(s)
    cells[(y - y0) * sz * sx + (z - z0) * sx + (x - x0)] = idx[s]
bits = max(2, (len(pal) - 1).bit_length())
big = 0
for i, v in enumerate(cells):
    big |= v << (i * bits)
n = (len(cells) * bits + 63) // 64
longs = [((big >> (64 * i)) & (2**64 - 1)) for i in range(n)]
longs = [v - 2**64 if v >= 2**63 else v for v in longs]
def entry(s):
    name, props = parse(s)
    e = Compound({"Name": String("minecraft:" + name)})
    if props:
        e["Properties"] = Compound({k: String(v) for k, v in props.items()})
    return e
tes = []
for p, nbt in w.nbt.items():
    if p in w.b:
        t = Compound(nbt)
        t.update(x=Int(p[0] - x0), y=Int(p[1] - y0), z=Int(p[2] - z0))
        tes.append(t)
V = lambda a, b, c: Compound({"x": Int(a), "y": Int(b), "z": Int(c)})
blocks = sum(1 for c in cells if c)
now = int(time.time() * 1000)
root = Compound({"MinecraftDataVersion": Int(4671), "Version": Int(7), "SubVersion": Int(1),
    "Metadata": Compound({"Name": String("Crimson Farm"), "Author": String("Buda"), "Description": String("preview"),
        "RegionCount": Int(1), "TotalVolume": Int(len(cells)), "TotalBlocks": Int(blocks),
        "TimeCreated": Long(now), "TimeModified": Long(now), "EnclosingSize": V(sx, sy, sz)}),
    "Regions": Compound({"Crimson Farm": Compound({"Position": V(0, 0, 0), "Size": V(sx, sy, sz),
        "BlockStatePalette": List[Compound]([entry(s) for s in pal]), "BlockStates": LongArray(longs),
        "TileEntities": List[Compound](tes), "Entities": List[Compound]([]),
        "PendingBlockTicks": List[Compound]([]), "PendingFluidTicks": List[Compound]([])})})})
nbtlib.File(root, gzipped=True).save("build/crimsoncitadel/schematics/build.litematic")

jar = "dist/Crimson_Farm-1.21.11.jar"
with zipfile.ZipFile(jar, "w", zipfile.ZIP_DEFLATED) as z:
    for d, _, files in os.walk("build"):
        for f in files:
            z.write(os.path.join(d, f), os.path.relpath(os.path.join(d, f), "build"))
from farm import COLS, YB
chests = [p for p, s in w.b.items() if s.startswith("chest") and YB - 7 <= p[1] < YB]
cols = {}
for n, (x, t, z, k) in COLS.items():
    a = w.at((x, t, z), k).pos(2, 0, 5)
    cols[n] = [[p[0]-x0, p[1]-y0, p[2]-z0] for p in chests if abs(p[0]-a[0]) <= 4 and abs(p[2]-a[2]) <= 1]
json.dump({"cols": cols, "lever": [lever[0]-x0, lever[1]-y0, lever[2]-z0], "size": [sx, sy, sz],
           "stand": rel}, open("ci/jar.json", "w"))
count = collections.Counter(s.split("[")[0] for s in w.b.values() if s != "air")
print("size", sx, sy, sz, "blocks", blocks, "stand", rel, os.path.getsize(jar))
print(count.most_common())
