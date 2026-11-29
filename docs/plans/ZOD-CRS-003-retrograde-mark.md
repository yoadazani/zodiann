# ZOD-CRS-003 Retrograde Mark on Crossing Results Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn the events of a successful crossing search into `Crossing` records that carry the retrograde mark.

**Architecture:** One pure function in `astro_core`, `crossingsFrom`, maps each `CrossingEvent` of a `CrossingSearchSuccess` to one `Crossing`. The solver, the event types and the fields of `Crossing` do not change.

**Tech Stack:** Dart 3.14.0 (Flutter 3.50.0 pinned), `package:test`; no new dependency.

**Spec:** [`docs/superpowers/specs/2026-11-29-zod-crs-003-retrograde-mark-design.md`](../superpowers/specs/2026-11-29-zod-crs-003-retrograde-mark-design.md), called "design §N" below. It is the authority for behaviour; read it with this plan.

**Task file:** [`ZOD-CRS-003`](../development/computation-engine/ZOD-CRS-003-implement-the-retrograde-mark-on-crossing-results.md). **Branch:** `task/ZOD-CRS-003-retrograde-mark` (from `main` @ `b69959e`).

## Global Constraints

- `astro_core` stays pure Dart (ARCH-2); synchronous, no mutable state (ARCH-1). No new dependency.
- No change to `findDegreeCrossings`, the event types, or the fields and validation of `Crossing`.
- `retrograde` is the **event's**. Never `segment.retrograde`, a speed, or a body-specific rule.
- `timeUtc` is the event's `instant` at full precision; nothing is rounded to the second.
- Every event gives exactly one row, touches and `DegreeJump`s included.
- Nothing derived is persisted (DATA-2): no JSON.
- Tests run on the host against synthetic ports. No device run, no Flutter tool command against a device.
- **Git:** explicit staging only; never stage `grep.exe.stackdump`. Every commit message ends with the attribution lines the session gives. Push and pull request only in Task 3; never merge.

## Review Focus

| # | Input a person could hit | Expected | Pinned in |
|---|---|---|---|
| 1 | A crossing at a turn where the speed's segment points the other way | The row has the direction of the longitude | Task 1 |
| 2 | A degree passed inside a leap second | One row, timed before the inserted second | Task 1 |
| 3 | Two date ranges sharing an instant exactly on a degree | Equal rows, so a duplicate can be removed | Task 1 |
| 4 | A range of a single instant on a degree, the body moving backward | One row, marked retrograde | Task 1 |
| 5 | A backward pass through 0° | Degree 0, marked retrograde | Task 1 |

## Commands

In Git Bash, `export PATH="$HOME/fvm/versions/3.50.0/bin:$PATH"` first (the binaries `fvm dart` runs; never the global Flutter).

- One test file: `cd packages/astro_core && dart test test/crossings/<file>`
- Package: `cd packages/astro_core && dart test`
- Gates, from the repository root: `dart run melos run lint` and `dart run melos run test`

## Files

| File | Change |
|---|---|
| `packages/astro_core/lib/src/crossings/crossings_from.dart` | Create: `crossingsFrom` |
| `packages/astro_core/lib/astro_core.dart` | Export it, between `crossing_event.dart` and `find_degree_crossings.dart` |
| `packages/astro_core/lib/src/crossing.dart` | Doc comments only |
| `packages/astro_core/test/crossings/crossings_from_test.dart` | Create: the mapping's rules |
| `packages/astro_core/test/crossings/crossings_dense_scan_test.dart` | Create: the small-step comparison |

Both test files use `function_port.dart` (`FunctionPort`, `day`) and `crossing_support.dart` (`splitDays`, `steppedPort`, `testTable`). The motions private to other test files are repeated locally; those files are not changed.

---

### Task 1: `crossingsFrom`

**Files:** `crossings_from.dart`, `astro_core.dart`, `crossing.dart`, `crossings_from_test.dart`.

**Interfaces:**
- Consumes: `CrossingSearchSuccess {Body body; List<CrossingEvent> events}`; `CrossingEvent {int degree; bool retrograde; MotionSegment segment; DateTime instant}`; `Crossing({required DateTime timeUtc, required Body body, required int degree, required bool retrograde})`.
- Produces: `List<Crossing> crossingsFrom(CrossingSearchSuccess result)`, unmodifiable, one row per event in event order.

