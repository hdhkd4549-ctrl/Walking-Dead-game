"""Pipeline smoke test."""
import subprocess, sys, os
sys.path.insert(0, "ci"); import mc
jar = mc.server_jar()
subprocess.run(["java", "-DbundlerMainClass=net.minecraft.data.Main", "-jar", jar, "--reports"], cwd="cache", check=True, capture_output=True)
os.system("cp cache/generated/reports/blocks.json out/blocks.json")
s = mc.Server()
print(s("version")); print(s("tick query"))
s.sprint(1200); print(s("tick query"))
s.stop()
print("\n".join(s.errors()[:20]))
