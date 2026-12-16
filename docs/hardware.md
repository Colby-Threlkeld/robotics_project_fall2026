# Hardware

The physical Icarus drone: the planned hardware, the on-board design, and what is implemented
so far.

> **Status:** the physical drone is at the **design and software stage**. The airframe in the bill
> of materials hasn't been built or flown, as far as this repository records. No bench-test or
> flight results exist yet. The on-board program in
> [`hardware/pi_controller`](../hardware/pi_controller) builds and runs camera-based detection,
> but it doesn't command motors. Every performance number in this repository is from simulation
> ([testing.md](testing.md)).

## Contents

- [Planned platform](#planned-platform)
- [Bill of materials](#bill-of-materials)
- [Planned on-board architecture](#planned-on-board-architecture)
- [On-board software status](#on-board-software-status)
- [Running the on-board program](#running-the-on-board-program)
- [Bench-test plan](#bench-test-plan)
- [Bring-up path](#bring-up-path)

## Planned platform

The design comes from the project proposal
([03_part_a_b_combined_v2.pptx](proposal/03_part_a_b_combined_v2.pptx), slides 5–17).

| Aspect | Plan |
|---|---|
| Airframe | Custom 3-inch quadcopter, 140 mm wheelbase, about 150 g (estimate) |
| Flight time | About 3–4 min per 3S 450 mAh pack (estimate) |
| Companion computer | Raspberry Pi Zero 2 W: vision, estimation, landing logic |
| Flight controller | JHEMCU GHF405AIO (F405 AIO with a 40 A ESC): attitude and rate control, EKF, motor drive, 5 V for the Pi |
| Landing camera | OV5647 with a 160° lens, facing down, 640×480 at about 30 fps over CSI-2 |
| Position hold | Matek 3901-L0X optical flow + time-of-flight height sensor, fused by the flight controller |
| Landing target | 30 × 30 cm pad with nested ArUco tags (22 cm + 7 cm), for a 0.3–2 m working range |
| Link Pi → FC | MAVLink over UART: velocity setpoints at about 20 Hz, speed capped at 0.3 m/s |
| Manual override | RC transmitter and receiver (lab loan, outside the budget) |

**Plan B** (from the proposal): if the airframe can't pass a 60 s position-hold hover, switch to a
ready-to-fly drone with an SDK (for example a Tello) and a glide-slope descent. The vision,
estimator and state-machine code carry over.

## Bill of materials

From the proposal (slide 17). Prices are estimates and haven't been re-verified; they exclude tax
and shipping.

| Category | Item | Qty | Est. cost | Role |
|---|---|---|---|---|
| Airframe | 3" toothpick frame, 140 mm wheelbase | 1 | $15 | Carries every component |
| Propulsion | HSKRC 1404 3800KV motors (4-pack) | 1 | $32 | Thrust |
| Flight control | JHEMCU GHF405AIO-BMI flight controller + 40 A ESC | 1 | $55 | IMU, EKF, attitude/rate control, motor drive, 5 V for the Pi |
| Propulsion | HQProp T3X3X3 3" props, 1.5 mm shaft (2 pairs) | 1 | $7 | Thrust |
| Sensing | Matek 3901-L0X optical flow + ToF | 1 | $40 | Velocity and height |
| Compute | Raspberry Pi Zero 2 W | 1 | $30 | Vision, estimation, state machine, MAVLink |
| Sensing | 160° OV5647 Pi Zero camera (with Zero cable) | 1 | $14 | Down-facing view of the pad |
| Power | Tattu 3S 450 mAh 75C, XT30 | 1 | $17 | Vehicle power |
| Power | iFlight M4AC LiPo charger, XT30 | 1 | $27 | Recharging between trials |
| Compute | SanDisk Ultra 16 GB microSD | 1 | $7 | OS and log storage |
| | **Total** | | **$244** | Budget cap $250 |

Supplied outside the budget: RC transmitter and receiver (lab loan), the printed pad and grid mat,
soldering tools, and a laptop. The proposal's wish list (slide 18) adds a second battery, an RC
set, a payload-release servo, a separate 5 V regulator, and printing, should any of them become
necessary.

## Planned on-board architecture

The proposal's computing flow (slides 8–10). **None of this pipeline exists in code yet, except
the camera capture and a simpler stand-in for detection** (see the next section).

```mermaid
flowchart LR
    cam[Down camera<br/>OV5647 160°] -->|CSI-2, ~30 fps| cap[Capture + validate]
    cap --> aruco[ArUco detect<br/>undistort corners, solvePnP]
    aruco -->|tag pose + timestamp| kf[Kalman estimator<br/>pad pose, velocity, height]
    fc[Flight controller<br/>IMU, EKF, rate control] -->|MAVLink telemetry| tel[Telemetry parser]
    flow[Flow + ToF<br/>Matek 3901-L0X] -->|UART| fc
    tel --> kf
    tel --> safety[Safety monitor<br/>tag lost, fps, battery]
    kf --> sm[Landing state machine]
    safety --> sm
    sm --> pid[PID / visual servo<br/>latency compensated]
    pid -->|velocity setpoints ~20 Hz| mav[MAVLink sender]
    mav -->|UART| fc
    fc --> motors[ESC + motors]
    kf --> log[(Logger, microSD)]
```

The proposal's landing control loop (slide 10):

| Phase | Behavior |
|---|---|
| SEARCH | Hold 1.5 m on ToF + flow; slow sweep (≤ 0.2 m/s) until the tag is valid in 5 frames in a row |
| ALIGN | Visual-servo PID centers the pad (< 15 cm); the estimator predicts across the vision delay |
| DESCEND | Funnel-gated: descend only while the error is inside the gate (15 → 8 → 5 cm), otherwise stop and re-center |
| FINAL (< 0.3 m) | Pad fills the view: dead-reckon on flow + ToF for ≤ 1 s, then land |
| ABORT | Tag lost > 1 s, stale or invalid input, or low battery → hover, re-search or land |

Phase changes require fresh data: frame age < 0.2 s, flow quality above its threshold, ToF reading
in 0.1–3 m, and vision ≥ 10 fps.

The simulation controllers implement this loop's logic (search, align, funnel-gated descent, final,
abort) on the simulated drone. See [architecture.md](architecture.md#landing-state-machine).

## On-board software status

`hardware/pi_controller` is a snapshot of
[tcoleman36-btye/Drone](https://github.com/tcoleman36-btye/Drone) at `89a523f`. It was ported from
the team's original Webots controller (`archive/drone_test2_original.cpp`), not from the tuned
simulation controllers.

| Planned component | Implemented | Notes |
|---|---|---|
| Camera capture | **Yes** | `Camera` wraps OpenCV `VideoCapture`: device 0, or a video file for testing |
| Pad detection | **Partial** | A red-color stand-in for ArUco: pixels with R > 100, R > 1.5·G and R > 1.5·B. At least 100 such pixels count as a detection; the centroid comes from image moments, along with the pad's share of the frame. Confirmed after 5 consecutive frames. |
| ArUco detection, camera calibration, solvePnP | No | |
| Kalman estimator | No | |
| Landing state machine | **Partial** | States and transitions exist (below). DESCEND has no transition to LANDED yet. |
| PID / visual servo | No | ALIGN and APPROACH only print which way the target is |
| MAVLink link to the flight controller | No | `FlightController::connect()` returns false ("not configured yet") |
| Sensor telemetry (altitude, attitude) | No | `SensorManager` holds data, but nothing feeds it; validity flags stay false |
| Safety | **Partial** | EMERGENCY after 10 failed camera reads, or on the space bar; Ctrl+C / SIGTERM stops cleanly |
| Logger | No | Console output only |

### Current state machine

```mermaid
stateDiagram-v2
    [*] --> TAKEOFF
    TAKEOFF --> EMERGENCY: no flight controller, or no altitude
    TAKEOFF --> ROTATE: altitude ≥ 1.0 m
    ROTATE --> SEARCH: full 360° yaw sweep
    SEARCH --> TARGET_FOUND: red target confirmed (5 frames)
    TARGET_FOUND --> ALIGN
    ALIGN --> SEARCH: target lost
    ALIGN --> APPROACH: within 15 px of center (x)
    APPROACH --> SEARCH: target lost
    APPROACH --> DESCEND: coverage ≥ 15% and within 30 px
    DESCEND --> EMERGENCY: no altitude
    LANDED --> [*]
```

Any state can also enter EMERGENCY after 10 consecutive failed camera reads, or when the space bar
is pressed in the preview window.

## Running the on-board program

Build it as described in [installation.md](installation.md#pi-controller-optional). Both programs
open an OpenCV preview window, so they need a display (a desktop session or X forwarding).

| Program | What it does | Keys |
|---|---|---|
| `build/test_detection` | Runs detection on `Videos/test_video.mp4` and draws the result. Run it from `hardware/pi_controller/` so the relative path resolves. | `q` quits |
| `build/icarus` | Opens camera 0, runs detection and the state machine, and shows the live view with the target center and state | `q` quits; `Space` triggers EMERGENCY |

**Expected behavior today:** no flight controller is connected, so `icarus` moves from TAKEOFF to
EMERGENCY on its first frame and reports `Flight Controller is unavailable!`. Detection and the
preview keep running. This is the intended fail-safe for a drone that can't command its motors,
not a bug. Exercising the later states needs the flight-controller and sensor interfaces to be
implemented, or stubbed for testing.

## Bench-test plan

From the proposal (slide 14). None of these has been run.

| # | Test | Proposal goal it covers |
|---|---|---|
| 1 | Build the airframe and hold a stable 60 s hover in position hold (flow + ToF) | Gate 0, before any vision work |
| 2 | ArUco frame rate and detection range on the Pi Zero 2 W | ≥ 15 fps; tag usable to about 2 m |
| 3 | Frame-to-command delay | ≤ 0.15 s |
| 4 | Mass, thrust and flight time | About 150 g; 3–4 min per pack |

The proposal's main risks: build and tuning time, the firmware target for the chosen flight
controller, Pi Zero compute and 5 V power noise, and the 3–4 min battery life. Each has a fallback:
the Plan B drone, iNav firmware, a separate 5 V regulator, and a second battery.

## Bring-up path

The order that gets the most out of each step:

1. **Bench test 2 first** (no airframe needed): ArUco detection on the Pi Zero 2 W with the OV5647.
   This answers the biggest open question, the frame rate, and replaces the red-color stand-in.
2. **MAVLink and telemetry:** implement `FlightController` and feed `SensorManager` from the
   flight controller's telemetry. The TAKEOFF and EMERGENCY checks then have real data.
3. **Port the tuned simulation logic:** tilt compensation, the ground-plane pad estimate, the
   funnel-gated descent and the ABORT timing from `simulation/controllers/drone_test2`.
4. **Logging:** per-trial logs of frames, poses and commands, matching the simulation's results
   format, so `analyze_trials.py` can score hardware trials too.
5. **Gate 0 hover, then tethered and free landings** under the 10-trial MVP protocol.
