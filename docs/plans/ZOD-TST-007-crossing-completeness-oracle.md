# ZOD-TST-007 Dense-Scan Crossing Comparison Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: use superpowers:executing-plans and implement task by task, in order, in one session (the tasks share interfaces). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Show on the shipped ephemeris that `queryCrossings` reports every degree crossing and no other (T-CRS-2, ACC-4), by comparing it with a naive fixed-step scan that exists only in test code.

**Architecture:** Three test-support files under `apps/astro_mobile/integration_test/support/`: the scan, the comparison (which asks the query in pieces) and the run definitions. Host tests drive them with synthetic motion; one device test drives them with the production Swiss Ephemeris port, each body and pass in a background isolate.

**Tech Stack:** Dart 3.14.0, Flutter 3.50.0 (pinned), `flutter_test`, `integration_test`, `astro_core`, `ephemeris_swiss`. No new dependency.

**Spec:** [`design`](../superpowers/specs/2026-11-29-zod-tst-007-crossing-completeness-oracle-design.md). **Task file:** [`ZOD-TST-007`](../development/testing-qa/ZOD-TST-007-author-the-dense-scan-crossing-completeness-oracle-t-crs-2-acc-4.md). **Branch:** `task/ZOD-TST-007-dense-scan-crossing-oracle` (from `main` @ `876a0d4`, which holds the merged ZOD-CRS-004). Dependency: ZOD-CRS-004 meets its start condition (host tests and code review).

## Global Constraints

- Test code only: no change under any `lib/`. No new dependency.
- Production port: `SupportedRangeEphemeris(SwissEphemeris(source: NativeSwissCalculationSource(binding)))`.
- The scan imports from `astro_core` only `Body`, `EphemerisPort` and `EphemerisSuccess`. Neither the scan nor the comparison uses the splitter, the solver, turn positions, angle helpers or the splitter's sampling steps.
- Whole pass: `SupportedDateRange.start` to `.end`, 10 minutes. Fine pass: `2022-07-01T00:00Z` to `2024-01-01T00:00Z`, 1 minute. Both: all eleven `Body` values.
- Turn margin 0.05″. Time slack 1 second.
- A difference is never removed by changing the scan, the comparison or the solver without a diagnosed cause; a production change is outside this task and raised first.
- Phone: the ZOD-CRS-002 design section 9 rules; documents write `-d <device id>`, never the id.
- Host commands run with `$HOME/fvm/versions/3.50.0/bin` on `PATH`. Android tools are not on it: `export PATH="$(cygpath -u "$LOCALAPPDATA")/Android/Sdk/build-tools/36.0.0:$(cygpath -u "$LOCALAPPDATA")/Android/Sdk/platform-tools:$PATH"`.
- Before every commit, `dart run melos run lint` from the root exits 0 and the touched host test files pass (for Task 4, its step 3 build succeeds); the full `dart run melos run test` is Task 5.
- Commits: `<type>(ZOD-TST-007): …` with the session's attribution trailers; explicit staging only.

## Review Focus

1. A mistyped `SCAN_BODY` or `SCAN_PASS` selects nothing and the run looks green: it must fail (Task 3).
2. The phone sleeps or the app leaves the front mid-run: the run does not count; look at the screen state before reading timings (Task 6).
3. The log ends early (process killed, cable pulled): a pass needs all 23 tests and 22 `SCAN` lines, not the absence of a failure (Task 6).
4. A turn inside the first or last step of a pass has no neighbouring step, so the margin check does not see it. Accepted limit, recorded (Task 7).
5. A real difference on the phone: reported with both sides, investigated with superpowers:systematic-debugging, criteria left open (Task 6).

## Decisions

Beyond the design's text:

- **Departure from the specification (owner decision, 2026-11-29):** "Automated tests in the pipeline" has all unit tests, T-CRS-2 among them, run on every change. The real comparison runs only on a phone. No CI slice on a computer build is added; ZOD-TST-017 settles how Gate 1 treats it. Task 7 records this in PROGRESS Technical Decisions and the ZOD-TST-017 notes.
- The checks that the run compared something (`coverageProblem`) apply to both passes, not only the fine one.
- The fine pass runs first: it is short, so a defect shows early.
- Pieces and rows are produced lazily, so only one 3,660-day piece of rows is held (the Moon over 1900 to 2100 has nearly a million).

