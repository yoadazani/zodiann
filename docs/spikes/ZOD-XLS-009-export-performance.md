# ZOD-XLS-009 Export performance: figures and verdict

Plan: `docs/plans/ZOD-XLS-009-export-performance-budget.md`. Code: `buildExportBytes` (`packages/shared_export_xlsx/lib/src/export/export_bytes.dart`); the phone test `apps/astro_mobile/integration_test/export_budget_test.dart`; the host probe `packages/shared_export_xlsx/test/export/export_stage_timing_test.dart`.

## Verdict

- **Criterion 1 (EX-5, 3 s at 61×61): met on the phone.** The slowest of 54 runs (three launches, 18 each, cold runs included) was **1,010 ms**; the budget is 3,000 ms.
- **Criterion 2 (the interface stays responsive): met under the gate the owner amended after this diagnosis (plan "Implementation notes").** The build (UI) thread meets ZOD-NFR-002's rule in every window (at most 12.6 ms p99, 22.7 ms worst); the raster failures and gaps occur as often with nothing exporting, so they are the phone's noise floor, not the export's (see "Diagnosis"). Under the first gate (an absolute raster rule and an interval cap) it was not met, and that gate was dropped for that reason.

## Method

The Galaxy A51 (SM-A515F, Android 13, arm64-v8a, 60 Hz), profile build, each pair runs the export window first and then a baseline window of the same length, side-by-side application `com.zodiann.app.devicetest` (the installed `com.zodiann.app` is not on this phone and was never touched). The time is the call of `buildExportBytes` to the bytes written to a file under the system temporary directory (deleted at once), all three modes at 61×61, six runs each. The frames: a rotating solid box, a 3 s warm-up, then three pairs of an export window (three date-and-time exports back to back) and a baseline window of the same length with nothing exporting; the frames are those whose vsync start lies between the last frame before the call and the last frame of the window (`FrameTimingSummarizer` and the interval rule of ZOD-NFR-002, interval cap 33.4 ms). Logcat was captured to a file while the test ran (`logcat -d` lost lines).

## Host stage profile (Task 1; 61×61)

| mode | sheets built | sheet XML (Square, Cell list, Helper) | `build()` | bytes |
|---|---|---|---|---|
| numbers | 100 ms | 19, 92, 70 ms | 330 ms | 919,068 |
| dates | 93 ms | 20, 110, 93 ms | 302 ms | 863,731 |
| date and time | 141 ms | 31, 167, 107 ms | 307 ms | 900,715 |

The sheet XML (the Cell list the most) is about 60 to 100 % of `build()`; ZIP packing is the smaller part. Nothing needed optimising, so Task 4 was not run.

## Phone: time (ms)

| launch | numbers (cold, then 5) | dates | date and time |
|---|---|---|---|
| 1 | 1010, 836, 785, 752, 756, 773 | 795, 817, 797, 799, 834, 764 | 871, 803, 840, 888, 886, 873 |
| 2 | 822, 756, 743, 698, 699, 732 | 770, 802, 803, 796, 793, 819 | 888, 912, 885, 872, 898, 810 |
| 3 (after the window fix, below) | 811, 782, 745, 780, 786, 732 | 760, 863, 798, 767, 794, 817 | 899, 878, 876, 885, 897, 901 |

The first value of launch 1 and 3 is the cold run of the launch; launch 2 restarted the app too (its first value is cold as well). 900 KB files in every mode.

## Phone: frames (build thread / raster thread, ms; interval in ms)

| launch, pair | window | frames | build p99 / worst | raster p99 / worst | worst interval | over 33.4 |
|---|---|---|---|---|---|---|
| 1, 1 | export | 178 | 6.2 / 11.0 | 23.5 / 36.6 | 33.34 | 0 |
| 1, 1 | baseline | 179 | 1.9 / 2.2 | 11.1 / 11.8 | 16.75 | 0 |
| 1, 2 | export | 177 | 3.9 / 7.3 | 20.4 / 31.7 | 33.33 | 0 |
| 1, 2 | baseline | 178 | 2.0 / 3.7 | 16.0 / 19.1 | 16.75 | 0 |
| 1, 3 | export | 179 | 7.6 / 10.4 | 11.6 / 12.0 | 16.73 | 0 |
| 1, 3 | baseline | 179 | 3.3 / 3.6 | 14.6 / 15.4 | 16.72 | 0 |
| 2, 1 | export | 177 | 4.0 / 15.8 | 24.3 / 27.0 | 16.81 | 0 |
| 2, 1 | baseline | 176 | 2.8 / 3.5 | 19.6 / 26.4 | 33.41 | 1 |
| 2, 2 | export | 176 | 4.2 / 18.0 | 22.0 / 52.5 | **50.29** | **2** |
| 2, 2 | baseline | 177 | 2.5 / 3.2 | 20.0 / 26.3 | 33.40 | 0 |
| 2, 3 | export | 178 | 2.6 / 15.6 | 13.2 / 15.8 | 16.73 | 0 |
| 2, 3 | baseline | 177 | 3.0 / 3.4 | 11.2 / 12.9 | 16.74 | 0 |

## What the figures say

