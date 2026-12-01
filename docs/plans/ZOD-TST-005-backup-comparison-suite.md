# ZOD-TST-005 Backup Comparison Suite (ACC-2) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task, sequentially in one session. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Close ACC-2 for the astronomy-engine backup: pin on the host which shared reference rows it is judged on and which it refuses, check its mean node, and remove its unsafe fetch tool.

**Architecture:** The ten-body comparison already exists as a device gate (`integration_test/astronomy_accuracy_test.dart`, 610 rows at 60″, from ZOD-EPH-006) and is not changed. This task adds host tests for what that gate leaves out (the 30 rows after the covered range, the node), removes the Backup Universal Time fetch tool, and records the evidence. No production code changes.

**Tech Stack:** Dart 3 / Flutter (pinned by `.fvmrc`), `package:test`, `flutter_test`, Melos.

**Spec:** `assets/zodiann-specification.md` (ACC-1, ACC-2) and [the task file](../development/testing-qa/ZOD-TST-005-author-the-astronomy-engine-backup-comparison-suite-acc-2.md).

## Global Constraints

- ACC-2: "The same set against the astronomy-engine backup (C version), with an allowed deviation of one arcminute, to detect a fault in the backup."
- Backup tolerance 60 arcseconds (`backupToleranceArcseconds`); node tolerance 0.01° (36″).
- The Backup's `coveredRange` stays 1899-12-31T12:00Z to 2100-01-01T12:00Z.
- No change under any `lib/`, `hook/` or `native/`. No change to a fixture's data, a device test's code, or a tolerance.
- No network request, no new dependency, no phone install.
- The repository is public: no device identifiers anywhere.
- SDK commands run on the pinned SDK through FVM, written `fvm.bat` because the blocks are Git Bash (`fvm` in PowerShell). Never the `dart` or `flutter` on PATH. Long checks run one process at a time.
- All commands run from the repository root; a command for a package runs in a subshell.

## Decisions

| ID | Decision |
|---|---|
| D1 | The covered range is kept. Of the 64 shared instants, 61 (610 rows) are judged at 60″ and the three after the range (30 rows) must be refused as `OutOfCoveredRange` without asking the source. The first acceptance criterion is worded to the covered range. The specification text is not edited. |
| D2 | The Backup Universal Time fetch tool is removed instead of hardened. `reference_longitudes.json` and its device copy stay as frozen, informational data. This closes the TST-001 design section 12 limit (no old-row rule, loose row matching): nothing is left that can overwrite the data. |
| D3 | The mean node is checked through the bare `AstronomyEphemeris` against `swiss_mean_node.json` at all 64 instants, 0.01°, on the host. The node does not use the source or the covered range. |
| D4 | The ten-body ACC-2 evidence is ZOD-EPH-006's phone run at `e5dff46` (Galaxy A51, Android 13, arm64-v8a; 42 of 42; largest error 17.589″, Neptune), reused only if Task 4 Step 2 finds no relevant change. |

## Review Focus

1. An instant added to the shared dataset: the host pins on 640, 610, 30 and 64 must fail, so someone decides whether the backup is judged on it (Tasks 1 and 2).
2. The covered range widened or narrowed unnoticed: the existing `astronomy_ephemeris_test.dart` pins both bounds and one microsecond outside each; Task 1 asks the real adapter for the 30 later rows with a source that fails if called.
3. A node reference regenerated for other dates: its instants must equal the shared date set (Task 2).
4. Download checks lost with the deleted test file: the 4 tests of code that stays move, and the count is checked (Task 3).
5. A node comparison that cannot fail, or breaks at 0°/360°: the judgement is tested just inside, just outside and across 360 (Task 2).

## File Map

| File | Change | Responsibility |
|---|---|---|
| `apps/astro_mobile/test/backup_reference_test.dart` | modify | which dataset rows the backup is judged on, and which it refuses |
| `packages/ephemeris_astronomy/test/mean_node_vs_swiss_test.dart` | create | the backup's node against Swiss Ephemeris |
| `packages/ephemeris_swiss/test/horizons_download_test.dart` | create | the shared download and `backupInstants` |
| `packages/ephemeris_astronomy/tool/fetch_horizons_reference.dart` | delete | |
| `packages/ephemeris_astronomy/test/horizons_backup_tool_test.dart` | delete | |
| `packages/ephemeris_swiss/tool/horizons/download.dart` | delete `checkHorizonsHeader`; comments | its only caller is removed |
| `apps/astro_mobile/integration_test/astronomy_reference_longitudes.dart` | comment only | frozen data header |
| `apps/astro_mobile/test/astronomy_reference_longitudes_match_test.dart`, `packages/ephemeris_astronomy/test/reference_fixture_test.dart` | comment only | what the frozen data is used for |
| task file, TST-001 task file and design, `TASKS.md`, `PROGRESS.md` | records | |

