# ZOD-TST-008 Crossing Precision and 0° Boundary Suites Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: use superpowers:executing-plans and implement task by task, in order, in one session. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Two dedicated, named, independently runnable host suites: T-CRS-1 (every crossing found is on its degree within 0.01″) and T-CRS-3 (across the 359.9999°→0° boundary the degree is 0, never 360 or negative).

**Architecture:** Two new test files in `packages/astro_core/test/accuracy/`, driving the public crossing API with analytic motions through the existing `FunctionPort`. Expected values come from the motion itself (`degreesAlongWalk` and the closed-form longitude), never from the solver. No production code changes.

**Tech Stack:** Dart 3.14.0 (pinned), `package:test`, `astro_core`. No new dependency.

**Spec:** `assets/zodiann-specification.md` (CRS-A3, CRS-A5, T-CRS-1, T-CRS-3). **Task file:** [`ZOD-TST-008`](../development/testing-qa/ZOD-TST-008-author-the-crossing-solver-accuracy-and-boundary-tests-t-crs-1-t-crs-3.md). **Branch:** `task/ZOD-TST-008-crossing-accuracy-boundary-tests` (from `main` @ `f858081`). Dependency: ZOD-CRS-002, Done and merged.

## Global Constraints

- Test code only: no change under any `lib/`. No new dependency. A test that fails against the current solver is a finding: stop, diagnose (superpowers:systematic-debugging) and raise it; do not loosen the test.
- CRS-A3: "down to a deviation of 0.01 arcseconds in longitude". CRS-A5: "The moment is displayed to the second. The degree of a body is the floor of the longitude".
- T-CRS-1 pass criterion: the longitude at the crossing moment is within the tolerance of the requested degree. T-CRS-3: "Longitude 359.9 after the crossing to 0 returns degree 0 and not 360 or a negative degree"; "Any value outside the range 0 to 359" fails.
- Accuracy suites (PROGRESS, Architecture Conventions): only the code under test is imported (`show …`); production constants and helpers are never used for expectations; each suite has a mutation proof recorded in its commit message.
- T-CRS-1 applies to a `DegreeCrossing`, not to the row of a leap-second `DegreeJump` (task Notes, from ZOD-CRS-003).
- The existing tests with `T-CRS-…` names (`find_degree_crossings_test.dart`, `solve_bracket_test.dart`, `integration_test/crossing_solver_test.dart`) stay unchanged.
- In Git Bash, first `export PATH="$HOME/fvm/versions/3.50.0/bin:$PATH"` (prepended, ahead of the global Flutter; the binaries `fvm dart` runs, as `fvm` is not callable there). Commands then run from `packages/astro_core` unless said otherwise.
- Before every commit: `dart run melos run lint` from the root exits 0 and the new files pass (for Tasks 1 and 2; the full `dart run melos run test` is Task 3, before the review fixes and documents are pushed).
- Commits: `<type>(ZOD-TST-008): …` with the session's attribution trailers; explicit staging only.

## Review Focus

Each is pinned by a test or outside this task:

1. A degree passed inside a leap second, with neither side within 0.01″, gives a `DegreeJump` whose row is not within 0.01″. Excluded from T-CRS-1; behaviour pinned by `test/crossings/time_steps_test.dart`, and at 0° by T-CRS-3.
2. Precision on the shipped ephemeris: checked only on a device (`crossing_solver_test.dart`), so a pull request is not blocked by it.
3. Precision on the astronomy-engine backup: not verified, and the ZOD-TST-005 task file does not mention crossings.
4. A reversal near 0° finer than the split resolves: the limits stated on `MotionSegment`, pinned by `split_into_segments_test.dart`.
5. A source answering 360 or a negative longitude: rejected by `EclipticPosition`, pinned by `ecliptic_position_test.dart`.

## Decisions

