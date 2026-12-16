# Technical reference

Lookup tables for scripts, configuration, data formats and the simulated hardware. For
explanations, see [architecture.md](architecture.md) and [usage.md](usage.md).

## Contents

- [Repository map](#repository-map)
- [Scripts](#scripts)
- [Environment variables](#environment-variables)
- [Data files](#data-files)
- [Controller tunables](#controller-tunables)
- [Webots devices](#webots-devices)

## Repository map

| Path | Contents |
|---|---|
| `simulation/worlds/` | `icarus_demo.wbt` (forest), `urban_wind.wbt` (urban, generated). The `.wbproj` files hold per-world Webots layout, including the position of the vision overlay. |
| `simulation/controllers/drone_test2/` | Forest controller: landing, mission planner, trial runner |
| `simulation/controllers/urban_flight/` | Urban controller: `drone_test2` + building-aware planner + wind model |
| `simulation/scripts/` | Trial planning, batch running, scoring, video assembly, world generation |
| `simulation/logs/` | Trial plans (committed inputs). Results and progress files are generated and ignored by git. |
| `simulation/logs/examples/` | A recorded results file, used as a CI fixture |
| `simulation/recordings/`, `simulation/video/` | Generated recordings and demo video (ignored by git) |
| `hardware/pi_controller/` | On-board C++ (snapshot of [tcoleman36-btye/Drone](https://github.com/tcoleman36-btye/Drone) at `89a523f`) |
| `media/` | Demo videos and the GitHub Pages demo page |
| `archive/` | The original Webots controller the others grew from (not built) |
| `docs/` | This documentation, the goals checklist, controller notes and proposal decks |
| `build-log/`, `screenshots/`, `notebooks/`, `scripts/` | Course Module 1 deliverables (required folder names) |

## Scripts

All scripts run from `simulation/`.

### `make_trial_plan.py`

```text
py -3.12 scripts\make_trial_plan.py
```

Writes `logs/trial_plan.csv` (10 trials) and `logs/trial_plan_showcase.csv` (5 trials). It is
seeded (`random.seed(2026)`), so the output never changes unless the script does.

| Plan | Trials |
|---|---|
| `trial_plan.csv` | 2 vision at 1.0 m; 3 vision at 1–2 m; 2 baseline at 1–2 m; 2 vision with wind and dim light; 1 vision with the pad covered |
| `trial_plan_showcase.csv` | vision, baseline, wind + dim light, covered pad, mission; all filmed (`record=1`) |

### `run_trials.ps1`

```text
powershell -ExecutionPolicy Bypass -File scripts\run_trials.ps1 [-Showcase] [-Reset]
```

Runs a plan in Webots batch mode (`--batch --mode=fast`) with `ICARUS_PLAN` and `ICARUS_BATCH=1`
set, and waits for Webots to exit.

- `-Showcase` uses the showcase plan with the window visible, so it can film.
- `-Reset` clears the plan's progress (`.counter`, `.retry`) and its results file.

It creates the plan if it's missing. It finds Webots in `%LOCALAPPDATA%\Programs\Webots` or
`C:\Program Files\Webots`, then falls back to `webots` on `PATH`.

### `run_urban.ps1`

```text
powershell -ExecutionPolicy Bypass -File scripts\run_urban.ps1 [-Wind <m/s>] [-From <deg>] [-Record]
```

| Parameter | Default | Meaning |
|---|---|---|
| `-Wind` | 5 | Mean wind at 10 m height, m/s (`ICARUS_WIND`) |
| `-From` | 250 | Compass direction the wind blows **from**, degrees (`ICARUS_WIND_FROM`) |
| `-Record` | off | Film the run to `recordings/urban_wind.mp4` (1920×1080, played back at 2x), then quit |

### `analyze_trials.py`

```text
py -3.12 scripts\analyze_trials.py <results.csv> [--out video/overlays]
```

Prints a goal table and writes `results.json` and `error_hist.png` to `--out`. Goals and targets
(from proposal slide 11):

| Goal | Target | Trials used |
|---|---|---|
| MVP mean error | ≤ 20 cm | nominal vision, 1 m start |
| MVP on-pad rate | ≥ 70 % | same |
| Final mean error | ≤ 10 cm | all nominal vision |
| Final on-pad rate | ≥ 90 % | same |
| Improvement vs open loop | ≥ 5x | baseline mean ÷ nominal mean |
| Acquisition time (worst) | ≤ 3 s | nominal vision |
| Landing time (worst) | ≤ 20 s | nominal vision |
| Crashes | 0 | all |
| Lost-pad abort within 1 s | 100 % | covered-pad trials |
| Wind / dim-light mean error | ≤ 15 cm | stress trials |

"On pad" means a landing error of 10 cm or less. Goals with no matching trials in the file are
left out of the table.

### `make_demo.py`

```text
py -3.12 scripts\make_demo.py
```

Builds `video/Icarus_demo.mp4` (1920×1080, 30 fps) from title cards, the clips in `recordings/`
(listed in `SCENES` at the top of the file) and the overlays from `analyze_trials.py`. Missing clips
are skipped with a warning. Needs FFmpeg on `PATH` and Pillow.

### `make_urban_world.py`

```text
py -3.12 scripts\make_urban_world.py
```

Regenerates `worlds/urban_wind.wbt`: a city grid with 70 buildings, 47 street lights, the
skybridge, park plaza, depot, pad and windsocks. The layout is deterministic.

## Environment variables

The controllers read these. Both controllers support every variable except the urban-only rows.

| Variable | Set by | Effect |
|---|---|---|
| `ICARUS_PLAN` | `run_trials.ps1` | Plan file name in `logs/`. If unset, the controller does one free run: the delivery mission if the world has a depot, otherwise a single landing. |
| `ICARUS_BATCH` | both scripts | Quit Webots when the plan or recording is done |
| `ICARUS_SPEED` | — | Playback speed multiplier in an interactive run (default 1.5 forest, 2.0 urban; `1` = real time). Batch runs and recordings are timed by simulation time and aren't affected. |
| `ICARUS_WIND` | `run_urban.ps1` | Urban: mean wind at 10 m, m/s |
| `ICARUS_WIND_FROM` | `run_urban.ps1` | Urban: wind direction, compass degrees |
| `ICARUS_RECORD` | `run_urban.ps1 -Record` | Urban: record the free run to `recordings/urban_wind.mp4` |
| `ICARUS_TRACE` | — | Write a per-step CSV trace (state, pose, velocities, pad estimate, commands) to this path |
| `ICARUS_STDOUT` | — | Append controller console output to this file |
| `ICARUS_SNAP` | — | Save a 3D-view JPEG every 0.5 s to this folder |

## Data files

### Trial plan (`logs/trial_plan*.csv`)

| Column | Type | Meaning |
|---|---|---|
| `trial` | int | 1-based trial number |
| `controller` | `vision` \| `baseline` \| `mission` | Vision landing, GPS-only landing (2 m 1σ error, no camera), or the delivery mission |
| `start_dx`, `start_dy` | m | Start offset from the pad center |
| `start_yaw` | rad | Start heading |
| `wind`, `dim_light`, `forced_lost_pad` | 0/1 | Stress conditions; `forced_lost_pad` covers the pad mid-descent |
| `record` | 0/1 | Film the trial to `recordings/trial_<NNN>_<tag>.mp4` |

### Trial results (`logs/trials.csv`, `logs/<plan>.results.csv`)

The main plan writes to `trials.csv`; any other plan writes to `<plan>.results.csv`.

| Column | Unit | Meaning |
|---|---|---|
| `trial`, `controller` | | As in the plan |
| `start_offset_m` | m | Actual horizontal start distance from the pad |
| `wind`, `dim_light`, `forced_lost_pad` | 0/1 | As in the plan |
| `landing_error_cm` | cm | Drone center to pad center from simulator ground truth, 1 s after touchdown |
| `acq_time_s` | s | SEARCH start to first pad lock |
| `landing_time_s` | s | Pad lock to touchdown |
| `crash` | 0/1 | Airframe flipped (roll or pitch over 1.2 rad) during the trial |
| `abort_time_s` | s | Covered-pad trials only: time from covering the pad to entering ABORT (hover) |

## Controller tunables

Named constants at the top of each controller. These are the ones most often changed:

| Constant | Forest | Urban | Meaning |
|---|---|---|---|
| `HOVER_H` | 1.5 m | 1.5 m | Search height (from the proposal) |
| `CRUISE_H` | 2.0 m | 10.0 m | Mission cruise height (under the canopy / above street furniture) |
| `CRUISE_SPEED` | 2.2 m/s | 3.0 m/s | Mission cruise speed (urban is tilt-limited) |
| `MAX_PITCH_TILT` | 0.17 rad | 0.20 rad | Pitch command cap |
| `PLAN_SAFETY` | 0.85 m | 1.6 m | Margin added to every obstacle by the planner |
| `WIND_FORCE_N` | 0.5 N | n/a | Force in the forest wind trials (urban uses the wind model) |
| `PLAYBACK_SPEED` | 1.5 | 2.0 | Default interactive playback speed |

Gains, descent rates and timeouts are next to these, each with a comment giving its unit and the
reason for its value. [controller-notes.md](controller-notes.md) records how they were tuned.

## Webots devices

The Mavic 2 Pro in both worlds has these devices added:

| Device | Type | Use |
|---|---|---|
| `downcam` | Camera, wide FOV, body-fixed, facing down | Pad detection |
| `frontcam` | Camera, facing forward | Shown in the obstacle-sensing overlay |
| `frontdepth` | RangeFinder, 160×120 | Obstacle sensing within 8 m |
| `hud` | Display | On-screen vision and status overlay |

These are in addition to the model's built-in GPS, inertial unit, gyro and propeller motors.

The controllers find world nodes by `DEF` name:

- `TARGET`: the pad
- `DEPOT`: the mission start
- `OBSTACLES`: what the planner avoids
- `SUN` and `SKY`: dimmed in dim-light trials
- `VIEW`: the follow camera

Renaming any of these in a world breaks the controller.
