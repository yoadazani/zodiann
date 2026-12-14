# ZOD-NFR-002: wheel drag frame rate

Measured 2026-12-14. **The automated figures fail the pass rule** (plan `docs/plans/ZOD-NFR-002-wheel-drag-frame-rate.md`, D4). The drag by hand is not yet reported.

## Setup

- **Phone:** Galaxy A51 (SM-A515F), Android 13, API 33, arm64-v8a, 60 Hz, 411 × 866 logical at 2.625. Awake and kept on, battery saver off, no accessibility service (`semantics` false), battery 100 %.
- **Build:** profile, commit `cf9b9c7`, `flutter build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/wheel_drag_performance_test.dart`, Flutter 3.50.0, package `com.zodiann.app.devicetest`.
- **Rendering backend:** Impeller, OpenGL ES.
- **Load:** 11 body markers and 45 aspect chords, rotate-wheel mode, one revolution every 3 s on the inner disc's rim; 3 s warm-up, then three runs of 10 s.
- The installed `com.zodiann.app` had the same version and install times before and after.

## Figures (ms)

| | Run 1 | Run 2 | Run 3 | Limit |
|---|---|---|---|---|
| Frames | 565 | 557 | 575 | (600 at 60 Hz) |
| Build average / p90 | 12.2 / 15.0 | 12.2 / 15.1 | 12.0 / 14.7 | |
| **Build p99** | **20.4** | **22.8** | **19.0** | ≤ 16 |
| **Build worst** | **34.3** | **34.9** | 30.5 | ≤ 32 |
| Build over 16 ms (frames) | 26 | 38 | 17 | |
| Raster average / p90 | 12.8 / 14.4 | 12.9 / 14.6 | 12.7 / 13.9 | |
| **Raster p99** | **19.2** | **21.0** | **17.0** | ≤ 16 |
| **Raster worst** | 29.0 | 30.4 | **33.3** | ≤ 32 |
| Raster over 16 ms (frames) | 14 | 31 | 16 | |
| Worst frame interval | 50.0 | 41.6 | 33.5 | recorded only |
| Intervals over 25 ms | 34 | 45 | 26 | recorded only |

## Reading

- Every run fails on build p99 and raster p99.
- The averages, about 12 ms for each, leave little of the 16 ms budget on either thread.
- The frames missing from 600 (35, 43, 25) are close to the intervals over 25 ms (34, 45, 26): display frames were skipped during the drag. With build and raster both over budget in places, this is consistent with the app missing frames rather than the test failing to ask for them; it is not proven.
- The cause of the cost is not yet investigated.

## Drag by hand

Not yet reported. Build: the same, with `-t integration_test/support/full_load_app.dart`.

## Not measured

The measured frames include the test binding's pointer overlay. Not measured: the crossings table with rows, change-date drag, another phone, iOS, a release build, TalkBack on.