- **Host suites with synthetic motion, no device run.** The task asks for "standalone unit tests distinct from the end-to-end ACC/T-CRS-2 suites", and these run in the `Core` CI job on every pull request. The real-ephemeris T-CRS-1 check already exists in `integration_test/crossing_solver_test.dart` (verified in ZOD-CRS-002; the solver, the splitter, that test and `ephemeris_swiss/lib` are unchanged since its merge `b69959e`).
- **What the new suites add** over the ZOD-CRS-002 tests: the longitude is judged on the motion itself at the reported instant (the existing helper reads the longitude the solver reported); curved, body-like motions with hundreds of degrees, where the existing T-CRS-1 cases are straight lines; a wrong speed size, which leaves only the bracket to converge; the public query path; a start at exactly 359.9999°, the largest double below 360°, samples exactly on 0°, several turns both ways, a turn on 0° and one just past it, a leap second passing 0°, and the specification's input 359.9°.
- **No TDD red phase:** the behaviour exists since ZOD-CRS-002. Each suite is shown able to fail by mutants of a scratch copy of the code instead.
- **Longitudes wrapped by hand (a convention change):** "Degree crossings" in PROGRESS says to compare longitudes with `signedDegreesBetween`, never by subtraction, with `crossing_scan.dart` as the one exception, while "Accuracy tests" forbids production helpers in expectations. Both suites follow the second, so that no judgement shares an angle helper with the code it checks (the `FunctionPort` stand-in still normalises its answers with `normalizeDegrees`); `horizons_reference_test.dart`, `mean_node_vs_swiss_test.dart` and `t_eph_2_mean_node_test.dart` already wrap by hand. Task 3 amends the convention.

## File Structure

| File (under `packages/astro_core/`) | Responsibility |
|---|---|
| `test/accuracy/t_crs_1_crossing_precision_test.dart` (new) | T-CRS-1 |
| `test/accuracy/t_crs_3_zero_boundary_test.dart` (new) | T-CRS-3; documents the boundary handling (CRS-A5) |

Both reuse, unchanged: `test/crossings/function_port.dart` (`FunctionPort`, `day`, `daysOf`, `degreesAlongWalk`) and, for T-CRS-3, `test/crossings/crossing_support.dart` (`splitDays`, `eventsIn`, `straightLines`, `steppedPort`, `testTable`; not `expectCrossing`, which judges with a production angle helper).

## Mutation proof (used by Tasks 1 and 2)

In a scratch directory: copy `packages/astro_core/lib`, `test/crossings/{function_port,crossing_support}.dart` and the suite, keeping their relative paths, with a `pubspec.yaml` naming `astro_core` (no `resolution: workspace`, dev dependency `test: ^1.32.0`); `dart pub get --offline`. Apply one mutant at a time, run the suite, restore. Every mutant listed for a suite must make it fail, and `git status --short packages/astro_core/lib` in the repository stays empty. A surviving mutant means the suite is strengthened, not that the mutant is dropped. The outcomes below were observed on drafts of both suites during planning.

| # | File under `lib/src/` | Mutant | Must fail |
|---|---|---|---|
| M1 | `crossings/solve_bracket.dart` | `crossingTolerance = 0.1 / 3600` | T-CRS-1 |
| M2 | same | `crossingTolerance = 0.02 / 3600` | T-CRS-1 |
| M3 | same | `_usable` no longer requires `_within(sample)` | T-CRS-1 |
| M4 | `crossings/crossings_from.dart` | row time cut to whole seconds | T-CRS-1 |
| M5 | `crossings/find_degree_crossings.dart` | `_solve`: `degree: degree` instead of `degree % 360` | both |
| M6 | same | `_atPoint`: the same | T-CRS-3 |
| M7 | same | `_requested`: `contains(degree)` | T-CRS-3 |
| M8 | same | every `degree: degree % 360` becomes `degree.abs() % 360` | both |
| M9 | `crossings/turn_position.dart` | `TurnPosition.degree` uses `degree.remainder(360)` | both |
| M10 | same | `follow` loses `next--` | both |
| M11 | same | `follow` loses `next++` | both |
| M12 | `crossings/find_degree_crossings.dart` | the `_atPoint(i, degree)` call removed | T-CRS-3 |
| M13 | `ephemeris/angles.dart` | `normalizeDegrees` may return 360 | T-CRS-3 |
| M14 | `zodiac/zodiac_position.dart` | `normalized.round() % 360` instead of `floor()` | T-CRS-3 |
| M15 | `crossings/find_degree_crossings.dart` | `_leap`: both events take `degree: degree` | T-CRS-3 |
| M16 | same | the turns are not walked: `_points = walked` | T-CRS-3 |
| M17 | `crossings/turn_search.dart` | `searchTurn` compares `a.longitude` with `b.longitude`, without the turn anchor | T-CRS-3 |
| M18 | same | `_near`: `contains(nearest.toInt())` without `% 360` | T-CRS-3 |
| M19 | same | `_near`: `(longitude - nearest % 360).abs()` instead of `signedDegreesBetween` | T-CRS-3 |