- [ ] **Step 1: Write the failing tests**

Local helpers:

```dart
CrossingSearchSuccess _search(
  FunctionPort port,
  Body body,
  double from,
  double to, {
  Set<int>? degrees,
  LeapSecondTable? table,
}) {
  final result = findDegreeCrossings(
    port,
    splitDays(port, body, from, to),
    degrees: degrees,
    leapSeconds: table,
  );
  expect(result, isA<CrossingSearchSuccess>(), reason: '$result');
  return result as CrossingSearchSuccess;
}

/// A highest point on 40 degrees at day 1.1, the speed reaching zero [offset]
/// days later.
FunctionPort _peak({double offset = 0}) => FunctionPort(
  longitude: (t) => 40 - 0.1 * (t - 1.1) * (t - 1.1),
  speed: (t) => -0.2 * (t - 1.1 - offset),
);

/// The mirror image: a lowest point.
FunctionPort _trough({double offset = 0}) => FunctionPort(
  longitude: (t) => 40 + 0.1 * (t - 1.1) * (t - 1.1),
  speed: (t) => 0.2 * (t - 1.1 - offset),
);

/// Direct, retrograde, direct around 100 degrees, stations at days 3 and 7.
FunctionPort _loop() => FunctionPort(
  longitude: (t) => 100 + 0.1 * (pow(t - 5, 3) / 3 - 4 * (t - 5)).toDouble(),
  speed: (t) => 0.1 * (pow(t - 5, 2).toDouble() - 4),
);

FunctionPort _linear(double start, double speed) =>
    FunctionPort(longitude: (t) => start + speed * t, speed: (_) => speed);

/// The Moon-like speed, in degrees per day, and one second in days.
const _v = 13.0;
const _s = 1 / 86400;

/// A leap second at day 3 (and the 1972-like step at day 1), with the longitude
/// [before] just before day 3.
FunctionPort _leap(double before, double speed) {
  final start = before - speed * (3 - 0.046 * _s);
  return steppedPort((d) => start + speed * d, (_) => speed, [
    (1, -0.046),
    (3, 1),
  ]);
}

final _leapTable = testTable([(1, 10), (3, 11)]);
```

Tests, in `group('crossingsFrom', ...)`:

1. `'copies each event in order, at full precision'` — a hand-built success:

```dart
final first = DateTime.utc(2026, 3, 1, 4, 5, 6, 700, 8);
final second = DateTime.utc(2026, 3, 2, 9, 10, 11, 120, 13);
LongitudeSample at(DateTime utc, double longitude, {double speed = 1}) =>
    LongitudeSample(timeUtc: utc, longitude: longitude, speed: speed);
final segment = MotionSegment(retrograde: false, samples: [at(first, 359)]);
// Deliberately inconsistent: the jump's segment and sample speeds say
// retrograde, the event says forward. The row follows the event.
final before = at(second, 359.9999, speed: -1);
final back = MotionSegment(retrograde: true, samples: [before]);
final rows = crossingsFrom(
  CrossingSearchSuccess(
    body: Body.venus,
    events: [
      DegreeCrossing(
        degree: 359,
        retrograde: true,
        segment: segment,
        timeUtc: first,
        longitude: 359,
        touch: false,
      ),
      DegreeJump(
        degree: 0,
        retrograde: false,
        segment: back,
        before: before,
        after: at(
          second.add(const Duration(microseconds: 1)),
          0.0001,
          speed: -1,
        ),
      ),
    ],
  ),
);
expect(rows, [
  Crossing(timeUtc: first, body: Body.venus, degree: 359, retrograde: true),
  Crossing(timeUtc: second, body: Body.venus, degree: 0, retrograde: false),
]);
```

2. `'the list cannot be changed'` — for the success of `_search(_linear(10.25, 1), Body.sun, 0, 2)` and for `CrossingSearchSuccess(body: Body.sun, events: const [])`: the second gives `isEmpty`; on both, `expect(rows.clear, throwsUnsupportedError)`.

