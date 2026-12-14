# ZOD-NFR-002: wheel drag frame rate

Measured 2026-12-14. **The automated figures fail the pass rule** (plan `docs/plans/ZOD-NFR-002-wheel-drag-frame-rate.md`, D4). Drags by injected touch show skipped frames on the display. The cause on the UI thread is found; the raster thread is only partly explained.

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
- The cause is examined below.

## Drags by injected touch

Build: `-t integration_test/support/full_load_app.dart`. A scratch helper injected one finger through Android's input service (as `adb shell input` does) at 120 moves a second, on a circle of 300 px radius about the wheel's centre: one turn in 6 s (slow) and in 1 s (fast). Frames on the display were counted with `dumpsys SurfaceFlinger --timestats` over 6 s in the middle of each drag, three runs each, with no profiler attached.

| | Slow 1 | Slow 2 | Slow 3 | Fast 1 | Fast 2 | Fast 3 |
|---|---|---|---|---|---|---|
| Frames shown | 339 | 337 | 339 | 303 | 318 | 308 |
| Shown late (over 17 ms after the previous) | 20 (6 %) | 24 (7 %) | 21 (6 %) | 58 (19 %) | 43 (14 %) | 50 (16 %) |

Nearly all late frames took 33 ms, one display frame skipped; a few took 50 ms.

**Baseline.** The same injector circling on the page below the wheel scrolls it up and down, with no wheel repaint in Dart: 0.8, 2.3, 1.7 % late (slow) and 2.8, 1.4, 1.7 % (fast); the longest interval was 50 ms. Impeller still draws the wheel and the top bar's blur on each of these frames. So some late frames come with this measurement itself, and the wheel drag's 6 to 19 % is well above them.

**What this does not show:** how a person perceives it. No tool here watches motion, and the feel under a real finger (lag) was not measured.

## Cause

From the Flutter VM service (the data DevTools shows): timeline and CPU samples during a 5 s slow and a 5 s fast drag. Profiling slows the app, so the shares matter here and the absolute times less. The timeline buffer kept about 4 s of each drag.

**UI thread.**

- Painting is most of each frame: about 10.7 ms of 13.4 ms on average. Layout is 2 to 3 ms; widget builds are under 0.4 ms each.
- About half of all UI samples are inside `WheelPainter.paint`.
- Inside it, **`TextPainter.layout` is 62 %**, and `TextPainter.paint` 10 %; creating and disposing paragraphs adds more. Every label (12 signs, 24 degree numbers, 11 body glyphs, 11 body degrees) is built, laid out and disposed **on every frame**, though only its position changes.
- `drawLine` (mostly the degree ticks, one call each) is 11 %.
- By layer: body markers 40 %, degree scale 38 %, sign ring 18 %, aspect chords 1 to 2 %.

**Raster thread.** About 12.9 ms a frame (encoding 11 ms), Impeller on OpenGL ES.

- Nine render passes a frame. One takes about 5.4 ms; the other eight about 2.7 ms together.
- Probable, not proven: the extra passes come from the top bar's `BackdropFilter` blur (`zodiann_top_bar.dart`), the only one in the app, redone on every frame.
- Probable, not proven: the roughly 348 separate tick draw calls add to encoding.
- Which of these costs what cannot be separated without a changed build.

**Ruled out:** semantics (off), widget rebuild cost, aspect chord drawing on the UI thread, the integration test harness as the source of the skipped frames (frames are late without it too).

## Not measured

The measured frames include the test binding's pointer overlay. Not measured: GPU time, the crossings table with rows, change-date drag, another phone, iOS, a release build, TalkBack on.
