# Testing and evaluation

How Icarus is evaluated, what has been measured, and what hasn't.

> **Every result in this repository comes from simulation** (Webots R2025a). No physical flight or
> bench test results are recorded here; see [hardware.md](hardware.md) for the status of the
> physical drone.

## Contents

- [Overview](#overview)
- [Simulation evaluation](#simulation-evaluation)
- [Results](#results)
- [How the simulation differs from the proposal's protocol](#how-the-simulation-differs-from-the-proposals-protocol)
- [Automated checks (CI)](#automated-checks-ci)
- [Testing a change](#testing-a-change)
- [Not yet tested](#not-yet-tested)

## Overview

| Layer | What it verifies | How to run it |
|---|---|---|
| Simulation trials | Landing accuracy, success rate, timing, safety and robustness against the proposal's goals | `run_trials.ps1` + `analyze_trials.py` |
| Mission runs | Obstacle-aware routing and landing in both environments | Free runs in Webots, `run_urban.ps1` |
| CI | Scripts lint and run; generated files match their generators; all three programs compile | Every push and pull request to `main` |

There is no unit-test suite. The controllers are single-file Webots programs, and they are
exercised end to end in simulation.

## Simulation evaluation

### Trial plan

`scripts/make_trial_plan.py` (seed 2026) writes the 10-trial plan in `logs/trial_plan.csv`:

| Trials | Controller | Start offset | Conditions | Purpose |
|---|---|---|---|---|
| 2 | vision | 1.0 m | calm | MVP accuracy set |
| 3 | vision | 1–2 m | calm | Final accuracy set |
| 2 | baseline | 1–2 m | calm | GPS-only comparison |
| 2 | vision | 1–2 m | wind + dim light | Robustness |
| 1 | vision | 1–2 m | pad covered mid-descent | Lost-pad safety |

Start directions and headings are random, but fixed by the seed. Each trial is a fresh world load,
so no state carries over between trials.

### What each controller mode does

- **Vision:** the full landing pipeline. Search at 1.5 m, then visual alignment, funnel-gated
  descent and touchdown ([architecture.md](architecture.md#landing-state-machine)).
- **Baseline:** a GPS-only descent. The drone flies to the pad position plus a fixed random error
  (2 m 1σ per axis, from the proposal's 4.9 m 95% figure) and descends without the camera.
- **Wind** (forest): a 0.5 N disturbance force, about 1 m/s² on the Mavic. **Dim light:** the sun
  and sky are dimmed. The detector's color-ratio test is what keeps working in the dark.
- **Covered pad:** the pad is hidden mid-descent to force the ABORT path, then shown again.

### Measurements

All measurements come from simulator ground truth through the Supervisor API, not from the drone's
own estimate:

| Metric | Definition |
|---|---|
| Landing error | Horizontal distance from drone center to pad center, 1 s after touchdown |
| On pad | Landing error ≤ 10 cm (the proposal's per-trial bound for keeping the airframe on the 30 cm pad) |
| Acquisition time | Search start to first confirmed pad lock |
| Landing time | Pad lock to touchdown |
| Abort time | Pad covered to entering ABORT |
| Crash | Roll or pitch over 1.2 rad (airframe flipped) |

### Scoring

`analyze_trials.py` checks the results against the proposal's success criteria (slide 11).
"Nominal" means calm vision trials with the pad visible.

| Goal | Target | Trials used |
|---|---|---|
| MVP mean error | ≤ 20 cm | nominal, 1 m start |
| MVP on-pad rate | ≥ 70 % | nominal, 1 m start |
| Final mean error | ≤ 10 cm | all nominal |
| Final on-pad rate | ≥ 90 % | all nominal |
| Improvement vs open loop | ≥ 5x | baseline mean ÷ nominal mean |
| Acquisition time (worst) | ≤ 3 s | nominal |
| Landing time (worst) | ≤ 20 s | nominal |
| Crashes | 0 | all |
| Lost-pad abort within 1 s | 100 % | covered pad |
| Wind / dim-light mean error | ≤ 15 cm | robustness |

## Results

These numbers come from the tuned controllers, as recorded in
[controller-notes.md](controller-notes.md) and the urban test log. The raw results files from these
runs aren't in the repository; rerun the plan to reproduce them.

### Forest: 10-trial plan plus the delivery mission

| Scenario | Result |
|---|---|
| Vision, calm (5 trials, 1–1.9 m start) | 0.8–2.4 cm, mean 1.4 cm; 12–14 s to land |
| Vision, wind + dim light (2) | 8.1 cm and 14.5 cm (mean 11.3 cm) |
| Covered pad (1) | Hovered, resumed when the pad returned, landed at 3.0 cm |
| Baseline, GPS only (2) | 96 cm and 110 cm, 73x worse than vision |
| Delivery mission | 1.3 cm; 0 collisions; closest pass 0.70 m outside a trunk's radius |

All 11 goal checks passed, with 0 crashes.

### Urban: delivery mission in wind

| Wind | Route | Landing error | Crashes | Peak wind at drone | Simulated time |
|---|---|---|---|---|---|
| 5 m/s from WSW (default) | 121.5 m, around the skybridge | 2.6 cm | 0 | 8.6 m/s | 86 s |
| 8 m/s from ENE (headwind) | same | 4.7 cm | 0 | 14.1 m/s | 88 s |

### The example results file

`logs/examples/trials_2026-12-13.csv` is an **earlier run, recorded before the controller was
tuned**. It fails two goals (final mean error 10.3 cm, on-pad rate 87.5 %), and one trial landed at
36.7 cm. It's kept as a realistic fixture for CI's scoring test, not as evidence of current
performance.

## How the simulation differs from the proposal's protocol

The simulation follows the proposal's goals, but not every detail of its test method:

| Proposal (physical drone) | Simulation | Effect |
|---|---|---|
| Nested ArUco tags (22 cm + 7 cm) on a 30 cm pad | Plain red 30 cm pad, detected by color ratio | Detection is easier than ArUco; pose comes from the pad centroid, not solvePnP. |
| Top-down photo on a 1 cm grid | Simulator ground truth | More precise and free of photo error |
| 10 trials (MVP) / 30 trials (final) | 10-trial plan, 5 of them nominal | Fewer samples, so the rates are coarse (each nominal trial is 20 %). |
| Box fan and room lights | Force-based wind and a dimmed sun/sky | Wind is a modeled force, not real aerodynamics. |
| Custom 3-inch quad, 160° OV5647 camera | Webots Mavic 2 Pro with a wide-FOV camera | Different dynamics, size and sensor noise |
| Flight controller holds position with optical flow + ToF | The controller holds position on simulated GPS and IMU, with the camera for the pad | The physical drone's sensing chain hasn't been modeled. |

Treat the simulation results as evidence that the control design works, not as predictions of the
physical drone's accuracy.

## Automated checks (CI)

`.github/workflows/ci.yml` runs on every push and pull request to `main`, on Ubuntu 24.04:

| Job | Steps |
|---|---|
| Scripts | `ruff check --select E9,F` (syntax errors and undefined names); byte-compile; regenerate the trial plans and urban world and fail on any difference; run `analyze_trials.py` on the example file |
| Webots controllers | Download the Webots R2025a controller SDK (cached); build `drone_test2` and `urban_flight` with `-Wall` |
| Pi controller | Install CMake and OpenCV; configure and build `icarus` and `test_detection` |

CI checks that everything builds and runs. It doesn't fly the drone: Webots needs a GPU and
display, so the trials stay a manual step.

To run the script checks locally:

```bash
ruff check --select E9,F simulation/scripts
cd simulation
python scripts/make_trial_plan.py && python scripts/make_urban_world.py
git diff --exit-code --ignore-cr-at-eol -- logs worlds
python scripts/analyze_trials.py logs/examples/trials_2026-12-13.csv --out "$(mktemp -d)"
```

## Testing a change

| Change | Minimum evidence |
|---|---|
| Forest controller | Rerun the 10-trial plan with `-Reset`. Every goal that passed before must still pass. Paste the `analyze_trials.py` table into the pull request. |
| Urban controller | Fly the default wind and `-Wind 8 -From 70`; report landing error, crashes and peak wind. |
| Shared landing logic | Both of the above: the two controllers are separate files. |
| Scripts or generators | CI passes, and regenerated files are committed. |
| Pi controller | CI build passes. If you have the hardware, run `test_detection` on `Videos/test_video.mp4`. |

## Not yet tested

These goals from the proposal can't be shown in simulation, and haven't been tested on hardware:

- Vision rate ≥ 15 fps and frame-to-command delay ≤ 0.15 s on the Pi Zero 2 W (proposal bench
  tests 2 and 3)
- Airframe build, a stable 60 s position-hold hover (Gate 0), mass and flight time (bench tests 1
  and 4)
- Any landing by the physical drone
- Cost under $250. This is a bill-of-materials estimate ($244), not a purchase record.

The status of each goal is in [goals-checklist.md](goals-checklist.md).