3. `'a degree passed three times is three rows, each marked'` — `_search(_loop(), Body.mercury, 0, 10, degrees: {100})`: degrees `[100, 100, 100]`, `retrograde` `[false, true, false]`, each `timeUtc` within 1 second of `day(5 - sqrt(12))`, `day(5)`, `day(5 + sqrt(12))`.

4. `"the mark is the event's, not the segment's"` — for `(_peak(offset: 0.003), true)` and `(_trough(offset: 0.003), false)`, with `_search(port, Body.mercury, 0, 2, degrees: {40})`: precondition `expect(success.events.single.segment.retrograde, !expected)`; then `crossingsFrom(success).single.retrograde == expected`.

5. `'a touch is one row marked with the direction after the turn'` — for `(_peak(), true)` and `(_trough(), false)`, same search: precondition `(success.events.single as DegreeCrossing).touch` is true; one row, degree 40, that mark, `timeUtc` within 1 second of `day(1.1)`.

6. `'a leap-second jump is one row at the last instant before it'` — for `(_leap(76 - _v * 0.5 * _s, _v), false)` and `(_leap(76 + _v * 0.5 * _s, -_v), true)`, with `_search(port, Body.moon, 2, 4, degrees: {76}, table: _leapTable)`: precondition `success.events.single` is a `DegreeJump`; rows equal `[Crossing(timeUtc: day(3).subtract(const Duration(microseconds: 1)), body: Body.moon, degree: 76, retrograde: expected)]`.

7. `'backward through 0 is degree 0, retrograde'` — `_search(_linear(0.3, -1), Body.sun, 0, 1)`: one row, degree 0, retrograde true.

8. `'ranges sharing an instant on a degree give equal rows'` — port `_linear(41, -1)`, `degrees: {40}`, for the ranges `(0.0, 1.0)`, `(1.0, 2.0)` and `(1.0, 1.0)` of `Body.sun`: each gives exactly `[Crossing(timeUtc: day(1), body: Body.sun, degree: 40, retrograde: true)]`.

9. `'every crossing of the mean node is retrograde'` — port:

```dart
final port = FunctionPort(
  longitude: (d) => meanAscendingNodeAt(day(d)).longitude,
  speed: (_) => meanNodeSpeedDegreesPerDay,
);
```

`_search(port, Body.node, 0, 100)`: degrees `[125, 124, 123, 122, 121, 120]`; every `retrograde` equals `Body.node.hasConstantMeanRetrograde`.

- [ ] **Step 2: Run them to verify they fail**

Run: `cd packages/astro_core && dart test test/crossings/crossings_from_test.dart`
Expected: FAIL, the file does not compile because `crossingsFrom` is not defined.

- [ ] **Step 3: Implement `List<Crossing> crossingsFrom(CrossingSearchSuccess result)`** in `crossings_from.dart`, with a library comment naming ZOD-CRS-003 and the design, and a doc comment stating: one row per event in order, unmodifiable; the mark is the event's; a touch and a jump are ordinary rows; only a success is accepted. Export it from `astro_core.dart`.

In `crossing.dart`, change comments only. Add to the class comment:

```dart
/// `crossingsFrom` builds these from a search. Two kinds of its rows differ
/// from that plain meaning: a touch carries the direction after the turn, and a
/// degree passed inside a leap second is timed at the last instant before it,
/// where the longitude is not within 0.01 arcseconds of the degree.
```

Replace the comment on `retrograde` with:

```dart
/// Whether the longitude was decreasing at the crossing; for a turning point
/// exactly on the degree, after it. Where the ephemeris cannot be asked past
/// that point (the end of its coverage or of the supported range), the
/// arriving direction.
```

- [ ] **Step 4: Run to verify they pass**

Run: `cd packages/astro_core && dart test test/crossings/crossings_from_test.dart`, then `dart test`
Expected: PASS, no failure in the package.

- [ ] **Step 5: Mutation proofs.** First `git add :/packages/astro_core/lib/src/crossings/crossings_from.dart`. Apply each mutation alone, run the file, see the named test fail, restore. Afterwards `git diff --exit-code -- :/packages/astro_core/lib/src/crossings/crossings_from.dart` prints nothing and the test file passes.

