# Icarus

![Icarus: a drone flies its route from the depot past a forest and city, locks onto the landing pad with its down camera and lands 1.3 cm from center](media/icarus_hero.svg)

**Vision-guided precision landing for a delivery drone.**

![Webots R2025a](https://img.shields.io/badge/Webots-R2025a-red)
![C++17](https://img.shields.io/badge/C%2B%2B-17-blue)
![Python 3.12](https://img.shields.io/badge/Python-3.12-blue)
![Platform: Windows](https://img.shields.io/badge/platform-Windows-lightgrey)

Icarus flies a delivery route around obstacles, then switches to a downward-facing camera to find
a landing pad and touch down on it. GPS alone puts a small drone within a meter or two of its target.
Icarus closes that gap with closed-loop visual servoing and lands within a few centimeters.

The system is developed and evaluated in [Webots](https://cyberbotics.com) on a DJI Mavic 2 Pro
model, in two environments:

- **Forest:** a 45 m route through a grove of about 70 trees, with scripted landing trials
  for wind, dim light and a covered pad.
- **Urban:** a 121 m route through street canyons, with a physics-based wind field that includes
  building wakes, gusts and channeling between buildings.

A C++ port of the control loop for the physical drone (Raspberry Pi Zero 2 W + OpenCV) is in
[`hardware/pi_controller`](hardware/pi_controller).

Robotics course project, Fall 2026. Colby Threlkeld, Andrew Dana, Terrel Coleman, Tuan Van Nguyen.

| Forest: obstacle-aware route | Forest: pad lock during descent | Urban: street-canyon route in wind |
|---|---|---|
| ![Forest route](screenshots/forest_route.jpg) | ![Vision landing](screenshots/forest_vision_landing.jpg) | ![Urban route](screenshots/urban_route.jpg) |

### Demo videos

Click a thumbnail to play it in your browser.

| Forest: final demo (0:56) | Urban: final demo (1:18) |
|---|---|
| [![Forest final demo](media/posters/forest_final_demo.jpg)](https://colby-threlkeld.github.io/robotics_project_fall2026/media/forest/forest_final_demo.mp4) | [![Urban final demo](media/posters/urban_final_demo.jpg)](https://colby-threlkeld.github.io/robotics_project_fall2026/media/urban/urban_final_demo.mp4) |

All five videos are on the [demo page](https://colby-threlkeld.github.io/robotics_project_fall2026/media/).

## Contents

- [Results](#results)
- [Features](#features)
- [How it works](#how-it-works)
- [Project structure](#project-structure)
- [Getting started](#getting-started)
- [Usage](#usage)
- [Configuration](#configuration)
- [Evaluation](#evaluation)
- [Roadmap](#roadmap)
- [Contributing](#contributing)
- [License](#license)

## Results

Landing error is measured from simulator ground truth (drone center to pad center) one second
after touchdown. All runs use Webots R2025a.

**Forest: 10-trial plan plus the delivery mission**

| Scenario | Landing error | Notes |
|---|---|---|
| Vision, calm (5 trials, 1–1.9 m start offset) | 0.8–2.4 cm (mean 1.4 cm) | 12–14 s to land |
| Vision, wind + dim light (2 trials) | 8.1 cm, 14.5 cm | |
| Vision, pad covered mid-descent (1 trial) | 3.0 cm | Hovers, reacquires, resumes |
| Baseline, GPS only (2 trials) | 96 cm, 110 cm | 73x worse than vision |
| Delivery mission | 1.3 cm | 0 collisions; closest pass 0.70 m from a trunk |

**Urban: 121.5 m route around a skybridge**

| Wind | Landing error | Peak wind at drone | Crashes |
|---|---|---|---|
| 5 m/s from WSW (default) | 2.6 cm | 8.6 m/s | 0 |
| 8 m/s from ENE (headwind) | 4.7 cm | 14.1 m/s | 0 |

How each result maps to a proposal goal is in [goals_checklist.md](simulation/docs/goals_checklist.md).

## Features

- **Tilt-compensated visual servoing.** The camera is fixed to the body, so the drone's own roll and
  pitch shift the pad in the image. IMU angles are removed before the pad offset is computed.
  Each detection becomes a ground-plane pad estimate, filtered with outlier rejection, and the
  drone flies to that estimate instead of chasing noisy pixel errors.
- **Lighting-independent detection.** Red-pad detection uses a color-ratio test rather than absolute
  brightness, so it holds up in the dim-light trials.
- **Gated descent.** The drone descends only while a 0.8 s smoothed position error stays inside a
  shrinking funnel (12 cm down to 5 cm), so gusts pause the descent instead of pulling it off the pad.
- **Safe failure modes.** If the pad is lost for 0.5 s, the drone holds its hover. It resumes if
  the pad reappears and starts a controlled emergency descent after 8 s. A manual emergency landing is on the space bar.
- **Path planning.** The planner runs A* with line-of-sight smoothing over obstacle positions read
  from the world (trees in the forest; building footprints, trees and a skybridge in the city).
  A forward depth camera adds a live avoidance layer on top of the planned route.
- **Urban wind model.** Power-law height profile, Dryden-like turbulence, 1-cosine gusts, building
  wakes and wall channeling. It's applied as a force each step, and the flight controller is never
  told the wind: it only reacts to drift.
- **Automated trials.** A batch runner executes randomized trial plans headlessly, logs one CSV row
  per trial and scores the results against the project goals.

## How it works

Both Webots controllers (`drone_test2` for the forest, `urban_flight` for the city) share the same
landing state machine:

```mermaid
stateDiagram-v2
    [*] --> TAKEOFF
    TAKEOFF --> SEARCH
    SEARCH --> ALIGN: pad detected
    ALIGN --> DESCEND: error inside funnel
    DESCEND --> FINAL: below 0.3 m
    FINAL --> LANDED: ground contact
    ALIGN --> ABORT: pad lost 0.5 s
    DESCEND --> ABORT: pad lost 0.5 s
    ABORT --> ALIGN: pad reacquired
    ABORT --> EMERGENCY: not reacquired in 8 s
    EMERGENCY --> LANDED: controlled descent
    LANDED --> [*]
```

On a free run (or a "mission" trial), the drone first flies the planned route from the depot, then
hands over to this state machine above the pad. The space bar triggers `EMERGENCY` (a controlled
descent) manually.

**Sensors used** (Mavic 2 Pro in Webots): GPS, inertial unit, gyro, a wide-FOV down camera
(`downcam`) for landing, and a forward camera with a range finder (`frontcam`, `frontdepth`,
160×120 at 10 Hz) for obstacle sensing. The controllers run as Webots Supervisors so the trial
runner can place the drone, apply wind and dim lighting, hide the pad and read ground truth.

**Design decisions** that came out of testing are recorded in
[CONTROLLER_NOTES.md](simulation/docs/CONTROLLER_NOTES.md). Examples: slew-limited tilt commands
(abrupt steps excited a wobble that flipped the drone), world reloads between trials (a
`simulationReset()` left the old controller running), and tilt caps that set the urban cruise speed.

## Project structure

```text
.
├── simulation/                 Webots project (run commands from here)
│   ├── worlds/                 icarus_demo.wbt (forest), urban_wind.wbt (urban)
│   ├── controllers/
│   │   ├── drone_test2/        forest controller: landing, mission planner, trial runner
│   │   └── urban_flight/       urban controller: drone_test2 + building-aware planner + wind model
│   ├── scripts/                trial plans, batch runner, scoring, video assembly, world generator
│   ├── logs/                   trial plans (inputs) and trial results
│   ├── setup/                  Windows setup script
│   └── docs/                   goals checklist and controller notes
├── hardware/pi_controller/     on-board C++ for the Raspberry Pi (OpenCV, CMake)
├── media/                      demo videos and the demo page (GitHub Pages)
├── docs/proposal/              project proposal decks
├── archive/                    the original Webots controller, kept for reference
└── build-log/, screenshots/,   course Module 1 deliverables
    notebooks/, scripts/
```

## Getting started

### Prerequisites

- Windows 10 or 11 (the launch scripts are PowerShell)
- [Webots R2025a](https://cyberbotics.com). Its bundled MinGW g++ compiles the controllers.
- Python 3.12 with `pandas`, `matplotlib` and `Pillow` (trial scoring and video assembly)
- FFmpeg on `PATH` (only for assembling the demo video)

### Installation

1. Clone the repository:

   ```powershell
   git clone https://github.com/Colby-Threlkeld/robotics_project_fall2026.git
   cd robotics_project_fall2026
   ```

2. Install the tools, if you don't have them yet:

   ```powershell
   winget install --id Cyberbotics.Webots -e
   winget install --id Gyan.FFmpeg -e
   py -3.12 -m pip install pandas matplotlib pillow
   ```

   `simulation/setup/setup_windows.ps1` does the same in one step. It also clones the upstream Pi
   repository into `simulation/code/`, which this repository doesn't need.

3. Build both controllers. Compiled binaries aren't committed. From `simulation/` in Git Bash:

   ```bash
   W="$LOCALAPPDATA/Programs/Webots"   # or "/c/Program Files/Webots"
   export PATH="$W/msys64/mingw64/bin:$PATH"
   for c in drone_test2 urban_flight; do
     g++ -O2 -std=c++17 -I"$W/include/controller/cpp" -I"$W/include/controller/c" \
         controllers/$c/$c.cpp -o controllers/$c/$c.exe \
         -L"$W/lib/controller" -lCppController -lController
   done
   ```

   Webots loads a controller only when the world loads. After rebuilding, reload the world
   (Ctrl+Shift+R).

## Usage

Run all commands from the `simulation/` folder.

### Forest demo

Open `worlds/icarus_demo.wbt` in Webots and press Run. A free run flies the full delivery mission:
takeoff from the depot, the planned route through the trees, then a vision landing. It plays at
1.5x real time.

To run the scripted landing trials headlessly and score them:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\run_trials.ps1 -Reset
py -3.12 scripts\analyze_trials.py logs\trials.csv
```

`-Reset` starts the plan from trial 1. `-Showcase` runs a filmed plan of four landing trials and
the mission, writing clips to `recordings/`. `scripts\make_demo.py` then assembles them into
`video\Icarus_demo.mp4`.

### Urban demo

```powershell
powershell -ExecutionPolicy Bypass -File scripts\run_urban.ps1                     # 5 m/s from WSW
powershell -ExecutionPolicy Bypass -File scripts\run_urban.ps1 -Wind 8 -From 70    # strong headwind
powershell -ExecutionPolicy Bypass -File scripts\run_urban.ps1 -Record             # film to recordings\urban_wind.mp4
```

`-From` is the compass direction the wind blows from, in degrees. The first load downloads the
city models from GitHub (about a minute). If buildings appear white or missing, reload the world.
The world file is generated: edit `scripts/make_urban_world.py` and run it to regenerate
`worlds/urban_wind.wbt`.

### Keyboard controls

Click the 3D view first.

| Key | Action | World |
|---|---|---|
| `Space` | Emergency landing | Both |
| `C` | Toggle the follow camera | Both |
| `W` / `Q` | Wind +1 / −1 m/s | Urban |
| `E` | Rotate the wind 45° | Urban |
| `G` | Trigger a gust | Urban |

## Configuration

The controllers read these environment variables. The launch scripts set the common ones.

| Variable | Effect |
|---|---|
| `ICARUS_PLAN` | Trial plan file in `logs/`. If unset, the controller does one free run. |
| `ICARUS_BATCH` | Quit Webots when the plan or recording is done |
| `ICARUS_WIND` | Urban mean wind speed at 10 m, in m/s (default 5) |
| `ICARUS_WIND_FROM` | Urban wind direction, compass degrees (default 250) |
| `ICARUS_RECORD` | Urban: record the free run to `recordings/urban_wind.mp4` |
| `ICARUS_SPEED` | Playback speed multiplier (`1` for real time) |
| `ICARUS_TRACE` | Write a per-step flight trace (CSV) to this path |
| `ICARUS_STDOUT` | Redirect controller console output to this file |
| `ICARUS_SNAP` | Save a 3D-view JPEG every 0.5 s to this folder |

Flight parameters (`CRUISE_SPEED`, `CRUISE_H`, `WIND_FORCE_N`, `PLAYBACK_SPEED`) are constants at
the top of each controller.

## Evaluation

The project is evaluated through simulation trials rather than unit tests.
`scripts/make_trial_plan.py` writes a 10-trial plan to `logs/trial_plan.csv`:

- 5 calm vision trials
- 2 vision trials with wind and dim light
- 1 vision trial with the pad covered mid-descent
- 2 GPS-only baseline trials

Start offsets are 1–2 m from the pad, in random directions. `run_trials.ps1` runs the plan in Webots batch mode,
reloading the world between trials so each one gets a fresh controller.
`analyze_trials.py` reads the results and reports:

- landing error and on-pad rate (≤ 10 cm)
- acquisition and landing times
- the improvement over the baseline

It checks each against its proposal target (for example, mean error ≤ 10 cm and a ≥ 5x
improvement over baseline), then writes `video/overlays/results.json` and an error histogram.

## Roadmap

- Replace the red pad with the nested ArUco marker from the proposal
- Fly the Pi controller on the physical airframe. Its flight-controller module is still a placeholder.
- Bench-test the hardware goals the simulation can't cover: frame rate and command latency on the
  Pi Zero 2 W, flight time, and the $250 bill of materials

## Contributing

This is a course project, but issues and pull requests are welcome. Make Pi controller changes in
the upstream repository, [tcoleman36-btye/Drone](https://github.com/tcoleman36-btye/Drone), first.
For controller changes, rebuild, re-run the trial plan and include the `analyze_trials.py` output
in the pull request.

## License

No license has been chosen yet, so the code is all rights reserved by its authors. Contact the team before reusing it.
