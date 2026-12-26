# rbxsim: a simulated Roblox client for testing Brandz Hub

rbxsim runs `BrandzHub9.lua` (or 8) outside Roblox: the real Luau VM and compiler (0.751), a mock engine whose
classes, properties, events and enums come from the Roblox API dump, a Delta-style executor API, and a small
made-up Blox Fruits-like world. Scenarios use the interface with a simulated finger or mouse, farm for a few
virtual minutes, measure engine calls, or render the interface to HTML for screenshots.

What a passing run proves: the script compiles and loads, every control can be reached and used without a Lua
error, the window works on PC and phone screens, and the farm logic behaves against the fake server. What it
does not prove: anything about the real game. The world in `sim/world.luau` (remote names, quest data, mob
names, damage rules) is test data that mirrors the hub's own Config, so it cannot tell whether those paths
exist in the live game. Physics, rendering and networking are simplified.

## Build (Linux or macOS)

Needs git, CMake 3.16+ and a C++17 compiler.

```
./build.sh
```

It clones Luau 0.751 into `luau/`, then builds `build/rbxsim` and `build/luau/luau-analyze` (about 2 minutes on
4 cores). Windows with MSVC should work with the same `CMakeLists.txt` (`cmake -S . -B build` then
`cmake --build build --config Release --target rbxsim`), but that path has not been tried.

## Run

```
./run.sh boot                         # load the hub, report errors, undefined globals and global writes
./run.sh selftest                     # 46 checks of the simulator against known Roblox behavior
./run.sh sweep9                       # tap every control of every tab of the 9.x interface, then check the window
./run.sh sweep9 viewport=800x360      # the same on a phone-sized screen
./run.sh sweep9 controls=0 viewport=1920x1080 input=mouse   # only the window checks (about 30 s), with a mouse
./run.sh sweep9 only=controls tab=Farm,Sea      # only the controls of some tabs; run several of these side by side
./run.sh farm level=10 secs=300       # auto farm by level for 300 virtual seconds
./run.sh start                        # starts with saved, broken and foreign window settings; closing, restarting and turning the phone while it loads
./run.sh hop                          # the "run again after a server hop" switch: what it queues, and what that code does
./run.sh cost "states=idle;Farm/Auto farm by level=true"   # engine calls per second in each state
./run.sh dupes                        # controls that share a tab/name key
./run.sh dirtywho                     # which hub lines (or tweens) make the GUI lay itself out again, idle and farming
```

`run.sh` runs from this folder and raises the stack limit (`ulimit -s unlimited`); the hub is one 14k-line
chunk and the simulator nests metamethod calls deeply.

Options every scenario takes:

| option | meaning |
|---|---|
| `hub=<path>` | the hub file to load (default `../BrandzHub9.lua`; `sweep` defaults to `../BrandzHub8.lua`) |
| `viewport=WxH` | screen size (default 1280x720) |
| `input=mouse` | a PC with mouse and keyboard and no touch screen: the scenarios click, drag and turn the wheel. Without it the device is a touch screen, like Delta on a phone or tablet |
| `caps=name=false,...` | switch executor features off: `hook, checkcaller, gethui, files, hiddenprop, touch, prompt, click, clipboard, http, queue, fpscap, upvalues, newcclosure, identify, customasset` |
| `art=fail` or `art=slow` | the hub's own icon images never load, or load late (it then draws the icons from lines) |
| `canvasunits=local` | `ScrollingFrame.CanvasPosition` counts unscaled pixels under a `UIScale`. Roblox does not document which it is, so the window is tested both ways |
| `layoutlag=1` | scripts read positions and sizes of the last finished frame, zeros for what was just created or shown. Also undocumented, also tested both ways |
| `cov=<file>` | writes how often each line of the hub ran, one `line count` pair per row (0: never) |

Scenario options: `sweep9 tab=Farm,Info` (only these tabs), `farm level= secs= every= mode=level|any|mob
keyed=1 snap=250 dmg=40 near=8 pull=1 showcalls=StartQuest,AbandonQuest loglines=60`, `shots out=shots level=1850`.

## Screenshots

