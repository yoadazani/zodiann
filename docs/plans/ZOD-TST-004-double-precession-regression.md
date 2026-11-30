# ZOD-TST-004 Double-Precession Regression Test Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: use superpowers:executing-plans and implement task by task, in order, in one session. Steps use checkbox (`- [ ]`) syntax.

**Goal:** A dedicated, permanent host test that fails clearly if a precession correction is added between a calculation source and the app's port, for the primary source and the backup.

**Architecture:** The test binds the app's position chain with `ephemerisOverrides`, once as the primary (`SupportedRangeEphemeris` → `SwissEphemeris`) and once as the backup (`SupportedRangeEphemeris` → `AstronomyEphemeris`), over a replay source that answers with the JPL Horizons longitudes, and requires each chain to return them unchanged. A test double that adds general precession on top of a chain must fail the same assertion by at least 0.13°. A root architecture guard keeps the test from being removed, skipped or loosened.

**Tech Stack:** Dart 3.14.0 / Flutter 3.50.0 (pinned), `flutter_test`, `package:test`, `flutter_riverpod`. No new dependency.

**Spec:** `assets/zodiann-specification.md` (NFR-A1, ACC-5, T-EPH-1, "Computation settings that must be fixed and documented"). **Task file:** [`ZOD-TST-004`](../development/testing-qa/ZOD-TST-004-author-the-double-precession-regression-test-t-eph-1-guard-acc-5.md). **Branch:** `task/ZOD-TST-004-double-precession-regression` (from `main` @ `f0c23d4`). Dependencies ZOD-EPH-002 and ZOD-TST-001: Done and merged. The backup adapter it also covers (ZOD-EPH-004) is merged.

## Global Constraints

- Test code only: no change under any `lib/` is committed. No new dependency. If the test fails against the current code, that is a finding: stop, diagnose (superpowers:systematic-debugging) and raise it; do not loosen the test.
- NFR-A1: "Body positions correspond to the ecliptic longitude of date (a tropical zodiac wheel), with no extra precession correction. This is a mandatory regression test". ACC-5: "The regression test for the double precession correction (T-EPH-1) remains mandatory." Specification: such a mistake "shifts all positions by a few tenths of a degree".
- Criterion 1: reintroducing a precession correction into a test double "causes this test to fail clearly, not marginally". Criterion 2: the test is "marked in the suite as permanent/non-removable (comment or tag)".
- Accuracy-test convention (PROGRESS): expected values are independent of production. The flag word, body numbers, precession coefficients, range ends and tolerances are literals in the test; no production constant or angle helper takes part in a judgement.
- The device accuracy gates, the Horizons dataset, the node reference and the adapters stay unchanged.
- In Git Bash, first `export PATH="$HOME/fvm/versions/3.50.0/bin:$PATH"` (prepended, ahead of the global Flutter). Run one test process at a time. If `git status --short` shows the generated files in `packages/shared_ui/lib/l10n/` deleted, restore them with `git checkout -- packages/shared_ui/lib/l10n`.
- Before every commit: `dart run melos run lint` from the root exits 0.
- Commits: `<type>(ZOD-TST-004): …` with the session's attribution trailers; explicit staging only.

## Review Focus

1. A real library, its build or its Dart binding (`NativeSwissCalculationSource`, `SwissEphemerisBinding`, `NativeBodyStateSource`, the C shim) answering in another frame: this host test cannot see it. The device gates `swiss_ephemeris_accuracy_test.dart` (1″) and `astronomy_accuracy_test.dart` (60″) cover it; neither runs in CI.
2. A correction added to one body only: each (body, instant) row is judged alone (mutant M3).
3. A correction that vanishes at its own reference epoch, so rows near it pass: the detectable rows are counted per epoch, and the rows must span the range of each source.
4. A changed flag word (J2000, sidereal, no nutation) instead of added arithmetic: the primary replay refuses any word but 258 (mutant M4).
5. A precession added in `bootstrapOverrides`, in `productionEphemerisDependencies` or above the port (feature code): not covered by this task, and no task file currently owns such a check.

## Decisions

