# ZOD-NFR-005: 61×61 square rendering

Measured 2026-12-16. **The gate is not met** (plan `docs/plans/ZOD-NFR-003-ZOD-NFR-005-square-refresh-and-61-render.md`, D8): the first render, the scroll and the resize each fail their agreed limit. The layout assertions pass. Verified by FrameTiming measurements only; not judged by eye, and finger-to-screen latency was not measured.

## Setup

- **Phone:** Galaxy A51 (SM-A515F), Android 13, arm64-v8a, 60 Hz, 411 × 866 logical at 2.625. Awake (stay-on while plugged was already set), battery saver off, no accessibility service (`semantics` false), battery 100 % at the start of the session and 91 % after both runs, 25.8 to 25.9 °C.
- **Build:** profile, code at commit `d3a02cf`, `flutter build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/square_render_performance_test.dart`, Flutter 3.50.0, package `com.zodiann.app.devicetest`. The run took 19 minutes 22 seconds and every assertion held ("All tests passed!").
- **Not recorded:** the rendering backend line (logcat was filtered to the `flutter` tag).
- The installed `com.zodiann.app` was not launched or changed: its `lastUpdateTime` is the same before and after (2026-12-15 00:34:22).
- Logcat was written to a file for the whole run (the phone's 256 KiB buffer had lost the first lines of the earlier NFR-003 run).

## Limits (agreed by the product owner)

First render: the slowest frame's build and raster each at most 100 ms (the cold start is recorded, not gated). Scroll: per run, build and raster p99 at most 16 ms and no frame over 32 ms in either. Resize: every step at which `cellSize` or the breakpoint changed has total at most 100 ms; a series with fewer than 3 changed steps is "not exercised". Layout: the assertions of plan D7.

## First render (slowest frame in the first 2 s, ms)

Cold start (the process's first, numbers 61×61): slowest build 991.1, slowest raster 118.2; its first five frames' totals were 12.1, 1115.0, 119.4, 35.1 and 21.5.

| Mode | Start | Round | Slowest build | Slowest raster | Frames |
|---|---|---|---|---|---|
| numbers | 61×61 | 1 | 991.1 | 118.2 | 51 |
| numbers | 17×17 | 1 | 87.2 | 26.7 | 111 |
| dates | 61×61 | 1 | 1040.5 | 23.7 | 57 |
| dates | 17×17 | 1 | 133.1 | 22.2 | 109 |
| datetime | 61×61 | 1 | 971.4 | 30.7 | 61 |
| datetime | 17×17 | 1 | 108.9 | 22.1 | 109 |
| dates | 61×61 | 2 | 737.9 | 18.8 | 74 |
| dates | 17×17 | 2 | 107.6 | 13.8 | 109 |
| datetime | 61×61 | 2 | 899.7 | 13.7 | 64 |
| datetime | 17×17 | 2 | 121.0 | 15.6 | 105 |
| numbers | 61×61 | 2 | 766.5 | 11.9 | 73 |
| numbers | 17×17 | 2 | 95.1 | 16.6 | 111 |
| datetime | 61×61 | 3 | 915.6 | 14.7 | 65 |
| datetime | 17×17 | 3 | 119.1 | 14.5 | 106 |
| numbers | 61×61 | 3 | 738.7 | 31.8 | 74 |
| numbers | 17×17 | 3 | 78.7 | 14.0 | 113 |
| dates | 61×61 | 3 | 825.7 | 15.1 | 69 |
| dates | 17×17 | 3 | 95.7 | 14.8 | 112 |

**Reading.**
- Every 61×61 start has a slowest build frame of 738 to 1,041 ms, against 79 to 133 ms for the 17×17 control of the same mode and round. The raster side is within the limit in all nine starts (11.9 to 31.8 ms; the cold start's 118.2 is not gated).
- The slow frame is the third of the first five in every start: one frame carries the cost. The controls' slowest frame is the startup's share; the square's share is the rest.
- **Verdict against the limit: not met** (9 of 9 gated starts over 100 ms on build).

## Scroll (3 runs of 10 s per axis and mode, 61×61, ms)

The finger swept 300 dp peak to peak on a 2 s triangle wave (300 dp/s), over the canvas. Each run moved the position, and at no run did the scroll sit at an end for more than a tenth of the frames (0 clamped frames in all 18).

| Mode | Axis | Run | Build p99 | Build worst | Raster p99 | Raster worst | Frames | Intervals over 25 ms | Worst interval |
|---|---|---|---|---|---|---|---|---|---|
| numbers | horizontal | 1 | 1.7 | 4.1 | 20.4 | 29.6 | 600 | 2 | 33.4 |
| numbers | horizontal | 2 | 1.7 | 3.9 | 21.4 | 30.7 | 599 | 3 | 33.4 |
| numbers | horizontal | 3 | 2.0 | 6.3 | 23.2 | 32.5 | 599 | 3 | 33.4 |
| numbers | vertical | 1 | 5.8 | 12.1 | 24.5 | 27.8 | 598 | 4 | 33.5 |
| numbers | vertical | 2 | 4.2 | 7.8 | 22.5 | 31.5 | 597 | 5 | 33.5 |
| numbers | vertical | 3 | 5.1 | 6.8 | 21.9 | 27.2 | 597 | 5 | 33.5 |
| dates | horizontal | 1 | 1.7 | 8.7 | 19.8 | 27.2 | 600 | 2 | 33.4 |
| dates | horizontal | 2 | 1.6 | 8.0 | 20.1 | 26.7 | 601 | 1 | 33.4 |
| dates | horizontal | 3 | 4.2 | 7.9 | 23.5 | 28.6 | 600 | 2 | 33.5 |
| dates | vertical | 1 | 5.4 | 14.7 | 20.5 | 22.0 | 600 | 2 | 33.5 |
| dates | vertical | 2 | 5.8 | 7.7 | 21.8 | 40.2 | 596 | 6 | 33.5 |
| dates | vertical | 3 | 5.6 | 8.2 | 20.6 | 24.7 | 601 | 1 | 33.3 |
| datetime | horizontal | 1 | 1.8 | 5.5 | 20.9 | 28.6 | 600 | 2 | 33.5 |
| datetime | horizontal | 2 | 2.0 | 7.4 | 22.5 | 37.1 | 598 | 4 | 33.5 |
| datetime | horizontal | 3 | 2.0 | 5.9 | 20.4 | 33.9 | 599 | 3 | 33.4 |
| datetime | vertical | 1 | 5.5 | 15.7 | 23.8 | 30.9 | 707 | 8 | 99.8 |
| datetime | vertical | 2 | 8.4 | 29.3 | 25.5 | 29.9 | 586 | 16 | 33.5 |
| datetime | vertical | 3 | 9.1 | 17.7 | 26.9 | 29.8 | 566 | 36 | 33.5 |

**Reading.**
- Build is within the limit in all 18 runs (p99 1.6 to 9.1 ms; worst 29.3 ms at most).
- Raster p99 is 19.8 to 26.9 ms in all 18 runs, above 16 ms. The worst raster frame is above 32 ms in 4 runs: numbers horizontal #3 (32.5), dates vertical #2 (40.2), date and time horizontal #2 (37.1) and #3 (33.9).
- Frame counts are close to 600 in nearly every run (the display kept up); intervals over 25 ms are 1 to 6 in most runs, 8 to 36 in the three date-and-time vertical runs (one run's worst interval was 99.8 ms).
- **Verdict against the limit: not met** (18 of 18 runs over 16 ms on raster p99).

## Resize stand-in (320 to 1,400 dp in 20 dp steps; synthetic, not a window being resized)

The device followed the size override (the rendered width matched at every step). At 61×61 the cell size is the breakpoint's normal size, so only the steps that cross a breakpoint relayout the labels (the plan expected this).

| Series | Steps | Changed (cell size or breakpoint) | Changed steps over 100 ms | Largest changed step |
|---|---|---|---|---|
| numbers 61×61 | 55 | 2 | 2 (700 dp: 729 ms; 1,100 dp: 796 ms) | 796 ms |
| dates 61×61 | 55 | 2 | 1 (700 dp: 786 ms) | 786 ms |
| date and time 61×61 | 55 | 2 | 1 (700 dp: 943 ms) | 943 ms |
| numbers 21×21 | 55 | 27 | 25 | 173 ms |
| dates 21×21 | 55 | 7 | 7 | 161 ms |
| date and time 21×21 | 55 | 2 | 1 (700 dp: 141 ms) | 142 ms |

- The three 61×61 series and the date-and-time 21×21 series have fewer than 3 changed steps, so by the agreed rule they are "not exercised"; the changed steps they have are over the limit anyway (729 to 943 ms), apart from the two 1,100 dp steps of dates and date and time at 61×61, which passed (49 and 41 ms).
- At 1,100 dp in dates and date and time the breakpoint changed but the cell size did not (52 and 58 dp stay), and the step took 49 and 41 ms: the cost sits in laying the labels out again for a new cell size, not in the relayout of the page.
- The stand-in does not resize the phone's real surface, so the raster time of these steps is about 0 ms and the totals are build time (layout and paint on the Dart side).
- The 21×21 series (441 labels, not the 3,721-label cost) have changed steps of 102 to 173 ms.
- **Verdict against the limit: not met.**

## Layout

All assertions held, in all three modes: the page has no horizontal scroll of its own at any step (the only horizontal scrollers are the square's and the text fields'); a horizontal drag on the controls panel moved nothing, on the phone as it is and at 320, 700, 1,100 and 1,400 dp; at 61×61 the square scrolled at every width, and at 17×17 and 21×21 it scrolled exactly when `squareCellSizing(...).scrolls` said it should. **Verdict: met.** A 61×61 square cannot fit any viewport (the content is at most 1,440 dp wide, the grid needs 1,892 dp or more), so this reading of "no unnecessary horizontal scroll" is the one the product owner confirmed.

## What this does not show

- The cause of the slow frame. The pattern (one 740 to 1,040 ms build frame on a first render and on each relayout of the 3,721 labels, and none when only scrolling) is consistent with the labels being laid out on the first paint of a new size, mode or cell size, which is the plan's suspicion (D9), not a finding. No profiler was attached and nothing was changed.
- Real rotation, a real window resize, a release build, TalkBack on, another phone, iOS, a hand check, and finger-to-screen latency.
