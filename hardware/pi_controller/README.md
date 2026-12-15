# Pi controller (on-board C++)

On-board flight software for the physical Icarus drone (Raspberry Pi Zero 2 W). It was ported from
the Webots `drone_test2` controller. It detects the red landing target with OpenCV (confirmed over
5 frames) and runs a state machine: TAKEOFF, ROTATE, SEARCH, TARGET_FOUND, ALIGN, APPROACH, DESCEND,
LANDED, EMERGENCY. The flight controller is a placeholder until the airframe is built.

> **Source:** snapshot of [tcoleman36-btye/Drone](https://github.com/tcoleman36-btye/Drone)
> at commit `89a523f`, written by Terrel Coleman. Make changes upstream first, then refresh this copy.

| File | Purpose |
|---|---|
| `main.cpp` | Entry point and state machine loop |
| `state_machine.hpp` | Flight states |
| `camera.*` | Camera and video input |
| `target_detection.*` | Red-target detection (OpenCV) |
| `sensor_manager.*` | Sensor readings |
| `flight_controller.*` | Motor and attitude commands (placeholder) |
| `test_detection.cpp` | Runs detection on `Videos/test_video.mp4` |

## Build
Requires a C++17 compiler, CMake 3.16+ and OpenCV (on Windows: MSYS2 UCRT64 with
`mingw-w64-ucrt-x86_64-opencv`; on the Pi: `sudo apt install libopencv-dev cmake`).

```bash
cmake -S . -B build
cmake --build build
./build/test_detection   # run from this folder so Videos/test_video.mp4 is found
./build/icarus
```

## Original README
This contains code that will make an automated drone. Originally, I made a code that made to help
simulate our vision of the drone using Weebot.
