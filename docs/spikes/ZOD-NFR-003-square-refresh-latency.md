# ZOD-NFR-003: square refresh latency

Measured 2026-12-16 on the phone, after the fix of plan Revision 2 (the label cache lays a cell out when it is first asked for, and the canvas paints the cells in view). **The gate is met: all 170 timed events, the cold first event included, took at most 79 ms against the limit of 100 ms** (U1). Verified by FrameTiming measurements only; not judged by eye, and finger-to-wheel latency was not measured (U3).

## Final status (2026-12-16): closed by the product owner

All 170 timed events were at most 78.7 ms against the agreed 100 ms (code `e88a76d`). Task status: Done. The code changed after this measurement (label reuse when only the side or cell size changes, `f1be9ae`; the one-cell margin, `5b42fa4`); NFR-003 was not measured again on it, by the product owner's instruction to close with the existing evidence. Both later changes only reduce the cells laid out and painted. The numbers size-up is typed through the field's text-input entry point, a stand-in for keystrokes.

## Setup

- **Phone:** Galaxy A51 (SM-A515F), Android 13, arm64-v8a, 60 Hz, 411 × 866 logical at 2.625, Impeller (OpenGLES). Awake, no accessibility service (`semantics` false).
- **Build:** profile, code at commit `e88a76d`, `flutter build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/square_refresh_latency_test.dart`, Flutter 3.50.0, package `com.zodiann.app.devicetest`. The log was captured to a file from before the app started.
- The installed `com.zodiann.app` was not launched or changed.

## How the measurement was made

`t0` is read just before the pointer goes up (before it goes down for the typed-count commit). The change frame is the first frame whose build starts after `t0`; total is `t0` to the end of that frame's raster work. Every event is asserted to have changed the canvas inputs it is meant to change. Ten events per kind. The clock check passed before the timed events (first-frame offsets 10.4, 14.2, 13.8, 14.4 and 13.2 ms, no idle frame in the 100 ms before each reading).

## Results (ms; 17 kinds × 10 = 170 events, all at 61×61 unless it is the size event)

| Event | Count | Total min | Total max | Over 100 ms | Worst build | Worst raster | Late placed |
|---|---|---|---|---|---|---|---|
| mode numbers → dates | 10 | 31 | 46 | 0 | 24 | 14 | 0 |
| mode numbers → date and time | 10 | 36 | 47 | 0 | 28 | 14 | 0 |
| mode dates → numbers | 10 | 27 | 37 | 0 | 16 | 11 | 0 |
| mode dates → date and time | 10 | 33 | 50 | 0 | 30 | 15 | 0 |
| mode date and time → dates | 10 | 32 | 44 | 0 | 22 | 15 | 0 |
| mode date and time → numbers | 10 | 25 | 45 | 0 | 25 | 11 | 0 |
| anchor to today, dates | 10 | 36 | 66 | 0 | 36 | 15 | 0 |
| anchor to now, date and time | 10 | 37 | 50 | 0 | 24 | 15 | 0 |
| size 61×61 → 21×21, numbers | 10 | 35 | 52 | 0 | 28 | 16 | 0 |
| size 61×61 → 21×21, dates | 10 | 34 | 55 | 0 | 29 | 17 | 0 |
| size 61×61 → 21×21, date and time | 10 | 38 | 79 | 0 | 41 | 25 | 0 |
| size 17×17 → 61×61, numbers (typed 3721, committed by the touch that leaves the field) | 10 | 34 | 45 | 0 | 17 | 14 | 0 |
| size 17×17 → 61×61, dates ("Show up to today") | 10 | 35 | 53 | 0 | 28 | 17 | 0 |
| size 17×17 → 61×61, date and time ("Show up to now") | 10 | 40 | 55 | 0 | 29 | 17 | 0 |
| select a cell, numbers (reference: no label rebuild) | 10 | 43 | 68 | 0 | 36 | 27 | 0 |
| select a cell, dates (reference) | 10 | 36 | 63 | 0 | 29 | 22 | 0 |
| select a cell, date and time (reference) | 10 | 45 | 66 | 0 | 33 | 24 | 0 |

- **Cold first event** (mode numbers → dates, lap 1): total 41.8 ms (build 20.0, raster 12.0).
- Before the fix the same events took 692 to 1,164 ms (mode and anchor), 129 to 217 ms (size reduction), and the cold event 829 ms; see the history below.
- The reference events (a selection change, which never laid labels out) now take about as long as the label-changing ones, which shows the label cost is gone from the events.

## Notes on the method

- **The typed count.** On the phone `WidgetTester.enterText` reaches no keyboard and does not change the field (a probe, `integration_test/square_cells_commit_probe_test.dart`, printed the text unchanged after it, and unchanged focus handling). The count is therefore typed through the text input client's own entry point (`EditableTextState.updateEditingValue`, the call the keyboard's input makes), after a real tap that focuses the field; it is committed by the field's own handling of a real touch outside it, which the timing starts before. No state controller is called. This is a stand-in for the keystrokes (a real soft keyboard is not driven), and says nothing about the keyboard's own latency.
- Two earlier runs, before the fix, are history: the first stopped at the clock check (corrected with the owner's approval, no threshold changed); the second and third measured 22 and then 110 events, all over 100 ms (mode and anchor 692 to 1,164 ms, size reductions 129 to 217 ms, cold 829 ms), and stopped at the numbers size-up, which did not commit because of the harness (above), not the product.

## Verdict

**Met.** NFR-P2 ("changing the date or mode in the square refreshes the display with no noticeable delay"), measured as touch to the end of the frame that shows the change, at most 100 ms for every timed event, the cold event included: 170 of 170 events, the slowest 79 ms.

## What this does not show

- The OS's input dispatch before the app sees the touch, the display's scan-out after the raster work, a real finger, a soft keyboard, TalkBack on, another phone, iOS, a release build.
- It does not measure the crossing-query speed, which ZOD-NFR-004 owns.