- **Host test, no device run.** The criterion asks for a test double, and a permanent guard has to run on every pull request (`Full suite`); device tests do not run in CI. What the replay proves is that `ephemerisOverrides`, the range guard, both adapters and the node formula return unchanged the longitude their calculation source gives them (the node: matches the Swiss mean node). The replay stands in for `NativeSwissCalculationSource` and `NativeBodyStateSource`, so those classes, the FFI bindings, the native code and the libraries' own frame are checked only by the device gates. No test compares a longitude obtained through `productionEphemerisDependencies` or `bootstrapOverrides` with a reference.
- **Both sources (owner decision, 2026-11-30):** NFR-A1 and the `EphemerisPort` contract forbid the correction for every source. The backup has its own range, which ends at 2100-01-01T12:00Z.
- **It lives in `apps/astro_mobile/test/accuracy/`**, not in an adapter package: only the app can bind `ephemerisOverrides`, so a correction added in `ephemerisOverrides`, the range guard, an adapter, the Swiss time conversion or the node formula fails the same test. This is the first app-level accuracy suite. It wraps angles by hand, so it shares no angle helper with the code it checks.
- **All eleven bodies.** The spec says "all positions". The ten physical bodies are compared with Horizons (630 rows for the primary, 1900 to 2100; 600 for the backup); the node, which does not pass through a library, with `swiss_mean_node.json` within 0.01° (63 rows under each source).
- **Left out of the rows:** the dataset's first instant (1899-12-31T12:00Z), which the app's chain rejects as outside the supported range; for the backup, the physical rows after 2100-01-01T12:00Z, which it does not cover.
- **The precession in the double:** the IAU 1976 general precession in longitude, `5029.0966″·T + 1.11113″·T²`, accumulated from an epoch to the instant, added and subtracted, from J2000 (the realistic mistake), B1950 and J1900.
- **The thresholds:** the replay must come back within 1e-9° (the adapters only normalise); a double must be off by at least 0.13° on every row 10 Julian years or more from its epoch (about 470 times the 1″ tolerance, 13 times the node tolerance), and by at least 1.39° on its worst row.
- **Marker:** a header comment `PERMANENT (ACC-5)`, not a `dart test` tag (the criterion allows either; a tag would add a `dart_test.yaml` and enforce nothing). The architecture guard of Task 2 goes one step beyond the criterion, to make "non-removable" fail a build.
- **No TDD red phase for the regression test:** the behaviour exists since ZOD-EPH-002 and ZOD-EPH-004. Temporary mutants of the production code show the test can fail. The guard is shown red before it is committed.

## File Structure

| File | Responsibility |
|---|---|
| `apps/astro_mobile/test/accuracy/double_precession_test.dart` (new) | The regression test: replay sources, judgement, precessing double |
| `test/architecture/double_precession_guard_test.dart` (new) | Fails if the regression test or the device T-EPH-1 gate is removed, skipped or loosened |

---

### Task 1: The regression test

**Files:** create `apps/astro_mobile/test/accuracy/double_precession_test.dart`.

**Interfaces — consumes:** `ephemerisOverrides(EphemerisDependencies(swissLoads:, prepareSwissData:, openSwissSource:, backupLoads:, openBackupSource:))`, `ephemerisPortProvider`, `ephemerisStatusProvider`, `ActiveEphemerisSource`, `ProviderContainer.test`; `SwissCalculationSource` (`calcUt(DateTime, int, {required int flags})`, `calcTt(double, int, {required int flags})`), `SwissCalcResult(longitude:, speed:, returnFlags:, error:)`; `BodyStateSource.bodyState(Body, DateTime)`, `BodyState(longitude:, x:, y:, z:, vx:, vy:, vz:)`; `horizonsReference` and `swiss_mean_node.json` (`entries[].utc`, `entries[].meanNodeDegrees`).

Paths: `../../integration_test/horizons_reference.dart` is an import relative to the test file; `../../packages/astro_core/test/fixtures/swiss_mean_node.json` is a `File` path relative to the working directory `apps/astro_mobile` (as in `horizons_reference_match_test.dart`).

