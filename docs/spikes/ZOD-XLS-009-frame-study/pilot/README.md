# ZOD-XLS-009 frame-isolation study: pilot report (technical pilot)

Plan: `docs/plans/ZOD-XLS-009-frame-isolation-test-plan.md` (Task 3). Authorised scope: one pilot launch on the Galaxy A51 to validate the technical assumptions. No sensitivity run, no confirmatory run, no margin (D-A) chosen or assumed.

**These data are not evidence about criterion 2.** The pilot validates the instrument. Its descriptive figures are labelled as such, and the frame-record figures are unreliable (see "Pilot failures"). Criterion 2 stays In Progress; D5 and the amendment are unchanged.

## What was run

| item | value |
|---|---|
| device | Galaxy A51 (SM-A515F), Android 13, 60 Hz, profile build, side-by-side `com.zodiann.app.devicetest` (the application `com.zodiann.app` is not installed and was not touched) |
| build | `flutter build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/export_frame_study_test.dart`, defaults: `XLS009S_BLOCKS=18`, `XLS009S_SEED=90009`, `XLS009S_MODE=pilot` |
| launch | one launch, 1 cold block plus 18 analysed blocks = 19 blocks, 57 windows (19 export, 38 idle); warm-up 3 s; windows 2.0 s; gaps 1.5 s; one export per window (61×61, date-and-time) |
| duration | 207.7 s by the Stopwatch (launch 14:24:45, closing line 14:28:14 on the host clock); capture by continuous `adb logcat -s flutter` to a file (never `-d`) |
| device state | before and after in `device-state/`: battery 26.5 °C then 26.7 °C, thermal status 0 both times, charging over USB, brightness 139 (manual), 60 Hz, screen awake, only the side-by-side package installed |
| not run | sensitivity run, confirmatory run, any margin or sample-size decision |

## Result of each technical assumption

| # | assumption (plan) | result |
|---|---|---|
| 1 | the engine clock and `FrameTiming` stay aligned over a launch of this length | **Validated for this launch.** The callback frame time minus the Stopwatch drifted 0.60 µs per second (125 µs over 208 s); callback frame times and `vsyncStart` agree to a median of 41 µs, and the first-decile and last-decile medians differ by 14 µs. Limit: this shows one clock base and no drift, not whether a frame's callback time is its own `vsyncStart` or the next one (the two differ by one frame and the comparison cannot tell). |
| 2 | complete log capture without dropped or truncated records | **NOT validated: failed.** The plan's 30 to 60 frames per line assumed a 4 KB line; the effective limit of this print path is **1,023 characters**. 305 of 306 frame lines were cut, losing **1,357 of 12,224 frame records (11.1%)**. The clock lines (941 characters at most) were complete. No log line was dropped by logcat itself: all 306 frame chunks, 310 clock chunks and 57 window lines arrived, in order, with no duplicates. |
| 3 | correct window boundaries and the one-frame lead | **Validated by the callback record, not fully by `FrameTiming`.** All 57 windows have an earlier callback frame in `[t0 - 20,000 µs, t0)`. By the `FrameTiming` records 52 of 57 have a frame there; the 5 failures (windows 24, 28, 41, 45, 49) are all frames whose record is missing, so they are an effect of the truncation and cannot be separated from it without a rerun. Window lengths: 1,999,669 to 2,002,401 µs by Stopwatch (nominal 2,000,000); 116 to 122 callback frames per window. |
| 4 | the continuous animation and the randomized block procedure | **Validated.** The animation ran throughout; 19 blocks of 3 windows, one export each; analysed orders `EII` 6, `IEI` 6, `IIE` 6; window starts 1,500,560 to 1,504,174 µs after the previous end (nominal 1,500,000); every export finished in 914 to 1,113 ms, inside the plan's `W - 500 ms`; the cold export took 1,113 ms. |
| 5 | device-state recording and data integrity | **Validated for the state capture** (read-only `dumpsys`, no serial in any file, checked); **the frame data integrity failed** as in row 2. |

