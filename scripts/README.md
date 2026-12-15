# Scripts

The project's scripts live with the simulation they drive, in
[`simulation/scripts/`](../simulation/scripts). Run them from the `simulation/` folder.

| Script | Purpose |
|---|---|
| `make_trial_plan.py` | Writes the landing-trial plans to `logs/` |
| `run_trials.ps1` | Runs the forest trials in Webots (`-Showcase` films them, `-Reset` starts over) |
| `analyze_trials.py` | Scores `logs/trials.csv` against the project goals and writes the overlays |
| `make_demo.py` | Assembles the filmed scenes into `video/Icarus_demo.mp4` |
| `make_urban_world.py` | Generates `worlds/urban_wind.wbt` |
| `run_urban.ps1` | Runs the urban wind demo (`-Wind`, `-From`, `-Record`) |
| `../setup/setup_windows.ps1` | Installs Webots, FFmpeg, Python and Python packages |
