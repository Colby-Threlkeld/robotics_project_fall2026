# Icarus simulation (Webots project)

This folder is a self-contained Webots R2025a project with two demo environments:

| Environment | World | Controller | Launcher |
|---|---|---|---|
| **Forest** delivery + landing trials | `worlds/icarus_demo.wbt` | `controllers/drone_test2` | `scripts/run_trials.ps1` |
| **Urban** delivery in gusty wind | `worlds/urban_wind.wbt` | `controllers/urban_flight` | `scripts/run_urban.ps1` |

Goal: show in simulation that the Icarus goals in [docs/goals_checklist.md](docs/goals_checklist.md)
were met. Read [docs/CONTROLLER_NOTES.md](docs/CONTROLLER_NOTES.md) before changing a controller.

Run every command below from this `simulation/` folder. Controller binaries aren't committed:
build them first (see "Build the controllers" at the end).

## Folders
- worlds/      `icarus_demo.wbt` (forest: Mavic 2 Pro, red 30 cm pad, down camera, depot, tree grove, houses), `urban_wind.wbt` (city grid)
- controllers/ `drone_test2` (forest), `urban_flight` (urban). The original controller is in `../archive/`.
- logs/        `trial_plan*.csv` (inputs), `trials.csv` (results written by the controller; the committed file is a sample run)
- recordings/  filmed scenes (generated, not committed)
- scripts/     `make_trial_plan.py`, `run_trials.ps1`, `analyze_trials.py`, `make_demo.py`, `make_urban_world.py`, `run_urban.ps1`
- video/       `Icarus_demo.mp4` and `overlays/` (generated, not committed)
- setup/       `setup_windows.ps1` installs Webots, FFmpeg, Python and the Python packages
- docs/        goals checklist, controller notes (read first)

The finished demo videos are in [`../media/`](../media).

## Forest demo workflow (PowerShell, from this folder)
1. Open worlds\icarus_demo.wbt in Webots. If you change the controller, build it, then reload the
   world (Ctrl+Shift+R). Press Run: the free run is the delivery mission (depot -> through the
   trees -> vision landing on the red pad). Press C to toggle the cinematic camera.
2. Make the trial plans:      py -3.12 scripts\make_trial_plan.py
3. Run all 10 trials:         powershell -ExecutionPolicy Bypass -File scripts\run_trials.ps1 -Reset
4. Score them:                py -3.12 scripts\analyze_trials.py logs\trials.csv
5. Film the showcase:         powershell -ExecutionPolicy Bypass -File scripts\run_trials.ps1 -Showcase -Reset
   (4 landing trials + the delivery mission)
6. Assemble the video:        py -3.12 scripts\make_demo.py      (writes video\Icarus_demo.mp4)

Tip: recordings\ can get large. If this folder is inside OneDrive or Dropbox, move it out if sync is slow.

## Urban wind demo (second world)
A delivery through a city grid in gusty wind: depot -> street canyons (around a skybridge that
blocks the direct street at cruise height) -> park plaza -> vision landing on the red pad.
The backyard demo above is unchanged; this one has its own world and controller.

- World:      worlds\urban_wind.wbt (generated: edit scripts\make_urban_world.py, then `py -3.12 scripts\make_urban_world.py`)
- Controller: controllers\urban_flight (drone_test2 + building-aware planner + urban wind model)
- Run it:     powershell -ExecutionPolicy Bypass -File scripts\run_urban.ps1
              add `-Wind 8 -From 70` for a strong headwind, `-Record` to film recordings\urban_wind.mp4
- Live keys (click the 3D view): W/Q wind +/-1 m/s, E turn the wind 45 deg, G gust, C camera, SPACE emergency.

What the wind model does (all in the controller, applied as a force each step; the flight
controller is never told the wind and only reacts to the drift):
- mean wind with a city height profile (power law, exponent 0.3, 10 m reference)
- turbulence (Gauss-Markov / Dryden-like, 25% intensity) and 1-cosine gusts every 7-14 s
- building wakes: sheltered (down to 20%) but more turbulent behind a building, for ~2.5 heights
- walls: flow blowing into a wall turns along it (channeling down the street) and up
- force = 0.0075 |w| w newtons (about 0.5 N at 8 m/s)
On screen: wind at the drone and its cause (open street / building wake / wall), the push in
newtons, and the controller's learned wind trim. Wind streaks (3D view only, hidden from the
drone's cameras and depth sensor) and two windsocks show the local flow.

First load downloads the city models from GitHub (about a minute). If some buildings show up
white or missing, GitHub dropped downloads: reload the world (Ctrl+Shift+R) and they fill in.

Tested (Webots R2025a, this machine, cruise 3 m/s, 2x playback):
| Wind | Route | Landing error | Crashes | Peak wind at drone | Sim time |
|---|---|---|---|---|---|
| 5 m/s from WSW (default) | 121.5 m, around the skybridge | 2.6 cm | 0 | 8.6 m/s | 86 s (~43 s on screen) |
| 8 m/s from ENE (headwind) | same | 4.7 cm | 0 | 14.1 m/s | 88 s |

Speed limits: cruise is capped by pitch tilt (0.20 rad, the tested-stable limit); the final
landing descent is kept at 0.3/0.15 m/s because that sets the cm-level accuracy.

## Build the controllers
Webots runs each controller as a compiled `.exe` next to its source. Binaries aren't committed, so
build both once after cloning, and again after any change (then reload the world with Ctrl+Shift+R).
From `simulation/` in Git Bash, with Webots installed in its default per-user location:

```bash
W="$LOCALAPPDATA/Programs/Webots"   # or "/c/Program Files/Webots"
export PATH="$W/msys64/mingw64/bin:$PATH"
for c in drone_test2 urban_flight; do
  g++ -O2 -std=c++17 -I"$W/include/controller/cpp" -I"$W/include/controller/c" \
      controllers/$c/$c.cpp -o controllers/$c/$c.exe \
      -L"$W/lib/controller" -lCppController -lController
done
```

`make` from each controller's Webots Makefile also works when `WEBOTS_HOME` and `TMP` are set in your shell.