Imports: `dart:convert`, `dart:io`, `flutter_test`, `flutter_riverpod`; `package:astro_mobile/src/di/ephemeris_wiring.dart` with `show EphemerisDependencies, ephemerisOverrides`, `.../di/ephemeris_providers.dart` with `show ephemerisPortProvider, ephemerisStatusProvider`, `.../ephemeris/ephemeris_status.dart` with `show ActiveEphemerisSource`; `astro_core` with `show Body, EclipticPosition, EphemerisPort, EphemerisResult, EphemerisSuccess, SupportedRangeEphemeris, UtcRange`; `ephemeris_swiss` with `show SwissCalcResult, SwissCalculationSource`; `ephemeris_astronomy` with `show BodyState, BodyStateSource`.

- [ ] **Step 1: Write the header comment.**

```dart
// PERMANENT (ACC-5): do not remove, skip or loosen this test.
// ZOD-TST-004, NFR-A1, T-EPH-1: a position source's longitudes are already
// apparent, on the ecliptic of date. A further precession correction shifts
// every position by a few tenths of a degree (0.38 degrees in 2026). This test
// fails if ephemerisOverrides, the range guard, an adapter or the node formula
// adds one, with the primary source or the backup bound.
// test/architecture/double_precession_guard_test.dart pins this file.
//
// Limit: the JPL Horizons dataset is replayed in place of the native
// calculation sources. Those classes, the FFI bindings and the real
// libraries' frame are checked only by the device gates
// integration_test/swiss_ephemeris_accuracy_test.dart (T-EPH-1 / ACC-1) and
// integration_test/astronomy_accuracy_test.dart (ACC-2).
```

- [ ] **Step 2: The sources and the app's port.**

`enum _Source { primary, backup }`.

Body numbers are a local literal map: `sun` 0, `moon` 1, `mercury` 2, `venus` 3, `mars` 4, `jupiter` 5, `saturn` 6, `uranus` 7, `neptune` 8, `pluto` 9.