Tasks are sequential in one session; none justifies a subagent.

---

### Task 1: The rows the backup is judged on and refuses

**Files:**
- Modify: `apps/astro_mobile/test/backup_reference_test.dart`

**Interfaces:**
- Consumes: `backupReference()` (`integration_test/support/backup_reference.dart`), `horizonsReference` (`integration_test/horizons_reference.dart`), the file's existing `_UnusedSource` and `rows`.
- Produces: nothing for later tasks.

- [ ] **Step 1: Add the test** after "from the first to the last instant of the backup's covered range", and add to the file header: `// ZOD-TST-005: the 30 rows after the range are refused.`

```dart
  test('the other 30 rows, at the three instants after the range, are refused '
      'without asking the source', () {
    final refused = [
      for (final row in horizonsReference)
        if (!rows.contains(row)) row,
    ];
    expect(horizonsReference, hasLength(640));
    expect(refused, hasLength(30));
    expect(
      {for (final r in refused) r.utc},
      {'2100-07-01T00:00:00Z', '2100-12-31T00:00:00Z', '2100-12-31T23:59:59Z'},
    );
    expect({for (final r in refused) '${r.body}|${r.utc}'}, hasLength(30));
    final port = AstronomyEphemeris(source: _UnusedSource());
    for (final row in refused) {
      final utc = DateTime.parse(row.utc);
      expect(
        port.position(Body.fromJson(row.body), utc),
        OutOfCoveredRange(requested: utc, covered: port.coveredRange),
        reason: '${row.body} ${row.utc}',
      );
    }
  });
```

- [ ] **Step 2: Show that it can fail.** The behaviour already exists, so the red run uses a temporary change: in `packages/ephemeris_astronomy/lib/src/astronomy_ephemeris.dart` set the range's end to `DateTime.utc(2100, 12, 31, 23, 59, 59)`.

Run: `(cd apps/astro_mobile && fvm.bat flutter test test/backup_reference_test.dart)`
Expected: FAIL, 2 failed and 2 passed: the new test with `not asked`, and "from the first to the last instant of the backup's covered range".

- [ ] **Step 3: Restore and run again.** Undo the edit by hand, then:

Run: `git diff --exit-code -- ':/packages/ephemeris_astronomy/lib' && (cd apps/astro_mobile && fvm.bat flutter test test/backup_reference_test.dart)`
Expected: exit 0, 4 tests passed.

- [ ] **Step 4: Lint and commit.** `fvm.bat dart run melos run lint` must exit 0.

```bash
git add apps/astro_mobile/test/backup_reference_test.dart
git commit -m "test(ZOD-TST-005): pin the reference rows the backup refuses"
```

### Task 2: The backup's mean node against Swiss Ephemeris

**Files:**
- Create: `packages/ephemeris_astronomy/test/mean_node_vs_swiss_test.dart`

**Interfaces:**
- Consumes: `packages/astro_core/test/fixtures/swiss_mean_node.json` (`referenceDatesVersion`, `entries[].utc`, `entries[].meanNodeDegrees`) and `reference_dates.json` (`version`, `dates`), read as `../astro_core/test/fixtures/...` like `reference_fixture_test.dart`; `AstronomyEphemeris(source:)`.
- Produces: nothing for later tasks.

- [ ] **Step 1: Write the test file.** Header comment: ZOD-TST-005, ACC-2's node part; ACC-1 judges the node against Swiss Ephemeris, not Horizons; the reference's frame and flags are asserted by `astro_core`'s `test/accuracy/mean_node_vs_swiss_test.dart`; run from the package directory.