## File Structure

| File (under `apps/astro_mobile/` unless rooted) | Responsibility |
|---|---|
| `integration_test/support/crossing_scan.dart` | The naive scan and its two stop conditions |
| `integration_test/support/crossing_comparison.dart` | The query asked in pieces; the row-by-row comparison |
| `integration_test/support/crossing_runs.dart` | Passes, run selection, the "compared something" check |
| `integration_test/crossing_completeness_test.dart` | The device test |
| `test/crossings/synthetic_port.dart` | A port made of functions of days |
| `test/crossings/crossing_scan_test.dart`, `crossing_comparison_test.dart`, `crossing_runs_test.dart` | Host tests |
| `/test/architecture/crossing_oracle_isolation_test.dart` | Production code never imports the support files; the scan stays independent |

---

### Task 1: The scan

**Files:** create `integration_test/support/crossing_scan.dart`, `test/crossings/synthetic_port.dart`, `test/crossings/crossing_scan_test.dart`.

**Interfaces — produces:**

```dart
/// A whole degree reached between the neighbouring samples [after] and [until].
typedef ScannedCrossing =
    ({int degree, bool retrograde, DateTime after, DateTime until});

/// The scan cannot answer.
final class ScanStopped implements Exception {
  ScanStopped(this.message);
  final String message; // toString: 'ScanStopped: $message'
}

/// 0.05 arcseconds, in degrees.
const turnMarginDegrees = 0.05 / 3600;

/// Lazy, in time order.
Iterable<ScannedCrossing> scanCrossings(
  EphemerisPort port,
  Body body, {
  required DateTime from,
  required DateTime to,
  required Duration step,
});
```

`synthetic_port.dart` produces `final epoch = DateTime.utc(2000);`, `DateTime day(double d)` (`epoch` plus `d` days, rounded to the microsecond) and `SyntheticPort({required double Function(double d) longitude, double Function(double d)? speed, bool Function(DateTime utc)? failWhen})`: `position` answers `normalizeDegrees(longitude(d))` with `speed?.call(d) ?? 0`, or `OutOfCoveredRange` when `failWhen`; `coveredRange` 1800 to 2400; `meanAscendingNode` throws `UnsupportedError`.

