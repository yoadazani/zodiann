# ZOD-XLS-009 Export performance: figures and verdict

Plan: `docs/plans/ZOD-XLS-009-export-performance-budget.md`. Code: `buildExportBytes` (`packages/shared_export_xlsx/lib/src/export/export_bytes.dart`); the phone test `apps/astro_mobile/integration_test/export_budget_test.dart`; the host probe `packages/shared_export_xlsx/test/export/export_stage_timing_test.dart`.

## Verdict

| criterion | status |
|---|---|
| 1. EX-5: the 61×61 export completes within 3 s on a mid-range device | **Passed.** The slowest of 54 runs (three launches, 18 each, cold runs included) was 1,010 ms; the budget is 3,000 ms. |
| 2. The UI thread remains responsive (no dropped frames) during the export | **Not demonstrated by the measurements; closed by an owner-approved exception (2026-12-28). It is not passed and it is not experimentally proven.** See "Closure of criterion 2" at the end of this record. The measurements and the three parts below are kept unchanged as the historical evidence. |

### Criterion 2, in three parts

**The originally approved gate (plan D5, approved before any measurement): not demonstrated.** D5 required, per export window, (a) the build and the raster thread each with p99 at most 16 ms and worst frame at most 32 ms, and (b) the worst gap between frames at most max(33.4 ms, the paired idle window's worst gap) with no more gaps over 33.4 ms than the paired idle window. On the 24 real-export pairs both parts held in 9: part (a) in 10 of 24 pairs, part (b) in 19 of 24. The plan requires both parts in every repetition, so as measured D5 was not met. It is recorded as not demonstrated, not as a failure of the export, for two stated reasons: 18 of the 24 windows used the late window start, so part (b) cannot be shown from them, and the test has no way to attribute a miss to the export (see "Reading these figures").

**The amendment (owner, after the 18-pair diagnosis; not an exception):** the owner chose to judge criterion 2 on (a) the build (UI) thread meeting the NFR-002 rule in every export window, and (b) the raster thread and the frame gaps being "no worse than the idle windows across all pairs". The amendment did not set a numeric meaning for "no worse", and the owner chose it on the 18-pair figures, before the last six pairs were measured.

- **Clause (a), the UI thread: passed.** In all 24 export windows the build thread had p99 at most 12.6 ms and worst frame at most 22.7 ms (limits 16 and 32).
- **Clause (b), the raster thread and the gaps: not demonstrated.** The figures below do not show that the export is no worse than idle, and they do not show that it is worse; they are inconclusive. They include: raster p99 above 16 ms in 14 of 24 export windows against 11 of 24 idle windows, and higher with the export than in its paired idle window in 15 of 24 pairs; 6 of 24 export windows contain a gap over the 33.4 ms cap (6 of 24 idle windows do too).

**Not established either way:** whether the raster and gap results are the phone's own variation or are partly caused by the export. The earlier wording "no worse than idle" and "the phone's noise floor" overstated the figures and has been removed. The UI thread is measurably slower with the export (below), within its limits.

### Which results used which window

Only the last six pairs (launch L6, spike "launch 3") used the corrected window start. The other 18 export windows (L2 to L5) began one frame late, so a freeze right at the start of a window would not have been counted as a gap in them; a launch excluded for another reason (L1) is described in `ZOD-XLS-009-evidence/README.md`. The raw logs, the analysis scripts and every per-window result are in `ZOD-XLS-009-evidence/`.

## Measured figures (24 real-export pairs, launches L2 to L6)

Every window is about 3 s with 169 to 182 frames, so the p99 is about the second-worst frame. The export and idle windows of a pair have the same length (checked for every pair), so D5 part (b)'s count "per second of window" is the plain count. Pass counts, as measured:

| condition | export windows | idle windows |
|---|---|---|
| build thread p99 ≤ 16 ms | 24 of 24 | 24 of 24 |
| build thread worst ≤ 32 ms | 24 of 24 | 24 of 24 |
| raster thread p99 ≤ 16 ms | 10 of 24 (14 fail) | 13 of 24 (11 fail) |
| raster thread worst ≤ 32 ms | 19 of 24 | 19 of 24 |
| worst gap ≤ 33.4 ms (the cap) | 18 of 24 (6 over) | 18 of 24 (6 over) |
| no gap of 25 ms or more (no dropped frame at all) | 14 of 24 | 15 of 24 |

The original D5 per pair: part (a) 10 of 24, part (b) 19 of 24, both 9 of 24; the idle windows alone meet part (a) in 12 of 24.

Pair by pair (export against its own idle window):

| measure | export higher | export lower | median export / idle | maximum export / idle |
|---|---|---|---|---|
| build p99 | 22 pairs | 2 | 5.1 / 2.4 ms | 12.6 / 3.55 |
| build worst | 24 pairs | 0 | 14.0 / 3.4 ms | 22.7 / 13.7 |
| raster p99 | 15 pairs | 9 | 18.1 / 15.3 ms | 24.5 / 25.1 |
| raster worst | 15 pairs | 9 | 26.2 / 20.8 ms | 52.5 / 90.0 |
| worst gap | 10 pairs | 14 | 16.8 / 16.8 ms | 50.3 / 100.4 |
| gaps over 33.4 ms (count) | 5 pairs (14 equal) | 5 | 0 / 0 | 2 / 3 |

Gaps over 33.4 ms in total: 8 with the export, 9 idle. Only the last six pairs (L6, corrected window start): raster p99 over 16 ms in 5 of 6 export windows against 3 of 6 idle (median 21.2 against 15.3 ms); worst gap over the cap in 2 of 6 against 2 of 6; build thread at most 11.4 ms p99 and 17.5 ms worst; original D5 part (a) 1 of 6, part (b) 4 of 6, both 1 of 6.

The other variants (6 pairs each, never counted in the 24): the CPU spin (an isolate that only burns CPU, no allocation) does not raise the build thread (at most 3.0 / 4.5 ms) and has raster p99 over 16 ms in 2 of 6 windows against 4 of 6 idle; the export without the file write raises the build thread as much as the export does (at most 7.0 / 18.4 ms, higher in 6 of 6 pairs) and has raster p99 over 16 ms in 1 of 6 against 3 of 6 idle.

### Reading these figures (interpretation, not measurement)

- The build (UI) thread is slower with the export in nearly every pair (worst frame higher in 24 of 24), within the NFR-002 limits. That is a measurable cost of the export on the UI thread, not an absence of effect.
- The idle windows themselves also break the raster limit and the cap (11 of 24 idle windows fail the raster p99 limit and 6 of 24 exceed the cap, against 14 and 6 of 24 export windows), so the original gate, applied literally, cannot separate this export from nothing on this phone with this test.
- With 24 pairs, no numeric definition of "no worse" and no significance test, the raster and gap figures neither show an export effect nor rule one out. The CPU-spin and no-write pairs show no matching raster rise, but they are 6 pairs each. The conclusion is that the evidence is inconclusive.

## Method

The Galaxy A51 (SM-A515F, Android 13, arm64-v8a, 60 Hz), profile build, each pair runs the export window first and then a baseline window of the same length, side-by-side application `com.zodiann.app.devicetest` (the installed `com.zodiann.app` is not on this phone and was never touched). The time is the call of `buildExportBytes` to the bytes written to a file under the system temporary directory (deleted at once), all three modes at 61×61, six runs each. The frames: a rotating solid box, a 3 s warm-up, then three pairs (L2 and L3; six pairs in L4 to L6, see the evidence README for each launch's build flags) of an export window (three date-and-time exports back to back) and a baseline window of the same length with nothing exporting; the frames are those whose vsync start lies between the start point and the last frame of the window (`FrameTimingSummarizer` and the interval rule of ZOD-NFR-002, interval cap 33.4 ms). The start point is the engine's frame time of the last frame before the call, which is one frame late in launches L2 to L5 and one frame (plus a margin) earlier in L6, the only launch with the corrected start (see below). Logcat was captured to a file while the test ran (`logcat -d` lost lines).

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
| 1 (L2) | 1010, 836, 785, 752, 756, 773 | 795, 817, 797, 799, 834, 764 | 871, 803, 840, 888, 886, 873 |
| 2 (L3) | 822, 756, 743, 698, 699, 732 | 770, 802, 803, 796, 793, 819 | 888, 912, 885, 872, 898, 810 |
| 3 (L6, after the window fix) | 811, 782, 745, 780, 786, 732 | 760, 863, 798, 767, 794, 817 | 899, 878, 876, 885, 897, 901 |

The first value of each launch is its cold run (the application was restarted for each launch). 900 KB files in every mode.

## Phone: frames (build thread / raster thread, ms; interval in ms)

| launch (ID), pair | window | frames | build p99 / worst | raster p99 / worst | worst interval | over 33.4 |
|---|---|---|---|---|---|---|
| 1 (L2), 1 | export | 178 | 6.2 / 11.0 | 23.5 / 36.6 | 33.34 | 0 |
| 1 (L2), 1 | idle | 179 | 1.9 / 2.2 | 11.1 / 11.8 | 16.75 | 0 |
| 1 (L2), 2 | export | 177 | 3.9 / 7.3 | 20.4 / 31.7 | 33.33 | 0 |
| 1 (L2), 2 | idle | 178 | 2.0 / 3.7 | 16.0 / 19.1 | 16.75 | 0 |
| 1 (L2), 3 | export | 179 | 7.6 / 10.4 | 11.6 / 12.0 | 16.73 | 0 |
| 1 (L2), 3 | idle | 179 | 3.3 / 3.6 | 14.6 / 15.4 | 16.72 | 0 |
| 2 (L3), 1 | export | 177 | 4.0 / 15.8 | 24.3 / 27.0 | 16.81 | 0 |
| 2 (L3), 1 | idle | 176 | 2.8 / 3.5 | 19.6 / 26.4 | 33.41 | 1 |
| 2 (L3), 2 | export | 176 | 4.2 / 18.0 | 22.0 / 52.5 | **50.29** | **2** |
| 2 (L3), 2 | idle | 177 | 2.5 / 3.2 | 20.0 / 26.3 | 33.40 | 0 |
| 2 (L3), 3 | export | 178 | 2.6 / 15.6 | 13.2 / 15.8 | 16.73 | 0 |
| 2 (L3), 3 | idle | 177 | 3.0 / 3.4 | 11.2 / 12.9 | 16.74 | 0 |

## Per-launch tables

The table "Phone: frames" above is launches L2 and L3 ("launch 1" and "launch 2"), the first six pairs. Every window of every launch is listed in `ZOD-XLS-009-evidence/results/xls009_all_windows.txt`; `ZOD-XLS-009-evidence/README.md` maps the launch IDs to the raw logs.

## What the first six pairs showed (L2 and L3, before the window-start fix)

- The build (UI) thread stays inside the rule in all six export windows (p99 at most 7.6 ms, worst at most 18.0 ms against 16 and 32).
- The raster thread fails the absolute rule (p99 at most 16, worst at most 32) in four of six export windows (p99 20.4 to 24.3; one worst frame 36.6 and one 52.5), and the idle baseline also fails it in two of six windows (p99 19.6 and 20.0, worst 26.4).
- The interval cap held in five of six pairs; in L3 pair 2 the export window had a 50.3 ms gap and two intervals over 33.4 ms (the idle window of that pair: 33.4 ms and no interval over the cap), so D5 part (b) fails there. In L2 pairs 1 and 2 the export window had one interval of two display frames (33.3 ms), inside the cap.

## Diagnosis launches (L4 and L5, before the window-start fix)

Two more launches on the same phone and build compared the real export with a CPU spin (L4) and with the export without the file write (L5), six pairs each, plus six more pairs of the real export in each. With L2 and L3 that is the 18 real-export pairs on which the owner chose the amendment:

| variant | windows | build p99 / worst, max | raster p99 over 16 ms | windows with a gap over 33.4 ms | worst interval |
|---|---|---|---|---|---|
| real export | 18 | 12.6 / 22.7 | 9 of 18 | 4 of 18 | 50.3 |
| its idle windows | 18 | 3.4 / 13.7 | 8 of 18 | 4 of 18 | 100.4 |
| export without the file write | 6 | 7.0 / 18.4 | 1 of 6 | 0 of 6 | 33.3 |
| its idle windows | 6 | 2.2 / 3.6 | 3 of 6 | 1 of 6 | 50.0 |
| CPU spin, no allocation | 6 | 3.0 / 4.5 | 2 of 6 | 0 of 6 | 33.3 |
| its idle windows | 6 | 3.5 / 3.9 | 4 of 6 | 1 of 6 | 50.5 |

- Interpretation (no controlled test isolates it): the build thread rises with the export, not with a CPU spin (6 pairs) and not less without the file write (6 pairs), which points at the build itself rather than at CPU contention or the file write. The likely cause is not proven: the export allocates several megabytes of text, isolates of one group share a heap, and a collection in the export isolate may pause the interface isolate for a moment.
- Lowering the export's allocation (writing the XML into bytes without building the large strings) would be a rewrite of the sheet writers; it was not done, because the build thread meets its rule.

## Final run, after a window-start fix found in the review (L6, spike "launch 3")

The independent review found that the phone test's window start (the engine's frame time, which is the vsync target, one frame after `vsyncStart`) dropped the last frame before the call, so a freeze at the call would not have counted as an interval. The start is now one 60 Hz frame and a margin earlier (`lastFrameMicros - 20000`); the printed lead (the first kept frame 3.3 ms after the start point) shows the frame before the call is kept. The whole test was run again (time part included, six pairs; the idle window of each pair runs after its export window, same length). **It is the only launch with the corrected start.**

| | windows | build p99 / worst, max | raster p99 over 16 ms | windows with a gap over 33.4 ms | worst interval |
|---|---|---|---|---|---|
| export | 6 | 11.4 / 17.5 | 5 of 6 | 2 of 6 | 50.0 |
| idle | 6 | 3.5 / 4.4 | 3 of 6 | 2 of 6 | 83.4 |

The slowest of its 18 time runs was 901 ms. The UI-thread clause holds in it (at most 11.4 / 17.5 ms). Its raster p99 is higher with the export in 5 of 6 pairs (median 21.2 against 15.3 ms) and fails in 5 of 6 export windows against 3 of 6 idle; with six pairs the raster and gap results stay inconclusive.

## Not verified

iOS; a second device; the time to open the file in Excel, LibreOffice or Google Sheets (not part of EX-5); the share or save step (ZOD-XLS-011).

## Rerun

From `apps/astro_mobile`, with the pinned Flutter (`<device id>` is the owner's phone; the side-by-side id only):

```
flutter build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/export_budget_test.dart --dart-define=XLS009_PAIRS=6
adb -s <device id> install -r -t build/app/outputs/flutter-apk/app-profile.apk
adb -s <device id> logcat -c
adb -s <device id> logcat -s flutter > xls009.txt     # keep it running; `logcat -d` lost lines
adb -s <device id> shell am start -n com.zodiann.app.devicetest/com.zodiann.app.MainActivity
```

The test defaults are 3 pairs, the real export only and the time part included; `--dart-define=XLS009_PAIRS=6` is what the last launch (L6) used (the test header's "three pairs" and `logcat -d` text are older than that). The `XLS009 time` and `XLS009 frames` lines are the figures above. Keep the capture running (earlier launches overlap in the raw logs); see `ZOD-XLS-009-evidence/README.md`.

## Closure of criterion 2 (owner-approved exception, 2026-12-28)

Criterion 2 ("the UI thread remains responsive (no dropped frames) during the export") is **closed by an owner-approved exception. It is not passed and it is not experimentally proven.** The task is Done on that basis. The checkbox in the task file stays unticked for the same reason.

**Decision.** No further frame-isolation testing and no optimisation will be done at this time, and the remaining uncertainty is accepted.

**Rationale.**
- No performance problem caused by the export has been demonstrated: no user-visible degradation has been established, and criterion 1 (the export takes at most 1,010 ms against 3,000 ms) passed with a large margin.
- The available measurements are inconclusive. Against the originally approved gate (D5) the 24 export/idle pairs were not met as measured, but the idle windows fail the same limits, so the test cannot attribute a miss to the export. Against the owner's amendment the UI-thread clause passed and the raster-and-gaps clause was not demonstrated (raster p99 over 16 ms in 14 of 24 export windows against 11 of 24 idle; higher with the export in 15 of 24 pairs).
- The two frame-isolation pilots were run for instrument validity only and computed no performance metric; pilot 2's two technical checks failed, so no result from them can be used as evidence either way.
- The measurements do not establish that the export causes user-visible degradation. They equally do not establish that it does not.

**What this exception does not claim.** It does not claim that the export is free of frame impact, that the 16 ms and 33.4 ms limits hold during an export, or that any threshold was met. The UI thread was measurably slower with the export in every pair (worst frame higher in 24 of 24), within its limits. No threshold, test or assertion was changed or weakened to reach this closure.

**Preserved as historical evidence (unchanged).** The 54 time runs and the 24 export/idle pairs above and in `docs/spikes/ZOD-XLS-009-evidence/`; the pilot 1 and pilot 2 records and checkers in `docs/spikes/ZOD-XLS-009-frame-study/` (including pilot 2's failed checks and the 0.42% of frames never reported to `FrameTiming`, cause not established); the test plan `docs/plans/ZOD-XLS-009-frame-isolation-test-plan.md` with its rule V6; and the owner decisions D-A to D-F of that plan, which **stay unresolved** because the study is not pursued.

**Reopening.** If user-visible jank during an export is ever reported, criterion 2 can be reopened and the study resumed from its plan; nothing here prevents it.