```dart
const _toleranceDegrees = 0.01;

/// The shortest angle between two longitudes, in degrees.
double _degreesBetween(double a, double b) => ((b - a + 180) % 360 - 180).abs();

bool _within(double a, double b) => _degreesBetween(a, b) <= _toleranceDegrees;

/// The node is formula-based: the source is never asked.
final class _UnusedSource implements BodyStateSource {
  @override
  BodyState bodyState(Body body, DateTime utc) => fail('not asked');

  @override
  BodyState bodyStateTt(Body body, double ttDaysSinceJ2000) =>
      fail('not asked');
}

Map<String, Object?> _read(String name) =>
    jsonDecode(File('../astro_core/test/fixtures/$name').readAsStringSync())
        as Map<String, Object?>;

void main() {
  final node = _read('swiss_mean_node.json');
  final dates = _read('reference_dates.json');
  final entries = (node['entries']! as List<Object?>)
      .cast<Map<String, Object?>>();
  final port = AstronomyEphemeris(source: _UnusedSource());

  test('the node reference holds the 64 shared instants, three of them after '
      'the covered range', () {
    expect(node['referenceDatesVersion'], dates['version']);
    final instants = [for (final e in entries) e['utc']! as String];
    expect(instants, hasLength(64));
    expect(instants.toSet(), (dates['dates']! as List<Object?>).toSet());
    expect(
      instants.where((s) => !port.coveredRange.contains(DateTime.parse(s))),
      hasLength(3),
    );
  });

  test('the judgement rejects 0.0101 degrees, accepts 0.0099, and wraps '
      'around 360', () {
    expect(_within(10, 10.0101), isFalse);
    expect(_within(10, 10.0099), isTrue);
    expect(_within(359.999, 0.002), isTrue);
    expect(_within(359.995, 0.006), isFalse);
  });

  test('the node of this adapter is within 0.01 degrees of Swiss Ephemeris at '
      'every shared instant', () {
    final off = <String>[];
    for (final entry in entries) {
      final utc = entry['utc']! as String;
      final result = port.position(Body.node, DateTime.parse(utc));
      expect(result, isA<EphemerisSuccess>(), reason: utc);
      final longitude = (result as EphemerisSuccess).position.longitude;
      final reference = (entry['meanNodeDegrees']! as num).toDouble();
      if (!_within(reference, longitude)) {
        off.add('$utc: ${_degreesBetween(reference, longitude)} degrees');
      }
    }
    expect(off, isEmpty);
  });
}
```

- [ ] **Step 2: Show that it can fail.** Temporarily set `_toleranceDegrees = 0.001`.

Run: `(cd packages/ephemeris_astronomy && fvm.bat dart test test/mean_node_vs_swiss_test.dart)`
Expected: FAIL, two tests: the judgement test (it stops at the 0.0099 case; at 0.001 the 359.999/0.002 case would be rejected too) and the node test, which lists 20 instants (the largest difference is 0.0021604° at 1899-12-31T12:00:00Z).

- [ ] **Step 3: Restore `0.01` and run again.**

Run: `(cd packages/ephemeris_astronomy && fvm.bat dart test test/mean_node_vs_swiss_test.dart)`
Expected: 3 tests passed.

- [ ] **Step 4: Lint and commit.** `fvm.bat dart run melos run lint` must exit 0.

```bash
git add packages/ephemeris_astronomy/test/mean_node_vs_swiss_test.dart
git commit -m "test(ZOD-TST-005): check the backup's mean node against Swiss Ephemeris"
```

### Task 3: Remove the Backup fetch tool

**Files:**
- Create: `packages/ephemeris_swiss/test/horizons_download_test.dart`
- Delete: `packages/ephemeris_astronomy/tool/fetch_horizons_reference.dart`, `packages/ephemeris_astronomy/test/horizons_backup_tool_test.dart`
- Modify: `packages/ephemeris_swiss/tool/horizons/download.dart` (delete `checkHorizonsHeader`; comments)
- Modify (comments only): `apps/astro_mobile/integration_test/astronomy_reference_longitudes.dart`, `apps/astro_mobile/test/astronomy_reference_longitudes_match_test.dart`, `packages/ephemeris_astronomy/test/reference_fixture_test.dart`

**Interfaces:**
- Keeps in `download.dart`: `HorizonsResponse`, `horizonsRequestTimeout`, `horizonsHttpGet`, `horizonsOutputRefusal`, `downloadHorizonsAnswer` and `backupInstants(List<String>)` (still imported by `packages/ephemeris_astronomy/tool/gen_pre1972_time.dart`).
- Removes: `checkHorizonsHeader`, whose only caller is the removed tool.