**Rules of the scan** (the body is the implementer's):

- Samples at `from`, `from + step`, … while before `to`, then `to` itself.
- A sample with `longitude == longitude.floorToDouble()` throws `ScanStopped` naming body, instant and longitude. So does any port answer other than `EphemerisSuccess`.
- Direction of a step: the sign of `b - a` after adding or removing 360 to bring it within ±180. Equal samples cross nothing and keep the previous direction.
- Degrees passed, from integer floors only (no longitude arithmetic, which can round a whole degree away), with `fa`, `fb` the floors: upward, `(fa + j) % 360` for `j` in `1..(fb - fa) % 360`; downward, `(fa - j) % 360` for `j` in `0..<(fa - fb) % 360`.
- Where the direction changes, the extreme sample is the earlier sample of the step that shows the change. After a rise, stop if `a.floor() + 1 - a < turnMarginDegrees`; after a fall, stop if `a - a.floor() < turnMarginDegrees`.
- The speed is never read.

- [ ] **Step 1: Write the failing tests** (`crossing_scan_test.dart`, port body `Body.mercury`):

| Test name | Motion (`d` in days), range, step | Assertions |
|---|---|---|
| `finds each degree of a retrograde loop across 0, in order, with its mark` | `0.35 + 0.1 * (pow(d - 5, 3) / 3 - 4 * (d - 5))`, speed `-1000` (wrong on purpose); 0..10; 10 min | degrees `[359, 0, 0, 0, 1, 2]`; retrograde `[false, false, true, false, false, false]`; each `until - after` is 10 min; for each, the unwrapped longitude at `after` and `until` lies on opposite sides of the degree; `after` values increase |
| `samples the last instant when the step does not divide the range` | `10.3 + 0.3 * d`; 0..2.5; 1 day | one crossing: degree 11, `after == day(2)`, `until == day(2.5)` |
| `passes several degrees in one step, both ways across 0` | `358.5 + 3 * d`, then `1.5 - 3 * d`; 0..1; 1 day | `[359, 0, 1]` forward; `[1, 0, 359]` retrograde |
| `stops on a sample exactly on a whole degree` | `9.5 + 0.5 * d`; 0..2; 1 day | `throwsA(isA<ScanStopped>())` from `.toList()` |
| `stops at a turn just short of the next degree` | three cases, step 1 day, range 3..7: `20 - 0.04 / 3600 - 0.3 * pow(d - 5, 2)`; `20 + 0.04 / 3600 + 0.3 * pow(d - 5, 2)` (0.3 so that neighbouring samples are not the same distance from a degree); `360 - 0.04 / 3600 - pow(d - 5, 2)`; and range 3..8 with `20 - 0.04 / 3600 + 0.25 - pow(d - 5.5, 2)` (two equal samples at days 5 and 6) | each throws `ScanStopped` |
| `goes on at a turn farther than the margin` | `20 - 0.06 / 3600 - pow(d - 5, 2)`; 3..7; 1 day | degrees `[16, 17, 18, 19, 19, 18, 17, 16]` |
| `counts both crossings of a turn just past a degree` | `20 + 0.01 / 3600 - pow(d - 5, 2)`; 3..7; 1 day | the two rows with degree 20 have retrograde `[false, true]` |
| `stops when the port fails` | linear, `failWhen` after `day(1)`; 0..3; 1 day | throws `ScanStopped` |

- [ ] **Step 2:** `cd apps/astro_mobile && flutter test test/crossings/crossing_scan_test.dart` — fails to compile (`crossing_scan.dart` missing).
- [ ] **Step 3:** Implement `scanCrossings` (a `sync*` generator) with a header comment saying it is the test-only oracle of T-CRS-2, never the production method (R-1), and why the margin is 0.05″: a turn overshoots its samples by at most `a·h²/8`, 0.02″ at 10 minutes and 0.9°/day² (spike `ZOD-CRS-001-station-scan.md` section 1); the closest measured station is 1.18″ from a whole degree (section 8). The comment also says that the ±360 wrap is written by hand on purpose, so the oracle shares no angle helper with the code it checks: the one exception to the `signedDegreesBetween` convention.
- [ ] **Step 4:** Run the file: all pass.
- [ ] **Step 5: Mutation proof**, one at a time, each restored, each must fail a test: floors differenced without `% 360`; downward `j` from 1; the whole-degree stop removed; the turn stop removed; the margin tested against the nearest degree instead of the one beyond; the margin tested on the later sample of the step that shows the change; equal samples forgetting the previous direction; a port failure ignored; the final `to` sample dropped; the mark inverted. Record in the commit message.
- [ ] **Step 6: Commit** `test(ZOD-TST-007): add the dense-scan crossing oracle`.

---

### Task 2: The query in pieces, and the comparison

**Files:** create `integration_test/support/crossing_comparison.dart`, `test/crossings/crossing_comparison_test.dart`.

**Interfaces — consumes** Task 1; `queryCrossings`, `CrossingQuery`, `SingleBody`, `Crossing`. **Produces:**

```dart
/// The query did not give every row.
final class QueryStopped implements Exception {
  QueryStopped(this.message);
  final String message; // toString: 'QueryStopped: $message'
}

/// The rows of [body] from [from] to [to], lazy.
Iterable<Crossing> queryInPieces(
  EphemerisPort port, Body body,
  {required DateTime from, required DateTime to});

/// [compared] pairs matched before the first difference, [retrograde] of them.
typedef Comparison = ({int compared, int retrograde, String? difference});

Comparison compareCrossings(
  Body body, Iterable<ScannedCrossing> scanned, Iterable<Crossing> rows);
```

**Rules:**

- Pieces: `end = min(start + CrossingQuery.maxSpan, to)`; `SingleBody(body)`, no filters, `allRows: true`; the next piece starts at `end`; the last has `end == to`. A row at a piece's start is skipped when the previous piece had a row at that instant with the same degree. A result that is not a success, or `total != rows.length`, throws `QueryStopped` with the result and the piece.
- Comparison: walk both together. Pair `i` matches when `row.body == body`, the degrees and marks are equal, and `row.timeUtc` is within `after - 1 s` to `until + 1 s`, both ends included. Stop at the first mismatch or when one side ends first. `difference` names the body, the pair's index, both sides (or which side ended) and the previous matched pair.

- [ ] **Step 1: Write the failing tests.**

Comparison, on hand-built lists (two scanned crossings, the second retrograde; matching rows placed at `after - 1 s` and `until + 1 s`):

| Test name | Assertions |
|---|---|
| `matching rows, up to a second outside the step, have no difference` | `difference` null, `compared` 2, `retrograde` 1 |
| `reports the first difference` — one case each: a missing row, an extra row, wrong degree, wrong mark, wrong body, a row at `after - 1 s - 1 µs`, a row at `until + 1 s + 1 µs` | `difference` not null and contains the body's name; `compared` equals the index of the faulty pair |

Query, on `SyntheticPort`:

| Test name | Motion, range | Assertions |
|---|---|---|
| `a crossing on the instant two pieces share is one row` | `200 + 0.0101 * (d - 3660)`, speed `0.0101`; `day(0)`..`day(7320)`; `Body.saturn` | precondition: `queryCrossings` over each 3,660-day half has a degree 200 row at `day(3660)`; `queryInPieces` degrees are `164..236` in order, once each; the 200 row is at `day(3660)` |
| `the scan and the query agree across pieces` | the same; scan step 7 hours | `compareCrossings` gives `difference` null, `compared` 73 |
| `the scan and the query agree on a retrograde loop` | Task 1's loop with its true speed `0.1 * (pow(d - 5, 2) - 4)`; 0..10; scan step 10 min; `Body.mercury` | `difference` null, `compared` 6, `retrograde` 1 |
| `reports a crossing just after the shared instant, from the second piece` | `200 - 5e-12 + (d - 3660)`, speed `1`; `day(0)`..`day(3661)`; `Body.sun` | 3,661 rows; exactly one row with degree 200 has `timeUtc == day(3660)` |
| `asks for every row` | `0.5 + 13 * d`, speed 13; 0..200; `Body.moon` | 2,600 rows |
| `stops when the query is rejected or fails` | `from: DateTime.utc(1899)`, `to: DateTime.utc(1901)`; separately `Body.sun` over `day(0)`..`day(10)` on a port with longitude `d` and `failWhen: (_) => true` | each `.toList()` throws `QueryStopped`; its `toString()` contains `CrossingQueryRejected` in the first case and `CrossingQueryFailed` in the second |

- [ ] **Step 2:** `flutter test test/crossings/crossing_comparison_test.dart` — fails to compile.
- [ ] **Step 3:** Implement both functions.
- [ ] **Step 4:** Run `flutter test test/crossings`: all pass.
- [ ] **Step 5: Mutation proof:** no shared-instant removal; the next piece starting one microsecond after the previous end; every row at a later piece's start skipped; `allRows: false`; a non-success treated as no rows; and in the comparison, each of the body, degree, mark, earlier-bound, later-bound, missing-row and extra-row checks removed in turn. Each must fail a test; restore; record.
- [ ] **Step 6: Commit** `test(ZOD-TST-007): compare the crossing query with the scan`.

---

### Task 3: Run definitions and the isolation guard

**Files:** create `integration_test/support/crossing_runs.dart`, `test/crossings/crossing_runs_test.dart`, `/test/architecture/crossing_oracle_isolation_test.dart`.

**Interfaces — produces:**

```dart
enum ScanPass { fine, whole } // each with from, to (UTC) and step

typedef ScanRun = ({ScanPass pass, Body body});

/// Empty selects all. Fine runs first, bodies in `Body` order.
/// Throws [ArgumentError] for a name that matches nothing.
List<ScanRun> selectRuns({String body = '', String pass = ''});

/// Why [result] cannot be [body]'s real result, or null: nothing compared;
/// a retrograde Sun or Moon; a node crossing that is not retrograde; a planet
/// (Mercury to Pluto) with no retrograde, or no forward, crossing.
String? coverageProblem(Body body, Comparison result);
```

- [ ] **Step 1: Write the failing tests** (`crossing_runs_test.dart`):
  - `the passes are the design's`: whole is `SupportedDateRange.start`, `.end`, `Duration(minutes: 10)`; fine is `DateTime.utc(2022, 7)`, `DateTime.utc(2024)`, `Duration(minutes: 1)`.
  - `nothing selected means every body in both passes`: 22 runs; the first 11 fine, in `Body.values` order; the last 11 whole.
  - `one body and one pass select one run`: `selectRuns(body: 'moon', pass: 'whole')` is `[(pass: ScanPass.whole, body: Body.moon)]`; `body: 'moon'` alone gives 2; `pass: 'fine'` alone gives 11.
  - `an unknown name is an error`: `body: 'luna'` and `pass: 'full'` each throw `ArgumentError`.
  - `coverage`: with `(compared, retrograde)` — null for sun (5, 0), moon (5, 0), node (5, 5), mars (5, 2); not null for sun (0, 0), sun (5, 1), moon (5, 1), node (5, 4), mercury (5, 0), mercury (5, 5), mars (5, 0), mars (5, 5), pluto (5, 0).
- [ ] **Step 2:** `cd apps/astro_mobile && flutter test test/crossings/crossing_runs_test.dart` fails to compile. **Step 3:** implement. **Step 4:** the same command passes.
- [ ] **Step 5: Write the guard** in `/test/architecture/crossing_oracle_isolation_test.dart`, reusing `productionSources` from `production_sources.dart`. It defines `List<String> oracleImports(Map<String, String> sources)`: the paths with an `import`, `export` or `part` directive (to its `;`, so conditional URIs count) containing `integration_test/`, `crossing_scan.dart`, `crossing_comparison.dart` or `crossing_runs.dart`. Tests:
  - `the guard sees such an import` (fixture strings): a relative import, a package-style import, an export and a conditional import are reported; a comment naming the file and an unrelated import are not.
  - `no production file imports the crossing oracle`: sources non-empty and `oracleImports(productionSources(Directory('.')))` empty.
  - `the scan imports only the port, the body and the success type`: the directives of `apps/astro_mobile/integration_test/support/crossing_scan.dart`, whitespace collapsed, are exactly `dart:` imports (if any) and `import 'package:astro_core/astro_core.dart' show Body, EphemerisPort, EphemerisSuccess;`.
  - `the comparison imports only the query API`: likewise for `crossing_comparison.dart`: `dart:` imports (if any), `import 'package:astro_core/astro_core.dart' show Body, Crossing, CrossingQuery, CrossingQuerySuccess, EphemerisPort, SingleBody, queryCrossings;` and `import 'crossing_scan.dart';`, nothing else.
- [ ] **Step 6:** From the root, `dart test test/architecture/crossing_oracle_isolation_test.dart`: passes. Prove it: add a temporary `import '../integration_test/support/crossing_scan.dart';` to a file in `apps/astro_mobile/lib` (the second test fails); add `signedDegreesBetween` to the scan's `show` list (the third fails) and to the comparison's (the fourth fails); restore each. Break, one at a time, each `coverageProblem` rule (nothing compared, retrograde Sun or Moon, node, planet without retrograde, planet without forward) and `selectRuns`' unknown-name error (a test fails each time); restore; record.
- [ ] **Step 7: Commit** `test(ZOD-TST-007): define the comparison runs and keep the oracle out of production`.

---

### Task 4: The device test

**Files:** create `integration_test/crossing_completeness_test.dart`.

**Interfaces — consumes** Tasks 1 to 3 and `installTestSwissData()` (`support/swiss_data.dart`).

Shape, following `crossing_query_test.dart`:

- Header comment: T-CRS-2 and ACC-4; the section 9 phone rules; the `--dart-define` names.
- `setUpAll`: install the test data and `setEphePath` once (it applies to every isolate).
- `selectRuns(body: const String.fromEnvironment('SCAN_BODY'), pass: const String.fromEnvironment('SCAN_PASS'))`; an `ArgumentError` declares one test that fails with its message.
- One test per run, named `'<pass>: <body>'`, `Timeout(Duration(minutes: 30))`. It calls a **top-level** function that wraps `Isolate.run` (so the closure captures only the run); inside the isolate the port is built and `compareCrossings(body, scanCrossings(...), queryInPieces(...))` runs over the pass's range and step.
- In the test body, after `Isolate.run` returns (never inside the isolate), prints `SCAN <pass> <body>: <compared> crossings, <retrograde> retrograde, <ms> ms`, followed by `, DIFFERENCE <text>` when there is one; then expects `difference` null and `coverageProblem` null.
- One more test, `Mercury crosses 40 degrees three times in 2023`, declared when the selection holds fine Mercury: over `2023-04-01` to `2023-06-01` at 1 minute, the scanned crossings of 40 have marks `[false, true, false]` and `until` values `2023-04-10T21:09Z`, `2023-05-04T00:58Z`, `2023-05-25T18:08Z` (the ZOD-CRS-001 one-minute scan, independent of the solver); the query rows of 40 over the same range compare with them with no difference and `compared` 3. In an isolate too.

- [ ] **Step 1:** Write the file.
- [ ] **Step 2:** From the root: `dart run melos run lint` exit 0.
- [ ] **Step 3:** From `apps/astro_mobile`: `flutter build apk --debug --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/crossing_completeness_test.dart` succeeds, and `aapt2 dump packagename build/app/outputs/flutter-apk/app-debug.apk` prints `com.zodiann.app.devicetest`. No device command.
- [ ] **Step 4: Commit** `test(ZOD-TST-007): run the crossing comparison on the production port`.

---

### Task 5: Review and host verification

- [ ] **Step 1:** superpowers:requesting-code-review: one fresh reviewer over `876a0d4..HEAD`, implementation only (code and tests). Fix important findings, test first for defects.
- [ ] **Step 2:** From the root: `dart run melos run lint` exit 0; `dart run melos run test` exit 0. Record the counts and the head (the ZOD-CRS-004 baseline is 2,818 passed, 4 skipped; expect that plus this task's tests).
- [ ] **Step 3:** `git diff --stat origin/main..HEAD -- ":(glob)**/lib/**"` is empty.

---

### Task 6: The phone run

Needs the owner: the phone connected, awake and the app in front for about 20 minutes (screen timeout set by the owner; the run changes no device setting), and the installed `com.zodiann.app.devicetest` dealt with first.

- [ ] **Step 1:** Build the reviewed head as in Task 4 step 3.
- [ ] **Step 2:** Follow the ZOD-CRS-002 design section 9, steps 3 to 7, with this APK. The test app is already installed, so step 4 stops: ask the owner to remove it on the phone, wait, and confirm it is absent for every user. No `adb uninstall` and nothing else from step 8's list. Step 3 below is how section 9's step 6 is done.
- [ ] **Step 3:** Before `am start`, tell the owner to keep the screen on. Directly after it, read the process id with `adb -s <device id> shell pidof com.zodiann.app.devicetest`, and stream `adb -s <device id> logcat -v time --pid=<pid>` to a file in the session scratchpad (never committed).
- [ ] **Step 4:** Pass: `All tests passed!` with 23 tests, 22 `SCAN` lines, no `DIFFERENCE`. Record each line, the totals, the device model, Android version, ABI, the head, and that `com.zodiann.app`'s facts are the same before and after (absent counts as a fact).
- [ ] **Step 5:** On anything else: a sleeping phone or a cut-off log is no result (say so and ask for a rerun). A `ScanStopped`, `QueryStopped`, difference or coverage problem is investigated with superpowers:systematic-debugging and reported before anything changes. If the phone run cannot happen or does not pass, Task 7 records the task **In Progress** with every criterion open.

---

### Task 7: Documents and pull request

| Document | Change (after a passing phone run) |
|---|---|
| ZOD-TST-007 task file | **Done**; tick the three criteria; Notes: head, device, counts, and the limits (design section 6, plus: no margin check on a turn inside the first or last step of a pass) |
| ZOD-CRS-003 task file | Tick criterion 2; **Done** |
| ZOD-CRS-004 task file | Tick criterion 4; stays **In Progress** (criterion 2) |
| ZOD-TST-017 task file, Notes | T-CRS-2 and ACC-4 run only on a phone (`crossing_completeness_test.dart`), so they cannot block a pull request; the host tests cover only the oracle's own rules. This departs from the specification's "Automated tests in the pipeline" (all unit tests run on every change); this task's criterion 1 must settle how Gate 1 treats the test |
| `docs/development/TASKS.md` | ZOD-TST-007 and ZOD-CRS-003 Done |
| `docs/PROGRESS.md` | Project Status, Completed Tasks (both), Current Task, Next Recommended Task, Blockers (close the CRS-003 criterion 2 and CRS-004 criterion 4 entries; the device app now installed), Architecture Conventions under "Degree crossings" (rerun `crossing_completeness_test.dart` after a change to the splitter, solver, query, Swiss adapter, its data files, the vendored library, or the time conversion and leap-second table), Technical Decisions, Verification, Git State |

Without a passing run: the ZOD-TST-007 task file and `TASKS.md` say **In Progress**, nothing is ticked in any task file, and `PROGRESS.md` records what ran and what is open. The ZOD-TST-017 note and the departure under PROGRESS Technical Decisions are still written.

- [ ] **Step 1:** Make the changes.
- [ ] **Step 2:** Search `git log -p origin/main..HEAD` for device identifiers and other personal data; stop if any is found.
- [ ] **Step 3:** Commit `docs(ZOD-TST-007): record verification and hand-offs`; `git push -u origin task/ZOD-TST-007-dense-scan-crossing-oracle`; `gh pr create` into `main`; commit `docs(ZOD-TST-007): record PR link` and push. No merge.

## Acceptance criteria

| Criterion | Verified by |
|---|---|
| 1. T-CRS-2: nothing missing or extra for a fast and a retrograde body across the full tested range | Task 6: `whole: moon` and `whole:` Mercury to Pluto (and both passes for the rest) |
| 2. ACC-4 for all ten bodies | Task 6: both passes, Sun to Pluto; the node in addition |
| 3. The oracle only in test code | Task 3's guard, in CI |
| ZOD-CRS-003 criterion 2; ZOD-CRS-004 criterion 4 | Task 6: marks compared with counts and times, through `queryCrossings` with all rows |

## Risks

- **Duration is an estimate** (about 125 million scan calls plus the query's own, at about 10 µs from the ZOD-CRS-004 device timings; a little over 20 minutes). A much slower awake run is reported, not shortened.
- **Ten minutes as a "very small step":** the closest double crossing implied by the measured stations is hours apart; the scan stops itself where a turn comes within the margin.
- **The real comparison is not in CI** (hand-off to ZOD-TST-017).

## Plan review

### Round 1: needs user decision

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | The turn-stop tests passed with the margin tested on the wrong sample | Applied: 0.3 coefficient in two motions; mutation added |
| I2 | Important | Nothing tested a gap between query pieces | Applied: test just after the shared instant; two mutations |
| I3 | Important | `QueryStopped` had no `toString`, losing the cause across the isolate | Applied, with assertions |
| I4 | Important | Early commits had no lint gate | Applied in Global Constraints |
| I5 | Important | `adb` and `aapt2` are not on `PATH` | Applied: `PATH` line |
| M1 | Minor | Only the scan's imports were pinned | Applied: guard test for the comparison |
| M2 | Minor | Mutation proofs incomplete | Applied; Mercury coverage cases added |
| M3 | Minor | "Say how to replace" the test app had no permitted method | Applied |
| M4 | Minor | `com.zodiann.app` is not installed; process id step missing | Applied |
| M5 | Minor | Code review scope | Applied: implementation only |
| M6 | Minor | Documents for a failed run not named | Applied |
| M7 | Minor | Rerun convention missed time conversion and library | Applied |
| M8 | Minor | Command and wording gaps | Applied |
| D1 | Decision | A phone-only comparison departs from "Automated tests in the pipeline" | Keep the phone run; record the departure (Decisions, Task 7, design section 6) |

### Round 2 (focused, `acd6c28..9b3b1ff`): approve

Every round-1 finding resolved; no Critical or Important finding.

| ID | Severity | Finding | Done |
|---|---|---|---|
| R2-M1 | Minor | The Android `PATH` line used a Windows-style path | Applied: `cygpath -u` |
| R2-M2 | Minor | The process id was read before the app started | Applied |
| R2-M3 | Minor | A failed run would not record the specification departure | Applied |
| R2-M4 | Minor | The commit gate could not be met for the device test | Applied |
| R2-M5 | Minor | The port-call estimate was low | Applied |
| R2-M6 | Minor | The hand-written angle wrap not named as an exception | Applied |
| R2-M7 | Minor | The design still spoke of replacing the test app | Applied |
| R2-M8 | Minor | The failing-port query case named no body or range | Applied |

Open items: none.
