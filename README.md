# Icarus

![Icarus: a drone flies its route from the depot past a forest and city, locks onto the landing pad with its down camera and lands 1.3 cm from center](media/icarus_hero.svg)

**Vision-guided precision landing for a delivery drone.**

![Webots R2025a](https://img.shields.io/badge/Webots-R2025a-red)
![C++17](https://img.shields.io/badge/C%2B%2B-17-blue)
![Python 3.12](https://img.shields.io/badge/Python-3.12-blue)
![Platform: Windows](https://img.shields.io/badge/platform-Windows-lightgrey)
[![CI](https://github.com/Colby-Threlkeld/robotics_project_fall2026/actions/workflows/ci.yml/badge.svg)](https://github.com/Colby-Threlkeld/robotics_project_fall2026/actions/workflows/ci.yml)

Icarus flies a delivery route around obstacles, then switches to a downward-facing camera to find
a landing pad and touch down on it. GPS alone puts a small drone within meters of its target.
Icarus closes that gap with closed-loop visual servoing and lands within a few centimeters.

The landing system is developed and evaluated in [Webots](https://cyberbotics.com) on a DJI Mavic 2
Pro model, in a forest environment and an urban environment with modeled wind. The physical drone,
a sub-$250 quadcopter with a Raspberry Pi Zero 2 W, is at the design and early-software stage.

> **Project status:** the simulation is complete and evaluated. The on-board software
> ([`hardware/pi_controller`](hardware/pi_controller)) builds and runs camera-based target
> detection, but it doesn't command motors yet, and the airframe hasn't been built or flown.
> All results below are from simulation.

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

- [Problem and objectives](#problem-and-objectives)
- [Features](#features)
- [Technology](#technology)
- [Architecture](#architecture)
- [Results](#results)
- [Limitations](#limitations)
- [Getting started](#getting-started)
- [Usage](#usage)
- [Testing and evaluation](#testing-and-evaluation)
- [Repository structure](#repository-structure)
- [Documentation](#documentation)
- [Roadmap](#roadmap)
- [Contributors and acknowledgments](#contributors-and-acknowledgments)
- [Contributing](#contributing)
- [License](#license)

## Problem and objectives

Delivery drones that rely on GPS alone miss the drop-off spot. Phone-grade GPS is accurate to about
4.9 m (95%, open sky), while a doorstep target is about 1 m wide. Under a standard error model, a
GPS-only touchdown lands within 0.5 m of its target only about 3% of the time. RTK GPS reaches
centimeters, but the receiver board alone costs about $260.

Icarus is a low-cost alternative: a down-facing camera and a printed landing pad handle the last
meter, with no extra positioning hardware. The project's targets, set in the proposal:

| Goal | MVP | Final |
|---|---|---|
| Start offset from the pad | 1 m | 1–2 m |
| Mean landing error | ≤ 20 cm | ≤ 10 cm |
| Trials on the 30 × 30 cm pad | ≥ 70 % | ≥ 90 % |
| Improvement over GPS-only descent | reported | ≥ 5x |
| Crashes | 0 | 0; lost pad → hover within 1 s |
| Robustness | n/a | ≤ 15 cm mean with wind and dim light |

The simulation goes beyond the proposal's scope. It adds obstacle-aware routing from a depot to the
landing area (the proposal ruled out en-route detect-and-avoid) and a city environment with modeled
wind.

## Features

What the simulation controllers implement:

- **Tilt-compensated visual servoing.** The camera is fixed to the body, so the drone's own roll and
  pitch shift the pad in the image. IMU angles are removed before the pad offset is computed. Each
  detection becomes a ground-plane pad estimate, filtered with outlier rejection, and the drone
  flies to that estimate instead of chasing noisy pixel errors.
- **Lighting-independent detection.** The red pad is detected with a color-ratio test rather than
  absolute brightness, so it holds up in dim light.
- **Funnel-gated descent.** The drone descends only while a 0.8 s smoothed position error stays
  inside a funnel that narrows from 12 cm to 5 cm. Gusts pause the descent instead of pushing the
  drone off the pad.
- **Safe failure modes.** If the pad is lost for 0.5 s, the drone hovers. It resumes if the pad
  reappears; after 8 s it starts a controlled emergency descent. A manual emergency landing is on
  the space bar.
- **Obstacle-aware routing.** A* with line-of-sight smoothing plans around obstacles read from the
  world, and a forward depth camera adds a live avoidance layer.
- **Urban wind model.** A power-law height profile, Dryden-like turbulence, gusts, building wakes
  and wall channeling, applied as a force. The controller is never told the wind; it only reacts to
  drift.
- **Automated, reproducible trials.** A seeded trial plan runs headlessly, ground-truth results are
  logged to CSV, and a scorer checks them against the proposal's goals.

## Technology

| Area | Technology |
|---|---|
| Simulation | Webots R2025a; DJI Mavic 2 Pro model; Webots PROTO assets for trees, buildings and roads |
| Flight controllers | C++17 on the Webots C++ API (Supervisor) |
| Tooling | Python 3.12 (pandas, matplotlib, Pillow), PowerShell launchers, FFmpeg |
| On-board software | C++17, OpenCV 4, CMake; target: Raspberry Pi Zero 2 W |
| CI | GitHub Actions on Ubuntu 24.04: ruff, reproducibility checks, all three builds |
| Demo site | GitHub Pages |

## Architecture

```mermaid
flowchart LR
    plan[make_trial_plan.py] -->|trial plan CSV| run[run_trials.ps1 / run_urban.ps1]
    run -->|ICARUS_* env vars| ctrl
    subgraph Webots
        ctrl[Controller<br/>drone_test2 / urban_flight] <-->|cameras, depth, GPS, IMU / motor commands| sim[(World + Mavic 2 Pro)]
    end
    ctrl -->|trials.csv| score[analyze_trials.py]
    ctrl -->|recordings| demo[make_demo.py]
    score --> demo
```

Each controller runs three layers:
- **Vision** at about 30 fps: pad detection and a ground-plane estimate
- **Position control** every step: a PID to the pad or the next waypoint; its integral term trims
  out steady wind
- **Attitude commands:** tilt-capped and slew-limited

A state machine sequences takeoff, search, alignment, gated descent and touchdown:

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

The controllers run as Webots Supervisors, so the same process can also be the test harness: it
places the drone, applies wind and lighting, hides the pad and reads ground truth. The details and
design decisions are in [docs/architecture.md](docs/architecture.md).

## Results

All results are from simulation in Webots R2025a. Landing error is measured from simulator ground
truth (drone center to pad center), 1 s after touchdown.

**Forest: 10-trial plan plus the delivery mission**

| Scenario | Landing error | Notes |
|---|---|---|
| Vision, calm (5 trials, 1–1.9 m start) | 0.8–2.4 cm (mean 1.4 cm) | 12–14 s to land |
| Vision, wind + dim light (2 trials) | 8.1 cm, 14.5 cm | |
| Vision, pad covered mid-descent (1 trial) | 3.0 cm | Hovered, reacquired, resumed |
| Baseline, GPS only (2 trials) | 96 cm, 110 cm | 73x worse than vision |
| Delivery mission (45 m, about 70 trees) | 1.3 cm | 0 collisions; closest pass 0.70 m from a trunk |

All 11 goal checks passed, with 0 crashes.

**Urban: 121.5 m route around a skybridge**

| Wind | Landing error | Peak wind at drone | Crashes |
|---|---|---|---|
| 5 m/s from WSW (default) | 2.6 cm | 8.6 m/s | 0 |
| 8 m/s from ENE (headwind) | 4.7 cm | 14.1 m/s | 0 |

## Limitations

- **Simulation only.** No physical flight or bench-test results exist. Hardware goals (Pi Zero
  frame rate, command latency, flight time, the $250 cost) haven't been tested; see
  [docs/hardware.md](docs/hardware.md).
- **Red pad instead of ArUco.** The simulation detects a plain red pad by color. The proposal's
  nested ArUco tags and solvePnP pose haven't been implemented.
- **Small samples.** The plan has 5 nominal vision trials (the proposal's final protocol calls for
  30), so the success rates are coarse.
- **Modeled disturbances.** Wind is an applied force, not aerodynamics, and the simulated drone is a
  Mavic 2 Pro, not the planned 3-inch quad.
- **On-board software is early.** The Pi program detects the target and runs a state machine. It
  has no flight-controller link, sensor input, estimator or logging, and it isn't yet aligned
  with the tuned simulation controllers.
- **Duplicated landing code.** The two simulation controllers share their landing logic by copy, so
  fixes have to be applied to both.

How the simulation differs from the proposal's test protocol is covered in
[docs/testing.md](docs/testing.md#how-the-simulation-differs-from-the-proposals-protocol).

## Getting started

**Requirements:** Windows 10/11, [Webots R2025a](https://cyberbotics.com), Python 3.12, FFmpeg
(for the demo video only).

```powershell
git clone https://github.com/Colby-Threlkeld/robotics_project_fall2026.git
cd robotics_project_fall2026\simulation
powershell -ExecutionPolicy Bypass -File setup\setup_windows.ps1   # installs what's missing + Python packages
```

Build both controllers (Git Bash, from `simulation/`):

```bash
W="$LOCALAPPDATA/Programs/Webots"   # or "/c/Program Files/Webots"
export PATH="$W/msys64/mingw64/bin:$PATH"
for c in drone_test2 urban_flight; do
  g++ -O2 -std=c++17 -I"$W/include/controller/cpp" -I"$W/include/controller/c" \
      controllers/$c/$c.cpp -o controllers/$c/$c.exe \
      -L"$W/lib/controller" -lCppController -lController
done
```

Then open `simulation/worlds/icarus_demo.wbt` in Webots and press Run. Linux builds, the Pi
controller and troubleshooting are in [docs/installation.md](docs/installation.md).

## Usage

From `simulation/`:

```powershell
# Forest: run the 10 landing trials headlessly, then score them
powershell -ExecutionPolicy Bypass -File scripts\run_trials.ps1 -Reset
py -3.12 scripts\analyze_trials.py logs\trials.csv

# Urban: fly the delivery mission in the default wind, or a strong headwind
powershell -ExecutionPolicy Bypass -File scripts\run_urban.ps1
powershell -ExecutionPolicy Bypass -File scripts\run_urban.ps1 -Wind 8 -From 70
```

In the 3D view:

| Key | Action |
|---|---|
| `Space` | Emergency landing |
| `C` | Toggle the follow camera |
| `W` / `Q` | Urban only: wind +1 / −1 m/s |
| `E` | Urban only: rotate the wind 45° |
| `G` | Urban only: trigger a gust |

There are no secrets or `.env` files. Behavior is set through `ICARUS_*` environment variables
(trial plan, wind, playback speed, tracing), which the launch scripts set for you. Filming, the
demo video, changing scenarios and debugging are covered in [docs/usage.md](docs/usage.md).
Every variable and data format is in [docs/reference.md](docs/reference.md).

## Testing and evaluation

- **Simulation trials** are the acceptance test. The seeded 10-trial plan has:
  - 5 calm vision trials
  - 2 with wind and dim light
  - 1 with the pad covered
  - 2 GPS-only baselines

  `analyze_trials.py` scores the results against the proposal's goals.
- **CI** runs on every push and pull request:
  - lints and byte-compiles the scripts
  - checks that the generated urban world and trial plans match their generators
  - runs the scorer on a recorded results file
  - builds both Webots controllers (against R2025a) and the Pi controller (CMake + OpenCV)
- **No unit tests.** The controllers are tested end to end in simulation.

The method, the measurements and what remains untested are in [docs/testing.md](docs/testing.md).

## Repository structure

```text
.
├── simulation/                 Webots project (run commands from here)
│   ├── worlds/                 icarus_demo.wbt (forest), urban_wind.wbt (urban, generated)
│   ├── controllers/            drone_test2 (forest), urban_flight (urban)
│   ├── scripts/                trial plans, batch runner, scoring, demo video, world generator
│   ├── logs/                   trial plans; examples/ holds a recorded results file
│   ├── setup/                  Windows setup script
│   └── requirements.txt        Python packages
├── hardware/pi_controller/     on-board C++/OpenCV program (CMake)
├── docs/                       documentation, controller notes, goals checklist, proposal decks
├── media/                      demo videos, posters, GitHub Pages demo page
├── archive/                    the original Webots controller, for reference
├── .github/                    CI workflow, issue and pull request templates
└── build-log/, screenshots/,   course Module 1 deliverables
    notebooks/, scripts/
```

## Documentation

| Document | Contents |
|---|---|
| [Installation](docs/installation.md) | Requirements, setup, builds on Windows and Linux, troubleshooting |
| [Usage](docs/usage.md) | Demos, trials, filming, controls, scenarios, debugging, output files |
| [Architecture](docs/architecture.md) | Control loop, state machine, planner, wind model, trial pipeline, design decisions |
| [Testing](docs/testing.md) | Evaluation method, results, how the simulation differs from the proposal, CI, untested goals |
| [Hardware](docs/hardware.md) | Planned drone and bill of materials, on-board design, software status, bring-up plan |
| [Development](docs/development.md) | Code organization, common changes, CI and demo site maintenance |
| [Reference](docs/reference.md) | Script options, environment variables, CSV formats, tunables, devices |

## Roadmap

- Replace the red pad with the nested ArUco marker from the proposal, in simulation and on the Pi
- Run the proposal's bench tests, starting with ArUco frame rate on the Pi Zero 2 W
- Implement the Pi's flight-controller link (MAVLink) and sensor input, then port the tuned
  simulation logic: tilt compensation, the ground-plane estimate and the funnel-gated descent
- Build the airframe, pass the 60 s hover gate, and run the 10-trial MVP protocol on hardware
- Factor the landing logic shared by the two simulation controllers into one header
- Extend the trial plan toward the proposal's 30-trial final protocol

## Contributors and acknowledgments

**Team 6, Robotics, Fall 2026.** Advisor: Prof. Yoon Jae Lee.

| Member | Role in the proposal |
|---|---|
| Colby Threlkeld | Vision (detection, camera calibration) and flight testing |
| Andrew Dana | Estimation and control |
| Terrel Coleman | Airframe build and electronics; author of the on-board C++ program ([upstream repo](https://github.com/tcoleman36-btye/Drone)) |
| Tuan Van Nguyen | On-board software: Pi software, MAVLink, logging, safety monitor |

The roles are the ones assigned in the proposal. The simulation in this repository was built on the
team's original Webots controller.

**Acknowledgments:**
- [Webots](https://cyberbotics.com) by Cyberbotics: the simulator, the Mavic 2 Pro model, and the
  PROTO assets used in both worlds
- [OpenCV](https://opencv.org): image processing in the on-board program

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for the workflow,
commit conventions and the trial evidence a controller change needs. Changes to the Pi controller
go upstream to [tcoleman36-btye/Drone](https://github.com/tcoleman36-btye/Drone) first.

## License

No license has been chosen yet, so the code is all rights reserved by its authors. Contact the team
before reusing it.
