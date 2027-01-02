"""Load the packaged jar on a real Fabric 1.21.11 server and check that it places and runs."""
import hashlib, io, json, re, sys, urllib.request, zipfile
sys.path.insert(0, "ci")
from mc import Server, fetch, CACHE

JAR = "dist/Crimson_Farm-1.21.11.jar"
def get(url):
    return json.load(urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "crimson-farm-ci"}), timeout=60))
z = zipfile.ZipFile(JAR)
for n in z.namelist():
    if n.startswith("META-INF/jars/"):
        h = hashlib.sha512(z.read(n)).hexdigest()
        try:
            v = get(f"https://api.modrinth.com/v2/version_file/{h}?algorithm=sha512")
            print("RESULT modrinth hash OK", n, v["version_number"])
        except Exception as e:
            print("RESULT modrinth hash FAIL", n, e)
meta = "https://meta.fabricmc.net/v2/versions"
loader = next(v["version"] for v in get(meta + "/loader") if v["stable"])
inst = next(v["version"] for v in get(meta + "/installer") if v["stable"])
launcher = fetch(f"{meta}/loader/1.21.11/{loader}/{inst}/server/jar", f"{CACHE}/fabric-server.jar")
s = Server(jar=launcher, mods=[JAR])
p = json.load(open("ci/jar.json"))
sx, sy, sz = p["size"]
s(f"forceload add -2 -2 {sx+1} {sz+1}")
print("RESULT loader", loader, "place:", s("execute positioned 0 -60 0 run function citadel:place_at_here"))
lx, ly, lz = p["lever"]
lever = f"{lx} {ly-60} {lz}"
print("RESULT lever present:", s(f"execute if block {lever} minecraft:lever"))
state = s(f"data get block {lever}")
s(f"forceload add -2 -2 {sx+1} {sz+1}")
s(f"setblock {lever} minecraft:lever[face=wall,facing=west,powered=true] replace")
s("scoreboard objectives add t dummy")
s("tick freeze"); s.sprint(12000)
n = 0
for x in range(sx):
    for y in range(0, 10):
        for zz in range(sz):
            m = re.search(r"Count: (\d+)", s(f"execute if items block {x} {y-60} {zz} container.* minecraft:crimson_roots"))
            if m: n += int(m.group(1))
print("RESULT crimson roots in containers (low levels) after 12000 ticks:", n)
for line in [l for l in s.errors() if "ERROR" in l or "citadel" in l.lower()][:8]:
    print("RESULT log:", line[:300])
s.stop()
