# ZOD-XLS-009 frame-isolation study: pilot 2 (instrument validity only)

Pilot mode, one launch, one run. It checks the **recorder and the schedule**. It reports no performance metric, chooses no margin (D-A) and says nothing about criterion 2.

**Status of the technical-validity checks: 2 of the checker's checks FAILED** (details below). The capture itself is complete and intact. The failed checks are reported as failed; the tolerances were not changed after seeing the data.

## What was run

- Build: `export_frame_study_test.dart`, profile, arm64, side-by-side package `com.zodiann.app.devicetest` (checked with `aapt`). Only that package is installed on the phone.
- One launch: 1 cold block plus 18 analysed blocks = 19 blocks, 57 windows (seed 90009, defaults of the recorder).
- Capture: continuous `adb logcat -s flutter` to `raw-logs/pilot2_L1.txt`, started after `logcat -c`. Device state before and after: `device-state/`. Battery 26.1 to 26.2 C, thermal status 0, screen awake.
- Recorder changes since pilot 1 (test-only): at most 25 records and 900 characters per line (the Android cut is 1,023), a chunk number, a record count and a checksum on every frames and ftimes line, totals snapshotted before printing, a fifth frame field (`rasterFinish`), a `lateCallbacks` counter, and an `_emit` guard that refuses any line past 900 characters.

## Results

Checker: `scripts/pilot2_check.js` (output `results/pilot2_report.txt`, `results/pilot2_windows.json`). Before the run it was self-tested on a synthetic log made by the real Dart encoder: the clean log passes and eight corruptions fail (`results/checker_selftest.txt`).

### Passed

| check | result |
|---|---|
| no line truncated | 1,134 `XLS009S` lines, longest 900 characters, none reaches 1,023 |
| duplicates | none |
| frames lines | 585 lines, 12,228 records; every line's count and checksum decode; chunks 0..584 contiguous; line count, record total and global checksum equal the end line |
| ftimes lines | 490 lines, 12,229 records; same checks, all equal the end line |
| closing totals | taken before printing and equal the printed records (no race); `lateCallbacks` = 282, reported separately, not in the totals |
| record sanity | `frameNumber` strictly increasing; `vsyncStart` and callback times non-decreasing; every record has a raster finish after its vsync |
| clock alignment | callback frame time minus Stopwatch: slope 1.35 us/s, 276 us over 205 s. Callback time minus nearest `vsyncStart`: p5 -41, median 13, p95 69 us; first-decile median 13, last-decile median 12 us |
| lead frame (FrameTiming) | all 57 windows have a record with `vsyncStart` in [t0 - 20000, t0]; the post-hoc stricter test (a frame at least 5 ms before t0) also holds for 57 of 57 |
| end of data | records reach past the last window |
| schedule | 19 blocks of 3 windows, one export each, printed order matches; analysed orders EII 6, IEI 6, IIE 6 (cold block IEI); gaps 1.5005 to 1.5036 s; exports 945 to 1052 ms (cold 999 ms), inside windowUs - 500 ms |
| animation | frames per window 119 to 122 |

### FAILED (reported as failed)

1. **"Every window has an earlier callback frame in [t0 - leadUs, t0)": 56 of 57.** Window 11E (block 3): the callback frame times near t0 are -33,704, 0, 17,001 us, while `FrameTiming` has records at -50,371, -16,667, 334 us. The slot at -16.7 ms has a `FrameTiming` record but no frame callback. (The lead-frame rule that the plan defines, on `vsyncStart`, is met in that window; this check was an additional one of mine.)
2. **"Window length by Stopwatch within 5 ms of 2 s": 55 of 57.** Windows 4I and 26I are 7.8 ms and 7.7 ms longer than nominal (idle windows; all others are within -0.6 to +4.4 ms). Pilot 1's range was -0.3 to +2.4 ms. The 5 ms figure is my own technical tolerance, not a plan requirement. Frames are selected by the engine-clock constants `t0 - leadUs` and `t0 + windowUs`, not by this measured length, so the frame set of those two windows is unaffected, but the idle timer overshoot is real and unexplained.

### Post-hoc analysis (written after the two failures; `scripts/posthoc_pilot2.js`, `results/posthoc_pilot2.txt`)

- Callbacks and `FrameTiming` records are **not the same set of frames**: 47 callbacks have no record within 2 ms and 46 records have no callback (19 and 20 of them inside windows). Callbacks 12,229, records 12,228. So the callback series is not a complete reference for the frames `FrameTiming` did not report, and the pilot-1 statement that a callback existed at every gap does not generalise as a rule. Why a callback is missing is not established.
- Unreported frames (`frameNumber` gaps): 40 gaps, 51 frames of 12,279 (0.42%; pilot 1 was 0.4%): 31 single, 7 double, 2 triple. **Inside windows: export windows 8 over 19 windows, idle windows 16 over 38; outside windows 27.** Pilot 1 had none in export windows; pilot 2 does, so "none in export windows" does not hold.
- Hypothesis check (not a finding): the frame before a gap finished raster a median of 20.8 ms after the next vsync slot began, against -3.5 ms over all frames, and had raster time over 16 ms in 11 of 40 gaps (20.6% of all frames). This is consistent with "a built frame is dropped while the raster thread is behind", which remains a hypothesis; it does not establish the cause.

## What this means for validity (no performance claim)

- The **log capture is valid**: complete, untruncated, reconciled, aligned. The truncation and total-race defects of pilot 1 are fixed.
- The **unreported-frame limitation (V6) stands**: the cause is not established, and unreported frames occur in export windows as well as idle ones, so the raster and build verdicts remain subject to V6.
- The **two failed checks are open**: whether a missing callback or an idle-timer overshoot of 8 ms matters to the study is the owner's call. No pilot-2 number may be used to choose a margin.
- Frame metrics of this pilot are not computed or reported.

## Files

- `raw-logs/pilot2_L1.txt`: the original capture (CRLF; protected by the `-text` rule for `raw-logs`).
- `device-state/before.txt`, `after.txt`; `scripts/capture_device_state.sh` is shared with pilot 1 (serial from the environment, never written).
- `scripts/pilot2_check.js`, `scripts/selftest.js`, `scripts/gen_synth.dart`, `scripts/posthoc_pilot2.js`.
- `results/pilot2_report.txt`, `pilot2_windows.json`, `checker_selftest.txt`, `posthoc_pilot2.txt`.