---

### Task 1: T-CRS-1, precision

**Files:** create `packages/astro_core/test/accuracy/t_crs_1_crossing_precision_test.dart`.

**Interfaces — consumes:** `splitIntoSegments`, `findDegreeCrossings`, `queryCrossings(port, CrossingQuery(bodies: SingleBody(body), start:, end:, allRows: true))`, `FunctionPort(longitude:, speed:)`, `day`, `daysOf`, `degreesAlongWalk`.

- [ ] **Step 1: Write the suite.** Header comment: this is the dedicated T-CRS-1 suite; the longitude is judged on the analytic motion, with a local tolerance and angle difference; the real-ephemeris check is `apps/astro_mobile/integration_test/crossing_solver_test.dart`; `DegreeJump` is excluded and every range is free of leap seconds; run from `packages/astro_core`.

Import `astro_core` with `show Body, CrossingQuery, CrossingQuerySuccess, CrossingSearchSuccess, DegreeCrossing, EphemerisSuccess, SegmentSplitSuccess, SingleBody, UtcRange, findDegreeCrossings, queryCrossings, splitIntoSegments`.

The oracle (local on purpose: neither `signedDegreesBetween` nor the production tolerance):

```dart
/// CRS-A3's 0.01 arcseconds, in degrees.
const _tolerance = 0.01 / 3600;

/// The signed difference `longitude - degree`, the short way round.
double _off(double longitude, int degree) =>
    (longitude - degree + 540) % 360 - 180;
```

Motions, each `base + rate*d + swing*sin(2πd/period)` with its exact derivative as the speed, `d` in days from `epoch`:

| Test name part | `Body` | base | rate | swing | period | from..to |
|---|---|---|---|---|---|---|
| `Moon` | moon | 100.3 | 13.2 | 6.3 | 27.55 | 10..40 |
| `Sun` | sun | 280.4 | 0.9856 | 1.9 | 365.25 | 10..130 |
| `Mercury, two retrograde loops` | mercury | 20.2 | 0.9856 | 22 | 115.9 | 10..260 |
| `Pluto, slow, with stations` | pluto | 358.1 | 0.004 | 0.9 | 367 | 10..800 |
| `the node, retrograde` | node | 5.2 | -0.053 | 0 | 1 | 10..210 |

One test per motion and per speed factor 1 and 3 (10 tests), named `T-CRS-1: <name>` and `T-CRS-1: <name>, the speed 3.0 times`; the port reports `factor * speed(d)` (comment: with a speed of the wrong size the corrections cannot help, and the bracket alone has to converge). Each test:

```dart
final expected = degreesAlongWalk(longitude, from, to, step: 0.001);
expect(expected, isNotEmpty);
// split, then search; both expected to succeed
expect([for (final event in events) event.degree], expected);
// for each event:
expect(event, isA<DegreeCrossing>());
expect(_off(longitude(daysOf(crossing.timeUtc)), crossing.degree).abs(),
    lessThanOrEqualTo(_tolerance));
expect(crossing.longitude,
    (port.position(body, crossing.timeUtc) as EphemerisSuccess)
        .position.longitude);
// queryCrossings succeeds
expect([for (final row in rows) row.degree], expected);
// for each row:
expect(_off(longitude(daysOf(row.timeUtc)), row.degree).abs(),
    lessThanOrEqualTo(_tolerance));
```

Failure reasons name the degree, the instant and the deviation in arcseconds.

- [ ] **Step 2:** `dart test test/accuracy/t_crs_1_crossing_precision_test.dart` — 10 pass.
- [ ] **Step 3: Mutation proof** M1, M2, M3, M4, M5, M8, M9, M10, M11: each fails the suite.
- [ ] **Step 4: Commit** `test(ZOD-TST-008): add the T-CRS-1 precision suite`, listing the mutants in the body.

---

### Task 2: T-CRS-3, the 0° boundary

**Files:** create `packages/astro_core/test/accuracy/t_crs_3_zero_boundary_test.dart`.

**Interfaces — consumes:** `findDegreeCrossings`, `crossingsFrom`, `queryCrossings`, `DegreeCrossing`, `DegreeJump`, `LeapSecondTable`, `ZodiacPosition.fromLongitude`, `ZodiacSign`, `FunctionPort`, `day`, `degreesAlongWalk`, `splitDays`, `eventsIn`, `straightLines`, `steppedPort`, `testTable`.