- The **build (UI) thread** stays inside the rule in all six export windows (p99 at most 7.6 ms, worst at most 18.0 ms against 16 and 32). The interface is not blocked by the build.
- The **raster thread** fails the absolute rule (p99 at most 16, worst at most 32) in four of six export windows (p99 20.4 to 24.3; one worst frame 36.6 and one 52.5), but the **idle baseline also fails it** in two of six windows (p99 19.6 and 20.0, worst 26.4), so a rotating box alone does not hold the rule on this phone every time.
- The **interval cap** held in five of six pairs; in launch 2, pair 2 the export window had a 50.3 ms gap and two intervals over 33.4 ms (the baseline of that pair: 33.4 ms), so the gate fails there. In launch 1, pairs 1 and 2, the export window had one interval of two display frames (33.3 ms), inside the cap.

## Diagnosis (after the owner chose "diagnose first")

Two more launches on the same phone and build: `export` against `spin` (an isolate that only burns CPU for the same time, no allocation) and `export` against `bytes` (the export without writing the file), six pairs each. With the first two launches, every window below is one export window or its paired idle baseline (nothing running but the animation), duplicates removed:

| variant | windows | build p99 / worst, max | raster p99 over 16 ms | windows with a gap over 33.4 ms | worst interval |
|---|---|---|---|---|---|
| real export | 18 | 12.6 / 22.7 | 9 of 18 | 4 of 18 | 50.3 |
| its idle baselines | 18 | 3.4 / 13.7 | 8 of 18 | 4 of 18 | 100.4 |
| export without the file write | 6 | 7.0 / 18.4 | 1 of 6 | 0 of 6 | 33.3 |
| its idle baselines | 6 | 2.2 / 3.6 | 3 of 6 | 1 of 6 | 50.0 |
| CPU spin, no allocation | 6 | 3.0 / 4.5 | 2 of 6 | 0 of 6 | 33.3 |
| its idle baselines | 6 | 3.5 / 3.9 | 4 of 6 | 1 of 6 | 50.5 |

- **The raster-thread and gap failures are the phone's noise floor, not the export's:** the windows with nothing running fail the absolute raster rule as often as the export windows (8 against 9 of 18), have as many gaps over 33.4 ms (4 against 4 of 18), and the worst gap of all (100 ms) is a baseline. A pure CPU spin shows the same. So the gate of plan D5 (an absolute raster rule and an interval cap) cannot tell this export from nothing on this phone.
- **What the export itself does:** the build (UI) thread goes from at most 3.4 ms (p99) in the idle windows to at most 12.6 ms, worst frame 22.7 ms. A pure CPU spin does not raise it (3.0 / 4.5 ms), and the export without the file write raises it just as much (7.0 / 18.4 ms), so the cost is not CPU contention and not the file write: it is in the build itself. The likely cause, not proven: the export allocates several megabytes of text, isolates of one group share a heap, and a collection in the export isolate pauses the interface isolate for a moment. Even so, the build thread stays inside ZOD-NFR-002's rule (p99 at most 16 ms, worst at most 32 ms) in every window.
- **Not done:** lowering the export's allocation (writing the XML into bytes without building the large strings) would be a rewrite of the sheet writers; it is not justified by the figures, because the build thread already meets the rule.


## Final run, after a window fix found in the review

The independent review found that the phone test's window start (the engine's frame time, which is the vsync target, one frame after `vsyncStart`) dropped the last frame before the call, so a freeze at the call would not have counted as an interval. The start is now one 60 Hz frame and a margin earlier (`lastFrameMicros - 20000`); the printed lead (the first kept frame 3.3 ms after the start point) confirms the frame before the call is kept. The whole test was run again (launch 3, time part included, six pairs; the baseline window of each pair runs after its export window, same length):

| | windows | build p99 / worst, max | raster p99 over 16 ms | windows with a gap over 33.4 ms | worst interval |
|---|---|---|---|---|---|
| export | 6 | 11.4 / 17.5 | 5 of 6 | 2 of 6 | 50.0 |
| idle baseline | 6 | 3.5 / 4.4 | 3 of 6 | 2 of 6 | 83.4 |

Time: the slowest of its 18 runs was 901 ms. Over all 24 real export windows against their 24 idle baselines (launch 1 and 2 pairs, the first diagnostic launch and this one): raster p99 over 16 ms in 14 against 11, windows with a gap over 33.4 ms in 6 against 6, worst gap 50.3 against 100.4 ms, build thread at most 12.6 / 22.7 ms in the export windows. The raster and gap figures are about the same with and without the export (slightly more raster p99 failures with it, within what this phone's idle windows show); the owner's amended gate judged "no worse than idle" on this evidence, without a numeric threshold, and it was set after the measurement, which the plan's notes record.
## Not verified

iOS; a second device; the time to open the file in Excel, LibreOffice or Google Sheets (not part of EX-5); the share or save step (ZOD-XLS-011).

## Rerun

From `apps/astro_mobile`, with the pinned Flutter (`<device id>` is the owner's phone; the side-by-side id only):

```
flutter build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/export_budget_test.dart
adb -s <device id> install -r -t build/app/outputs/flutter-apk/app-profile.apk
adb -s <device id> logcat -c
adb -s <device id> logcat -s flutter > xls009.txt     # keep it running
adb -s <device id> shell am start -n com.zodiann.app.devicetest/com.zodiann.app.MainActivity
```

The `XLS009 time` and `XLS009 frames` lines are the figures above.
