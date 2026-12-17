# ZOD-NFR-001: the crossing search in a background isolate, with progress and Stop

Measured 2026-12-17 with `apps/astro_mobile/integration_test/crossing_stop_performance_test.dart` (plan `docs/plans/ZOD-NFR-001-crossing-isolate-progress-stop.md`, Task 6). It measures and prints; it judges nothing.

## Setup

- **Phone:** Galaxy A51 (SM-A515F), Android 13, API 33, arm64-v8a, 60 Hz, 411 × 866 logical at 2.625; awake, on USB power, no accessibility service (`semantics` false).
- **Build:** profile, `flutter build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/crossing_stop_performance_test.dart`, Flutter 3.50.0, package `com.zodiann.app.devicetest` (checked on the APK). Only that package was installed or touched; no other Zodiann package was on the phone.
- **Source:** the real Swiss Ephemeris (`productionEphemerisDependencies`), over the device-test application's own storage. The app ran in Hebrew (its saved language), so the toast text was Hebrew.
- **Query:** all bodies except the Moon, 2020-01-01 to 2029-12-31 (3652 days, inside the 3660-day limit), degree 1 of each sign.
- **Drag:** one injected finger on the wheel's inner-disc rim, one turn every 3 s, one move and one frame per display frame (the ZOD-NFR-002 method). 3 s warm-up, then a 10 s baseline drag with nothing computing, then the same drag while the search ran.

## Result: criterion 1 (NFR-P3)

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
- **Not met:** NFR-002's build p99 and worst rule, in a 2 s window. Three build frames took over 16 ms (worst 32.7 ms) before the result arrived. The raster thread was inside its limits. The result frames were fast, so the slow frames are not the table's rebuild.
- **Cause not established.** Candidates, none measured: the filter change that starts the search, the toast appearing at 0.6 s, and the panel redrawing at each of the nine progress steps. Whether the isolate's work affects the build thread was not measured: isolates from `Isolate.spawn` share one isolate group, so garbage-collection pauses or CPU contention on the phone are also candidates.
- Earlier runs of the same test (before the frames were split) gave the same picture: build p99 14.9 to 18.5, worst 29.8 to 36.4, worst interval 33 to 50 ms.
- Not judged by eye; finger lag was not measured.

## After the panel stopped rebuilding on progress steps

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

## Result: criterion 2 (Stop really stops)

- **The isolate exits.** Ten Stops at 100 ms to 1000 ms after the toast appeared, each with a temporary instrument (removed, never committed). Just before `cancel()` killed the isolate it registered a second `ReceivePort` of its own through `Isolate.addOnExitListener` and started a stopwatch; the figure is the time from there to that port's exit message. The committed code closes its own port first, so it never sees the exit message; the instrument added the port and so measures the kill, not the committed path: 0.43 to 0.89 ms, median 0.52 ms (last run). An earlier run with a Stop at the same points gave 0.39 to 1.28 ms in nine of ten and **11.5 ms** in one. A Stop tap showed the canceled toast within 13 to 30 ms (a `tester.tap` plus one frame).
- **Host test.** `crossing_run_test.dart` shows the work of a killed isolate stops growing; removing the `kill` calls makes it fail.
- **The native Swiss call.** `Isolate.kill` takes effect when a native call returns. These runs call the real library, and the Swiss calls are short, so most Stops took under 1 ms. The 11.5 ms exit may be a Stop that landed inside a call, but it cannot be told apart from other delays (a garbage collection, scheduling) with this instrument, and a Stop inside a call was not provoked on purpose. The most that is shown: the longest exit in 20 Stops was 11.5 ms.
- The canceled toast stayed after each Stop and the results area showed no rows and no message.

## After Stop

A search after the Stops answered with 50 crossings for the year 2026 (Sun to Pluto and the node, degree 0), the same count as the same query computed on the interface isolate.

## Limits of this record

- One phone, one run of the final test (two earlier runs of the same measurement are quoted above).
- The 3652-day range took 2 s here; a slower phone or the backup source would give a longer window, in which the progress toast and Stop matter more. ZOD-NFR-004 measures the time.