- [ ] **Step 1: Move the 4 tests of code that stays** into the new file, names and assertions unchanged:
  - "the covered instants of the shared date set are the 61" and "backupInstants sorts and keeps both boundaries";
  - the `downloadHorizonsAnswer` group (2 tests), with the `_offlineTest` helper, its own temporary `scratch` directory (created in `setUp`, deleted in `tearDown`) and the `inScratch` helper.

  The reference dates stay `../astro_core/test/fixtures/reference_dates.json`. Header comment: ZOD-TST-001, ZOD-TST-005: the shared download code (`tool/horizons/download.dart`); nothing here reaches the network.

  The other 14 tests are not moved: 6 test the removed tool (the request parameters and its runs) and 8 test `checkHorizonsHeader`. The output-directory refusal stays covered by `horizons_fetch_test.dart` ("an output directory inside the repository"), and the two sample answers stay (`horizons_tool_test.dart` uses them).

Run: `(cd packages/ephemeris_swiss && fvm.bat dart test test/horizons_download_test.dart)`
Expected: 4 tests passed.

- [ ] **Step 2: Delete the two files** with `git rm`, and delete `checkHorizonsHeader` with its doc comment from `download.dart`.

- [ ] **Step 3: Correct the comments.**
  - `download.dart`, first lines: used by `tool/fetch_horizons_reference.dart` here; `ephemeris_astronomy`'s `tool/gen_pre1972_time.dart` uses `backupInstants`. Keep the sentence that it imports only `dart:` libraries.
  - `download.dart`, `backupInstants` doc: delete "Its reference holds no others." and add "Used by `ephemeris_astronomy`'s `tool/gen_pre1972_time.dart`."
  - `astronomy_reference_longitudes.dart` header: ZOD-EPH-004's Universal Time reference, a Dart const copy of `packages/ephemeris_astronomy/test/fixtures/reference_longitudes.json` (JPL Horizons, quantity 31, geocentric, apparent, retrieved 2026-11-26). Frozen: the tool that fetched it was removed (ZOD-TST-005). The device test prints it for information and takes its frame-check instants from it; ACC-2 is judged on `horizons_reference.dart`. The match test keeps the copy equal. Keep why `utc` is a string.
  - Same file, the doc of `astronomyToleranceArcseconds`: `/// The tolerance recorded in the frozen fixture; no accuracy gate reads it.`
  - The match test and `reference_fixture_test.dart` headers: replace the statement that the on-device ACC-2 check uses this data with the same facts (frozen, informational; the device test prints it and takes its frame-check instants from it; ACC-2 is judged on `horizons_reference.dart`).
  - `reference_fixture_test.dart` header, one more sentence: no tool can add rows now, so a new in-range instant in `reference_dates.json` fails this test and needs an owner decision.

- [ ] **Step 4: Check that nothing refers to the removed code** and that the data is unchanged.

Run: `git grep -nE "horizons_backup_tool|ephemeris_astronomy/tool/fetch_horizons_reference|Backup reference tools|checkHorizonsHeader" -- ':/' ':!/docs'`
Expected: no output (exit 1).

Run: `git diff HEAD --stat -- ':/packages/ephemeris_astronomy/test/fixtures'`
Expected: no output.

Run, one at a time; each exits 0:

```bash
fvm.bat dart run melos run lint
(cd packages/ephemeris_astronomy && fvm.bat dart test)
(cd packages/ephemeris_swiss && fvm.bat dart test)
(cd apps/astro_mobile && fvm.bat flutter test test/astronomy_reference_longitudes_match_test.dart)
```

- [ ] **Step 5: Commit** (the deletions are already staged by `git rm`).

```bash
git add packages/ephemeris_swiss/test/horizons_download_test.dart packages/ephemeris_swiss/tool/horizons/download.dart apps/astro_mobile/integration_test/astronomy_reference_longitudes.dart apps/astro_mobile/test/astronomy_reference_longitudes_match_test.dart packages/ephemeris_astronomy/test/reference_fixture_test.dart
git commit -m "refactor(ZOD-TST-005): remove the backup Horizons fetch tool"
```

### Task 4: Verification, review and records

