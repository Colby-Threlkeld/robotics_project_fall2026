# Controller notes

Controller: `simulation/controllers/drone_test2/drone_test2.cpp`. World: `simulation/worlds/icarus_demo.wbt`.
Other paths in this document are relative to `simulation/`.
The original controller is kept as archive/drone_test2_original.cpp at the repository root.
Both have been built and flown in Webots R2025a (see "Tested" below).

## What the demo does
- **Free run** (press Run with no trial plan): the delivery mission. The drone takes off from the
  depot (blue/yellow square by the warehouse), flies a 45 m route that an A* planner threads through
  a pine grove and a cypress gate, then switches to the down camera and lands on the red pad.
- **Trial plans** (scripts/run_trials.ps1): 10 landing trials from 1-2 m offsets (5 vision,
  2 baseline, 2 wind + dim light, 1 covered pad). The showcase plan adds the delivery mission.
- **Camera**: in every run the 3D view follows the drone from just behind and above it (a chase
  view along the route during the mission). Click the 3D view and press C to take the view back.
- **Computer-vision view** (bottom right, every run): the drone's down camera. Pixels the detector
  classifies as pad are painted green, the detection is boxed (yellow = candidate, green = locked),
  and the bottom bar shows the pad pixel count, height and offset. Its size and position are saved
  in worlds/.icarus_demo.wbproj (drag or resize the overlay in Webots to change them).
- **Obstacle sensing** (same window, while the mission flies the route): the drone's forward
  camera with its depth sensor (RangeFinder "frontdepth", 160x120, 10 Hz) overlaid. Everything the
  sensor sees within 8 m is tinted by distance (orange near, blue far) and boxed with its distance.
  The green tunnel is the flight corridor (1.2 m wide, 1 m tall, 1.5-3 m ahead). Anything inside it
  closer than 3 m turns red, the title switches to AVOIDING, and the drone slows and pushes sideways
  away from it. The route itself is still planned from the tree positions in the map; the depth
  sensor is a live safety layer on top of it. In a typical mission it triggers 5 times, for ~2.6 s.
  The down camera takes over again for the landing.

- **Playback speed**: started in Webots' normal (real-time) mode, the run plays at 1.5x real time.
  The controller switches Webots to fast mode and paces it, so the physics and results are the same
  as at 1x. Pressing the normal play button keeps 1.5x. Change `PLAYBACK_SPEED` at the top of the
  .cpp, or set the environment variable `ICARUS_SPEED=1` for real time. Batch trials and recordings
  are not affected (recordings are timed by simulation time).

## What changed and why
| Before | Now | Why |
|---|---|---|
| Trial reset moved the drone after it had started flying | Drone is moved once, right after the first step, then settles for 0.4 s with motors idle | Fixes the "respawn and tweak out" at the end of a trial |
| Cubic altitude law, overshoot to ~2 m on takeoff | PID on height with vertical-speed damping; climb starts once airborne | Smooth takeoff, holds height within a few cm |
| simulationReset() between trials | worldReload() between trials | A reset does not restart controllers, so the old controller kept running and sometimes fought the new one (trials lost their results) |
| Tilt commands applied as jumps | Commands ramp at 6 units/s (CMD_SLEW) and are capped at 0.17 rad pitch, 0.12 rad roll | Jumps of ~3 units excited a wobble that flipped the drone. Ramped steps were tested stable to 0.2 rad pitch, 0.12 rad roll |
| Position gains KP 1.45 / KD 2.4 / KI 0.5 | KP 2.6 / KD 3.2 / KI 1.2 | Faster than the wind gusts; wind landings went from 17 cm / 48 s to ~10 cm / 20 s |
| Descent gate on the instant error | Gate on a 0.8 s smoothed error (12 cm -> 5 cm), instant error must stay within 2x | Gusts no longer stall the descent |
| Pad position from one frame | Tilt-compensated pad estimate in world coordinates, filtered, with outlier rejection | Landing error ~2-4 cm without wind |
| Flat world | Grove, gate, house, manor, windmills, fences, depot, warehouse, distant forest | The mission needs obstacles; looks better on video |

## Tested (Webots R2025a, this machine): the 10-trial plan, scored by analyze_trials.py
| Run | Result |
|---|---|
| Vision, no wind (5 trials, 1-1.9 m start) | 0.8-2.4 cm, mean 1.4 cm, landing 12-14 s |
| Vision, wind + dim light (2) | 8.1 and 14.5 cm, mean 11.3 cm |
| Covered pad (1) | hovers, resumes, lands 3.0 cm |
| Baseline, GPS only (2) | 96 and 110 cm (73x worse than vision) |
| Delivery mission | 1.3 cm, 0 collisions, closest tree 0.70 m beyond its trunk radius |
All 11 goal checks passed, 0 crashes.

Between trials the controller reloads the world, which gives each trial a fresh controller. As a
safety net, if a trial ever leaves no result, the next start runs it again, once
(logs/<plan>.retry remembers it; -Reset clears it).

## Things you might tune
- `CRUISE_SPEED` (2.2 m/s) and `CRUISE_H` (2 m, under the pine canopy) at the top of the .cpp.
- `WIND_FORCE_N` (0.5 N, about 1 m/s^2 on the Mavic) sets how hard the wind trials are.
- The obstacle list the planner uses comes from the trees in the world's `DEF OBSTACLES` group,
  so moving trees in the world moves the route.

## Debug switches (environment variables)
- `ICARUS_TRACE=<file.csv>`: per-step trace (state, pose, velocities, pad estimate, commands).
- `ICARUS_STDOUT=<file.log>`: send the controller's console output to a file.
- `ICARUS_SNAP=<folder>`: save a 3D-view JPEG every 0.5 s.

## Facts the scripts rely on
1. Baseline mode models "GPS only" as a fixed random error (sigma 2 m per axis, from the proposal's
   4.9 m 95% figure). It does not use the camera.
2. Landing error is measured from simulator ground truth (drone centre vs pad centre), one second
   after touchdown. On-pad counting uses 10 cm (proposal slide 11).
3. analyze_trials.py scores only vision and baseline rows; mission runs are for the video.
4. After rebuilding the controller, reload the world (Ctrl+Shift+R); Webots loads the
   controller only when the world loads.

## What the simulation can and cannot show
It shows: landing error, on-pad rate, improvement vs open loop, acquisition and landing time,
crash count, lost-pad abort, wind/dim-light robustness, obstacle-aware delivery.
It does not show: the $250 cost (use the bill of materials), Pi Zero 2 W frame rate and delay,
flight time. Say so in the video (the last card does).
