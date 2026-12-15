# Icarus: vision-guided precision landing drone

Robotics, Fall 2026. Team: Colby Threlkeld, Andrew Dana, Terrel Coleman, Tuan Van Nguyen.

Icarus is a small delivery drone that finds a landing pad with its down-facing camera and lands on
it to within a few centimeters, where GPS alone misses by a meter or more. We built and tested it
in [Webots](https://cyberbotics.com) on a DJI Mavic 2 Pro model, in two environments: a **forest**
delivery route and an **urban** route through street canyons in gusty wind. The same control logic
is ported to C++ for the physical drone's Raspberry Pi Zero 2 W.

| Forest: route through the tree grove | Forest: vision lock during descent | Urban: street canyons in wind |
|---|---|---|
| ![Forest route](screenshots/forest_route.jpg) | ![Vision landing](screenshots/forest_vision_landing.jpg) | ![Urban route](screenshots/urban_route.jpg) |

**Demo videos:** [forest final demo](media/forest/forest_final_demo.mp4) ·
[urban final demo](media/urban/urban_final_demo.mp4) · [all videos](media/README.md)

## Results (Webots R2025a)

**Forest** ([controller notes](simulation/docs/CONTROLLER_NOTES.md)): 10-trial plan plus the delivery mission

| Run | Result |
|---|---|
| Vision landing, no wind (5 trials, 1–1.9 m start offset) | 0.8–2.4 cm error, mean 1.4 cm, 12–14 s to land |
| Vision landing, wind + dim light (2 trials) | mean 11.3 cm |
| Pad covered mid-descent (1 trial) | hovers, resumes, lands at 3.0 cm |
| Baseline, GPS only (2 trials) | 96 and 110 cm, 73x worse than vision |
| Delivery mission (45 m route around 70 trees) | 1.3 cm, 0 collisions |

All 11 goal checks passed with 0 crashes.

**Urban** ([simulation README](simulation/README.md#urban-wind-demo-second-world)): 121.5 m route around a skybridge

| Wind | Landing error | Crashes | Peak wind at drone |
|---|---|---|---|
| 5 m/s from WSW (default) | 2.6 cm | 0 | 8.6 m/s |
| 8 m/s headwind from ENE | 4.7 cm | 0 | 14.1 m/s |

The simulation can't show hardware goals such as the $250 cost, Pi frame rate or flight time. See
the [goals checklist](simulation/docs/goals_checklist.md).

## Repository layout

```
.
├── simulation/            Webots project: worlds, controllers, scripts, trial logs
│   ├── worlds/            icarus_demo.wbt (forest), urban_wind.wbt (urban)
│   ├── controllers/       drone_test2 (forest), urban_flight (urban)
│   ├── scripts/           trial runner, scoring, video assembly, urban world generator
│   ├── setup/             Windows setup script
│   ├── logs/              trial plans and results
│   └── docs/              goals checklist, controller notes
├── hardware/
│   └── pi_controller/     on-board C++ for the Raspberry Pi (OpenCV target detection)
├── media/                 demo videos (Git LFS)
├── docs/                  proposal decks and an index of project docs
├── archive/               the original Webots controller, kept for reference
├── build-log/             Module 1: GoPiGo build log
├── screenshots/           stills used in this README
├── notebooks/             course notebooks
└── scripts/               index of the project scripts (they live in simulation/scripts)
```

## Quick start

Requirements: Windows 10/11, [Webots R2025a](https://cyberbotics.com), Python 3.12, FFmpeg, and
[Git LFS](https://git-lfs.com) for the videos.

```powershell
git clone https://github.com/Colby-Threlkeld/robotics_project_fall2026
cd robotics_project_fall2026\simulation
powershell -ExecutionPolicy Bypass -File setup\setup_windows.ps1   # installs the tools, if needed
```

1. Build the two controllers: see [Build the controllers](simulation/README.md#build-the-controllers).
2. **Forest demo:** open `simulation/worlds/icarus_demo.wbt` in Webots and press Run. To run and
   score the landing trials:
   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts\run_trials.ps1 -Reset
   py -3.12 scripts\analyze_trials.py logs\trials.csv
   ```
3. **Urban demo:**
   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts\run_urban.ps1             # default wind
   powershell -ExecutionPolicy Bypass -File scripts\run_urban.ps1 -Wind 8 -From 70   # strong headwind
   ```
   The first load downloads the city models (about a minute). If buildings are missing, reload the
   world (Ctrl+Shift+R).

The full workflow, live keyboard controls and the wind model are in
[simulation/README.md](simulation/README.md).

## Module 1: GoPiGo robot

Exercise 0 set up this repository with the `build-log/`, `screenshots/`, `notebooks/` and `scripts/`
folders. Exercise 1, building the GoPiGo3 robot, is written up in
[build-log/README.md](build-log/README.md).
