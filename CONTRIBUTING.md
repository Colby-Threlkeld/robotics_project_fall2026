# Contributing

Icarus is a course project from a four-person team, and changes from outside the team are welcome.
Start with [installation.md](docs/installation.md) for a working setup and
[development.md](docs/development.md) for how the code is organized.

## Workflow

1. Open an issue first for anything larger than a small fix, so the approach can be agreed on.
2. Create a branch from `main`, named `<type>/<short-description>`. Types are `feat`, `fix`,
   `docs`, `sim` (worlds and trial plans) and `ci`. For example: `fix/descent-gate-gusts`.
3. Make the change, run the checks below, and open a pull request against `main`. The pull request
   template lists what reviewers need.

**Pi controller code** (`hardware/pi_controller/`) is a snapshot of
[tcoleman36-btye/Drone](https://github.com/tcoleman36-btye/Drone). Make those changes upstream, then
refresh the snapshot here in a separate commit that names the upstream commit.

## Commit messages

Follow the style already in the history:

- An imperative, sentence-case subject of 72 characters or fewer, with no trailing period:
  `Add CMake build for the Pi controller`
- A body after a blank line when the reason isn't obvious from the diff: what changed and why
- One logical change per commit. Regenerated files (`urban_wind.wbt`, trial plans) go in the same
  commit as the generator change that produced them.

## Code style

- **C++** (controllers and Pi code): C++17, two-space indentation in the controllers, and constants
  in `UPPER_SNAKE_CASE` in the tunables block at the top of the file. Every tunable carries a
  comment with its unit and, where it isn't obvious, why it has that value.
- **Python** (`simulation/scripts/`): standard library first, then the packages in
  `requirements.txt`. Each script starts with a docstring giving its usage, inputs and outputs.
  Scripts run from `simulation/`.
- **PowerShell**: scripts run from `simulation/`, find Webots without hard-coded user paths, and
  report a clear error when something is missing.
- Don't commit build outputs (`.exe`, `.o`, `build/`), recordings or trial results.
  `.gitignore` covers them.

## Checks before a pull request

| Change | Required |
|---|---|
| Anything | CI passes: lint, reproducibility, scoring smoke test, all three builds |
| Script in `simulation/scripts/` | Run it once on real data and describe the output in the pull request |
| `make_urban_world.py` or `make_trial_plan.py` | Commit the regenerated output (CI fails otherwise) |
| Forest controller (`drone_test2`) | Run the 10-trial plan (`run_trials.ps1 -Reset`) and paste the `analyze_trials.py` table into the pull request. Every goal that passed before must still pass. |
| Urban controller (`urban_flight`) | Fly the default wind and `-Wind 8 -From 70`; report landing error and crashes |
| Shared landing logic | Apply it to both controllers; they are separate files (see [development.md](docs/development.md#inside-a-controller)) |

Results in the README and in `docs/controller-notes.md` must come from an actual run. Update them
when a change moves the numbers.

## Media

Demo videos must play in the browser from GitHub Pages. Encode them as described in
[development.md](docs/development.md#demo-site-and-media), keep each under 50 MB, and don't use Git LFS.
