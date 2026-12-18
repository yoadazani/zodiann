# ZOD-CRS-004 criterion 2: the full 3,660-day crossing query on a mid-range phone

Task: [ZOD-CRS-004](../development/computation-engine/ZOD-CRS-004-implement-the-degree-crossing-query-api-range-body-filter-product.md), criterion 2. Plan: [`docs/plans/ZOD-CRS-004-full-range-budget-measurement.md`](../plans/ZOD-CRS-004-full-range-budget-measurement.md). Date: 2026-12-18.

## Verdict

**Met.** The slowest of 864 runs (three launches of 288) was **6,081.6 ms**, the Moon at every degree from 2000-01-01, against the limit of **20 s** (2 seconds a year, scaled to 3,660 days: 20.05 s; 20 s used). No run exceeded 6.1 s, and none of the three counted launches was invalid.

## What was measured

- Device: Samsung Galaxy A51 (SM-A515F), Android 13, arm64-v8a. Build: **profile**, test app `com.zodiann.app.devicetest`, code head `0bdb4c1` (test file `integration_test/crossing_full_range_budget_test.dart`; no production code changed).
- Path: `wheelCrossingSearchProvider` as the app binds it (the ZOD-NFR-001 isolate), no UI. The time runs from the call that starts the run to the arrival of `CrossingRun.result`, so isolate start-up, the computation and the transfer of the rows are included; drawing the rows is not.
- Range: `start + CrossingQuery.maxSpan` (3,660 days), start 2026-01-01 and 2000-01-01 (UTC).
- Cells per start year (24 each, 48 in all): each of the 11 bodies at every degree and at degree 0; "all except the Moon" at every degree and at degree 0. Six runs per cell per launch; three separate launches (the app force-stopped and started again), so 18 runs per cell. The first query of each launch is `cold`.
- Conditions: phone awake and the test app in front before and after every launch (checked with `dumpsys`), USB power, the active source `primary` (the app's own `zodiann ephemeris source:` line) in all three launches. The log was streamed to a file throughout each launch and read by process id; each launch shows `FULLRANGE done 288 runs` and no `FAILED` line. An earlier attempt (a log buffer overflow and a test missing one cell) and one launch whose log stopped early because of a script fault were discarded and none of their numbers are used.
- The test asserts what was computed (success, rows inside the range, at most 2,500 rows, `total` not below the row count, time order; the Moon at every degree returns exactly 2,500 rows with the true total above the cap; all-except-Moon at every degree has a total above its rows). It prints the times and asserts no limit.

## Results (milliseconds; min, mean, max over the 18 runs of a cell, the three launches together)

| Cell (3,660 days) | 2026 start | 2000 start |
|---|---|---|
| moon, all-degrees | 5522 / 5647 / 5915 | 5812 / 5899 / 6082 |
| all-except-moon, all-degrees | 3004 / 3063 / 3146 | 3153 / 3207 / 3248 |
| moon, degree0 | 2432 / 2482 / 2568 | 2709 / 2765 / 2945 |
| all-except-moon, degree0 | 1783 / 1815 / 1875 | 1914 / 1959 / 1999 |
| mercury, all-degrees | 877 / 898 / 969 | 912 / 942 / 1000 |
| venus, all-degrees | 512 / 537 / 586 | 532 / 554 / 657 |
| mercury, degree0 | 491 / 510 / 561 | 542 / 556 / 596 |
| sun, all-degrees | 445 / 471 / 499 | 462 / 480 / 495 |
| mars, all-degrees | 390 / 403 / 420 | 402 / 422 / 449 |
| mars, degree0 | 224 / 233 / 261 | 244 / 254 / 291 |
| venus, degree0 | 229 / 237 / 255 | 242 / 255 / 266 |
| sun, degree0 | 207 / 218 / 258 | 226 / 235 / 253 |
| jupiter, all-degrees | 165 / 171 / 187 | 175 / 184 / 205 |
| saturn, all-degrees | 145 / 149 / 160 | 154 / 159 / 177 |
| uranus, all-degrees | 133 / 138 / 149 | 137 / 147 / 170 |
| pluto, degree0 | 121 / 124 / 129 | 128 / 136 / 165 |
| pluto, all-degrees | 128 / 134 / 150 | 136 / 141 / 160 |
| neptune, all-degrees | 126 / 132 / 146 | 134 / 141 / 156 |
| jupiter, degree0 | 121 / 126 / 132 | 129 / 134 / 145 |
| uranus, degree0 | 119 / 128 / 160 | 128 / 132 / 142 |
| saturn, degree0 | 118 / 123 / 134 | 129 / 133 / 141 |
| neptune, degree0 | 116 / 121 / 135 | 126 / 132 / 138 |
| node, degree0 | 6 / 7 / 9 | 14 / 16 / 24 |
| node, all-degrees | 7 / 8 / 10 | 15 / 16 / 18 |

(Sorted by the slowest cell. Each figure is min / mean / max. The per-run lines are in the launch logs, which are not committed.)

Per launch, the slowest run: launch 1, 6,081.6 ms (Moon, every degree, 2000); launch 2, 5,952.8 ms (same cell); launch 3, 5,995.9 ms (same cell). Cold runs (Sun, every degree, 2026): 488.9, 498.8 and 480.6 ms. The Moon at every degree finds 48,220 crossings from 2026 and 48,227 from 2000 and returns 2,500 rows, so the row-cap path is the one timed.

## Reading

- Criterion 2 asks that the 3,660-day query return "within the 2-second-per-year budget scaled appropriately". Scaled, that is 20 s; the worst case the API accepts takes about 6.1 s on a mid-range phone in a profile build, 30 % of the limit. Time for a wheel user's own filter (one body, one degree): at most 2,945 ms for the Moon, 1,999 ms for the default "all except the Moon" at degree 0.
- The one-year figure of ZOD-NFR-004 (slowest 587.4 ms) is corroborating context only; this measurement is what verifies criterion 2.
- The earlier S22 Ultra debug figures (Moon 1,986 ms, all except the Moon 1,289 ms, with the phone awake, one run each) stay as history.

Deviation from the plan: the plan asked for a table per launch; this record gives one table over the 18 runs of each cell plus the per-launch slowest and cold runs. Every per-launch maximum is at most the table's maximum, so the verdict is unchanged.

## Not measured

Edge years near 1900 and 2100, another phone, a release build, the phone asleep or throttled, and the time from the result to a drawn table (ZOD-NFR-001's finding).