| Mutation | Must fail |
|---|---|
| `retrograde: event.segment.retrograde` | 4 |
| Only `DegreeCrossing` events mapped | 1, 6 |
| A jump timed at `after.timeUtc` | 1, 6 |
| `timeUtc` truncated to the second | 1 |
| A growable list returned | 2 |
| Rows in reverse order | 1, 3 |
| Touches left out | 5 |
| A jump's mark read from `segment.retrograde` or from a sample speed (before or after) | 1 |
| `body: Body.sun` instead of the result's body (with the import of `../ephemeris/body.dart` it needs; a file that fails to load does not count) | 1 |
| `degree: (event.degree + 1) % 360` | 1 |

- [ ] **Step 6: Commit** the four files: `feat(ZOD-CRS-003): build Crossing records with the retrograde mark`, with the mutation results in the body.

---

### Task 2: Small-step comparison

**Files:** `crossings_dense_scan_test.dart`.

**Interfaces:**
- Consumes: `crossingsFrom` (Task 1).
- Produces: nothing for later tasks.

- [ ] **Step 1: Write the test.** The file comment says it compares against an oracle that uses only the analytic motion, and that it is **not** the specification's T-CRS-2 run against real output (ZOD-TST-007).

The motion is a retrograde loop across 0° with no scanned instant on a whole degree:

```dart
double _longitude(double d) =>
    0.35 + 0.1 * (pow(d - 5, 3) / 3 - 4 * (d - 5)).toDouble();
double _speed(double d) => 0.1 * (pow(d - 5, 2).toDouble() - 4);

/// One minute, in days.
const _step = 1 / 1440;

typedef _Passed = ({int degree, DateTime by, bool retrograde});

/// Every whole degree between neighbouring instants of the scan, in time order,
/// with the later instant.
List<_Passed> _scan(double from, double to) {
  final found = <_Passed>[];
  var previous = _longitude(from);
  final count = ((to - from) / _step).round();
  for (var i = 1; i <= count; i++) {
    final d = from + i * _step;
    final next = _longitude(d);
    expect(next, isNot(next.roundToDouble()), reason: 'precondition, day $d');
    final down = next < previous;
    final low = down ? next : previous;
    final high = down ? previous : next;
    final degrees = [for (var k = low.floor() + 1; k <= high.floor(); k++) k];
    for (final k in down ? degrees.reversed : degrees) {
      found.add((degree: k % 360, by: day(d), retrograde: down));
    }
    previous = next;
  }
  return found;
}
```

Test `'the rows match a one-minute scan across a retrograde loop'`: `expected = _scan(0, 10)`; preconditions `degrees == [359, 0, 0, 0, 1, 2]` and `retrograde == [false, false, true, false, false, false]`. Rows come from `splitDays(port, Body.mercury, 0, 10)`, `findDegreeCrossings`, `crossingsFrom`. Assert equal lengths, and for each index: equal `degree` and `retrograde`; `row.timeUtc` not after `expected.by` plus 1 second, and after `expected.by` minus 1 minute and 1 second.

- [ ] **Step 2: Run it**

Run: `cd packages/astro_core && dart test test/crossings/crossings_dense_scan_test.dart`
Expected: PASS (it verifies Task 1; Step 3 shows it can fail).

- [ ] **Step 3: Mutation proofs**, each alone on `crossings_from.dart`, then restored: `retrograde: false`; the first event skipped; `timeUtc` moved 2 minutes later. Each must fail the test. Afterwards `git diff --exit-code -- :/packages/astro_core/lib/src/crossings/crossings_from.dart` prints nothing and the Step 2 command passes.

- [ ] **Step 4: Commit** `test(ZOD-CRS-003): compare the crossing rows with a one-minute scan`, with the mutation results in the body.

---

### Task 3: Review, verification and records

- [ ] **Step 1: Gates.** From the root, `dart run melos run lint` (exit 0) and `dart run melos run test` (all pass). Record the counts and the code head.
- [ ] **Step 2: Review.** REQUIRED SUB-SKILL: `superpowers:requesting-code-review`, one fresh reviewer over `b69959e..HEAD`, implementation only. Fix important findings test-first, then repeat Step 1.
- [ ] **Step 3: Records** (REQUIRED SUB-SKILL: `superpowers:verification-before-completion`).

