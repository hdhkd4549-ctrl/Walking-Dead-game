"""Write a datapack folder from structures and functions."""
import json, os, shutil

class Pack:
    def __init__(self, root):
        shutil.rmtree(root, ignore_errors=True)
        self.root = root
        os.makedirs(root)
        json.dump({"pack": {"description": "crimson farm", "min_format": 94, "max_format": [94, 99]}},
                  open(f"{root}/pack.mcmeta", "w"))
        self.tags = {}

    def fn(self, ns, name, lines, tag=None):
        p = f"{self.root}/data/{ns}/function/{name}.mcfunction"
        os.makedirs(os.path.dirname(p), exist_ok=True)
        open(p, "w").write("\n".join(lines) + "\n")
        if tag:
            self.tags.setdefault(tag, []).append(f"{ns}:{name}")
            d = f"{self.root}/data/minecraft/tags/function"
            os.makedirs(d, exist_ok=True)
            json.dump({"values": self.tags[tag]}, open(f"{d}/{tag}.json", "w"))

    def structure(self, ns, name, world):
        return world.save_structure(f"{self.root}/data/{ns}/structure/{name}.nbt")