`_ReplaySwiss implements SwissCalculationSource`, built from `horizonsReference`:
- `calcUt` answers rows whose instant is before `DateTime.utc(1972)`, keyed by (instant, body number);
- `calcTt` answers the other rows, keyed by (`tjdTt.toStringAsFixed(9)` equal to the row's `jdTt`, body number);
- either returns null when `flags != 258` or no row matches; otherwise `SwissCalcResult(longitude: row, speed: 0.5, returnFlags: 258, error: '')`.

`_ReplayBackup implements BodyStateSource`: keyed by (body, instant); returns `BodyState(longitude: row, x: 1, y: 0, z: 0, vx: 0, vy: 0.01, vz: 0)`; throws `StateError` when no row matches.

`Future<EphemerisPort> _appPort(_Source source)` binds `ephemerisOverrides` and reads `ephemerisPortProvider` from `ProviderContainer.test`:

| Member | primary | backup |
|---|---|---|
| `swissLoads` | `() => true` | `() => false` |
| `prepareSwissData` | `() async => '/replay'` | `fail(…)` |
| `openSwissSource` | `(_) => _ReplaySwiss()` | `fail(…)` |
| `backupLoads` | `fail(…)` | `() => true` |
| `openBackupSource` | `fail(…)` | `() => _ReplayBackup()` |

Call `await _appPort(source)` inside each test body (`ProviderContainer.test` registers a tear-down). `ephemerisOverrides` catches everything, a `TestFailure` included, so `_appPort` itself expects `container.read(ephemerisStatusProvider).source` to be the matching `ActiveEphemerisSource` and the port to be a `SupportedRangeEphemeris` (as in `ephemeris_wiring_test.dart`).

- [ ] **Step 3: The rows and the judgement.**

```dart
typedef _Row = ({Body body, DateTime utc, double expected, double tolerance});

/// Tolerances in degrees: the replay must come back unchanged; the node is
/// formula-based and compared with the Swiss mean node (T-EPH-2's 0.01).
const _replayTolerance = 1e-9;
const _nodeTolerance = 0.01;

/// The signed difference `actual - expected`, the short way round.
double _signed(double actual, double expected) =>
    (actual - expected + 540) % 360 - 180;
```

`List<_Row> _rowsFor(_Source source)`: every `horizonsReference` row and every node entry whose instant is within `DateTime.utc(1900)` and `DateTime.utc(2100, 12, 31, 23, 59, 59)`, both ends included; for the backup, physical rows after `DateTime.utc(2100, 1, 1, 12)` are left out (node rows are not).

`List<(_Row, double)> _errors(EphemerisPort port, List<_Row> rows)`: each row's `position` must be `EphemerisSuccess` (reason: body and instant); the error is `_signed`.

`void _expectNoAddedCorrection(EphemerisPort port, List<_Row> rows)`: `off`, the rows with `error.abs() > row.tolerance`, formatted `'<body> <instant>: <error> degrees'`, must be empty; reason `'${off.length} rows: a correction was added on top of the source longitude (ACC-5, NFR-A1)'`.

- [ ] **Step 4: The precessing double.**

`_Precessed implements EphemerisPort`, with `_Precessed(EphemerisPort inner, {required DateTime epoch, required int sign})`: delegates, and for an `EphemerisSuccess` returns the same speed with longitude `(longitude + sign * (_precession(utc) - _precession(epoch)) + 360) % 360`; `meanAscendingNode` shifts the same way.

```dart
/// IAU 1976 general precession in longitude since J2000, in degrees
/// (Lieske et al. 1977), with T in Julian centuries.
double _precession(DateTime utc) {
  final t = utc.difference(DateTime.utc(2000, 1, 1, 12)).inMicroseconds /
      (86400e6 * 36525);
  return (5029.0966 * t + 1.11113 * t * t) / 3600;
}
```

- [ ] **Step 5: The tests**, in `group('ACC-5: no double precession correction', …)`. The tests marked "per source" are declared inside `for (final source in _Source.values)`, name their rows `rows`, their port `port` and their double `bad`, and end with the source name. Each test name stays one string literal.

| Test name | Per source | Assertions |
|---|---|---|
| `the rows span the range for all eleven bodies` | no | primary: 693 rows, 630 physical, 63 node, 63 distinct instants, reaching `DateTime.utc(1900)` and `DateTime.utc(2100, 12, 31, 23, 59, 59)`; backup: 663 rows, 600 physical, 63 node, the physical rows spanning 60 instants from `DateTime.utc(1900)` to `DateTime.utc(2100, 1, 1, 12)`; both contain every `Body.values` |
| `the app's position chain adds nothing to the library longitude, <source>` | yes | `_expectNoAddedCorrection(port, rows)`; for the primary, every physical row's speed is exactly 0.5 |
| `a precession from <J2000, B1950, J1900>, <added, subtracted>, fails clearly, <source>` (6 per source) | yes | with `bad = _Precessed(port, …)`: `expect(() => _expectNoAddedCorrection(bad, rows), throwsA(isA<TestFailure>().having((e) => e.message, 'message', contains('a correction was added'))))`; the rows with `utc.difference(epoch).abs() >= const Duration(days: 3652, hours: 12)` number exactly: primary 627 / 616 / 671, backup 597 / 586 / 641 (J2000 / B1950 / J1900); each has `error.abs() >= 0.13`; the largest `error.abs()` of all rows is `>= 1.39` |
| `from J2000 the shift is a few tenths of a degree in 2026, and nothing at J2000` | no | for the primary J2000 double, sign +1: the 11 rows at `DateTime.utc(2026, 11, 12)` have error in `inInclusiveRange(0.37, 0.38)`; the 10 physical rows at `DateTime.utc(2000, 1, 1, 12)` are within the replay tolerance (comment: why the rows must span both ends of the range) |

Epochs: J2000 `DateTime.utc(2000, 1, 1, 12)`, B1950 `DateTime.utc(1949, 12, 31, 22, 9)`, J1900 `DateTime.utc(1899, 12, 31, 12)`.

- [ ] **Step 6:** from `apps/astro_mobile`: `flutter test test/accuracy/double_precession_test.dart` — 16 tests pass.

- [ ] **Step 7: Mutation proof.** One at a time, edit the production file, run the command of Step 6, observe the named `…adds nothing…` tests fail with the row counts, undo the edit. "P" is the J2000 precession of Step 4, written inline in the mutated file.

| # | File | Mutant | Primary fails with | Backup fails with |
|---|---|---|---|---|
| M1 | `packages/ephemeris_swiss/lib/src/swiss_ephemeris.dart` | `longitude: normalizeDegrees(result.longitude + P(utc))` | 620 rows | passes |
| M2 | `packages/astro_core/lib/src/ephemeris/supported_range_ephemeris.dart` | the `inside` branch adds P to a success, wrapped in `normalizeDegrees` (temporarily import `angles.dart`) | 680 rows | 650 rows |
| M3 | `swiss_ephemeris.dart` | P added for `Body.moon` only | 62 rows | passes |
| M4 | `packages/ephemeris_swiss/lib/src/swiss_calculation_source.dart` | `swissAdapterFlags = seflgSwieph \| seflgSpeed \| 32` | the first row is not `EphemerisSuccess` (no count) | passes |
| M5 | `packages/astro_core/lib/src/ephemeris/mean_node.dart` | P added to the node longitude, normalised | 60 rows | 60 rows |
| M6 | `packages/ephemeris_astronomy/lib/src/astronomy_ephemeris.dart` | `longitude: normalizeDegrees(state.longitude + P(utc))` | passes | 590 rows |

Afterwards `git status --short` shows no file under any `lib/`.

- [ ] **Step 8: Commit** `test(ZOD-TST-004): add the double-precession regression test`, with M1 to M6 and these results in the body.

---

### Task 2: The permanence guard

**Files:** create `test/architecture/double_precession_guard_test.dart`.

**Interfaces — produces:** `List<String> permanenceProblems(String? source, {required String mustContain})`: `['missing']` for a null source; otherwise `'lacks "<mustContain>"'` when absent and `'disabled'` when `RegExp(r'\bskip\s*:|@Skip\b|\bSkip\(|@TestOn\b|\bsolo\s*:|markTestSkipped')` matches the source. `mustContain` is searched in the source with every line whose first non-blank characters are `//` removed, and then every block comment removed (`RegExp(r'/\*.*?\*/', dotAll: true)`), except when `mustContain` itself starts with `//` (the marker), which is searched in the whole source.

- [ ] **Step 1: Write the guard** (imports only `dart:io` and `package:test`; header: ZOD-TST-004, ACC-5).

| Test name | Assertions |
|---|---|
| `the guard sees a removed, unmarked, commented-out or skipped test` | `permanenceProblems(null, mustContain: 'x')` is `['missing']`; `('y', 'x')` is `['lacks "x"']`; `('// x', 'x')` is `['lacks "x"']`; `('/* x\n */', 'x')` is `['lacks "x"']`; `('// x', '// x')` is `[]`; with `mustContain: 'x'`, each of `'x skip: true'`, `"@Skip('r') x"`, `"x onPlatform: {'windows': Skip()}"`, `"@TestOn('vm') x"`, `'x solo: true'`, `"x markTestSkipped('r')"` gives `['disabled']`; `'x'` gives `[]` |
| `ACC-5: the double-precession regression test stays in the suite` | for `apps/astro_mobile/test/accuracy/double_precession_test.dart` (a missing file reads as null), the problems collected over each string below are empty |
| `ACC-5: the device gate T-EPH-1 stays in the suite` | `apps/astro_mobile/integration_test/swiss_ephemeris_accuracy_test.dart` with `"'T-EPH-1 / ACC-1: "`: no problems |

The strings pinned in the regression test:

```
// PERMANENT (ACC-5)
group('ACC-5: no double precession correction'
position chain adds nothing to the library longitude
enum _Source { primary, backup }
for (final source in _Source.values)
_expectNoAddedCorrection(port, rows)
_expectNoAddedCorrection(bad, rows)
fails clearly
const _replayTolerance = 1e-9;
const _nodeTolerance = 0.01;
```

- [ ] **Step 2: Red.** After each edit, from the root `dart test test/architecture/double_precession_guard_test.dart`, then undo:
  - rename the marker to `PERMANENT (removed)`: fails with `lacks "// PERMANENT (ACC-5)"`;
  - add `, skip: true` to one test: fails with `disabled`;
  - comment out the `…adds nothing…` test: fails with `lacks "position chain adds nothing to the library longitude"` and `lacks "_expectNoAddedCorrection(port, rows)"`.
- [ ] **Step 3: Green:** the same command — 3 tests pass; `git status --short` shows only `?? test/architecture/double_precession_guard_test.dart`.
- [ ] **Step 4: Commit** `test(ZOD-TST-004): guard the permanence of the precession regression test`.

---

### Task 3: Review, verification, documentation

- [ ] **Step 1:** superpowers:requesting-code-review, one fresh reviewer over the whole branch; resolve important findings. If a fix changes the test, rerun its mutants and the guard.
- [ ] **Step 2: Verify** (superpowers:verification-before-completion), one process at a time, recording exit codes and counts:
  - from `apps/astro_mobile`: `flutter test test/accuracy/double_precession_test.dart` — 16 pass.
  - from the root: `dart test test/architecture` — all pass; `dart run melos run lint` and `dart run melos run test` — exit 0; record the counts and the code head. If the run is interrupted, run only the packages not yet run, one at a time. Run it again after any later fix to code or tests.
  - `Core`, `Lint` and `Full suite` also run on the pull request.
- [ ] **Step 3: Documents.**
  - Task file: Status Done, both criteria ticked, naming the test and the guard.
  - `TASKS.md`: the row to Done.
  - `PROGRESS.md`: Completed Tasks (commands, results, code head), Current Task, Next Recommended Task, Verification, Git State, the Project Status line, and a Technical Decisions row for the location and the limit (host replay through `ephemerisOverrides`; the native sources, the bindings and the libraries' frame are checked only on a device).
  - Architecture Conventions, the first "Accuracy tests" bullet: add "A suite that needs the app's DI bindings lives in `apps/astro_mobile/test/accuracy/`; `double_precession_test.dart` there is permanent (ACC-5), and `double_precession_guard_test.dart` pins it and the device T-EPH-1 gate."
  - Architecture Conventions, "Degree crossings": add `apps/astro_mobile/test/accuracy/double_precession_test.dart` to the hand-wrap exceptions.
  - ZOD-TST-017 Notes: the ACC-5 host test runs in `Full suite`, its guard in `Core` and `Full suite`; the real libraries' frame is checked only on a device.
- [ ] **Step 4:** Commit `docs(ZOD-TST-004): record verification`, push, open the pull request into `main`, record its link (`docs(ZOD-TST-004): record PR link`) and push.

## Plan review

**Round 1 (head `c840922`): needs user decision.** No Critical finding.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | The guard did not notice removal of the load-bearing test or a loosened tolerance | Applied: more pinned strings, comment lines ignored, `Skip(` caught, a third red check |
| I2 | Important | Wrong expected output for the guard's green step | Applied |
| I3 | Important | The coverage claim was wider than what the replay exercises | Applied: Goal, Decisions, Review Focus, header comment |
| I4 | Important | Departures from the recorded accuracy-test and angle conventions without amendments | Applied: Decisions and Task 3 |
| U1 | Needs user decision | Whether to cover the backup source | Resolved: covered (see Decisions) |
| M1 | Minor | Backup coverage attributed to the wrong task | Applied differently: the backup is now covered; its device gate is named |
| M2 | Minor | Mutants without expected results; one needs an import | Applied |
| M3 | Minor | Where to bind the port; a mis-binding is swallowed | Applied |
| M4 | Minor | Imports and path bases | Applied |
| M5 | Minor | The ZOD-TST-001 hand-off note and the CI wording | Applied: task file note, Task 3 |

**Round 2 (revision `c840922..a41175f`): approve.** No Critical or Important finding, nothing needing a user decision. The row counts, mutant counts and thresholds matched an independent simulation. Minor, all applied: R1 (the guard also ignores block comments), R2 (the "fails clearly" tests require the judgement's own failure message), R3 (`show` lists for the app imports), R4 (the wording of the backup rationale in PROGRESS), R5 (no task owns the uncovered areas). Open items: none.