**Files:**
- Modify: the task file, `docs/development/testing-qa/ZOD-TST-001-build-the-jpl-horizons-reference-dataset-t-eph-1-acc-1.md`, `docs/development/TASKS.md`, `docs/PROGRESS.md`, `docs/superpowers/specs/2026-11-26-zod-tst-001-horizons-reference-design.md` (sections 4 and 10 to 12)

- [ ] **Step 1: Run the host verification** at the code head and record exit codes and counts.

Run, one at a time:

```bash
fvm.bat dart run melos run lint
fvm.bat dart test test/architecture
fvm.bat dart run melos exec --concurrency=1 --dir-exists=test --no-flutter -- dart test
fvm.bat dart run melos exec --concurrency=1 --dir-exists=test --flutter -- flutter test --concurrency=2
```

Expected: all exit 0. Against ZOD-EPH-006's counts at `e5dff46`:

| Package | Expected | Change |
|---|---|---|
| `ephemeris_astronomy` | 85 | 100 − 18 + 3 |
| `ephemeris_swiss` | 196 | 192 + 4 |
| `astro_core`, `gann_core`, root | 462, 196, 473 | none |
| **Dart total** | **1,412** | |
| `astro_mobile` | 363 | 362 + 1 |
| `feature_wheel`, `shared_storage`, `shared_ui` | 136 and 4 skipped, 66, 993 | none |
| **Flutter total** | **1,558**, 4 skipped | |
| `test/architecture` | 313 (inside the root's 473) | none |

Explain any other count before going on.

- [ ] **Step 2: Check that the phone evidence still applies** (D4). Run from the repository root (`cd "$(git rev-parse --show-toplevel)"`). With

```bash
P="apps/astro_mobile/integration_test apps/astro_mobile/lib apps/astro_mobile/android apps/astro_mobile/pubspec.yaml packages/ephemeris_astronomy/lib packages/ephemeris_astronomy/hook packages/ephemeris_astronomy/pubspec.yaml packages/ephemeris_swiss/lib packages/ephemeris_swiss/hook packages/ephemeris_swiss/assets packages/ephemeris_swiss/pubspec.yaml packages/astro_core/lib packages/astro_core/pubspec.yaml packages/shared_storage/lib packages/shared_storage/pubspec.yaml packages/gann_core/lib packages/gann_core/pubspec.yaml packages/shared_ui/lib packages/shared_ui/assets packages/shared_ui/pubspec.yaml native pubspec.yaml pubspec.lock .fvmrc"
git diff --stat e5dff46..HEAD -- $P
git status --short
git diff --stat HEAD -- $P
git ls-files --others --exclude-standard -- $P
git diff e5dff46 -- apps/astro_mobile/integration_test | grep -E '^[+-]' | grep -vE '^(\+\+\+|---)|^[+-]//'
```

Expected: the only changed path is `astronomy_reference_longitudes.dart`; the last command prints nothing (comment lines only); nothing untracked or uncommitted in `$P`. Any other result: stop. The ACC-2 gate must then run on the phone again, and replacing the installed test app needs the owner's approval first.

- [ ] **Step 3: Request one independent review** of the whole branch's implementation (`superpowers:requesting-code-review`). Resolve Critical and Important findings, test-first for defects, and repeat Steps 1 and 2 for what changed.

- [ ] **Step 4: Update the records.**
  - Task file: status Done, tick the criterion, with the evidence (the phone run at `e5dff46`; the host tests of Tasks 1 and 2).
  - `TASKS.md`: status Done.
  - `TASKS.md` section 5.3, the ZOD-EPH-004 entry, append: "*Update (ZOD-TST-005):* closed for the backup: ZOD-EPH-006 aligned its time conversion, and ACC-2 is judged on the 61 in-range instants; it is not validated after 2100-01-01T12:00Z."
  - TST-001 design, after the "open for ZOD-TST-005" statements of sections 10 and 11: "Update (ZOD-TST-005): closed. ZOD-EPH-006 aligned the time conversion; ACC-2 covers the 61 in-range instants." Under the section 12 Backup tools limit: "Update (ZOD-TST-005): the Backup fetch tools are removed (the TT tool by ZOD-EPH-006, the UT tool by ZOD-TST-005); the UT fixture is frozen." After section 4's "The backup keeps its own two fixtures until ZOD-TST-005.": "Update (ZOD-TST-005): the TT fixture was removed by ZOD-EPH-006; the UT fixture stays, frozen."
  - TST-001 task file, a new dated note: ZOD-TST-005 removed the Backup UT fetch tool instead of hardening it (ZOD-EPH-006 removed the TT tool); the UT fixture is frozen.
  - `PROGRESS.md`: Project Status, Current Task, Completed Tasks, Next Recommended Task, Technical Decisions (anything execution changed), Verification (commands, counts, head, how the phone evidence was reused), Git State. Limits to state: the backup is not validated after 2100-01-01T12:00Z; ACC-2's ten-body gate runs on a phone only and is outside the pipeline's automated tests (ZOD-EPH-004 D3; left to ZOD-TST-017); iOS and x86_64 unverified; the frozen UT fixture limit under Risks and Limits.
  - `PROGRESS.md`, at the TST-001 entry's "Deferred review minors (TST-001)" and "Hand-offs (TST-001)" (c), append: "*Update (ZOD-TST-005):* the items about the Backup fetch tools and `checkHorizonsHeader` are closed by removal."

- [ ] **Step 5: Commit, push and open the pull request** (workflow Section 8), after checking `git log -p origin/main..HEAD` for device identifiers.

## Acceptance Criteria Map

| Criterion | Proof |
|---|---|
| Every body within 1 arcminute at every fixture instant in the covered range | the device gate "ACC-2 gate: all ten bodies, 61 instants" (D4); the 610-row selection and the 60″ bound pinned by `backup_reference_test.dart`; the device copy equal to the shared dataset (`horizons_reference_match_test.dart`) |
| The later instants are refused as `OutOfCoveredRange` | Task 1 |

The node (D3) is an addition recorded in the task's Notes, not a criterion.

## Risks and Limits

- The specification says "the same set"; three of its 64 instants are outside the backup and are not judged for accuracy.
- The phone evidence is a build of 2026-12-01; Step 2 compares repository state, not the local toolchain.
- The ten-body comparison cannot run on the host: the native library is built for Android only.
- `packages/ephemeris_astronomy/test/reference_fixture_test.dart` still requires every shared instant in the backup's range to be in the frozen UT fixture. No tool can add one now, so a task that adds such an instant to `reference_dates.json` fails that test and needs an owner decision (a new tool, or a test pinned to the frozen instants).

## Plan review

### Round 1 (plan `0e84431`): approve after corrections

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | SDK commands used the global SDK; the suite ran concurrently | applied: `fvm.bat`, one process at a time |
| I1 | Important | Task 2 red run: wrong expected output | applied |
| I2 | Important | Task 1 red run also fails an existing test | applied |
| I3 | Important | `cd` chains break; the restore check could pass falsely | applied: subshells and root pathspecs |
| I4 | Important | Task 3 commit left out the new and edited files | applied |
| I5 | Important | the frozen fixture must still cover new in-range instants | applied: recorded in Risks, the test header and the PROGRESS limits; test unchanged |
| I6 | Important | records left stale or missing | applied: Task 4 Step 4; the Technical Decisions entry is added at planning |
| M1 | Minor | `checkHorizonsHeader` left with no caller | applied: removed with its 8 tests; counts updated |
| M2 | Minor | Review Focus 2 overstated Task 1 | applied |
| M3 | Minor | the evidence check omitted two packages | applied |
| M4 | Minor | comment instructions not exact | applied |
| M5 | Minor | no per-package counts or per-commit lint | applied |
| M6 | Minor | evidence and limit wording | applied |

Needs user decision: none.

### Round 2, focused (revision `0e84431..9ab006a`): approve after corrections

Every round 1 finding was confirmed resolved.

| ID | Severity | Finding | Done |
|---|---|---|---|
| R2-C1 | Critical | the Task 3 reference check had an invalid exclude pathspec | applied: `':!/docs'` |
| R2-M1 | Minor | Task 3 file list still called `download.dart` comment-only | applied |
| R2-M2 | Minor | the Task 1 test block was not formatter-clean | applied |
| R2-M3 | Minor | the evidence check omitted `shared_ui` | applied |
| R2-M4 | Minor | three older statements would stay stale | applied: Task 4 Step 4 |
| R2-M5 | Minor | Task 2 red-run wording | applied |

Needs user decision: none. Open items: none.