- [ ] **Step 1: Write the suite.** Header comment, as the documentation CRS-A5 asks for: the degree of a longitude is its floor, so 359.9999° is in degree 359 (Pisces 29); a crossing at the boundary is reported as degree 0 in both directions; 360 and negative degrees never appear. A degree passed inside a leap second is included: T-CRS-3 judges the degree of every row, while only T-CRS-1 excludes a `DegreeJump`.

Import `astro_core` with `show Body, Crossing, CrossingQuery, CrossingQuerySuccess, CrossingSearchSuccess, DegreeCrossing, DegreeJump, EphemerisSuccess, LeapSecondTable, SingleBody, ZodiacPosition, ZodiacSign, crossingsFrom, findDegreeCrossings, queryCrossings`.

A local helper runs the search over `[from, to]` days (optional `degrees` and `leapSeconds`), requires success, requires every `crossingsFrom` row to have `degree` in `inInclusiveRange(0, 359)`, and returns the rows. `linear(s, v)` below is longitude `s + v*d`, speed `v`. Marks are `(degree, retrograde)`. "At `x`" means within 1 second of `day(x)`. All tests are in `group('T-CRS-3', …)` (22 tests).

| Test name | Motion, body, range (days) | Assertions |
|---|---|---|
| `from 359.9999 forward into 0` | `linear(359.9999, 1)`, sun, 0..0.5 | the port answers exactly 359.9999 at `day(0)`; marks `[(0, false)]`; at 0.0001. The specification's input, `linear(359.9, 1)` over 0..0.5, also gives `[(0, false)]`, at 0.1 |
| `from 0.0001 backward through 0 into 359.9999` | `linear(0.0001, -1)`, sun, 0..0.0002 | `[(0, true)]`; at 0.0001 |
| `backward past 0 the next degree is 359` | same motion, 0..1.5 | `[(0, true), (359, true)]`; second at 1.0001 |
| `ending at 359.9999 reports nothing` | `linear(359.9998, 1)`, sun, 0..0.0001 | empty |
| `the largest longitude below 360` | `straightLines([(0, 359.99999999999994), (1, 361)])`, speed 1, sun, 0..0.5 | the port answers exactly that at `day(0)`; `[(0, false)]`; at 0 |
| `a sample exactly on 0, <direction>, <range>` (6 tests) | `linear(359.5, 1)` forward, `linear(0.5, -1)` backward; sun; 0..1 `inside the range`, 0..0.5 `ending on it`, 0.5..1 `starting on it` | the port answers exactly 0.0 at `day(0.5)`; one row `(0, speed < 0)`; `timeUtc == day(0.5)` |
| `0 reached on three turns, <direction>` (2 tests) | `linear(359.9999, 13)`, `linear(0.0001, -13)`; moon; 0..60 | row degrees equal `degreesAlongWalk` of the motion; three rows of degree 0, at `(turn*360 + 0.0001) / 13` for turns 0, 1, 2, each with the motion's direction |
| `a retrograde loop across 0 reaches it three times` | `360 + 0.1*(pow(d-5, 3)/3 - 4*(d-5))`, speed `0.1*(pow(d-5, 2) - 4)`, mercury, 0..10 | row degrees equal `degreesAlongWalk`; the degree-0 rows have marks `false, true, false`, at `5 - sqrt(12)`, `5`, `5 + sqrt(12)` |
| `a turn exactly on 0, its <highest or lowest> point` (2 tests) | `sign*0.1*(d-1)²`, speed `sign*0.2*(d-1)`, sign -1 highest and +1 lowest, mercury, 0..2, `degrees: {0}` | one event, a `DegreeCrossing`: degree 0, `retrograde == sign < 0`, `touch` true, `timeUtc` within 1 second of `day(1)`, and `(longitude + 180) % 360 - 180` within `0.01 / 3600` of 0 (local, no production helper) |
| `a turn just past 0, its <highest or lowest> point` (2 tests) | `-sign*past + sign*0.1*(d-1.1)²`, speed `sign*0.2*(d-1.1)`, sign as above, mercury, 0..2, `degrees: {0}` | `past = 1e-12`: marks `[(0, sign > 0), (0, sign < 0)]`; `past = -1e-12`: empty |
| `a leap second passing 0, <as a jump or within the tolerance>` (2 tests) | `steppedPort((d) => -shortOf + 13*(d-3), (_) => 13, [(3, 1)])`, moon, 2.5..3.5, `degrees: {0}`, `leapSeconds: testTable([(1, 10), (3, 11)])`; `shortOf` is `13 * 0.5 / 86400` for the jump and `1e-7` within the tolerance | one event from `findDegreeCrossings`, a `DegreeJump` or a `DegreeCrossing` respectively, with degree 0; the row marks are `[(0, false)]` |
| `the degree filter and the query: 0 is Aries 0, 359 is Pisces 29` | `linear(359.9999, 1)`, search 0..0.5; `queryCrossings` for the sun over 0..1.5 with `sign` and `degreeInSign`; also `linear(0.0001, -1)` | search with `{0}` gives `[(0, false)]`, with `{359}` nothing. Query forward: Aries 0 gives `[(0, false)]`, Pisces 29 nothing. Query backward: Aries 0 gives `[(0, true)]`, Pisces 29 gives `[(359, true)]` |
| `the degree of a longitude is its floor` | `ZodiacPosition.fromLongitude` | 359.9999 is `(pisces, 29)`; each of 0.0, 360.0 and -1e-15 is `(aries, 0)` |

