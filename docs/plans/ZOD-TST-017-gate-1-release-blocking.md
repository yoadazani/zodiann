# ZOD-TST-017 Gate 1 Release-Blocking Checks Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task, sequentially in one session. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make a pull request that breaks a Gate 1 test that CI runs unmergeable, and document exactly which tests Gate 1 is.

**Architecture:** The three required checks already block merging. This task (1) runs T-EPH-1 / ACC-1, T-EPH-3 and ACC-2 in `Full suite` over the vendored C libraries compiled on the runner with `gcc`, (2) adds a root guard holding the Gate 1 manifest, so a listed test cannot be removed, skipped or dropped from the pipeline unnoticed, (3) documents the group and the phone-only release checklist, and (4) tightens the `main` ruleset and proves the blocking on GitHub.

**Tech Stack:** Dart 3 / Flutter (pinned by `.fvmrc`), `package:test`, `package:yaml` (root, already a dev dependency), C (`gcc`), GitHub Actions and rulesets (`gh`).

**Spec:** `assets/zodiann-specification.md` ("Unit tests for the core", ACC-1 to ACC-5, "Automated tests in the pipeline", Gate 1), [the task file](../development/testing-qa/ZOD-TST-017-wire-all-unit-accuracy-spiral-tests-as-release-blocking-in-ci.md), [`docs/ci.md`](../ci.md).

## Global Constraints

- Criterion 1: "A PR that breaks any Gate-1 test that CI runs cannot merge; the phone-only comparisons are on the release checklist and must pass on the release head." Criterion 2: "The Gate-1 check group is documented (e.g., in the CI config or a short README) so its scope is unambiguous."
- Tolerances are unchanged and never loosened: ACC-1 one arcsecond; ACC-2 one arcminute; node 0.01°.
- No change under any `lib/`, `hook/` (comments aside), `native/` or `assets/`, and none to a fixture or an existing tolerance or expectation. Temporary mutation proofs are restored before each commit.
- Each commit that adds or changes a test lists in its body every mutation run for it and the tests that mutation failed (the `PROGRESS.md` convention).
- No new dependency and no new action. `.github/workflows/ci.yml` is unchanged. The `Full suite` budget stays 240 s.
- The host tests need `gcc` on `PATH` and fail, never skip, without it.
- The repository is public: no device identifiers, no user-profile paths.
- SDK commands call the pinned SDK by path. In Git Bash, from the repository root, `export PATH="$HOME/fvm/versions/3.50.0/bin:$PATH"; export MELOS_SDK_PATH="$HOME/fvm/versions/3.50.0"`; `dart` and `flutter` below mean those. Never call `fvm.bat` in that shell. A package command runs in a subshell in that package. One test process at a time.
- Run `test/architecture` with `dart test`, never `flutter test`.
- Commit messages are `<type>(ZOD-TST-017): <summary>` plus the session's attribution trailers; staging is by explicit path.
- Never merge a pull request. Never run `gh pr merge`.
- A failing acceptance criterion, a `Full suite` timed step over 240 s, or a need to change something outside this plan stops the work for the owner.

## Decisions

| ID | Decision |
|---|---|
| D1 | The fixed-instant comparisons run in CI over host-compiled libraries: T-EPH-1 / ACC-1, T-EPH-3, ACC-2 (ACC-3 already does). |
| D2 | **Phone only, not release-blocking in CI:** T-CRS-1 on the real ephemeris, T-CRS-2 / ACC-4 against real output, and every comparison of the Android build, the FFI binding and the lock. They form a release checklist. A departure from "Automated tests in the pipeline". |
| D3 | Gate 1 is a **documented group** inside `Core` and `Full suite`. No new job or check. |
| D4 | The `main` ruleset gains "branch must be up to date" and pins `Core`, `Lint` and `Full suite` to the GitHub Actions app (id `15368`, read from the check runs of `1a13997`). |
| D5 | `astrolog_cross_check_test.dart` is renamed `swiss_host_accuracy_test.dart` and gains T-EPH-1 and T-EPH-3, so the Swiss library is still compiled once. |
| D6 | The backup gets its own host tool and compile in `ephemeris_astronomy`; no shared helper package. |
| D7 | The "Degree crossings" convention's hand-wrapped-angle exceptions name `ephemeris_swiss/test/accuracy/swiss_host_accuracy_test.dart` (renamed) and `ephemeris_astronomy/test/accuracy/acc_2_backup_horizons_test.dart`. |
| D8 | Criterion 1 is worded for the tests CI runs, with the phone-only comparisons required on the release head (the task file quotes the original wording). When both criteria pass, the task is Done and Gate 1 is enforced. |
| D9 | The branch is pushed and a **draft** pull request into `main` opened after Task 3, before the final verification, so the new host runs and the `Full suite` time are proved on the runner before the ruleset changes. |

## Measured while planning

Host trial, gcc 5.1.0 x86_64 on the development computer; library values at the dataset's time, not through the adapter.

| Check | Result |
|---|---|
| Swiss library against Horizons, 640 rows, worst | 0.5598″ (phone: within 0.56″) |
| astronomy-engine shim against Horizons, 610 rows, worst | 17.5894″, Neptune 2090-01-01 (phone: 17.589″) |
| Compile of the shim with a trial tool | 1.6 s |
| One `swe_calc_ut` at a 10-minute step | about 21.5 µs, so the full T-CRS-2 scan (about 125 million calls) is about 45 minutes on one core |
| CI run 46666780544: `ephemeris_astronomy` ended | 37 s before `ephemeris_swiss` |
| Same run: `ephemeris_swiss` ended after the next pure-Dart package | 3 s; timed step 222.4 s of 240 s |

