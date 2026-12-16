# ZOD-NFR-003: square refresh latency

Measured 2026-12-16. **The gate is not met, and the measurement is still incomplete** (plan `docs/plans/ZOD-NFR-003-ZOD-NFR-005-square-refresh-and-61-render.md`, D8). All 110 timed events that were captured took far more than the agreed 100 ms. The run stopped, as agreed, at the numbers-mode size-up, where the typed count again was not committed on the phone. Verified by FrameTiming measurements only; not judged by eye, and finger lag was not measured.

## Setup

- **Phone:** Galaxy A51 (SM-A515F), Android 13, arm64-v8a, 60 Hz, 411 × 866 logical at 2.625, Impeller (OpenGLES). Awake, no accessibility service (`semantics` false), battery 51 % at the end (temperature 26.7 °C).
- **Build:** profile, code at commit `16f32d7`, `flutter build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/square_refresh_latency_test.dart`, Flutter 3.50.0, package `com.zodiann.app.devicetest`.
- **Log:** `adb logcat -v time -s flutter` captured to a file from before the app started, so no line was lost.
- The installed `com.zodiann.app` was not launched or changed (`lastUpdateTime` 2026-12-15 00:34:22 before and after).

## History of the measurement

1. First run: stopped at the clock check (it required exactly one frame; a mode change is followed by a short run of frames). The check was corrected with the product owner's approval, no threshold changed.
2. Second run: the clock check passed but its lines, the cold event and the first events were lost with the phone's 256 KiB log buffer; it stopped at the numbers size-up (`Expected: <61>, Actual: <17>`). 22 events survived, all over 100 ms.
3. **Third run (this record, the one rerun the product owner approved):** the log captured to a file; the numbers size-up now taps the Cells field first (so it has focus), types 3721, then touches elsewhere. The count still did not commit (`Expected: <61>, Actual: <17>`), the event is recorded as **not measured**, and the run stopped there as agreed. No controller call stands in for it.

## Clock check (printed this time)

Five readings, each: no frame in the 100 ms idle before, and the first frame at or after the reading started within 17 ms of the end of the pump. Offsets of the first frame after the reading: 9.7, 14.0, 13.2, 12.9 and 13.8 ms; `idle_frames_before` was 0 in all five. The check passed before the timed events.

## Results (110 events, ms)

Mode events and the anchor events at 61×61 (10 each); size events from 61×61 to 21×21 (10 each). Total is the time from the touch to the end of the raster work of the frame that showed the change; build is the Dart side of that frame (layout and paint included); raster is the raster thread.

| Event | Count | Total min | Total max | Over 100 ms | Worst build | Worst raster |
|---|---|---|---|---|---|---|
| mode numbers → dates | 10 | 726 | 900 | 10 | 870 | 20 |
| mode numbers → date and time | 10 | 871 | 972 | 10 | 937 | 25 |
| mode dates → numbers | 10 | 713 | 841 | 10 | 819 | 24 |
| mode dates → date and time | 10 | 820 | 989 | 10 | 958 | 24 |
| mode date and time → dates | 10 | 738 | 835 | 10 | 803 | 25 |
| mode date and time → numbers | 10 | 692 | 811 | 10 | 785 | 24 |
| anchor to today, dates | 10 | 751 | 844 | 10 | 812 | 22 |
| anchor to now, date and time | 10 | 881 | 1,164 | 10 | 1,122 | 33 |
| size 61×61 → 21×21, dates | 10 | 129 | 172 | 10 | 142 | 20 |
| size 61×61 → 21×21, date and time | 10 | 146 | 217 | 10 | 179 | 24 |
| size 61×61 → 21×21, numbers | 10 | 140 | 171 | 10 | 145 | 19 |

- **Cold first event** (mode numbers → dates, lap 1): total 828.8 ms, build 804.9 ms, raster 15.9 ms.
- No event had a late-placed frame.
- In every event the time is in the build: the raster is 14 to 33 ms.

## Not measured

- **Size up to 61×61**, in all three modes. The numbers event is the one that failed: the typed count did not commit when the field was left, with the field tapped first. The dates and date-and-time size-ups come after it in the test and did not run.
- **The cell-select reference** (the baseline with no label rebuild).
- Why the count does not commit on the phone was not investigated (that would be a further cycle); the host tests of the field pass.

## Verdict

**Not met** against the agreed limit (every timed event at most 100 ms, the cold event included): 110 of 110 captured events are over it, by seven to eleven times for mode and anchor changes and by 30 to 120 % for size reductions. **Incomplete**: the size-up and cell-select events are not measured.

## What this does not show

- The cause. The profiling investigation of the plan revision (NFR-005) covers it.
- The OS's input dispatch before the app sees the touch, the display's scan-out after the raster work, a real finger, TalkBack on, another phone, iOS, a release build.
