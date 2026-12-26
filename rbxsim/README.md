# rbxsim

A small fake Roblox client in plain Luau, used to load BrandzHub and drive it through its own controls.

    python3 rbxsim/run.py BrandzHub10.lua --luau /path/to/luau

Get `luau` from https://github.com/luau-lang/luau/releases (luau-ubuntu.zip / luau-windows.zip). Exit code 1 means a test failed.

Files:
- `runtime.luau`: datatypes (Vector3, CFrame, UDim2, Color3, Enum, ...), Instances, signals, a 60 fps frame scheduler
  (task.wait / spawn / delay, Stepped -> physics -> Heartbeat), tweens, JSON, an in-memory file system, and the executor
  functions the hub detects (getgenv, isnetworkowner, sethiddenproperty, writefile...). No hookmetamethod, no HTTP.
- `world.luau`: a made-up Blox Fruits-like place (player, tools, mobs with simple AI and network ownership, Modules.Net
  RegisterAttack / RegisterHit / seed, a keyed remote, CommF_, gifts with elves, a server movement check) and the
  "server" rules in `SIM.rules`.
- `tests.luau`, `christmas.luau`, `travel.luau`, `features.luau`: the checks (God mode pacing against a flood rule,
  One Click level boost, teleport and reset with island respawns, boat fly, the Sea tab: buying, sitting, sailing,
  fights on sea mobs, sea beasts and enemy boats, bringing every kind of mob).
- Invented rules added for 9.2g, all made up and none measured in Roblox: a seat weld (you and the boat move
  together), Humanoid.Sit = false stands you up, VehicleSeat Throttle/Steer written by the joystick,
  VirtualInputManager key events recorded in `SIM.keyEvents`, `SIM.rules.respawnAtSpawnPoint` with a
  `SetSpawnPoint` CommF_ command, and `SIM.rules.teamBoats` (the dealer refuses the other team's boats).

What it proves: the hub loads without errors, its switches do what they say, the hit storm, freeze, travel and gift loops
behave sensibly under each rule. What it does not prove: anything about the real game. Every rule in `SIM.rules`
(what counts as a hit, damage, hit budgets, who simulates mobs, the speed check) is invented; the real values are unknown.