## Review Focus

1. `gcc` is missing or the compile fails: the test fails with the compiler's output and leaves no build folder (Task 2 Step 1; the Swiss side is pinned by `horizons_fetch_test.dart`).
2. A host tool prints fewer lines than asked: `StateError`, never a partial comparison (Task 2 Step 1).
3. A Gate 1 test file is renamed, moved, skipped or commented out: the guard names it (Task 3).
4. A new file under a `test/accuracy/` folder is not in the manifest: the guard fails (Task 3).
5. A Melos script or a workflow line is narrowed (a name filter, an excluded tag, a `dart_test.yaml`): the guard fails (Task 3).

---

### Task 1: T-EPH-1 / ACC-1 and T-EPH-3 over the host Swiss library

**Files:**
- Rename: `packages/ephemeris_swiss/test/accuracy/astrolog_cross_check_test.dart` → `swiss_host_accuracy_test.dart` (`git mv`)
- Modify: `packages/ephemeris_swiss/test/support/host_swiss_source.dart`
- Modify (path in a comment only): `packages/ephemeris_swiss/hook/build.dart`, `packages/astro_core/test/accuracy/astrolog_reference_test.dart`, `apps/astro_mobile/integration_test/astrolog_cross_check_test.dart`, `docs/decisions/ZOD-TST-006-astrolog-cross-check.md` (line 62)
- Modify (header comments that say the comparison does not run in CI): `apps/astro_mobile/integration_test/retrograde_marking_test.dart`, `apps/astro_mobile/integration_test/support/retrograde_windows.dart`, `apps/astro_mobile/test/retrograde/retrograde_windows_test.dart`, `packages/astro_core/test/accuracy/horizons_reference_test.dart`

**Interfaces:**
- Consumes: `HostSwissLibrary`; `judgeRetrogradeWindow(EphemerisPort, RetrogradeWindow)` and `publishedRetrogradeWindows` from `../../../../apps/astro_mobile/integration_test/support/retrograde_windows.dart`; `horizons_reference.json` (`entries`: `body`, `utc`, `jdTt`, `longitudeDegrees`; `utcCrossCheck`: `body`, `utc`, `longitudeDegrees`; `toleranceArcseconds`).
- Produces, in `host_swiss_source.dart`:
  - `typedef HostAdapterRun = ({SwissEphemeris port, Map<(Body, DateTime), EphemerisResult> results, Map<(Body, DateTime), HostRequest> requests});` where `port` is the replaying adapter and answers only the recorded pairs (and the node).
  - `List<SwissCalcResult> HostSwissLibrary.calcTt(List<({double julianDayTt, int body})> asks, {required int flags})`: one tool run of kind `tt` with the packaged files; refuses `SE_EPHE_PATH` as the other methods do.

- [ ] **Step 1: Rename the file and write the failing tests**

Update the header comment to name all three IDs and the file's limits (host build, not the Android library). Add a second `adapterPositions` run in `setUpAll` over the Horizons instants and the ten bodies. Add before the last test (which keeps the `compiles == 1` assertion):

- `'T-EPH-1 / ACC-1: the adapter at each instant within 1 arcsecond of Horizons at the matching TT'`: `expect(dataset['toleranceArcseconds'], 1)`; 640 rows checked; ten bodies; every result `EphemerisSuccess`; prints each body's worst; no row over 1″.
- `'T-EPH-1 / ACC-1: from 1972, within 1 arcsecond of Horizons asked at UTC'`: 420 `utcCrossCheck` rows, none before 1972, none over 1″.
- `'T-EPH-1 / ACC-1: the dataset TT is the TT the adapter uses'`: the 64 Moon rows; adapter longitude against `calcTt(jdTt, body 1, flags 258)`, each ≤ 0.0005″.

and a group for T-EPH-3:

- `'T-EPH-3: ${window.body.name} retrograde from $day over the host library'`, one per published window. A test-local port (`with MeanAscendingNodeFormula implements EphemerisPort`) records the instants the judgement asks and returns `OutOfCoveredRange`; `adapterPositions` answers them; the judgement runs again over `SupportedRangeEphemeris(run.port)`. Expect `mismatches` empty and `(asserted, retrograde)` equal to the literals `(102, 42)`, `(83, 23)`, `(82, 22)`.
- `'T-EPH-3: the node is mean retrograde over the host library'`: `motionOf(Body.node, …)` of the Horizons run's `port` at 2023-08-01T12:00Z is `BodyMotion.meanRetrograde`.

- [ ] **Step 2: Run and see the expected failure**

Run: `(cd packages/ephemeris_swiss && dart test test/accuracy/swiss_host_accuracy_test.dart)`
Expected: compile error, `calcTt` and `port` are not defined.

- [ ] **Step 3: Implement the two interface additions** in `host_swiss_source.dart`.

- [ ] **Step 4: Run** the same command. Expected: all pass, the ACC-3 tests included; the T-EPH-1 worst values are at most 0.56″.

