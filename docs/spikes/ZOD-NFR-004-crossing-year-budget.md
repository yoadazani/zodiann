# ZOD-NFR-004: one-year crossing query on the mid-range phone

Measured 2026-12-18 on the phone. **The budget is met: the slowest of 828 timed runs took 587.4 ms against the limit of 2,000 ms** (Moon, 2000, every degree, launch 3). Every run of every body, the three cold runs included, was under 600 ms.

## Setup

- **Phone:** Galaxy A51 (SM-A515F), Android 13, arm64-v8a. Awake, screen on and the test app in front, on USB power, battery 100%.
- **Build:** profile, code at commit `ed65446` (the test file; the production code is unchanged by this task), `flutter build apk --profile --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/crossing_year_budget_test.dart`, Flutter 3.50.0, package `com.zodiann.app.devicetest`. The package id of each built APK was read with `aapt2` before it was installed.
- **Source:** the app's own line `zodiann ephemeris source: primary` appears in all three launches, so the primary (Swiss) source was active, not the backup.
- **Device safety:** the production `com.zodiann.app` is not installed on this phone (before or after), so there were no facts of it to compare and it was never touched. The test app existed from earlier tasks; it was replaced by two installs of `com.zodiann.app.devicetest` (`-r -t`). No other package, no `pm clear`, no uninstall.

## Method

- The test starts each query through `wheelCrossingSearchProvider` as the app binds it, which starts the ZOD-NFR-001 isolate, with no UI. The time runs from the call that starts the run to the completion of `CrossingRun.result`: isolate start-up, the computation and the transfer of the rows are in it; drawing the rows is not. The rows are capped at 2,500 as the panel asks; `total` counts all crossings.
- One body at a time over 365 days (1 January 00:00 UTC to 1 January the next year), for the years 2026 and 2000, for each of the 11 bodies. Two kinds: **every degree** (the gate, 360 targets) and **degree 0 in any sign** (the panel's own filter, a reference). Then the default "all except the Moon", degree 0, per year (a reference).
- **Launch** = one start of the test app; **run** = one timed query. Six runs per (year, body, kind) per launch, three launches (stop and start of the test app), so 18 runs per cell: 276 runs per launch, 828 in all. The first query of each launch (Sun, 2026, every degree) is labeled `cold`.
- The test asserts correctness (every result a success, rows in range, `total` ≥ rows, time order) and prints the times; the limit is judged from the printed figures. All three launches passed their assertions.
- The device log is not cleared, so each launch's log also held lines of earlier launches; lines were selected by the app's process id (13939, 14103, 14211).
- **Red check:** a build with the year 1500 failed on the "success" assertion with `CrossingQueryRejected(outsideSupportedRange)`, as intended. That build was never used for measurement.

## Results (ms; 18 runs per cell: 3 launches × 6)

### Every degree, one year (the gate)

| Body | 2026 min | 2026 avg | 2026 max | 2026 crossings | 2000 min | 2000 avg | 2000 max | 2000 crossings |
|---|---|---|---|---|---|---|---|---|
| Sun | 47 | 50 | 61 | 360 | 44 | 46 | 52 | 360 |
| Moon (rows capped at 2,500) | 532 | 546 | **568** | 4,818 | 539 | 560 | **587** | 4,799 |
| Mercury | 87 | 89 | 94 | 449 | 86 | 89 | 97 | 451 |
| Venus | 51 | 55 | 71 | 346 | 52 | 55 | 60 | 445 |
| Mars | 41 | 43 | 49 | 237 | 41 | 42 | 47 | 247 |
| Jupiter | 18 | 20 | 25 | 49 | 17 | 18 | 23 | 55 |
| Saturn | 15 | 17 | 22 | 26 | 15 | 17 | 23 | 26 |
| Uranus | 14 | 15 | 18 | 11 | 14 | 15 | 17 | 12 |
| Neptune | 13 | 15 | 18 | 8 | 13 | 15 | 20 | 8 |
| Pluto | 14 | 14 | 19 | 6 | 13 | 15 | 24 | 6 |
| Mean node | 1 | 2 | 2 | 20 | 1 | 2 | 2 | 20 |

### Per launch

| Launch | Slowest run (every degree) | Cold run (Sun, 2026) | Runs over 2,000 ms |
|---|---|---|---|
| 1 | Moon, 2026, run 1: 568.1 | 53.6 | 0 |
| 2 | Moon, 2000, run 4: 576.0 | 52.1 | 0 |
| 3 | Moon, 2000, run 2: **587.4** | 52.5 | 0 |

### The panel's own filter and the default query (references)

- Degree 0 in any sign, one body, one year: the slowest was the Moon at 255 ms (Mercury 62, Venus 36).
- The default "all except the Moon", degree 0: 2026, 174 to 203 ms, 50 crossings (equal to the 50 of the ZOD-NFR-001 record); 2000, 171 to 191 ms, 54 crossings.

## Verdict

**Met.** The slowest run of the whole measurement was 587.4 ms, 29% of the 2-second budget, including the first (cold) run of every launch and including isolate start-up and the transfer of the rows. The Moon, with the most crossings, is the slowest body in every launch.

## What this does not show

- Another phone, a release build, a debug build, the backup source (not active in these runs), the phone asleep or throttled (the ZOD-CRS-004 note recorded 7 to 120 seconds for a sleeping phone, for 3,660 days on a Galaxy S22 Ultra, debug build), iOS.
- The time from the result to a drawn table (the frame cost of mounting the rows is ZOD-NFR-001's finding), and the 3,660-day range (ZOD-CRS-004's own device test).