- [ ] **Step 2:** `dart test test/accuracy/t_crs_3_zero_boundary_test.dart` — 22 pass.
- [ ] **Step 3: Mutation proof** M5 to M19: each fails the suite.
- [ ] **Step 4: Commit** `test(ZOD-TST-008): add the T-CRS-3 zero boundary suite`, listing the mutants in the body.

---

### Task 3: Review, verification, documentation

- [ ] **Step 1:** superpowers:requesting-code-review, one fresh reviewer over the whole branch; resolve important findings. If a fix changes a suite, rerun that suite's mutants.
- [ ] **Step 2: Verify** (superpowers:verification-before-completion), one process at a time, recording exit codes and counts:
  - `dart test test/accuracy/t_crs_1_crossing_precision_test.dart` — 10 pass.
  - `dart test test/accuracy/t_crs_3_zero_boundary_test.dart` — 22 pass.
  - from the root: `dart run melos run lint` and `dart run melos run test` — exit 0; record the counts and the code head. If the run is interrupted, run only the packages not yet run, one at a time. Run it again after any later fix to code or tests.
  - The `Core`, `Lint` and `Full suite` checks also run on the pull request.
- [ ] **Step 3: Documents.** Task file: Status Done, both criteria ticked with the file names. `TASKS.md`: the row to Done. `PROGRESS.md`: Completed Tasks (commands, results, code head), Current Task, Next Recommended Task, Verification, Git State, the Project Status line, a Technical Decisions row, and in the "Degree crossings" convention this sentence for the exception: "The exceptions are test code that wraps by hand so that it shares no angle helper with the code it checks: the scan `crossing_scan.dart` (ZOD-TST-007) and the accuracy suites in `packages/astro_core/test/accuracy/`." ZOD-TST-017 Notes: T-CRS-1 and T-CRS-3 are the two files above, run by `Core`; T-CRS-1 on the shipped ephemeris runs only on a device.
- [ ] **Step 4:** Commit `docs(ZOD-TST-008): record verification`, push, open the pull request into `main`, record its link (`docs(ZOD-TST-008): record PR link`) and push.

## Plan review

**Round 1 (head `d23141d`): approve after corrections.** No Critical finding, nothing needing a user decision.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | The leap-second path at 0° (`_leap`) was untested | Applied: two tests, mutant M15 |
| I2 | Important | The suites did not follow the `show` import rule | Applied |
| I3 | Important | The turn-on-0 cases judged with a production angle helper | Applied: local check |
| I4 | Important | The full test run was dropped | Applied: `melos run test` in Task 3 |
| M1 | Minor | No turn just past 0° between samples | Applied: two tests, mutant M16 |
| M2 | Minor | The specification's input 359.9 not constructed | Applied |
| M3 | Minor | `PATH` order implicit | Applied |
| M4 | Minor | An out-of-scope item named no owner | Applied |

Added by the orchestrator: the hand-written longitude wrap departs from the "Degree crossings" convention, so it is now a recorded decision with a documentation step.

**Round 2 (revision `d23141d..8828769`): approve.** No Critical or Important finding. Minor, all applied: R1 (Review Focus 1 wording), R2 (the wrap decision's scope and precedent, and the convention sentence), R3 (the list of what the suites add), R4 (mutants M17 to M19), R5 (reruns after later fixes), R6 (a test name). Open items: none.