- [ ] **Step 5: Prove the new tests can fail** (the behaviour existed). Apply one at a time, run the same command, record which tests failed, restore:
  - M1: add `32` (`SEFLG_J2000`) to `swissAdapterFlags` → at least the T-EPH-1 tests and the existing flags-258 test fail.
  - M2: add 10 seconds to the TT offset in `ephemerisTimeFor` (about 5″ of Moon motion) → at least all three T-EPH-1 tests, the existing times test and the matched ACC-3 test fail.
  - M3: invert the sign test in `motionOf` → the three T-EPH-3 windows fail.

Then `git status --short` shows nothing under any `lib/`.

- [ ] **Step 6: Update the comments.** The four path references; and in the four headers listed under Files, say that the comparison also runs in `Full suite` over the host-built library (name the file), the Android build, binding and lock staying phone only. Then run `dart analyze --fatal-infos packages/ephemeris_swiss packages/astro_core apps/astro_mobile` and `dart format --output=none --set-exit-if-changed packages/ephemeris_swiss packages/astro_core apps/astro_mobile`. Expected: no issues, no change.

- [ ] **Step 7: Commit** `test(ZOD-TST-017): run T-EPH-1 and T-EPH-3 over the host Swiss library`, the body listing M1 to M3 and what each failed.

### Task 2: ACC-2 over the host astronomy-engine library

**Files:**
- Create: `packages/ephemeris_astronomy/tool/state_grid.c`
- Create: `packages/ephemeris_astronomy/test/support/host_astronomy_source.dart`
- Create: `packages/ephemeris_astronomy/test/accuracy/acc_2_backup_horizons_test.dart`
- Modify (comments only): `apps/astro_mobile/test/backup_reference_test.dart`, `apps/astro_mobile/test/accuracy/double_precession_test.dart`, `packages/ephemeris_astronomy/hook/build.dart`

**Interfaces:**
- Consumes: `AstronomyEphemeris`, `BodyStateSource`, `BodyState.fromBuffer`, `shimBodyIds`, `daysSinceJ2000`; `native/astronomy_c/zodiann_astronomy_shim.{c,h}`.
- Produces:
  - `state_grid.c`: arguments in groups of three, `<ut|tt> <days since J2000> <shim body id>`, calling `zodiann_body_state` or `zodiann_body_state_tt`; one line per request with the eight doubles as `%.17g`, a NaN printed as the text `NaN`; a non-zero shim status exits 1 with the status on stderr; a malformed argument list exits 2.
  - `typedef ProcessRunner = ProcessResult Function(String executable, List<String> arguments);`
  - `typedef HostRequest = ({String kind, double days, int body});`
  - `typedef HostAstronomyRun = ({Map<(Body, DateTime), EphemerisResult> results, Map<(Body, DateTime), HostRequest> requests});`
  - `final class HostAstronomyLibrary { HostAstronomyLibrary(Uri packageRoot, {ProcessRunner run = Process.runSync}); HostAstronomyRun adapterPositions(List<(Body, DateTime)> asks); void delete(); }`
  - Compile: `gcc -O1 -std=gnu99 -I <native/astronomy_c> -I <native/astronomy_c/upstream> -o <exe> <tool/state_grid.c> <zodiann_astronomy_shim.c> -lm` into a system temporary folder, removed on any failure. Record then replay, as `host_swiss_source.dart`: the recording source returns a dummy state with `x: 1` and zero velocity.

