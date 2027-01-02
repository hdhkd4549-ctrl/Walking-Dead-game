"""Download, run and talk to a real Minecraft 1.21.11 server (offline, RCON)."""
import hashlib, json, os, shutil, socket, struct, subprocess, time, urllib.request

MC = "1.21.11"
CACHE = os.path.abspath("cache")

def fetch(url, path, sha1=None, sha512=None):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if not os.path.exists(path):
        req = urllib.request.Request(url, headers={"User-Agent": "crimson-farm-ci"})
        with urllib.request.urlopen(req, timeout=120) as r, open(path + ".part", "wb") as f:
            shutil.copyfileobj(r, f)
        os.replace(path + ".part", path)
    for algo, want in (("sha1", sha1), ("sha512", sha512)):
        if want:
            got = hashlib.new(algo, open(path, "rb").read()).hexdigest()
            if got != want:
                raise SystemExit(f"hash mismatch {path}: {algo} {got} != {want}")
    return path

def version_json():
    m = fetch("https://piston-meta.mojang.com/mc/game/version_manifest_v2.json", f"{CACHE}/manifest.json")
    v = next(v for v in json.load(open(m))["versions"] if v["id"] == MC)
    return json.load(open(fetch(v["url"], f"{CACHE}/{MC}.json", sha1=v["sha1"])))

def server_jar():
    d = version_json()["downloads"]["server"]
    return fetch(d["url"], f"{CACHE}/server-{MC}.jar", sha1=d["sha1"])

class Rcon:
    def __init__(self, port=25575, password="t"):
        self.s = socket.create_connection(("127.0.0.1", port), timeout=600)
        self.n = 0
        if self._req(3, password)[0] == -1:
            raise RuntimeError("rcon auth failed")

    def _send(self, kind, body):
        self.n += 1
        data = struct.pack("<ii", self.n, kind) + body.encode() + b"\0\0"
        self.s.sendall(struct.pack("<i", len(data)) + data)
        return self.n

    def _recv(self):
        def exact(k):
            b = b""
            while len(b) < k:
                c = self.s.recv(k - len(b))
                if not c:
                    raise RuntimeError("rcon closed")
                b += c
            return b
        data = exact(struct.unpack("<i", exact(4))[0])
        rid, _ = struct.unpack("<ii", data[:8])
        return rid, data[8:-2]

    def _req(self, kind, body):
        self._send(kind, body)
        rid, out = self._recv()
        if len(out) >= 4000:  # fragmented: send a marker and drain
            marker = self._send(100, "")
            while True:
                r2, more = self._recv()
                if r2 == marker:
                    break
                out += more
        return rid, out.decode("utf-8", "replace")

    def __call__(self, cmd):
        return self._req(2, cmd)[1]

class Server:
    def __init__(self, root="server", datapacks=(), jar=None, extra_cmd=None, props=None, mods=()):
        self.root = os.path.abspath(root)
        shutil.rmtree(self.root, ignore_errors=True)
        os.makedirs(f"{self.root}/world/datapacks")
        for dp in datapacks:
            shutil.copytree(dp, f"{self.root}/world/datapacks/{os.path.basename(dp)}")
        os.makedirs(f"{self.root}/mods")
        for m in mods:
            shutil.copy(m, f"{self.root}/mods/")
        p = {"online-mode": "false", "level-type": "minecraft\\:flat", "enable-rcon": "true",
             "rcon.password": "t", "rcon.port": "25575", "pause-when-empty-seconds": "-1",
             "difficulty": "normal", "spawn-monsters": "true", "max-tick-time": "-1",
             "sync-chunk-writes": "false", "view-distance": "8", "simulation-distance": "8",
             "generate-structures": "false", "enforce-secure-profile": "false",
             "spawn-protection": "0", "function-permission-level": "4", "broadcast-rcon-to-ops": "false"}
        p.update(props or {})
        open(f"{self.root}/server.properties", "w").write("".join(f"{k}={v}\n" for k, v in p.items()))
        open(f"{self.root}/eula.txt", "w").write("eula=true\n")
        self.cmd = extra_cmd or ["java", "-Xms2G", "-Xmx4G", "-jar", jar or server_jar(), "nogui"]
        self.log = f"{self.root}/stdout.log"
        self.proc = subprocess.Popen(self.cmd, cwd=self.root, stdout=open(self.log, "w"),
                                     stderr=subprocess.STDOUT, stdin=subprocess.PIPE)
        t = time.time()
        while True:
            txt = open(self.log, errors="replace").read()
            if "Done (" in txt and "RCON running" in txt:
                break
            if self.proc.poll() is not None or time.time() - t > 300:
                print(txt[-8000:])
                raise RuntimeError("server did not start")
            time.sleep(1)
        self.rcon = Rcon()

    def __call__(self, cmd):
        return self.rcon(cmd)

    def sprint(self, ticks, timeout=3600):
        """Run `ticks` game ticks as fast as possible and wait for the report."""
        before = open(self.log, errors="replace").read().count("Sprint completed")
        self("tick sprint %d" % ticks)
        t = time.time()
        while open(self.log, errors="replace").read().count("Sprint completed") <= before:
            if self.proc.poll() is not None or time.time() - t > timeout:
                raise RuntimeError("sprint failed")
            time.sleep(0.5)

    def stop(self):
        try:
            self("stop")
        except Exception:
            pass
        try:
            self.proc.wait(60)
        except subprocess.TimeoutExpired:
            self.proc.kill()

    def errors(self):
        return [l for l in open(self.log, errors="replace").read().splitlines()
                if ("ERROR" in l or "WARN" in l or "Exception" in l)]
