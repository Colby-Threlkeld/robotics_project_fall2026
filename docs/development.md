# Development guide

How the code is organized, and how to make common changes safely. To set up a machine, see
[installation.md](installation.md). For the pull request process and conventions, see
[CONTRIBUTING.md](../CONTRIBUTING.md).

## Contents

- [Code organization](#code-organization)
- [Workflow](#workflow)
- [Common changes](#common-changes)
- [Continuous integration](#continuous-integration)
- [Demo site and media](#demo-site-and-media)
- [Refreshing the Pi controller snapshot](#refreshing-the-pi-controller-snapshot)

## Code organization

| Path | Owns | Language |
|---|---|---|
| `simulation/controllers/drone_test2/drone_test2.cpp` | Forest controller: landing, mission planner, trial runner, HUD | C++17, Webots API |
| `simulation/controllers/urban_flight/urban_flight.cpp` | Urban controller: the above plus a building-aware planner and wind model | C++17, Webots API |
| `simulation/worlds/` | Worlds. The forest world is edited in Webots; the urban world is generated. | Webots `.wbt` |
| `simulation/scripts/` | Host tooling: plans, batch runs, scoring, video, world generation | Python 3.12, PowerShell |
| `simulation/logs/` | Committed trial plans; generated results | CSV |
| `hardware/pi_controller/` | On-board program (snapshot of the upstream repo) | C++17, OpenCV, CMake |
| `docs/` | Documentation and the proposal decks | Markdown |
| `media/` | Demo videos, posters, the Pages demo page | MP4, HTML |
| `archive/` | The original controller, for reference; not built | C++ |
| `build-log/`, `screenshots/`, `notebooks/`, `scripts/` | Course Module 1 deliverables; the folder names are required by the course | Markdown, images |

### Inside a controller

Each controller is one file, laid out in fixed sections. Search for the `// ----` banners:

1. **tunables**: every gain, speed, height, timeout and rate, with its unit and the reason for
   its value
2. **trial plan**: `loadTrial()` and `appendResult()`
3. **obstacles + planner**: obstacle extraction, `planRoute()` (A*), route following
4. **control helpers**: `accelToCmd()`, `holdAccel()` (position PID), HUD and camera helpers
5. **main**: device setup, trial setup, then the per-step loop (sense → estimate → state machine →
   actuate → log)

`urban_flight.cpp` has one more section, **urban wind model**, between the control helpers and `main`.

`urban_flight.cpp` started as a copy of `drone_test2.cpp`. The two share their landing code by
copy, not through a library, so **a fix to the shared logic has to be made in both files**. Factoring
it into a shared header is a known improvement (see [Roadmap](../README.md#roadmap)). It hasn't been
done, because each controller is tuned and verified as it stands.

### Conventions

- Tunables are `const double UPPER_SNAKE_CASE` in the tunables block, never literals in the loop.
- Controllers read their configuration only from `ICARUS_*` environment variables
  ([reference.md](reference.md#environment-variables)); there are no config files.
- Scripts run from `simulation/` and use paths relative to it.
- Generated artifacts are deterministic: both generators are seeded.

## Workflow

1. Branch from `main`: `<type>/<short-description>`, where the type is `feat`, `fix`, `docs`,
   `sim` or `ci`.
2. Make the change. Rebuild any controller you touched, then reload the world.
3. Gather the evidence your change type needs ([testing.md](testing.md#testing-a-change)).
4. Open a pull request. The template asks for the area, the verification and any doc updates.

Commit subjects are imperative and sentence case, with no trailing period, matching the existing
history. For example: `Add CMake build for the Pi controller`.

## Common changes

### Tune a controller

1. Change the constant in the tunables block. Keep or update its comment (unit and reason).
2. Rebuild, reload, and run the 10-trial plan with `-Reset`.
3. Compare the `analyze_trials.py` table with the previous run. Every goal that passed must still
   pass.
4. If the results change, update [controller-notes.md](controller-notes.md), the README results
   and [testing.md](testing.md#results).

### Add a trial condition

1. Add a column to the plan in `make_trial_plan.py` (`HEADER` and `add()`), then regenerate the plans.
2. Read it in `loadTrial()` and apply it during trial setup in `main()`.
3. If it should be scored, write it in `appendResult()` and add a check in `analyze_trials.py`.
4. Document the new column in [reference.md](reference.md#data-files).

### Add a scoring goal

Add a `check(name, value, ok, target)` call in `analyze_trials.py`'s `main()`. Guard it with
`if len(subset):` when it depends on trials that a plan might not contain. `make_demo.py` reads
`results.json`, so the results card picks the new goal up automatically.

### Change the urban city

Edit `scripts/make_urban_world.py`, run it, and commit the script and `worlds/urban_wind.wbt`
together. CI fails if the committed world doesn't match the generator. Building footprints come
from `SimpleBuilding` nodes, which the urban planner reads at runtime, so routes adapt on their own.

### Change the forest

Edit `worlds/icarus_demo.wbt` in Webots. Keep obstacles inside `DEF OBSTACLES`, and keep the `DEF`
names the controller looks up: `TARGET`, `DEPOT`, `SUN`, `SKY` and `VIEW`
([reference.md](reference.md#webots-devices)).

## Continuous integration

`.github/workflows/ci.yml` runs three jobs on Ubuntu 24.04 for every push and pull request to
`main`. The jobs are described in [testing.md](testing.md#automated-checks-ci). Notes for
maintaining it:

- **Webots version:** the job downloads the official R2025a tarball (about 150 MB), extracts only
  the controller headers and libraries, and caches them under the key
  `webots-R2025a-controller-sdk`. To move to another Webots release, change `WEBOTS_VERSION`.
- **Lint scope:** ruff runs only the error-level rules (`E9`, `F`). The scripts use some compact
  one-line statements on purpose, so style rules (`E7`) aren't enforced.
- **Line endings:** the reproducibility check uses `--ignore-cr-at-eol`, because Windows checkouts
  may convert line endings.

## Demo site and media

The demo page, <https://colby-threlkeld.github.io/robotics_project_fall2026/media/>, is served by
GitHub Pages from the root of `main`. Three files exist for it:

- `media/index.html`: the video page
- `index.html`: a redirect from the site root to `media/`
- `.nojekyll`: serve the files as-is, without a Jekyll build

Rules for videos:
- H.264 + AAC MP4, `yuv420p`, `+faststart`, no wider than 1280 px, each file under 50 MB
- Store them as regular git files. GitHub Pages doesn't serve Git LFS content, and GitHub's file
  view only offers MP4s as downloads.
- Add a poster frame to `media/posters/` and an entry in `media/index.html` and `media/README.md`.

```bash
ffmpeg -i in.mp4 -vf "scale='min(1280,iw)':-2,format=yuv420p" -c:v libx264 -preset slow -crf 25 \
       -profile:v high -c:a aac -b:a 128k -movflags +faststart out.mp4
ffmpeg -ss 20 -i out.mp4 -frames:v 1 -vf scale=960:-2 -q:v 4 poster.jpg
```

## Refreshing the Pi controller snapshot

`hardware/pi_controller/` mirrors [tcoleman36-btye/Drone](https://github.com/tcoleman36-btye/Drone).
`CMakeLists.txt` and `README.md` are local to this repository.

1. Merge the change upstream first.
2. Copy the upstream source files (`*.cpp`, `*.hpp`, `Videos/`) over the snapshot. Leave out
   `main.exe` and `.vscode/`.
3. Update the commit hash in `hardware/pi_controller/README.md` and in [hardware.md](hardware.md).
4. Commit as `Update Pi controller snapshot to <hash>`, and confirm the CI Pi build passes.
