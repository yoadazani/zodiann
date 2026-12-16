# ZOD-NFR-005: 61×61 square rendering

Measured 2026-12-16, after the fix of plan Revision 2 (the label cache lays a cell out when it is first asked for, and the canvas paints the cells in view plus a margin of three). **The gate is not met: the first render and the layout pass; the scroll fails on raster time; the resize fails at some steps.** Verified by FrameTiming measurements only; not judged by eye, and finger-to-screen latency was not measured (U3).

## Final status (2026-12-16): closed by the product owner with two accepted exceptions

**This is not a claim that the original acceptance criteria fully passed.** The product owner reviewed the results below and accepted them as sufficient for the project. Task status: Done, with these exceptions recorded.

| Criterion | Original threshold | Final result | Status |
|---|---|---|---|
| First render, gated starts, slowest build and raster | at most 100 ms each | build at most 82.8 ms, raster at most 29.3 ms (code `e88a76d`); at most 62.0 and 25.7 ms (code `f1be9ae`); at most 54.6 and 30.4 ms (code `5b42fa4` with a build that also had the Vulkan flag) | **Met** (the cold start, not gated: 127 to 193 ms build, 148 to 214 ms raster) |
| Scroll, build p99 and no build frame over 32 ms | 16 ms | p99 at most 9.8 ms, worst frame 29.1 ms (18 runs) | **Met** |
| Layout: no page-level horizontal scroll, the square's own scroller scrolls exactly when the sizer says | assertions | all pass | **Met** |
| Resize, every changed step except the 700 dp step of the numbers series | at most 100 ms | at most 61 ms (dates, date and time, 61×61 and 21×21), 21×21 numbers 26 of 27 changed steps under 100 ms | **Met** |
| **Scroll, raster p99 and no raster frame over 32 ms** | 16 ms, 32 ms | on the shipped OpenGLES backend (code `f1be9ae`): p99 16.8 to 24.6 ms in 18 of 18 runs, worst frame up to 56.8 ms, 4 runs over 32 ms. With the Vulkan flag (not shipped): p99 13.4 to 18.8 ms, 9 of 18 over 16, 6 runs with a frame over 32 | **Not met: accepted exception 1** |
| **Resize, the 700 dp step of the numbers series** | at most 100 ms | 61×61: 114 ms; 21×21: 116 ms (code `5b42fa4`; 148 and 124 ms before the one-cell margin) | **Not met: accepted exception 2** |

**Why the two exceptions were accepted (evidence, in `ZOD-NFR-005-profiler-investigation.md`):**
1. *Scroll raster.* The raster time per frame does not depend on the square: with nothing drawn in the canvas the p99 is still 17.4 ms, and removing the controls, details, legend or any single layer changes nothing. A plain Settings screen dragged the same way has p99 20.3 ms and a frame of 44.9 ms. The Skia backend is worse; Impeller's Vulkan backend is better but still above the limit in half the runs and changes the engine for every user, so it was not adopted.
2. *The 700 dp numbers step.* The label font changes at that breakpoint, so about 280 cells (432 before the one-cell margin) are really laid out again; on top of that the page changes its layout. The step also varies with the state of the device (68 to 126 ms on a fresh process, 160 to 280 ms after 40 s of scroll runs at 27 to 29 % battery). A cheaper paragraph path (Fix C) would save an estimated 10 to 15 ms; it was not implemented.

**What was kept:** lazy per-cell labels and painting only the cells in view with a margin of one cell (`167be7e`, `5b42fa4`), and label reuse when only the side or cell size changes (`f1be9ae`). **Not kept:** the Vulkan backend flag, Fix C, Fix D.

**What the final code was and was not measured with.** No full run was made on the exact shipped configuration (OpenGLES with the one-cell margin). The figures above come from three full runs: `e88a76d` (the tables below), `f1be9ae` (label reuse, margin 3, OpenGLES) and `5b42fa4`'s margin with the Vulkan flag. The build-side figures, first render and resize do not depend on the backend as far as measured; the OpenGLES scroll raster figures are those of `f1be9ae`. Smoothness was not judged by eye (decision U3); finger-to-screen latency was not measured.

The sections below are the first post-fix run (code `e88a76d`, margin 3) and are kept as the record of that run.

## Independent code review of the branch (2026-12-16)

A fresh reviewer read the whole branch (no Critical finding; `feature_square/test/canvas` 218 tests and `flutter analyze` clean at review time). Two Important findings are **open: the product owner instructed that no application code change be made beyond the one-cell margin, so they are recorded, not fixed.**

1. **Blank cells when a viewport grows with no scroll and no rebuild of the canvas** (`square_view_tracker.dart`). A scroll position does not notify when its viewport grows. A reproduction test (a canvas whose enclosing viewport grows from 300 to 800 dp with the canvas widget not rebuilt) failed: the painted rows stayed at 8 and the rows the taller viewport uncovers were not painted until the next scroll. In the app the viewport normally changes together with a rebuild of the canvas or a `MediaQuery` change (rotation, window resize, keyboard), which the tracker handles, so the case has not been seen on the phone; it is not proven impossible. Suggested fix (not applied): re-check the view in a post-frame callback that re-registers itself while the tracker is mounted (a post-frame callback schedules no frame), with the reproduction test kept.
2. **`SquareViewState.update(null, ...)` never repaints** (`square_view.dart`): if the scrollables go away the view becomes "paint all" but a partial picture stays. Suggested fix (not applied): notify when the view becomes null and the painted area does not cover the canvas.

Minor findings, also not applied: `SquareDrawing.cellNumbers` allocates and sorts a list per layer per paint (build it once per drawing); `rangeOf` would throw on a non-finite rectangle (theoretical); two equivalence tests check call counts or subsets only (compare the call lists); no widget test for a theme change together with a side change in one frame, nor for a scroll controller swap. No device identifier or personal data was found in the diff.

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
