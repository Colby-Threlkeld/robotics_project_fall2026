# Installation

How to get the simulation running on a new machine, and how to build the Pi controller.

## Contents

- [Requirements](#requirements)
- [1. Clone the repository](#1-clone-the-repository)
- [2. Install the tools](#2-install-the-tools)
- [3. Build the Webots controllers](#3-build-the-webots-controllers)
- [4. Check the installation](#4-check-the-installation)
- [Pi controller (optional)](#pi-controller-optional)
- [Troubleshooting](#troubleshooting)

## Requirements

| Component | Version | Needed for | Notes |
|---|---|---|---|
| Operating system | Windows 10 or 11 | Launch scripts (`*.ps1`) | The controllers and Python scripts also run on Linux; see [Linux](#linux). |
| [Webots](https://cyberbotics.com) | **R2025a** | The simulation | The worlds and controllers were built and tested on R2025a only. |
| C++ compiler | C++17 | Building the controllers | Windows: the MinGW g++ bundled with Webots. Linux: system g++. |
| Python | 3.12 | Trial plans, scoring, video assembly, urban world generation | The scripts call `py -3.12`. |
| Python packages | see [`simulation/requirements.txt`](../simulation/requirements.txt) | `pandas`, `matplotlib`, `pillow` | `make_trial_plan.py` and `make_urban_world.py` need only the standard library. |
| FFmpeg | any recent | `make_demo.py` only | Must be on `PATH`. |
| Internet access | first run | Webots downloads the PROTO models the worlds use | About a minute for the urban world. |

There are no accounts, API keys or `.env` files.

## 1. Clone the repository

```powershell
git clone https://github.com/Colby-Threlkeld/robotics_project_fall2026.git
cd robotics_project_fall2026
```

The demo videos are regular files, so no Git LFS is needed. The checked-out files total about 80 MB.

## 2. Install the tools

**Option A: setup script.** From `simulation/`, run:

```powershell
cd simulation
powershell -ExecutionPolicy Bypass -File setup\setup_windows.ps1
```

It installs whatever is missing with winget (Python 3.12, FFmpeg, Git, Webots), then runs
`py -3.12 -m pip install -r requirements.txt`. Close and reopen PowerShell afterwards so `PATH`
changes apply.

**Option B: by hand.**

```powershell
winget install --id Python.Python.3.12 -e
winget install --id Cyberbotics.Webots -e
winget install --id Gyan.FFmpeg -e
py -3.12 -m pip install -r simulation\requirements.txt
```

Make sure the Webots release is **R2025a**. Other releases may load the worlds, but they haven't
been tested.

## 3. Build the Webots controllers

Compiled controllers aren't committed. Webots runs each controller as an executable named after its
folder, so build both once:

```bash
# Git Bash, from simulation/
W="$LOCALAPPDATA/Programs/Webots"   # per-user install; use "/c/Program Files/Webots" for a system install
export PATH="$W/msys64/mingw64/bin:$PATH"
for c in drone_test2 urban_flight; do
  g++ -O2 -std=c++17 -I"$W/include/controller/cpp" -I"$W/include/controller/c" \
      controllers/$c/$c.cpp -o controllers/$c/$c.exe \
      -L"$W/lib/controller" -lCppController -lController
done
```

Two alternatives also work:

- **Webots' built-in editor:** open the `.cpp` file and choose Build → Build.
- **`make`:** run it in each controller folder, using the standard Webots `Makefile`. This needs
  `WEBOTS_HOME` and `TMP` set in your shell.

Rebuild after every change to a controller, then reload the world (Ctrl+Shift+R). Webots loads a
controller only when the world loads.

### Linux

The controllers are portable C++; CI builds them on Ubuntu 24.04 against Webots R2025a. With
Webots installed (for example in `/usr/local/webots`):

```bash
export WEBOTS_HOME=/usr/local/webots
for c in drone_test2 urban_flight; do
  g++ -O2 -std=c++17 -I"$WEBOTS_HOME/include/controller/cpp" -I"$WEBOTS_HOME/include/controller/c" \
      controllers/$c/$c.cpp -o controllers/$c/$c \
      -L"$WEBOTS_HOME/lib/controller" -lCppController -lController
done
```

The PowerShell launchers are Windows-only. On Linux, open the worlds in Webots directly and set the
`ICARUS_*` variables yourself ([usage.md](usage.md#running-without-the-launch-scripts)).

## 4. Check the installation

1. Open `simulation/worlds/icarus_demo.wbt` in Webots and press Run. The drone should take off from
   the depot, fly through the trees and land on the red pad. The Webots console prints
   `Package delivered! Landed on the pad.`
2. From `simulation/`, run the scorer on the example results. It should print a goal table:

   ```powershell
   py -3.12 scripts\analyze_trials.py logs\examples\trials_2026-12-13.csv --out $env:TEMP\icarus_overlays
   ```

## Pi controller (optional)

Only needed to work on the on-board code. Requires CMake 3.16+ and OpenCV 4:

```bash
# Raspberry Pi OS / Ubuntu
sudo apt install build-essential cmake libopencv-dev
cd hardware/pi_controller
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build
```

On Windows, use MSYS2 UCRT64 with `mingw-w64-ucrt-x86_64-opencv` and `mingw-w64-ucrt-x86_64-cmake`.
What the program does today is described in [hardware.md](hardware.md#on-board-software-status).

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Urban buildings are white, untextured or missing | GitHub dropped some PROTO downloads on first load | Reload the world (Ctrl+Shift+R); the rest download. |
| "Webots not found" from a launch script | Webots isn't in `%LOCALAPPDATA%\Programs\Webots` or `C:\Program Files\Webots` | Install it there, or add your path to `$candidates` in the script. |
| The drone sits still and Webots reports it can't find or start the controller | The controller hasn't been built | Build it ([step 3](#3-build-the-webots-controllers)), then reload the world. |
| A controller change has no effect | Webots is still running the old binary | Rebuild, then reload the world. Pressing Reset isn't enough. |
| `make` fails in a controller folder | `WEBOTS_HOME` or `TMP` isn't set in the shell | Use the g++ command above instead. |
| `py -3.12` not found | Python launcher missing, or a different version installed | Install Python 3.12 from winget or python.org (it includes the `py` launcher). |
| "Running scripts is disabled on this system" | PowerShell execution policy | Run the scripts as shown: `powershell -ExecutionPolicy Bypass -File ...` |
| `analyze_trials.py`: `ModuleNotFoundError` | Packages not installed for 3.12 | `py -3.12 -m pip install -r simulation\requirements.txt` |
| Trials stop part-way or results are missing | A run was interrupted | Rerun with `-Reset`. Progress is kept in `logs/<plan>.counter`. |