## Pilot failures and limitations (all of them)

1. **Log lines cut at 1,023 characters** (row 2). A cut entry can end inside a number and still parse, so the checker treats any line of 1,023 characters, or with fewer entries than declared, as cut and drops its last entry. Fix needed: at most about 25 frame records per line (about 700 characters), and a payload-length guard in the recorder.
2. **FrameTiming never reported 52 frames (0.4%)**: 44 inside lines and 8 at chunk boundaries (frame numbers skipped). The cause is not known. If these are the janky frames they bias the tail low; this needs a rule before the confirmatory run (for example, a window with an unreported frame is flagged and counted).
3. **The recorder reads its closing totals after printing.** A frame arrived during printing, so the clock total in the closing line is 12,400 while the printed chunks hold 12,399. No data lost; the totals must be taken before printing.
4. **The plan's "six orders" are three.** The idle windows are named by time (early and late), so a block has only `EII`, `IEI` and `IIE`. The pilot's 18 blocks are still balanced (6 each). The plan text (design, V4, Task 1 `blockOrders`, "6m analysed blocks") should say three orders and multiples of three; this report did not edit the plan.
5. **Descriptive figures from the frame records are unreliable.** The checker prints them in section 5 of `results/pilot_report.txt` with a warning; for example gaps counted from the damaged records average about 3 per window, against about 0.2 from the complete callback times. Do not use them.
6. **Figures from the complete callback times** (descriptive, 18 analysed blocks, no verdict): windows with a gap over 33.4 ms: export 0 of 18, idle 6 of 36; mean worst gap by callback time: export 18.6 ms, idle 25.1 and 27.9 ms. Raster and build times cannot be reported from this launch.
7. **Pre-registration order.** The plan commits the margin option before pilot data (D-A is open) and sizes `N` and `σ_idle` from the pilot. This pilot ran without D-A, so its data must not be used to choose or size a margin; a margin set from them would be set after seeing data. The pilot data therefore serve only to validate the technique, and a pilot to size `N` must be rerun after D-A. This is an owner decision.
8. **One launch, one phone, 207 s, charging over USB.** Thermal status stayed 0 and the battery rose 0.2 °C; heat over launches of up to 37 blocks, and the effect of charging, are untested.
9. **The checker is temporary.** `scripts/pilot_check.js` is not the plan's pre-registered Dart analysis module (Task 1, not built) and sets no margin.

## Recommendation

**The plan is not yet technically ready for the next stage.** Two assumptions hold (clock alignment, window procedure) and one failed in a way that blocks the confirmatory design: the capture truncates frame lines. Before any further device run:

1. Change the recorder to at most about 25 frame records per line with a payload-length guard, read the closing totals before printing, and add a check that each line is under 1,000 characters. These are changes to the test-only recorder, not to the plan's design.
2. Rerun the pilot (a second pilot run, which needs your approval) to confirm complete capture and the `FrameTiming` lead check on all windows.
3. Decide D-A, then size `N` from a pilot that follows the pre-registration order; correct the plan text on the number of orders (item 4).
4. Decide the rule for frames that `FrameTiming` never reports (item 2).

## Files

| path | content |
|---|---|
| `raw-logs/pilot_L1.txt` | the capture, as received |
| `device-state/before.txt`, `after.txt` | read-only device state |
| `scripts/capture_device_state.sh` | the state capture (serial from the environment, never written) |
| `scripts/pilot_check.js` | the temporary checker; run `node scripts/pilot_check.js raw-logs/pilot_L1.txt results` |
| `results/pilot_report.txt`, `pilot_windows.json`, `pilot_windows_callback_gaps.json` | the checker output |

SHA-256 of the capture as received: `2cc36e54f2d5789ee3ddff7be1e4ed242f4c3825e7c191d8d084c68de7845394`.