```
mkdir -p shots
./run.sh shots view=phone tabs=Info,Farm,Misc extra=popup,search,toasts,ball out=shots
./run.sh shots view=pc tabs=Info,Farm out=shots          # the same window, on 1280x720
./run.sh splash viewport=800x360 prefix=loading out=shots times=0.4,2.0,3.6   # the loading screen; skip=1.2 taps Skip
npm install playwright && npx playwright install chromium
node shoot.js "$PWD/shots" 2
```

`shots` writes one HTML page per view, `shoot.js` turns each into a PNG at the given pixel ratio. `shots check=1`
also lists every text that does not fit its box. The HTML painter (`sim/render.luau`) handles frames, corners,
strokes, gradients, text, clipping and the hub's own images; other images are placeholders.

Text is measured with the real letter widths of Montserrat (what Roblox draws for the Gotham fonts) and Inconsolata
(for Code), and `TextSize` is the height of a line, as in Roblox. For screenshots with the same letters, put
`montserrat-latin-<400|500|600|700|900>-normal.woff2` and `inconsolata-latin-400-normal.woff2` (Fontsource, OFL) in a
folder and add `fonts=<folder>`; otherwise the page uses whatever is installed.

## Files

| file | what it is |
|---|---|
| `host/rbxsim.cpp` | the C++ host: Luau VM, compiler and a few host functions (read file, clock, compile) |
| `sim/main.luau` | entry point; builds the client, then runs the scenario |
| `sim/core.luau` | virtual clock, task scheduler, signals, error capture |
| `sim/instance.luau`, `sim/apidata.luau` | instances checked against the API dump (`apidata.luau` is generated by `gen_apidata.py` from Roblox-Client-Tracker's `Full-API-Dump.json`, version in `version.txt`) |
| `sim/datatypes.luau`, `sim/enum.luau` | Vector3, CFrame, UDim2, Color3 and the other value types; enums |
| `sim/services.luau`, `sim/parts.luau` | services and class behaviors (Players, RunService, TweenService, Humanoid, GUI objects, ...) |
| `sim/layout.luau`, `sim/input.luau` | GUI layout (list layouts, padding, AutomaticSize, scrolling) and touch, mouse and keyboard input |
| `sim/executor.luau`, `sim/env.luau` | the executor API with switchable capabilities; the global environments |
| `sim/world.luau` | the fake server and world (test data only) |
| `sim/ui.luau`, `sim/report.luau`, `sim/render.luau` | GUI driver (finger or mouse), shared reporting, HTML painter |
| `sim/scenarios/*.luau` | the scenarios listed above |

## Results for BrandzHub9.lua at this commit

All runs in the simulator only; nothing here was run in Roblox or Delta.

| check | result |
|---|---|
| `boot`, also with `art=fail` and `art=slow` | 0 uncaught errors, no undefined global reads, no global writes |
| `selftest` | 46 of 46 |
| `sweep9 only=controls`: finger at 800x360, `input=mouse` at 1280x720, and with every executor feature off | each time 602 controls used, 0 unreachable, 132 sections folded, 87 slider values typed, 0 uncaught errors |
| `sweep9 controls=0` at 390x760, 667x375, 800x360, 1024x768, 1280x720, 1920x1080 and 2560x1440, with a mouse on the three largest, plus `canvasunits=local`, `layoutlag=1` and every executor feature off | all window checks pass: 91 with a finger, 88 with a mouse (no fly buttons to hold there, but hovering) |
| `start`, phone and PC | 37 of 37 |
| `hop` | 10 of 10 |
| `farm level=10 secs=300` | level 10 to 134, 0 errors; with every executor feature off 10 to 70 in 150 s |
| `farm level=20 secs=90` | level 20 to 58; finishes a half-done Gorilla quest before it takes the boss quest |
| `cost`, idle | FindFirstChild 1750 to 547 calls/s, FindFirstChildOfClass 1692 to 514 (8.0 to 9.1) |
| `cost`, farming | FindFirstChild 2016 to 1276 calls/s, FindFirstChildOfClass 1747 to 1025 |
| `dupes` | 0 duplicate keys |

These switches refuse with a message, by design: Ctrl+click teleport on a touch device, Spectate (needs a locked target),
Auto farm the selected boss and HUNT (need a pick first). Without executor features also Remote logger, Silent aim,
Learn giver positions and Record remote calls (they need hooks).
