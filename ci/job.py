"""1) bone stream alone reaches the end chest. 2) the packaged jar on Fabric: rate per column."""
import sys, re, json
sys.path.insert(0, "ci")
from mc import Server, fetch, CACHE

def count(s, p):
    m = re.search(r"Count: (\d+)", s("execute if items block %d %d %d container.* *" % tuple(p)))
    return int(m.group(1)) if m else 0

s = Server(datapacks=["ci/pack"])
s("function t:setup"); s("function t:place")
for x, y, z in [(-3, 14, 3), (16, 8, 3), (31, 0, 17), (12, -6, 17)]:
    s(f"setblock {x} {y} {z} minecraft:polished_blackstone_bricks")
s("tick freeze"); s.sprint(6000)
print("RESULT stream: end chest+hopper items", count(s, (11, -6, 15)) + count(s, (12, -6, 15)), "of ~250 emitted")
s.stop()

def get(u):
    import urllib.request
    return json.load(urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "crimson-farm-ci"}), timeout=60))
meta = "https://meta.fabricmc.net/v2/versions"
loader = next(v["version"] for v in get(meta + "/loader") if v["stable"])
inst = next(v["version"] for v in get(meta + "/installer") if v["stable"])
launcher = fetch(f"{meta}/loader/1.21.11/{loader}/{inst}/server/jar", f"{CACHE}/fabric-server.jar")
s = Server(jar=launcher, mods=["dist/Crimson_Farm-1.21.11.jar"])
p = json.load(open("ci/jar.json"))
sx, sy, sz = p["size"]
s(f"forceload add -2 -2 {sx+1} {sz+1}")
s("execute positioned 0 -60 0 run function citadel:place_at_here")
s(f"forceload add -2 -2 {sx+1} {sz+1}")
w = lambda q: (q[0], q[1] - 60, q[2])
s("setblock %d %d %d minecraft:lever[face=wall,facing=west,powered=true] replace" % w(p["lever"]))
s("tick freeze"); s.sprint(6000)
def snap():
    return {n: sum(count(s, w(c)) for c in cs) for n, cs in p["cols"].items()}
a = snap(); s.sprint(36000); b = snap()
for n in a:
    print(f"RESULT column {n}: {(b[n]-a[n])*2} items/h")
print("RESULT total stored items/h:", 2 * (sum(b.values()) - sum(a.values())))
s.stop()
