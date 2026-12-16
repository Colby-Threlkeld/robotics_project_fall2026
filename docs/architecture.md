# Architecture

## Contents

- [Overview](#overview)
- [Simulation controllers](#simulation-controllers)
  - [Control loop](#control-loop)
  - [Landing state machine](#landing-state-machine)
  - [Mission planning and obstacle sensing](#mission-planning-and-obstacle-sensing)
  - [Urban wind model](#urban-wind-model-urban_flight-only)
  - [Why Supervisor controllers](#why-supervisor-controllers)
- [Trial pipeline](#trial-pipeline)
- [On-board controller](#on-board-controller)

## Overview

Icarus has two runtimes that share one control design:

- **Simulation** (`simulation/`): two Webots controllers that fly a Mavic 2 Pro model, plus the
  Python and PowerShell tooling that plans, runs and scores trials. The results in the README come
  from here.
- **On-board** (`hardware/pi_controller/`): a C++/OpenCV port of the landing logic for a
  Raspberry Pi Zero 2 W. It detects the pad and runs the state machine. Motor output is still a
  placeholder because the airframe hasn't been built.

```mermaid
flowchart LR
    subgraph Tooling["simulation/scripts (host)"]
        plan[make_trial_plan.py] -->|logs/trial_plan*.csv| run[run_trials.ps1 / run_urban.ps1]
        world[make_urban_world.py] -->|worlds/urban_wind.wbt| run
    end
    subgraph Webots["Webots R2025a"]
        ctrl[Controller<br/>drone_test2 / urban_flight]
        sim[(World + Mavic 2 Pro)]
        ctrl <-->|sensors / motor commands| sim
        ctrl -->|Supervisor: place drone,<br/>wind, light, ground truth| sim
    end
    run -->|env vars ICARUS_*| ctrl
    ctrl -->|logs/trials.csv| score[analyze_trials.py]
    ctrl -->|recordings/*.mp4| demo[make_demo.py]
    score -->|video/overlays| demo
```

## Simulation controllers

Each controller is a single C++17 file built against the Webots C++ API. There is no shared library
between them: `urban_flight.cpp` started as a copy of `drone_test2.cpp` and adds the city planner and
wind model. Fixes to the shared landing logic need to be made in both.

`drone_test2.cpp` is laid out in fixed sections, in this order. `urban_flight.cpp` follows the
same order, with an extra urban wind model section before `main()`.

| Section | Responsibility |
|---|---|
| Tunables | All gains, speeds, heights, timeouts and sensor rates as named constants |
| Trial plan | `loadTrial()`: reads the next row of `logs/$ICARUS_PLAN` and advances a counter file |
| Obstacles + planner | Obstacle extraction from the world, `planRoute()` (A*), route following |
| Control helpers | Acceleration-to-attitude mapping, position hold (PID), HUD text, camera helpers |
| `main()` | Device setup, trial setup, then the per-step loop: sense → estimate → state machine → actuate → log |

### Control loop

The loop has three layers, each with its own rate:

1. **Vision** (`downcam`, every 32 ms, about 30 fps like the Pi camera). The detector marks pad
   pixels with a red-ratio test, which works regardless of brightness. It finds their centroid,
   then removes the drone's current roll and pitch (from the IMU) to get the pad's true direction.
   It projects that onto the ground to give a world-frame pad position. Fixes are filtered with
   outlier rejection into one estimate.
2. **Position** (every simulation step). A PID on the position error to the pad estimate (or the
   next route waypoint) outputs a desired horizontal acceleration. Gains: `KP_POS 2.6`, `KD_POS 3.2`
   and `KI_POS 1.2`. The integral term is what trims out steady wind; neither controller is told
   the wind.
3. **Attitude command.** Acceleration maps to pitch and roll commands, capped at 0.17 rad pitch and
   0.12 rad roll (0.20 rad pitch in the urban controller). Commands are slew-limited
   (`CMD_SLEW = 6` units/s), because step changes excited a wobble that flipped the drone in testing.

Height uses its own PID with vertical-speed damping.

### Landing state machine

```mermaid
stateDiagram-v2
    [*] --> TAKEOFF
    TAKEOFF --> SEARCH: at search height (1.5 m)
    SEARCH --> ALIGN: pad detected
    ALIGN --> DESCEND: within 15 cm and slow
    DESCEND --> FINAL: camera below 0.3 m
    FINAL --> LANDED: ground contact
    ALIGN --> ABORT: pad lost 0.5 s
    DESCEND --> ABORT: pad lost 0.5 s
    ABORT --> ALIGN: pad reacquired
    ABORT --> EMERGENCY: not reacquired in 8 s
    EMERGENCY --> LANDED: 0.4 m/s descent
```

While in DESCEND, a gate checks the position error, smoothed over 0.8 s, against a funnel that
narrows from 12 cm to 5 cm as the drone gets lower. When the error is outside the funnel, the
descent pauses rather than continuing off-center. Gusts then cost time, not accuracy. Touchdown is
detected from ground contact. The motors then ramp down over 0.5 s, and the landing error is
measured 1 s later from simulator ground truth.

### Mission planning and obstacle sensing

On a free run, or a `mission` trial, the drone flies from the depot to the landing area first:

- **Map.** The forest controller reads the trees in the world's `DEF OBSTACLES` group as circles
  (trunk position + radius). The urban controller reads building footprints, the skybridge's box
  and trees, but only those that reach cruise height (10 m).
- **Planner.** A* on a 0.25 m grid. Each obstacle is inflated by a safety margin (0.85 m forest,
  1.6 m urban, to leave room for gusts). Cells near obstacles cost extra, so the path keeps clear
  where it can. The path is then shortened with line-of-sight smoothing.
- **Live sensing.** The forward range finder (`frontdepth`, 160×120 at about 10 Hz) checks a
  1.2 m-wide corridor 1.5–3 m ahead. Anything inside it closer than 3 m slows the drone and pushes
  it sideways. The plan comes from the map; the depth sensor is a safety layer on top of it.

Moving trees in the world moves the route; there is no hard-coded path.

### Urban wind model (`urban_flight` only)

Wind is applied each step as an external force on the drone body: `F = 0.0075 · |w| · w` newtons,
about 0.5 N at 8 m/s. The local wind `w` combines:

- a mean wind with a power-law height profile (exponent 0.3, 10 m reference), set by
  `ICARUS_WIND` and `ICARUS_WIND_FROM`
- Gauss-Markov (Dryden-like) turbulence: 25% intensity, 15 m length scale
- discrete 1-cosine gusts every 7–14 s
- building wakes: sheltered down to 20% of the free-stream speed but more turbulent, for about
  2.5 building heights downwind
- wall interaction: flow into a wall turns along it (street channeling) and upward

The HUD shows the wind at the drone, its cause (open street, wake or wall) and the controller's
learned trim. The wind streaks are hidden from the drone's cameras and depth sensor, so they can't
leak information to the controller.

### Why Supervisor controllers

Both controllers run as Webots Supervisors rather than plain robot controllers, so one process can
also act as the test harness:

- place the drone at each trial's start pose
- apply wind and dim lighting, and hide the pad
- read ground truth for scoring

Between trials the controller reloads the world (`worldReload()`), which also restarts the
controller. An earlier version used `simulationReset()`, which doesn't restart controllers; the old
and new controller then fought over the drone and trials lost their results.

## Trial pipeline

| Stage | Input | Output |
|---|---|---|
| `make_trial_plan.py` (seed 2026) | none | `logs/trial_plan.csv` (10 trials), `logs/trial_plan_showcase.csv` (5) |
| `run_trials.ps1` | plan name via `ICARUS_PLAN`, `ICARUS_BATCH=1` | Webots runs one trial per world load |
| Controller | one plan row per load; `logs/<plan>.counter` tracks progress | one CSV row per trial; `recordings/trial_*.mp4` when `record=1` |
| `analyze_trials.py` | `logs/trials.csv` | goal table on stdout, `video/overlays/results.json`, `error_hist.png` |
| `make_demo.py` | recordings + overlays | `video/Icarus_demo.mp4` |

If a trial ever leaves no result, the next world load runs it once more (`logs/<plan>.retry`).
Column definitions are in [reference.md](reference.md#data-files).

## On-board controller

`hardware/pi_controller/` is the start of the physical drone's software: OpenCV camera capture, a
red-color stand-in for the planned ArUco detector, and a state machine. The flight controller and
sensor interfaces are placeholders, so it doesn't command motors yet. It follows the original
simulation controller (`archive/drone_test2_original.cpp`), not the tuned controllers above.

The implemented-versus-planned breakdown, the current state machine and the planned on-board
pipeline (ArUco, Kalman estimator, MAVLink) are in [hardware.md](hardware.md).