- [ ] **Step 1: Write the failing tests** in `acc_2_backup_horizons_test.dart` (`@Timeout(Duration(minutes: 3))`; header: ACC-2 over the host build; the Android library only on a phone; before 1972 the dataset's TT is the primary source's, up to 1.21 s from the backup's). One library in `setUpAll`, asked for the dataset rows whose instant is within the literal range `1899-12-31T12:00:00Z` to `2100-01-01T12:00:00Z`, inclusive. Print `gcc -dumpmachine` and `--version` first.

  - `'ACC-2: all ten bodies, 61 instants, within 60 arcseconds of Horizons over the host library'`: 610 rows, ten bodies, 61 instants, every result `EphemerisSuccess`, per-body worst printed, none over the literal `60`.
  - `'the backup asks at the dataset TT from 1972 and in UT before it'`: 390 requests of kind `tt` with `days` within `1e-8` of `jdTt - 2451545.0`; 220 of kind `ut` with `days` within `1e-8` of the test's own count of days from `2000-01-01T12:00Z` to the instant.
  - `'a failed compile throws and leaves no build folder'`: a runner returning exit code 1 makes the constructor throw `StateError`, and a runner that throws `ProcessException` (no `gcc`) propagates it; in both the `-o` folder it was given does not exist afterwards (as `swiss_host.dart`).
  - `'a short answer throws'`: a runner that succeeds at compiling and prints nothing makes `adapterPositions` throw `StateError`.

- [ ] **Step 2: Run** `(cd packages/ephemeris_astronomy && dart test test/accuracy)`. Expected: compile error, `HostAstronomyLibrary` is not defined.

- [ ] **Step 3: Write `state_grid.c` and `host_astronomy_source.dart`.**

- [ ] **Step 4: Run** the same command. Expected: 4 pass; the largest ACC-2 value is about 17.589″ (Neptune).

- [ ] **Step 5: Prove the tests can fail.** One at a time, restored after each:
  - M4: in `zodiann_astronomy_shim.c`, add `0.02` degrees to both `out[0]` writes (the Moon's in `zodiann_moon_body_state`, `s[0]` in `zodiann_state_at`) → ACC-2 fails.
  - M5: in `astronomy_ephemeris.dart`, call `bodyState(body, utc)` in the `TerrestrialTime` case → the time test fails.

Then `git status --short` shows nothing under `lib/` or `native/`.

- [ ] **Step 6:** In the header of `backup_reference_test.dart` say that ACC-2 also runs in `Full suite` over the host-built library (name the file), the Android build and binding staying phone only. In `double_precession_test.dart` leave line 1 (`// PERMANENT (ACC-5)…`) unchanged and reword the Limit paragraph: the native calculation sources, the FFI bindings and the Android libraries are checked only by the two device gates; the libraries' frame is also compared in `Full suite` over host builds by `swiss_host_accuracy_test.dart` and `acc_2_backup_horizons_test.dart` (full paths). In `ephemeris_astronomy/hook/build.dart` replace "so host tests never need a C toolchain" with: no host test may rely on a native call of this asset; one host test, `test/accuracy/acc_2_backup_horizons_test.dart` (ZOD-TST-017), compiles the shim itself with `gcc` and runs it as a program, so it needs `gcc`. Then `dart analyze --fatal-infos packages/ephemeris_astronomy apps/astro_mobile`, `dart format --output=none --set-exit-if-changed packages/ephemeris_astronomy apps/astro_mobile`, and the package's whole suite `(cd packages/ephemeris_astronomy && dart test)`. Expected: clean and all pass.

- [ ] **Step 7: Commit** `test(ZOD-TST-017): run ACC-2 over the host astronomy library`, the body listing M4 and M5 and what each failed.

### Task 3: The Gate 1 manifest guard and its documentation

**Files:**
- Create: `test/architecture/permanence.dart`, `test/architecture/permanence_test.dart`, `test/architecture/gate_1.dart`, `test/architecture/gate_1_checker_test.dart`, `test/architecture/gate_1_guard_test.dart`
- Modify: `test/architecture/double_precession_guard_test.dart` (import `permanenceProblems` instead of declaring it; its checker test moves out), `test/architecture/ci_workflow_test.dart`, `docs/ci.md`

**Interfaces:**
- `permanence.dart`: `List<String> permanenceProblems(String? source, {required String mustContain})`, moved with its three patterns (`_disabled`, `_lineComment`, `_blockComment`); the one change is that `_disabled` also matches `\btestOn\s*:`. The disabled pattern reads the raw source, string literals and comments included, so **no file that a guard checks may hold text matching it**: the fixtures live in `permanence_test.dart` and `gate_1_checker_test.dart`.
- `gate_1.dart`:
  - `enum GateRun { core, fullSuite, phone }`
  - `typedef GateTest = ({List<String> ids, GateRun run, String path, String marker});`
  - `const gateIds`: `T-EPH-1`, `T-EPH-2`, `T-EPH-3`, `T-CRS-1`, `T-CRS-2`, `T-CRS-3`, `T-ASP-1`, `T-GAN-1` to `T-GAN-4`, `T-FMT-1`, `ACC-1` to `ACC-5`.
  - `const gateTests`: the table below.
  - `List<String> entryProblems(GateTest test, String? source)`: `permanenceProblems` for the marker; the path ends `_test.dart`; `core` paths start with `packages/astro_core/test/`, `packages/gann_core/test/` or `test/architecture/`; `fullSuite` paths with `test/` or match `(apps|packages)/<member>/test/`; `phone` paths with `apps/astro_mobile/integration_test/`. Each problem names the path.
  - `List<String> manifestProblems(List<GateTest> tests, {required Set<String> ids, required Iterable<String> accuracyTests, required String document})`: every id has a `core` or `fullSuite` entry; every `accuracyTests` path is listed; every listed path appears in `document`.
  - `String gateSection(String markdown)`: the text from the `## 9. Gate 1` heading to the next `## ` heading or the end; empty when absent.
  - `List<String> pipelineProblems({required String pubspec, required String workflow, required Iterable<String> testConfigs})`: `melos.scripts.test.steps` is exactly `[test:dart, test:flutter]`; the two `run` strings are exactly `dart run melos exec --dir-exists=test --no-flutter "dart test"` and `dart run melos exec --dir-exists=test --flutter "flutter test"`; the workflow has steps whose trimmed `run` is exactly each of
    `dart run tool/ci/timed.dart core-tests -- dart run melos exec --scope="astro_core,gann_core" "dart test"`,
    `dart run tool/ci/timed.dart architecture -- dart test test/architecture`,
    `dart run tool/ci/timed.dart full-suite --budget-seconds 240 -- dart run melos run test`;
    `testConfigs` is empty.

**Manifest.** Paths: `AC` = `packages/astro_core/test`, `GC` = `packages/gann_core/test/accuracy`, `ES` = `packages/ephemeris_swiss/test`, `EA` = `packages/ephemeris_astronomy/test`, `APP` = `apps/astro_mobile/test`, `DEV` = `apps/astro_mobile/integration_test`, `ARCH` = `test/architecture`. The code writes full paths. Markers are literal source substrings (raw strings where they hold `$`).

| IDs | Run | Path | Marker |
|---|---|---|---|
| T-EPH-2 | core | `AC/accuracy/t_eph_2_mean_node_test.dart` | `'T-EPH-2: mean node equals the spec formula'` |
| T-EPH-3 | core | `AC/ephemeris/body_motion_test.dart` | `'a negative speed is retrograde for every physical body'` |
| none (ZOD-EPH-005) | core | `AC/accuracy/zodiac_position_exact_test.dart` | `'matches exact arithmetic around every whole minute'` |
| T-CRS-1 | core | `AC/accuracy/t_crs_1_crossing_precision_test.dart` | `'T-CRS-1: ` |
| T-CRS-2, ACC-4 | core | `AC/crossings/crossings_dense_scan_test.dart` | `'the rows match a one-minute scan across a retrograde loop'` |
| T-CRS-2, ACC-4 | core | `ARCH/crossing_oracle_isolation_test.dart` | `'no production file imports the crossing oracle'` |
| T-CRS-3 | core | `AC/accuracy/t_crs_3_zero_boundary_test.dart` | `group('T-CRS-3'` |
| T-ASP-1 | core | `AC/accuracy/t_asp_1_aspect_boundary_test.dart` | `group('T-ASP-1'` |
| T-GAN-1 | core | `GC/t_gan_1_spiral_test.dart` | `'cell 1 is the center and cell 2 is directly left of it'` |
| T-GAN-2 | core | `GC/t_gan_2_ring_counts_test.dart` | `'9×9 square (rings 1–4): 16 blue, 16 yellow, 16 gray'` |
| T-GAN-3 | core | `GC/t_gan_3_axes_test.dart` | `'only the diagonals are yellow and only the axes are blue (61×61)'` |
| T-GAN-4 | core | `GC/t_gan_4_date_mapping_test.dart` | `group('anchor cell is the anchor date'` |
| T-FMT-1 | core | `GC/t_fmt_1_date_format_test.dart` | `group('literal spot checks'` |
| ACC-1 | core | `AC/accuracy/horizons_reference_test.dart` | `'every body at every shared instant, once'` |
| ACC-1 | core | `AC/accuracy/mean_node_vs_swiss_test.dart` | `'the formula is within 0.01 degrees of Swiss at every shared instant'` |
| ACC-1 | core | `AC/accuracy/reference_dates_test.dart` | `group('reference_dates.json'` |
| ACC-3 | core | `AC/accuracy/astrolog_reference_test.dart` | `'ACC-3: the matched run is within 1 arcsecond of Horizons'` |
| ACC-5 | core | `ARCH/double_precession_guard_test.dart` | `'ACC-5: the double-precession regression test stays in the suite'` |
| T-EPH-1, ACC-1 | fullSuite | `ES/accuracy/swiss_host_accuracy_test.dart` | `'T-EPH-1 / ACC-1: the adapter at each instant` |
| T-EPH-3 | fullSuite | same file | `retrograde from $day over the host library` |
| ACC-3 | fullSuite | same file | `'ACC-3: the adapter within 1 arcsecond of Astrolog at the same TT'` |
| ACC-1 | fullSuite | `ES/horizons_reference_time_test.dart` | `'from 1972 the TT is the one the app conversion gives'` |
| ACC-2 | fullSuite | `EA/accuracy/acc_2_backup_horizons_test.dart` | `'ACC-2: all ten bodies` |
| ACC-2 | fullSuite | `EA/mean_node_vs_swiss_test.dart` | `'the node of this adapter is within 0.01 degrees of Swiss` |
| ACC-2 | fullSuite | `APP/backup_reference_test.dart` | `'610 rows: ten bodies at 61 instants'` |
| T-EPH-1, ACC-5 | fullSuite | `APP/accuracy/double_precession_test.dart` | `group('ACC-5: no double precession correction'` |
| ACC-1 | fullSuite | `APP/horizons_reference_match_test.dart` | `'every const entry equals the dataset entry` |
| ACC-3 | fullSuite | `APP/astrolog_reference_match_test.dart` | `'every const entry equals the fixture row` |
| T-CRS-2, ACC-4 | fullSuite | `APP/crossings/crossing_comparison_test.dart` | `group('compareCrossings'` |
| T-CRS-2, ACC-4 | fullSuite | `APP/crossings/crossing_runs_test.dart` | `'nothing selected means every body in both passes'` |
| T-CRS-2, ACC-4 | fullSuite | `APP/crossings/crossing_scan_test.dart` | `'finds each degree of a retrograde loop across 0` |
| T-EPH-3 | fullSuite | `APP/retrograde/retrograde_windows_test.dart` | `'the table holds the three published windows'` |
| T-EPH-1, ACC-1 | phone | `DEV/swiss_ephemeris_accuracy_test.dart` | `'T-EPH-1 / ACC-1: ` |
| ACC-1 | phone | `DEV/swiss_mean_node_test.dart` | `'the mean node at every shared instant, at the dataset TT'` |
| ACC-2 | phone | `DEV/astronomy_accuracy_test.dart` | `'ACC-2 gate: all ten bodies` |
| ACC-2 | phone | `DEV/backup_suite_test.dart` | `group('astronomy_accuracy', accuracy.main)` |
| ACC-3 | phone | `DEV/astrolog_cross_check_test.dart` | `'ACC-3: the adapter on this device` |
| T-EPH-3 | phone | `DEV/retrograde_marking_test.dart` | `retrograde from $day'` |
| T-CRS-1 | phone | `DEV/crossing_solver_test.dart` | `'T-CRS-1: every body over 2023'` |
| T-CRS-2, ACC-4 | phone | `DEV/crossing_completeness_test.dart` | `test('${pass.name}: ${body.name}'` |

- [ ] **Step 1: Write the failing tests.** The four checker tests, on in-memory fixtures, go in `gate_1_checker_test.dart`:
  - `'the checker sees a missing, skipped, misplaced or unmarked test'`: `entryProblems` for a null source, a source with `skip: true`, a commented-out marker, a `core` entry under `packages/ephemeris_swiss/test/`, a `fullSuite` entry under `integration_test/`, a path not ending `_test.dart`; each non-empty; a good entry empty.
  - `'the checker sees an uncovered ID, an unlisted accuracy test and an undocumented path'`.
  - `'the checker sees a narrowed pipeline'`: a changed Melos step list, a changed script, `-x slow` appended to the Core line, a missing Full line, a `dart_test.yaml`.
  - `'gateSection reads only the Gate 1 section'`.

  `gate_1_guard_test.dart` holds only the three live tests:
  - `'every Gate 1 test is present and runs'`: `entryProblems` over all `gateTests` is empty.
  - `'every ID is covered, every accuracy test listed, every path documented'`: accuracy tests are the `_test.dart` files under `test/accuracy` of the root and of every `apps/*` and `packages/*` member, with forward slashes; the document is `gateSection` of `docs/ci.md`.
  - `'the pipeline runs the whole suite'`: `testConfigs` are any `dart_test.yaml` at the root or a member root.

  In `ci_workflow_test.dart` add `'the Gate 1 guard stays in the suite'`: `permanenceProblems` of `gate_1_guard_test.dart` with marker `'every Gate 1 test is present and runs'` is empty.

- [ ] **Step 2: Run** `dart test test/architecture/gate_1_checker_test.dart test/architecture/gate_1_guard_test.dart`. Expected: compile error, `gate_1.dart` does not exist.

- [ ] **Step 3: Write `permanence.dart` and `gate_1.dart`**; switch the double-precession guard to the import. Move its test `'the guard sees a removed, unmarked, commented-out or skipped test'` to `permanence_test.dart` and add the fixture `"x testOn: 'windows'"` with the pattern still unchanged; run `dart test test/architecture/permanence_test.dart` and see it fail on that fixture; then add `\btestOn\s*:` to `_disabled` and see it pass.

- [ ] **Step 4: Run** the Step 2 command and `dart test test/architecture/permanence_test.dart`. Expected: the checker and permanence tests pass; in the guard file only the documentation test fails, naming every listed path.

- [ ] **Step 5: Write the documentation** in `docs/ci.md`:
  - New `## 9. Gate 1`, with:
    - what Gate 1 means mechanically, and what blocks a merge (the required checks and the ruleset);
    - one table per run (`Core`, `Full suite`) with each path, the IDs it belongs to and a "What it proves" column;
    - a per-ID table of what CI proves and what only the phone proves. T-CRS-1: CI synthetic motion only, the shipped ephemeris on the phone. T-CRS-2 / ACC-4: CI the synthetic dense scan, oracle isolation and harness rules only, the real comparison on the phone. T-EPH-1, T-EPH-3, ACC-1, ACC-2, ACC-3, ACC-5: CI the app's Dart over host-built libraries or replayed data, the Android build, binding and lock on the phone. T-EPH-2, T-CRS-3, T-ASP-1, T-GAN-1 to 4, T-FMT-1: CI;
    - **the release checklist** of phone-only files, listing every phone file by its full repository path (the trigger table may use short names), which must pass on the release head, pointing to the phone procedure in `docs/superpowers/specs/2026-11-29-zod-crs-002-crossing-solver-design.md` section 9. It is also due before merging a change to:

      | Changed | Phone files |
      |---|---|
      | the splitter, solver or query | `crossing_solver_test`, `crossing_completeness_test` |
      | the Swiss adapter or its flags, its data files, the vendored library | `swiss_ephemeris_accuracy_test`, `swiss_mean_node_test`, `astrolog_cross_check_test`, `retrograde_marking_test`, `crossing_solver_test`, `crossing_completeness_test` |
      | the time conversion or leap-second table | the Swiss row's files and `backup_suite_test` |
      | `motionOf` | `retrograde_marking_test` |
      | the astronomy shim, backup adapter or vendored astronomy-engine | `backup_suite_test` (it includes `astronomy_accuracy_test`) |
      | a build hook, FFI binding or native source | the files of that library |

      with the specification's "rerun T-EPH-1 and T-EPH-2 before merging" for a library upgrade;
    - how to add a Gate 1 test (list it in `gate_1.dart` and here); the departure (D2); and the limits listed under Risks and limits.
  - Section 1: the `gcc` paragraph and the `Full suite` row name both host compiles and the renamed file.
  - Section 8: remove "the Gate 1 required-checks group (ZOD-TST-017)".

- [ ] **Step 6: Run** `dart test test/architecture`. Expected: all pass.

- [ ] **Step 7: Prove the guard on the real repository.** One at a time, expect the named failure, restore: add `skip: true` to the `T-ASP-1` group; rename `t_gan_2_ring_counts_test.dart`; remove `packages/ephemeris_astronomy/test/accuracy/acc_2_backup_horizons_test.dart`; add an empty `packages/astro_core/test/accuracy/zz_test.dart`; add `--exclude-tags=slow` to `test:dart`; add `packages/gann_core/dart_test.yaml`; delete every mention of one path from section 9; rename the guard's live test (fails `ci_workflow_test`).

- [ ] **Step 8:** `dart run melos run lint` and `dart run melos run test`. Expected: both exit 0. Record the counts. (If memory stops the run, run only the unrun packages, one at a time.)

- [ ] **Step 9: Commit** `test(ZOD-TST-017): pin the Gate 1 tests with a manifest guard`, the body listing each Step 7 change and the test it failed.

### Task 4: Draft pull request and the CI evidence

- [ ] **Step 1:** Scan `git log -p origin/main..HEAD` for device serials and user-profile paths with `grep -cF` (check that a known word gives a non-zero count). Push with `git push -u origin task/ZOD-TST-017-gate-1-release-blocking` (always name the branch: the local `backup/ZOD-CRS-001-unpublished` is never pushed) and open a **draft** pull request into `main`.
- [ ] **Step 2:** Wait for the three checks. Expected: all pass. From the `Full suite` log record: the timed step (must be under 240 s), the `gcc` version, the T-EPH-1 and ACC-2 worst values, and how long after the next package `ephemeris_swiss` ended. Add the run to the timing table in `docs/ci.md` section 1. Over 240 s, or the `concatenated.dill` crash again: stop and report to the owner, with no rerun loop and no budget change.
- [ ] **Step 3: Commit** `docs(ZOD-TST-017): record the first CI run with the host comparisons`

### Task 5: The ruleset and the blocking proof

Changes a repository setting and opens pull requests on GitHub, as D4 and criterion 1 require.

- [ ] **Step 1:** Save the current ruleset. `before.json` and `after.json` are absolute paths in the session scratchpad, never in the repository:
  `gh api repos/yoadazani/zodiann/rulesets/27719587 --jq '{name,target,enforcement,bypass_actors,conditions,rules}' > before.json`. Check it still shows what `docs/ci.md` section 7 describes; otherwise stop.
- [ ] **Step 2:** Build `after.json` with the same query followed by
  `| (.rules[] | select(.type=="required_status_checks") | .parameters) |= (.strict_required_status_checks_policy=true | .required_status_checks |= map(.integration_id=15368))`,
  compare the two files (only those fields differ), then `gh api -X PUT repos/yoadazani/zodiann/rulesets/27719587 --input after.json`.
- [ ] **Step 3:** Read the ruleset back and diff it with `after.json`. Before creating each proof branch (this one and Step 4's), `git fetch origin` and `git merge-base --is-ancestor origin/main HEAD`; if it fails, stop and report. If `mergeStateStatus` is `UNKNOWN`, query again until it is not, and judge only the settled value. Then a **control** pull request proves a passing change is still mergeable: branch `proof/ZOD-TST-017-0` (task branch head plus one empty commit), **not** draft (a draft reports `DRAFT`), titled `[proof, do not merge] ZOD-TST-017 0`. When its three checks pass, expect `gh pr view <n> --json mergeStateStatus,statusCheckRollup` to report `CLEAN`. Record it, close it, delete the branch; never merge. If all three checks succeed and the state is not `CLEAN`, restore `before.json` with the same `PUT` and stop.
- [ ] **Step 4:** Three proof pull requests, each a one-commit branch `proof/ZOD-TST-017-<n>` from the task branch head, **not** draft, titled `[proof, do not merge] ZOD-TST-017 <n>`:

| n | Change | Expected |
|---|---|---|
| 1 | In `spiralCell` (`packages/gann_core/lib/src/spiral/spiral.dart`) change `x: -a` to `x: a` | `Core` fails on T-GAN-1, and `Full suite` fails too (`gann_core` runs in both); `Lint` passes |
| 2 | M4 (the `0.02` degrees in the shim) | `Full suite` fails on the host ACC-2 test; `Core` and `Lint` pass |
| 3 | `skip: true` on the `T-ASP-1` group | `Core` and `Full suite` fail in the guard; `Lint` passes |

  Scan each commit before pushing. For each, when its checks finish, record the run URL, the failing check and test, and `mergeStateStatus` (expected `BLOCKED`). **Do not attempt a merge.** Close it and delete its branch (`gh pr close <n> --delete-branch`, then the local branch). A result other than expected stops the work.
- [ ] **Step 5:** In `docs/ci.md` update section 7 (the two new parameters, the previous values as the way back) and add the control and the three proofs to section 9. The strict rule is verified by read-back only.
- [ ] **Step 6: Commit** `docs(ZOD-TST-017): record the ruleset change and the blocking proof`

### Task 6: Review, verification and records

- [ ] **Step 1:** `requesting-code-review`: one fresh reviewer over the whole branch from `1a13997`, scoped to the implementation. Resolve Critical and Important findings, defects test-first.
- [ ] **Step 2:** `verification-before-completion` on the final code head: `dart run melos run lint`, `dart run melos run test`, both exit 0 with counts; the final CI run green and under 240 s; `git diff --stat 1a13997..HEAD -- 'apps/*/lib/*' 'packages/*/lib/*' 'apps/*/assets/*' 'packages/*/assets/*' 'packages/*/hook/*' native .github` shows only `packages/ephemeris_astronomy/hook/build.dart` and `packages/ephemeris_swiss/hook/build.dart` (comments only). The `/*` is needed: without it the wildcard pathspecs match nothing.
- [ ] **Step 3: Records** (no further requirement or criterion text is rewritten):
  - Task file: tick both criteria with evidence; status Done.
  - `docs/development/TASKS.md`: the status; in 6.3 add to the Gate 1 line "mechanics: [`docs/ci.md`](../ci.md) section 9". Gate 1 being enforced is not a claim that the phone checklist ran on this head; say so, naming the last verified phone run of each file from `PROGRESS.md`.
  - `docs/development/release-preparation/ZOD-REL-007-final-specification-coverage-verification-pass.md`: a dated Note that the release checklist in `docs/ci.md` section 9 is part of release verification and must pass on the release head.
  - `docs/decisions/ZOD-EPH-006-backup-time-scale.md` (the "ACC-2 runs on a phone only" hand-off row) and the ZOD-TST-006 task file's criterion evidence (the old test path) are kept as history; add to each a short dated note naming the host ACC-2 test and the renamed file.
  - `docs/PROGRESS.md`: Project Status, Current Task, Completed Tasks, Next Recommended Task, Blockers, Technical Decisions (D1 to D8 and the departure), Verification, Git State, and Architecture Conventions: add that a new core accuracy test is listed in `gate_1.dart` and `docs/ci.md`; amend "Degree crossings" per D7; update "Positions and motion" and "Astrolog reference" to name the host runs.
- [ ] **Step 4:** Commit, scan, push, mark the pull request ready only if the owner asks, and add the PR link to Git State in a follow-up commit.

---

## Acceptance criteria

| Criterion | Where |
|---|---|
| 1. A breaking PR cannot merge (CI-run tests); the phone-only comparisons are on the release checklist | Tasks 1 and 2 (host runs), 3 (guard, checklist), 5 (ruleset and proof) |
| 2. The group is documented | Task 3 Step 5, pinned by the guard |

## Risks and limits

- **Phone-only comparisons do not block a merge** (D2): a change to the crossing solver that only the real ephemeris exposes, or to the Android build, binding or lock, can merge. The release checklist is a rule people follow, not a check.
- The host libraries are x86_64 builds by the runner's `gcc`, with other flags than the Android build.
- The guard pins one marker per entry: removing other tests in a file, or loosening a tolerance, passes it (ACC-5 pins more). A pull request that edits the guard, the manifest or the workflow together with the code can still merge; review is the only protection. The ruleset can be edited by the repository owner.
- `Full suite` time: about 18 s under its warning budget at the last run; `ephemeris_swiss` ends last, and the new Swiss tests add up to five short tool runs to it (a 640-request run takes about 0.2 s locally).
- The intermittent `concatenated.dill` tooling crash (run 46666780544, cause not confirmed) now fails a release-blocking check; a rerun of the failed job passed. No fix is planned here.
- A local `melos run test` needs `gcc`, as before.

## Execution

Sequential, in this session (`executing-plans`): the tasks depend on each other (the guard lists Tasks 1 and 2's files; the proof needs the guard and the ruleset), so subagent-driven development is not justified.

## Plan review

**Round 1** (head `7290ffb`): needs a product decision; 3 Critical, 7 Important, 8 Minor. All applied.

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | The ACC-5 entry failed the guard on its own fixtures | Applied: fixtures move to `permanence_test.dart` |
| C2 | Critical | The guard's own fixtures would fail the new `ci_workflow_test` check | Applied: checker tests in a separate file |
| C3 | Critical | The "no production change" pathspec matched nothing | Applied |
| I1 | Important | Nothing showed a passing PR stays mergeable after the ruleset change | Applied: control pull request |
| I2 | Important | Release-checklist triggers too narrow | Applied: trigger table |
| I3 | Important | The documented group would overstate CI coverage | Applied: "What it proves" and per-ID tables |
| I4 | Important | The node test alone satisfied the T-EPH-3 marker | Applied |
| I5 | Important | Headers would say the comparisons do not run in CI | Applied |
| I6 | Important | The "Degree crossings" convention went stale | Applied: D7 and records step |
| I7 | Important | Mutations not recorded in commit messages | Applied |
| M1 | Minor | `testOn:` not detected; wrong pattern count | Applied |
| M2 | Minor | Incomplete expected failures | Applied |
| M3 | Minor | UT requests only counted | Applied |
| M4 | Minor | Missing `gcc` not covered | Applied |
| M5 | Minor | Proof 1 under-specified | Applied |
| M6 | Minor | Ruleset files would land in the repository | Applied |
| M7 | Minor | Node-test port and run count | Applied |
| M8 | Minor | Decisions not in the task file | Applied: dated Note in the task file |
| U1 | Decision | Criterion 1 and the status under D2 | Decided: criterion reworded (D8) |

**Round 2** (focused, `7290ffb..d679eda`): approve after corrections; every round 1 finding resolved except I5, partly (R2-I2). No Critical; 2 Important, 6 Minor. All applied. No open item.

| ID | Severity | Finding | Done |
|---|---|---|---|
| R2-I1 | Important | The backup hook comment would become false | Applied: Task 2, constraints, Task 6 Step 2 |
| R2-I2 | Important | The ACC-5 test header would become wrong | Applied: Task 2 Step 6 |
| R2-M1 | Minor | `UNKNOWN` or `BEHIND` states would trigger restore or stop | Applied |
| R2-M2 | Minor | Wrong test file cited in Review Focus 1 | Applied |
| R2-M3 | Minor | The `testOn` failing run was not a step | Applied |
| R2-M4 | Minor | Ambiguous Step 5 and 7 wording | Applied |
| R2-M5 | Minor | Two records would go stale | Applied: dated notes in Task 6 |
| R2-M6 | Minor | Goal wider than the criterion | Applied |