| File | Change |
|---|---|
| ZOD-CRS-003 task file | Status **In Progress**. Tick criterion 1; leave criterion 2 unticked. Notes: what was verified and at which head; criterion 1 is read with the event's direction; touches and jumps are ordinary rows (design §4); criterion 2 stays open until ZOD-TST-007, which then sets this task Done |
| `docs/development/TASKS.md` | ZOD-CRS-003: In Progress |
| ZOD-CRS-004 task file, Notes | Call `crossingsFrom` on each body's success, after handling failures; merge by time; remove the duplicate on an instant two ranges share. Rows do not say touch or jump. Start condition: ZOD-CRS-003 implemented, host tests passing and code review passed (met). Its criterion 4 is T-CRS-2, authored by ZOD-TST-007, which depends on ZOD-CRS-004: settle at ZOD-CRS-004 planning how the two close |
| ZOD-TST-007 task file, Notes | Its comparison closes ZOD-CRS-003 criterion 2: marks compared as well as counts and times; then tick it and set ZOD-CRS-003 Done in its task file, `TASKS.md` and PROGRESS. A touch is one row; near a turn and at a time step the oracle needs its own tolerance |
| ZOD-TST-008 task file, Notes | T-CRS-1 applies to `DegreeCrossing`, not to the row of a jump |
| ZOD-WHL-021 and ZOD-XLS-013 task files, Notes | A touch and a jump are ordinary rows; round to the second for display only; rounding a jump's moment to the nearest second shows the instant after the leap second; the node's rows are all retrograde, and the table and export show them as mean ℞ (spec "Retrograde") |
| `docs/PROGRESS.md` | Project Status (overall status and last update), Current Task, Next Recommended Task, Blockers (criterion 2), Architecture Conventions under "Degree crossings" (build rows with `crossingsFrom`), Technical Decisions (touch and jump rows; criterion 2), Verification, Git State |

Acceptance criteria and requirement text are not edited.

- [ ] **Step 4: Commit, push, pull request** (workflow Section 8): `docs(ZOD-CRS-003): record verification and hand-offs`; before each push, search `git log -p origin/main..HEAD` for device identifiers and other personal data and stop if any is found; `git push -u origin task/ZOD-CRS-003-retrograde-mark`; `gh pr create` into `main`, saying the task stays In Progress until ZOD-TST-007; then `docs(ZOD-CRS-003): record PR link` and push. No merge.

## Acceptance criteria

| Criterion | Evidence |
|---|---|
| 1. A crossing in a backward-moving segment is marked retrograde, a forward one is not (read with the event's direction, task file Notes) | Task 1 tests 3 to 7 and 9 |
| 2. Covered by T-CRS-2 | **Stays open** until ZOD-TST-007. Task 2 is synthetic evidence only |

## Execution

Native, sequential, in the current session: the two code tasks depend on one another and are too small to run separately.

## Open items

None.

## Plan review

### Round 1 (`c150e6e`)

**Verdict:** approve after corrections. The reviewer ran the planned code and tests in a scratch copy: the tests passed and the listed mutations failed them.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | A jump's mark taken from its segment or a sample speed passed every test | Applied: test 1 makes them disagree with the event; mutation row added |
| M1 | Minor | The restore check ran on an untracked file and could show nothing | Applied |
| M2 | Minor | No mutation proof for `body` and `degree` | Applied |
| M3 | Minor | "Mean ℞" for the node not handed to the display tasks | Applied |
| M4 | Minor | No scan for personal data before pushing | Applied |
| M5 | Minor | The `retrograde` comment ignored the arriving-direction case at a coverage end | Applied |
| M6 | Minor | ZOD-CRS-004 criterion 4 and ZOD-TST-007 depend on each other | Applied: noted for ZOD-CRS-004 planning |

### Round 2 (`c150e6e..5991ea2`)

**Verdict:** approve; no Critical or Important finding. Every round 1 correction was confirmed, and the planned code, tests and mutations behaved as stated in a scratch copy.

| ID | Severity | Finding | Done |
|---|---|---|---|
| M7 | Minor | The restore checks used paths that fail silently from the package directory | Applied: repository-root paths |
| M8 | Minor | The `body` mutation did not load without an import | Applied |
| M9 | Minor | "This task" was ambiguous in the ZOD-CRS-004 note | Applied |

**Open items:** none.
