# ZOD-NFR-003: square refresh latency

Measured 2026-12-16. **The gate is not met, and the measurement is incomplete** (plan `docs/plans/ZOD-NFR-003-ZOD-NFR-005-square-refresh-and-61-render.md`, D8). Every timed event that was captured took far more than the agreed 100 ms, and the run stopped at its first numbers-mode size-up, where the typed count was not committed on the phone. Verified by FrameTiming measurements only; not judged by eye, and finger lag was not measured.

## Setup

- **Phone:** Galaxy A51 (SM-A515F), Android 13, arm64-v8a, 60 Hz, 411 × 866 logical at 2.625. Awake, battery saver off, no accessibility service (`semantics` false), battery 100 %.
- **Build:** profile, code at commit `d3a02cf`, `flutter build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/square_refresh_latency_test.dart`, Flutter 3.50.0, package `com.zodiann.app.devicetest`.
- The installed `com.zodiann.app` was not launched or changed (`lastUpdateTime` 2026-12-15 00:34:22 before and after).

## What happened, in order

1. **First run** stopped at the clock check: it required exactly one frame within 17 ms of each reading, and reading 1 matched two (a mode change is followed by a short run of frames). Nothing was reported. With the product owner's approval the check became: the 100 ms of idle before each reading has no frame, and the first frame at or after the reading starts within 17 ms of the end of the pump (plan, "Notes from implementation").
2. **Second run** (this record): the new clock check let the run go on to the timed events, which it would not have done had it failed. **The clock check's own printed lines were lost**: the phone's log buffer is 256 KiB and had rolled over by the time it was read, so the check's readings are not in this record.
3. The run then took the mode and anchor events, the size-down events and the first numbers size-up. It failed there: `Expected: <61>, Actual: <17>`. The tap on the cells summary, which should commit the typed 3721 by leaving the field, left the side at 17. The plan says this is recorded as not measured and the gate is not met, and that no controller call stands in for it. The size-up events of dates and date and time, and the cell-select reference events, had not run yet.
4. **Lost data.** Only the log lines that were still in the buffer survive: the 14 mode events below and the last 8 size-down events. The other captured events (the first mode events, the cold event, the anchor events, the first size-down events) were printed and lost with the buffer. The NFR-005 run, made afterwards, was captured to a file for that reason.

## Figures that survive (ms)

Each row is one event at 61×61 (size events from 61×61 to 21×21). Total is the time from the touch to the end of the raster work of the frame that showed the change; build is the Dart side of that frame (layout and paint included).

| Event | Lap | Wait | Build | Raster | Total |
|---|---|---|---|---|---|
| mode dates → date and time | 1 | 6.2 | 897.4 | 21.7 | 926.4 |
| mode date and time → numbers | 1 | 6.7 | 715.1 | 20.9 | 743.6 |
| mode numbers → date and time | 1 | 6.1 | 850.5 | 15.8 | 873.6 |
| mode date and time → dates | 1 | 7.9 | 724.8 | 20.3 | 754.1 |
| mode dates → numbers | 1 | 7.0 | 680.4 | 13.6 | 701.9 |
| mode numbers → dates | 2 | 10.6 | 757.2 | 17.3 | 786.1 |
| mode dates → date and time | 2 | 5.8 | 866.7 | 17.3 | 891.0 |
| mode date and time → numbers | 2 | 14.6 | 711.5 | 18.3 | 745.4 |
| mode numbers → date and time | 2 | 9.5 | 838.5 | 16.9 | 866.1 |
| mode date and time → dates | 2 | 5.3 | 683.7 | 21.8 | 711.8 |
| mode dates → numbers | 2 | 7.6 | 701.5 | 17.2 | 727.5 |
| mode numbers → dates | 3 | 5.7 | 792.2 | 16.4 | 815.5 |
| mode dates → date and time | 3 | 7.7 | 830.1 | 16.3 | 855.1 |
| mode date and time → numbers | 3 | 8.6 | 690.5 | 18.7 | 718.9 |
| size 61×61 → 21×21, date and time | 3 | 9.8 | 148.0 | 22.4 | 181.6 |
| size 61×61 → 21×21, date and time | 4 | 10.9 | 141.7 | 21.8 | 176.0 |
| size 61×61 → 21×21, date and time | 5 | 13.0 | 143.4 | 21.4 | 179.0 |
| size 61×61 → 21×21, date and time | 6 | 10.2 | 147.5 | 19.8 | 178.8 |
| size 61×61 → 21×21, date and time | 7 | 11.1 | 133.2 | 22.1 | 167.7 |
| size 61×61 → 21×21, date and time | 8 | 10.3 | 148.8 | 21.5 | 181.7 |
| size 61×61 → 21×21, date and time | 9 | 12.6 | 132.3 | 21.7 | 167.7 |
| size 61×61 → 21×21, date and time | 10 | 13.2 | 114.8 | 18.1 | 146.8 |

None had a late-placed frame. Mode changes at 61×61 took 702 to 926 ms and size changes down to 21×21 took 147 to 182 ms, in every captured event over the 100 ms limit. The time is in the build (the Dart side): 680 to 897 ms for a mode change, 115 to 149 ms for the size change, against a raster of 14 to 22 ms.

## Verdict

**Not met** against the agreed limit (every timed event at most 100 ms, the cold event included): all 22 captured events are over it. **Incomplete**: the numbers size-up is not measured (the typed count did not commit on the phone), and the anchor events, the dates and date-and-time size-up events, the cell-select baseline, the cold event and the clock check's readings were not captured.

## What this does not show

- The cause: the pattern is consistent with the labels of a changed mode or size being laid out again on the first paint of the new frame (the plan's D9 suspicion), but no baseline (the cell-select reference) was captured and no profiler was attached.
- The OS's input dispatch before the app sees the touch, the display's scan-out after the raster work, a real finger, TalkBack on, another phone, iOS, a release build.
