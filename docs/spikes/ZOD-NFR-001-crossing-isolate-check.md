# ZOD-NFR-001: the crossing search in a background isolate, with progress and Stop

Measured 2026-12-17 with `apps/astro_mobile/integration_test/crossing_stop_performance_test.dart` (plan `docs/plans/ZOD-NFR-001-crossing-isolate-progress-stop.md`, Task 6). It measures and prints; it judges nothing.

## Setup

- **Phone:** Galaxy A51 (SM-A515F), Android 13, API 33, arm64-v8a, 60 Hz, 411 × 866 logical at 2.625; awake, on USB power, no accessibility service (`semantics` false).
- **Build:** profile, `flutter build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/crossing_stop_performance_test.dart`, Flutter 3.50.0, package `com.zodiann.app.devicetest` (checked on the APK). Only that package was installed or touched; no other Zodiann package was on the phone.
- **Source:** the real Swiss Ephemeris (`productionEphemerisDependencies`), over the device-test application's own storage. The app ran in Hebrew (its saved language), so the toast text was Hebrew.
- **Query:** all bodies except the Moon, 2020-01-01 to 2029-12-31 (3652 days, inside the 3660-day limit), degree 1 of each sign.
- **Drag:** one injected finger on the wheel's inner-disc rim, one turn every 3 s, one move and one frame per display frame (the ZOD-NFR-002 method). 3 s warm-up, then a 10 s baseline drag with nothing computing, then the same drag while the search ran.

## First measurement: criterion 1 (NFR-P3), before any fix (superseded)

**This section and the next are history, kept as measured. Their reading was overtaken by the later sections: "Cause not established" and "the result frames were fast" are disproved by "Where the slow frames are", and the figures here are not the final ones. The final result is in "Final result and accepted exception".**

The search takes about **2 s** on this phone (1973, 1979 and 2060 ms in three runs), so the whole window is short. The toast appeared after 611 to 620 ms (the 600 ms delay) and the percent rose 10, 20 … 90 (and 80 in one run), then the toast went with the result.

