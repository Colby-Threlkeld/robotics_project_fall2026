# Usage

How to run the demos and trials, read the output, and change scenarios. Run every command from
`simulation/`. If anything is missing, start with [installation.md](installation.md).

## Contents

- [Forest demo](#forest-demo)
- [Forest landing trials](#forest-landing-trials)
- [Filming and the demo video](#filming-and-the-demo-video)
- [Urban demo](#urban-demo)
- [Keyboard controls](#keyboard-controls)
- [Running without the launch scripts](#running-without-the-launch-scripts)
- [Changing scenarios](#changing-scenarios)
- [Debugging a flight](#debugging-a-flight)
- [Output files](#output-files)

## Forest demo

Open `worlds/icarus_demo.wbt` in Webots and press Run. With no trial plan set, the controller runs
the **delivery mission**:

1. take off from the depot (the blue and yellow square by the warehouse)
2. fly a 45 m route that the A* planner threads through the pine grove and a cypress gate, at 2 m
   (under the canopy)
3. at the yard, hand over to the down camera, search, align and land on the red pad

The run plays at 1.5x real time. The physics and results are the same as at 1x; see `ICARUS_SPEED`
in [reference.md](reference.md#environment-variables).

The overlay in the bottom-right corner shows what the drone senses:

| Panel | When | Shows |
|---|---|---|
| **Obstacle sensing** | En route | Forward camera with the depth sensor overlaid, objects within 8 m tinted by distance, and the flight corridor (green). An object inside the corridor turns red and the title switches to AVOIDING. |
| **Computer vision** | Search and landing | Down camera with pad pixels painted green. The detection box is yellow for a candidate and green when locked. The bottom bar shows pad pixel count, height and offset. |

The overlay's size and position are saved in `worlds/.icarus_demo.wbproj`. Drag it in Webots to
move it.

## Forest landing trials

```powershell
powershell -ExecutionPolicy Bypass -File scripts\run_trials.ps1 -Reset
py -3.12 scripts\analyze_trials.py logs\trials.csv
```

`run_trials.ps1` runs the 10-trial plan (`logs/trial_plan.csv`) headlessly in Webots fast mode with
the window minimized, and returns when Webots quits. Each trial is one world load. The controller
places the drone at the trial's start offset and applies the trial's conditions (wind, dim light,
covered pad). It then lands and appends one row to `logs/trials.csv`.

- **`-Reset`** starts the plan from trial 1 and deletes the previous results. Without it, an
  interrupted run resumes where it stopped.
- **`analyze_trials.py`** prints each goal with its target and PASS/FAIL. It also writes
  `video/overlays/results.json` and `error_hist.png`.

The trial mix and the scoring rules are in [testing.md](testing.md).

## Filming and the demo video

```powershell
powershell -ExecutionPolicy Bypass -File scripts\run_trials.ps1 -Showcase -Reset
py -3.12 scripts\analyze_trials.py logs\trials.csv
py -3.12 scripts\make_demo.py
```

- **`-Showcase`** runs the 5-trial showcase plan (vision, baseline, wind + dim light, covered pad,
  mission) with the window visible. Each trial is filmed to `recordings/trial_<NNN>_<tag>.mp4`.
  Results go to `logs/trial_plan_showcase.csv.results.csv`.
- **`make_demo.py`** joins title cards, the filmed scenes with captions, and the results card into
  `video/Icarus_demo.mp4` (1920×1080, 30 fps). It needs FFmpeg. Missing scenes are skipped with a
  warning. To change captions or the order, edit `SCENES` at the top of the script.

## Urban demo

```powershell
powershell -ExecutionPolicy Bypass -File scripts\run_urban.ps1                     # 5 m/s from 250° (WSW)
powershell -ExecutionPolicy Bypass -File scripts\run_urban.ps1 -Wind 8 -From 70    # strong ENE wind, a headwind on most of the route
powershell -ExecutionPolicy Bypass -File scripts\run_urban.ps1 -Record             # film to recordings\urban_wind.mp4, then quit
```

The drone flies a 121.5 m route through the street canyons at 10 m, around a skybridge that blocks
the direct street, to the park plaza. It then lands on the pad by vision. Playback is 2x real time.

The HUD shows:
- the wind at the drone and its cause (open street, building wake or wall)
- the force it applies in newtons
- the controller's learned wind trim

The controller never sees the wind directly; it only reacts to drift. Wind streaks (visible in the
3D view only) and two windsocks show the local flow.

The first load downloads the city models from GitHub. See
[installation.md](installation.md#troubleshooting) if buildings are missing.

## Keyboard controls

Click the 3D view first.

| Key | Action | World |
|---|---|---|
| `Space` | Emergency landing (controlled descent at 0.4 m/s) | Both |
| `C` | Toggle the follow camera, to move the view yourself | Both |
| `W` / `Q` | Wind +1 / −1 m/s | Urban |
| `E` | Rotate the wind direction by 45° | Urban |
| `G` | Trigger a gust now | Urban |

## Running without the launch scripts

The launch scripts only set environment variables and start Webots. To do the same by hand (for
example on Linux, or to run one specific plan), set the variables before starting Webots:

```powershell
$env:ICARUS_PLAN  = "trial_plan.csv"   # omit for a free run (the delivery mission)
$env:ICARUS_BATCH = "1"                # quit when the plan is done
& "$env:LOCALAPPDATA\Programs\Webots\msys64\mingw64\bin\webotsw.exe" --batch --mode=fast worlds\icarus_demo.wbt
```

```bash
# Linux: urban run with a 7 m/s northerly wind
ICARUS_WIND=7 ICARUS_WIND_FROM=0 webots worlds/urban_wind.wbt
```

Every variable is listed in [reference.md](reference.md#environment-variables).

## Changing scenarios

| To change | Do this |
|---|---|
| Trees on the forest route | Move, add or remove trees inside the `DEF OBSTACLES` group in `icarus_demo.wbt` (in Webots). The planner reads them on every run; there is no stored path. |
| The city | Edit `scripts/make_urban_world.py`, then run `py -3.12 scripts\make_urban_world.py`. Don't edit `urban_wind.wbt` by hand; CI checks it matches the generator. |
| The trial mix | Edit `scripts/make_trial_plan.py` and rerun it. It's seeded, so the plan is reproducible. |
| Cruise speed, heights, gains, wind force | Constants at the top of each controller ([reference.md](reference.md#controller-tunables)). Rebuild and reload afterwards. |
| Urban wind strength or direction | `-Wind` / `-From`, or `W`/`Q`/`E` during the flight |

## Debugging a flight

| Variable | Output |
|---|---|
| `ICARUS_TRACE=trace.csv` | One CSV row per step: state, pose, velocities, pad estimate, commands |
| `ICARUS_STDOUT=run.log` | Controller console output appended to a file (useful in batch mode) |
| `ICARUS_SNAP=snaps` | A 3D-view JPEG every 0.5 s |

Webots starts each controller in its own folder, so relative paths end up under
`controllers/<name>/`; use absolute paths. The trace and log files are appended to, not
overwritten.

For example, a traced urban run:

```powershell
$env:ICARUS_TRACE = "$PWD\urban_trace.csv"
powershell -ExecutionPolicy Bypass -File scripts\run_urban.ps1
```

## Output files

All of these are generated and git-ignored.

| Path | Written by | Contents |
|---|---|---|
| `logs/trials.csv` | Controller (main plan) | One row per trial ([format](reference.md#trial-results-logstrialscsv-logsplanresultscsv)) |
| `logs/<plan>.results.csv` | Controller (other plans) | Same format |
| `logs/<plan>.counter`, `.retry` | Controller | Plan progress; cleared by `-Reset` |
| `recordings/*.mp4` | Controller | Filmed trials and the urban recording |
| `video/overlays/results.json`, `error_hist.png` | `analyze_trials.py` | Scored goals and the error histogram |
| `video/Icarus_demo.mp4` | `make_demo.py` | Assembled demo video |
