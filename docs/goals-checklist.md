# Icarus goals -> simulation evidence

Source: Icarus_PartA_PartB_Combined_v2.pptx, slides 5, 7 and 11.

A Webots simulation can prove the vision-guided landing behavior. It cannot prove hardware goals (cost, Pi Zero fps, flight time). Those are listed at the bottom as "show with a bench test, not the sim".

| # | Goal (from slides) | MVP target | Final target | Sim test to run | Evidence for the video |
|---|--------------------|-----------|--------------|-----------------|------------------------|
| 1 | Landing error (pad center to drone center) | mean <= 20 cm | mean <= 10 cm, >= 90% of trials <= 10 cm | 10 trials from 1 m offset (MVP), 30 trials from 1-2 m (final) | Top-down camera at touchdown with a 1 cm grid, error histogram |
| 2 | On-pad success rate | >= 70% | >= 90% | Same trials | Counter "27/30 on pad" |
| 3 | Improvement vs baseline | reported | >= 5x lower error than open-loop descent | Same protocol with the vision controller off | Side-by-side: baseline scatter vs vision scatter |
| 4 | Acquisition time | reported | pad detected <= 3 s after search starts at 1.5 m | Log timestamps | Timer overlay |
| 5 | Landing time | reported | <= 20 s from acquisition to touchdown | Log timestamps | Timer overlay |
| 6 | Zero crashes | 0 | 0 | Every trial | Crash counter stays at 0 |
| 7 | Safety: lost pad | n/a | hover/abort within 1 s in 100% of forced tests | Cover the pad mid-descent | State overlay: TRACK -> ABORT -> hover |
| 8 | Robustness (final only) | n/a | mean <= 15 cm with wind and dim light | Wind + low light trials | Wind arrow + light level overlay |

## Not provable in simulation (bench or paper evidence)
- Cost under $250 (BOM total $244, slide 17)
- Vision >= 15 fps and frame-to-command delay <= 0.15 s on the Pi Zero 2 W (bench tests 2 and 3)
- Flight time, mass, hover gate (bench tests 1 and 4)

## What the Pi controller (`hardware/pi_controller`) does today
- C++ controller for the Pi Zero 2 W, ported from the Webots `drone_test2` controller (that source is not in the repo).
- Detects a **red** target with OpenCV (`target_detection.cpp`), confirmed over 5 frames.
- States: TAKEOFF, ROTATE, SEARCH, TARGET_FOUND, ALIGN, APPROACH, DESCEND, LANDED, EMERGENCY.
- Flight controller is a placeholder until the airframe is built.
- No trial logging yet. Landing error, acquisition time and landing time are not recorded anywhere.

Gaps against the goals: no ArUco detection, no logged landing error, no open-loop baseline mode, no "abort within 1 s" timer, no wind or dim-light runs. The `emergency` path exists, so the lost-pad test (goal 7) is the nearest to ready.

## How the simulation maps to the proposal
The demo uses a red 30 x 30 cm pad as a stand-in for the nested ArUco pad, seen by a down-facing wide camera
(~42 px for the pad at 1.5 m, matching slide 14). Say on screen that red replaces ArUco in simulation.
States follow the proposal: SEARCH, ALIGN, DESCEND, FINAL, ABORT (plus EMERGENCY).
See [controller-notes.md](controller-notes.md) for what is untested.