Last run, frames (ms; NFR-002's rule is p99 ≤ 16 and worst ≤ 32 on each thread):

| | Baseline, 10 s | While computing | From the result on |
|---|---|---|---|
| Frames | 598 | 111 | 6 |
| Build p99 / worst | 14.1 / 19.7 | **28.4 / 32.7** | 10.6 / 10.6 |
| Build frames over 16 ms | 1 | 3 | 0 |
| Raster p99 / worst | 13.0 / 19.4 | 12.8 / 13.3 | 8.5 / 8.5 |
| Worst interval | 33.3 | 33.4 | 16.7 |
| Intervals over 25 ms | 3 | 5 | 0 |

Reading:

- The interface was not blocked: frames kept coming at about 55 a second for the whole search, the drag kept moving, and no interval was longer than 50 ms.
- **Not met:** NFR-002's build p99 and worst rule, in a 2 s window. Three build frames took over 16 ms (worst 32.7 ms) before the result arrived. The raster thread was inside its limits. The result frames were fast, so the slow frames are not the table's rebuild. (Disproved below: the result frame is the slowest.)
- **Cause not established.** Candidates, none measured: the filter change that starts the search, the toast appearing at 0.6 s, and the panel redrawing at each of the nine progress steps. Whether the isolate's work affects the build thread was not measured: isolates from `Isolate.spawn` share one isolate group, so garbage-collection pauses or CPU contention on the phone are also candidates.
- Earlier runs of the same test (before the frames were split) gave the same picture: build p99 14.9 to 18.5, worst 29.8 to 36.4, worst interval 33 to 50 ms.
- Not judged by eye; finger lag was not measured.

## After the panel stopped rebuilding on progress steps (earlier measurement, superseded)

The crossings panel now rebuilds only when the search state changes, not on each of the nine progress steps (test `progress steps do not rebuild the panel`, red before, green after). Nothing the user sees changed: the toast still shows each step. Same test, same phone and conditions, two runs of the new build (commit `74b5188`):

| Build thread while computing | Run 1 | Run 2 | Before the change (last run) | Limit |
|---|---|---|---|---|
| Frames | 112 | 112 | 111 | |
| Build p99 | **27.1** | **21.4** | 28.4 | ≤ 16 |
| Build worst | 32.9 | **37.8** | 32.7 | ≤ 32 |
| Raster p99 / worst | 13.5 / 14.1 | 13.7 / 14.9 | 12.8 / 13.3 | ≤ 16 / ≤ 32 |
| Intervals over 25 ms | 7 | 4 | 5 | |

Baseline drag (nothing computing) in the same runs: build p99 14.8 and 13.1, worst 33.0 and 17.3.

**Reading:** build p99 is still above 16 ms and the worst frame in run 2 is above 32 ms, so criterion 1 stays open. The change did not bring the figure under the rule; two runs are too few to say whether it moved it at all (27.1 and 21.4 against 28.4 before). The cause stays unestablished. Stop and the post-Stop search behaved as before in both runs (taps shown in 13 to 33 ms, 50 crossings after Stop). No further optimization was made.

## Where the slow frames are (diagnosis)

`integration_test/crossing_stop_performance_test.dart` now also prints every frame over 10 ms with its time after the search began. In every run the slow frames are three, and they are the same three:

| Frame | When | Build ms (with the drag) |
|---|---|---|
| The filter changes and the search starts | 10 to 30 ms | 13.6 to 19.2 |
| The progress toast appears | about 600 to 710 ms | up to 17 |
| **The result arrives and the rows are built** | the last frame, about 1.9 to 2.0 s | **30.2 to 37.2** |

The frames between them look like the baseline drag. Nothing points at the isolate slowing the interface down: the slow frames are not spread over the search (which GC pauses or CPU contention would give), and `FrameTimingSummarizer` reports no GC counts on this build (`-1`).

**The result frame is slow with no drag at all.** `integration_test/crossing_result_frame_test.dart` runs the same eight searches with nothing else going on (build ms, 8 searches each):

| Frame | No drag |
|---|---|
| The filter changes | 7.3 to 12.7 |
| The progress toast appears | 4.4 to 9.7 |
| **The result arrives** | **24.3 to 43.5, median 29.8** |

So mounting the result rows takes about 25 to 30 ms on this phone before the wheel's own 8 to 10 ms drag frame is added. That alone is over the 16 ms budget and often over 32 ms.

What a result frame does (Flutter's widget timeline, the average of 16 to 22 result frames, in English and in Hebrew, the same):

- It builds 7 rows (the list shows what fits in 590 px) and lays out about 40 to 44 paragraphs, 6 or 7 per row, none twice.
- Paragraph creation and layout is the largest part, about 10.5 to 11.8 ms (about 0.3 ms a paragraph), then painting, 5 to 6 ms, then about 8 ms spread over many small widgets: text, rows, semantics, focus, mouse, gesture.

Experiments on the unchanged rows, no drag, 8 searches each, not committed:

| Change tried | Result frame, median (range) ms |
|---|---|
| None | 29.8 (24.3 to 43.5) |
| Rows replaced by empty boxes of the same height | 5.3 (4.3 to 8.0) |
| The tap, focus and hover wrapper removed from each row | 25.1 (23.1 to 31.9) |
| The astrological glyphs replaced by a letter | 27.2 (25.9 to 50.3) |
| The previous rows kept mounted but hidden while computing, so the next result updates them | 23.5 (17.7 to 26.0) |

The glyph fonts and the language are not the cause. No single widget is: the rows cost about 3.5 ms each, in text and widgets together.

## What was changed, and what it gave

Two costs found in the drag itself were removed, with a test each (a cache key was hashed three times a lookup, about sixty lookups a frame; the readout measured three texts with new painters every frame). The baseline drag, nothing computing, stayed at build p99 13.7 to 14.4 ms (13.1 to 14.8 before): the change is inside the noise and was not measurable on its own.

Three runs of the whole test after those changes: build p99 while computing 19.2, 19.1 and 21.5 ms; worst frame 37.2, 32.5 and 32.6 ms. The criterion is still not met, and the result frame is the reason.

## Result: criterion 2 (Stop really stops)

- **The isolate exits.** Ten Stops at 100 ms to 1000 ms after the toast appeared, each with a temporary instrument (removed, never committed). Just before `cancel()` killed the isolate it registered a second `ReceivePort` of its own through `Isolate.addOnExitListener` and started a stopwatch; the figure is the time from there to that port's exit message. The committed code closes its own port first, so it never sees the exit message; the instrument added the port and so measures the kill, not the committed path: 0.43 to 0.89 ms, median 0.52 ms (last run); this instrument was temporary and is not in the committed code. An earlier run with a Stop at the same points gave 0.39 to 1.28 ms in nine of ten and **11.5 ms** in one. A Stop tap showed the canceled toast within 13 to 30 ms (a `tester.tap` plus one frame).
- **Host test.** `crossing_run_test.dart` shows the work of a killed isolate stops growing; removing the `kill` calls makes it fail.
- **The native Swiss call.** `Isolate.kill` takes effect when a native call returns. These runs call the real library, and the Swiss calls are short, so most Stops took under 1 ms. The 11.5 ms exit may be a Stop that landed inside a call, but it cannot be told apart from other delays (a garbage collection, scheduling) with this instrument, and a Stop inside a call was not provoked on purpose. The most that is shown: the longest exit in 20 Stops was 11.5 ms.
- The canceled toast stayed after each Stop and the results area showed no rows and no message.

## After Stop

A search after the Stops answered with 50 crossings for the year 2026 (Sun to Pluto and the node, degree 0), the same count as the same query computed on the interface isolate.

## Final result and accepted exception

**Criterion 1 (NFR-P3) was not met. It is closed as an accepted exception by the owner (2026-12-17), not as a pass.** The acceptance criteria were not changed.

Final figures (Galaxy A51, profile build, three runs of the whole test at the final code; the ZOD-NFR-002 rule):

| | Run 1 | Run 2 | Run 3 | Limit |
|---|---|---|---|---|
| Build p99 while computing (ms) | **19.2** | **19.1** | **21.5** | ≤ 16 |
| Build worst frame (ms) | **37.2** | **32.5** | **32.6** | ≤ 32 |

Both limits were missed in all three runs (run 2 and 3 are 0.5 and 0.6 ms over the worst-frame limit). The drag with nothing computing sits at build p99 13.7 to 14.4 ms, so it has little room. Stop (criterion 2) passed.

**The remaining limitation.** The slow frames are three one-off frames: the search start (13.6 to 19.2 ms with the drag), the toast's appearance (up to 17 ms) and, above all, the frame the result arrives in (30 to 37 ms with the drag, 24 to 43 ms with none). Mounting the 7 visible result rows costs about 3.5 ms each on this phone (paragraph layout about 10.5 to 11.8 ms, painting 5 to 6 ms, about 8 ms in many small widgets). It happens on the interface thread whatever isolate computed the rows, so moving the work off it does not help.

**Investigation.** Frames over 10 ms were listed per run; a no-drag test (`crossing_result_frame_test.dart`) separated the result frame from the drag; Flutter's widget timeline counted builds and layouts. Tried and not kept (no drag, result frame median): none 29.8 ms; empty boxes of the same height 5.3; the tap/focus/hover wrapper removed 25.1; a letter instead of the glyphs 27.2; the old rows kept mounted but hidden 23.5. A `Row` for the date and time, and staging the rows through the list's cache extent, changed nothing.

**Kept.** The panel rebuilds only on a state change, not on each progress step (test first); a wheel label's cache key is hashed once; the readout's sign texts are measured once. The last two are inside measurement noise on their own. None changes what the user sees.

**Measured, not adopted.** A hidden, staged build of the result rows (2 rows a frame while the panel shows the computing state, shown at once when the rows in view exist) gave build p99 16.1 to 19.3 ms and worst frame 18.3 to 23.6 ms over five runs at 2 rows a frame, and p99 15.3 to 24.6 ms and worst 17.5 to 26.3 ms over four runs at 1 row a frame (p99 ≤ 16 ms in one of those nine runs); with the old rows kept hidden it gave p99 16.8 to 18.2 and worst 17.0 to 25.3 over four runs. It also delayed the result by about 0.1 to 0.3 s and held the toast at 100% until the rows were ready, which changes the progress behavior. The owner stopped further optimization, so it was not implemented, tested or committed.

**Why it stopped.** Meeting the target needs a change to how the results appear or a rewrite of the row widgets, each of which touches the interface the owner asked to keep unchanged, and even the staged build did not pass reliably. The window holds about 130 frames, so p99 is about the second-worst frame, and the drag's own spikes (about 0.7% of baseline frames over 16 ms) leave little room.

## Limits of this record

- One phone. The final figures are three runs of the whole test at the final code (see "Final result and accepted exception"); the earlier tables above were taken before the fixes and are kept as history.
- The 3652-day range took 2 s here; a slower phone or the backup source would give a longer window, in which the progress toast and Stop matter more. ZOD-NFR-004 measures the time.
