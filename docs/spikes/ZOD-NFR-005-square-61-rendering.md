# ZOD-NFR-005: 61×61 square rendering

Measured 2026-12-16, after the fix of plan Revision 2 (the label cache lays a cell out when it is first asked for, and the canvas paints the cells in view plus a margin of three). **The gate is not met: the first render and the layout pass; the scroll fails on raster time; the resize fails at some steps.** Verified by FrameTiming measurements only; not judged by eye, and finger-to-screen latency was not measured (U3).

## Setup

- **Phone:** Galaxy A51 (SM-A515F), Android 13, arm64-v8a, 60 Hz, 411 × 866 logical at 2.625, Impeller (OpenGLES). Awake, no accessibility service (`semantics` false).
- **Build:** profile, code at commit `e88a76d`, `flutter build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/square_render_performance_test.dart`, Flutter 3.50.0, package `com.zodiann.app.devicetest`. The run took 19 minutes 7 seconds and every assertion in the test passed. The log was written to a file for the whole run.
- The installed `com.zodiann.app` was not launched or changed.

## Limits (agreed by the product owner)

First render: the slowest frame's build and raster each at most 100 ms (the cold start is recorded, not gated). Scroll: per run, build and raster p99 at most 16 ms and no frame over 32 ms in either. Resize: every step at which `cellSize` or the breakpoint changed has total at most 100 ms; a series with fewer than 3 changed steps is reported as "not exercised". Layout: no page-level horizontal scroll; only the square's own scroller scrolls sideways, and exactly when the sizer says it must.

## First render: met (the cold start is not gated)

Slowest frame in the first 2 s of each 61×61 start, against its 17×17 control of the same mode and round (ms).

| Start | Slowest build | Slowest raster |
|---|---|---|
| 61×61, 8 gated starts (rounds 1 to 3, three modes, the cold start excluded) | 42.6 to 82.8 | 13.3 to 29.3 |
| 17×17 controls | 25.8 to 53.7 | 15.4 to 20.3 |
| **Cold start** (numbers, round 1; recorded, not gated) | **155.0** | **204.1** |

Before the fix every gated 61×61 start had a slowest build of 738 to 1,041 ms. The cold start is now the only frame over 100 ms; it is the first frame of the process, so it also carries the engine's first-use work (the 17×17 control that follows it took 36 ms).

## Scroll (3 runs of 10 s per axis and mode, 61×61): not met

Build is fine; raster is not. Per run, p99 and the worst frame (ms), limit 16 and 32.

| Mode and axis | Build p99 | Build worst | Raster p99 | Raster worst |
|---|---|---|---|---|
| numbers, horizontal (3 runs) | 6.5, 6.6, 7.0 | 18.1, 17.7, 15.9 | 22.9, 23.0, 24.7 | 29.8, 30.4, 30.2 |
| numbers, vertical | 5.5, 6.6, 5.9 | 6.9, 15.6, 15.1 | 23.4, 23.3, 24.7 | 32.2, **58.1**, 29.3 |
| dates, horizontal | 2.2, 2.3, 1.8 | 4.7, 8.6, 8.1 | 21.0, 20.5, 20.9 | 27.3, 31.5, 29.4 |
| dates, vertical | 7.6, 7.3, 8.2 | 8.1, 12.0, 17.2 | 22.1, 21.7, 20.3 | 27.6, 28.1, 26.2 |
| date and time, horizontal | 8.9, 8.2, 9.1 | 21.7, 24.8, 14.7 | 24.3, 25.3, 23.6 | 29.2, 28.4, 28.7 |
| date and time, vertical | 9.5, 9.7, 9.3 | 16.2, 19.6, 12.3 | 26.6, 25.4, 24.1 | 30.3, 30.5, 30.6 |

- Build p99 is 1.8 to 9.7 ms in all 18 runs and no build frame is over 25 ms: **the build side passes.**
- **Raster p99 is 20.3 to 26.6 ms in 18 of 18 runs (limit 16)**, essentially as before the fix (19.8 to 26.9 ms), and two runs have a raster frame over 32 ms (32.2 and 58.1 ms).
- **The raster time does not depend on the labels.** Before the fix the picture held 3,721 cells, now about 300 to 400, and the raster time per scroll frame did not change (about 12 ms on average on the raster thread either way). A probe (`square_raster_probe_test.dart`) with a 17×17 square gave the same, and a control drag on the Settings screen (`square_raster_control_test.dart`) gave a raster p99 of 20.3 ms (worst 44.9 ms), on the About screen 10.2 ms, on the Square screen 18.4 ms. See the profiler investigation record.

## Resize stand-in (320 to 1,400 dp in 20 dp steps): not met

Steps at which the cell size or the breakpoint changed (limit 100 ms). The stand-in leaves the real surface unresized, so the raster is about 0 and the totals are build time.

| Series | Steps | Changed steps | Over 100 ms | Slowest changed step |
|---|---|---|---|---|
| 61×61 numbers | 55 | 2 (700, 1,100 dp) | 2 | 151 ms |
| 61×61 dates | 55 | 2 | 0 | 62 ms |
| 61×61 date and time | 55 | 2 | 0 | 69 ms |
| 21×21 numbers | 55 | 27 | **25** | 184 ms |
| 21×21 dates | 55 | 7 | 3 | 114 ms |
| 21×21 date and time | 55 | 2 | 0 | 66 ms |

The three 61×61 series have fewer than 3 changed steps ("not exercised" by the rule above), and the numbers one is over the limit at both of them. Each slow step shows a build time that follows the number of cells in view: on a wide window all 441 cells of a 21×21 square, or the 400 or so of a 61×61 one, are laid out again for the new cell size. Before the fix these steps took 729 to 943 ms at 61×61 and 102 to 173 ms at 21×21.

## Layout: met

No page-level horizontal scroll at any step; a drag outside the square moved nothing; the square scrolled exactly when the sizer said so, at every width, in all three modes.

## Verdict

**Not met.** Passing: first render (gated starts), the build side of scrolling, layout. Failing: the raster side of scrolling (all 18 runs), and the resize at 21×21 numbers, 21×21 dates and 61×61 numbers. See `docs/spikes/ZOD-NFR-005-profiler-investigation.md` for the cause of the raster figure and the plan's Revision 3 for what is proposed.

## What this does not show

- Real rotation, a real window resize, a release build, TalkBack on, another phone, iOS, a hand check and finger-to-screen latency.
