# ZOD-CRS-004 Degree-Crossing Query API Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One core entry point that returns the degree crossings of one body, or of all except the Moon, in a date range, with the product limits enforced.

**Architecture:** A synchronous, stateless function in `astro_core`, `queryCrossings`, checks the limits, then runs `splitIntoSegments`, `findDegreeCrossings` and `crossingsFrom` for each body over the whole range, merges the rows by time and applies the row cap. The splitter, the solver and `crossingsFrom` do not change.

**Tech Stack:** Dart 3.14.0 (Flutter 3.50.0 pinned), `package:test`, `integration_test` for the phone run; no new dependency.

**Spec:** [`docs/superpowers/specs/2026-11-29-zod-crs-004-crossing-query-design.md`](../superpowers/specs/2026-11-29-zod-crs-004-crossing-query-design.md), called "design §N" below. It is the authority for behaviour; read it with this plan.

**Task file:** [`ZOD-CRS-004`](../development/computation-engine/ZOD-CRS-004-implement-the-degree-crossing-query-api-range-body-filter-product.md). **Branch:** `task/ZOD-CRS-004-crossing-query-api` (from `main` @ `0b45861`, which holds the merged ZOD-CRS-003). Dependencies: ZOD-CRS-001 and 002 Done; ZOD-CRS-003 meets its start condition (its criterion 2 waits for ZOD-TST-007).

## Global Constraints

- `astro_core` stays pure Dart (ARCH-2): synchronous, no mutable state outside a call, request and result sendable between isolates (ARCH-1). No new dependency. No `dart:isolate` in `lib/`.
- No change to `splitIntoSegments`, `findDegreeCrossings`, `crossingsFrom`, `Crossing` or the event and result types.
- Limits: range span at most `Duration(days: 3660)` between the two instants; at most `2500` rows unless all rows are asked for; both instants inside `SupportedDateRange` (never restated).
- "All except the Moon" is every `Body` but `Body.moon`, the mean node included.
- The total is the number of crossings found, never changed by the cap.
- A rejection or failure carries no rows.
- Each body's range is split and searched whole, never in pieces.
- Nothing derived is persisted (DATA-2): no JSON.
- Host tests use synthetic ports. The only device run is Task 5 Step 3, under design §5 and that step's phone rules: physical device only, no emulator, no Flutter tool command against a device, the installed app never touched.
- Documents and commit messages write `-d <device id>`, never an id.
- **Git:** explicit staging only; never stage `grep.exe.stackdump`. Every commit message ends with the attribution lines the session gives. Push and pull request only in Task 5; never merge.

## Review Focus

| # | Input a person could hit | Expected | Pinned in |
|---|---|---|---|
| 1 | A From and To that are the same instant, a body exactly on an asked degree | One row, success | Task 2 |
| 2 | A range that holds no crossing of the asked degree | Success with no rows and total 0, not a failure | Task 2 |
| 3 | A range ending at the last supported instant with a body exactly on a degree there | The row is returned; the given port is not asked past 2100 | Task 2 |
| 4 | Several bodies crossing at the same instant | Rows in `Body` order, the same every run | Task 2 |
| 5 | A caller changing the returned list | It cannot be changed | Task 2 |
| 6 | The ephemeris failing for a later body | A failed result naming it, no rows | Task 3 |
| 7 | A span a microsecond or an hour over 3,660 days, as local dates across a clock change can be | `rangeTooLong` (adjusting the end is ZOD-WHL-020's) | Task 2 |
| 8 | More than 2,500 crossings | The first 2,500 by time with the true total | Task 2 |
| 9 | The heaviest query on a phone | Under 20 seconds | Task 4, run in Task 5 |

## Commands

In Git Bash, `export PATH="$HOME/fvm/versions/3.50.0/bin:$PATH"` first (the binaries `fvm dart` runs; never the global Flutter).

- One test file: `cd packages/astro_core && dart test test/crossings/<file>`
- Package: `cd packages/astro_core && dart test`
- Gates, from the repository root: `dart run melos run lint` and `dart run melos run test`
- Before each commit, from the root, `dart run melos run lint` exits 0.

## Files

All paths under `packages/astro_core/` unless they start with another root.

| File | Change |
|---|---|
| `lib/src/crossings/crossing_query.dart` | Create: the request, the limits and the result types |
| `lib/src/crossings/query_crossings.dart` | Create: `queryCrossings` |
| `lib/astro_core.dart` | Export both, in alphabetical order |
| `test/crossings/crossing_query_test.dart` | Create: the request types |
| `test/crossings/bodies_port.dart` | Create: a synthetic port with one motion per body that records its calls |
| `test/crossings/query_crossings_test.dart` | Create: rows, merge, filters, cap, limits, range ends |
| `test/crossings/query_crossings_failures_test.dart` | Create: failures and the isolate round trip |
| `apps/astro_mobile/integration_test/crossing_query_test.dart` | Create: the phone checks |

---

### Task 1: The request and result types

**Files:** `crossing_query.dart`, `astro_core.dart`, `crossing_query_test.dart`.

**Interfaces:**
- Consumes: `Body`, `ZodiacSign` (`index` 0 to 11), `Crossing`, `CrossingSearchFailure`.
- Produces:

```dart
sealed class CrossingBodies {
  const CrossingBodies();
  List<Body> get included; // in Body order, unmodifiable
}
final class SingleBody extends CrossingBodies {
  const SingleBody(this.body);
  final Body body;
}
final class AllExceptMoon extends CrossingBodies {
  const AllExceptMoon();
}

final class CrossingQuery {
  CrossingQuery({
    required this.bodies,
    required this.start,       // DateTime, UTC, included
    required this.end,         // DateTime, UTC, included
    this.sign,                 // ZodiacSign?
    this.degreeInSign,         // int?, 0..29
    this.allRows = false,
  });
  static const Duration maxSpan = Duration(days: 3660);
  static const int maxRows = 2500;
  Set<int>? get degrees;       // absolute degrees; null when both filters are absent
}

sealed class CrossingQueryResult { const CrossingQueryResult(); }
final class CrossingQuerySuccess extends CrossingQueryResult {
  CrossingQuerySuccess({required List<Crossing> rows, required this.total});
  final List<Crossing> rows;   // an unmodifiable copy
  final int total;
}
enum CrossingQueryRejectionReason { endBeforeStart, outsideSupportedRange, rangeTooLong }
final class CrossingQueryRejected extends CrossingQueryResult {
  const CrossingQueryRejected(this.reason);
  final CrossingQueryRejectionReason reason;
}
final class CrossingQueryFailed extends CrossingQueryResult {
  const CrossingQueryFailed({required this.body, required this.failure});
  final Body body;
  final CrossingSearchFailure failure;
}
```

`CrossingQuery` accepts `end` before `start` and any span: those are rejected by `queryCrossings`, not thrown. `CrossingQueryRejected` and `CrossingQueryFailed` have a `toString` naming their fields.

- [ ] **Step 1: Write the failing tests** in `crossing_query_test.dart`, with `final from = DateTime.utc(2026); final to = DateTime.utc(2027);` and a helper `CrossingQuery query({ZodiacSign? sign, int? degreeInSign})` for `AllExceptMoon` over them.

| Test | Assertions |
|---|---|
| `'all except the Moon is every other body, the node included, in order'` | `const AllExceptMoon().included` equals `[Body.sun, Body.mercury, Body.venus, Body.mars, Body.jupiter, Body.saturn, Body.uranus, Body.neptune, Body.pluto, Body.node]` |
| `'one body is that body, the Moon included'` | for every `Body b`: `SingleBody(b).included == [b]` |
| `'the included bodies cannot be changed'` | `included.clear` throws `UnsupportedError`, for both choices |
| `'the limits are the product limits'` | `maxSpan == const Duration(days: 3660)`, `maxRows == 2500` |
| `'the cap applies unless all rows are asked for'` | `query().allRows` is false |
| `'no filter asks for every degree'` | `query().degrees` is null |
| `'a sign is its thirty degrees'` | `query(sign: ZodiacSign.leo).degrees` equals `{for (var d = 120; d < 150; d++) d}` |
| `'a degree in sign is that degree of all twelve'` | `query(degreeInSign: 15).degrees` equals `{15, 45, 75, 105, 135, 165, 195, 225, 255, 285, 315, 345}` |
| `'a sign and a degree are one degree'` | aries 0 → `{0}`; taurus 0 → `{30}`; pisces 29 → `{359}` |
| `'a degree in sign outside 0 to 29 throws'` | -1 and 30 throw `ArgumentError`; 0 and 29 do not |
| `'a local instant throws'` | a local `start`, and separately a local `end`, throw `ArgumentError` |
| `'a reversed or long range is not a programming error'` | `start: to, end: from`, and a 20,000-day span, construct without throwing |
| `'success keeps an unchangeable copy of the rows'` | build from a growable list, add to the original afterwards: `rows` unchanged; `rows.clear` throws `UnsupportedError` |

- [ ] **Step 2: Run to verify they fail**

Run: `cd packages/astro_core && dart test test/crossings/crossing_query_test.dart`
Expected: FAIL, does not compile (`CrossingQuery` not defined).

- [ ] **Step 3: Implement** the declarations above in `crossing_query.dart`, with a library comment naming ZOD-CRS-004 and the design, doc comments stating WH-16, WH-17, WH-20, that nothing here is persisted, and that the span is elapsed time between the instants. Export from `astro_core.dart`.

- [ ] **Step 4: Run** the same command. Expected: PASS.

- [ ] **Step 5: Commit** the three files: `feat(ZOD-CRS-004): define the crossing query request and results`.

---

### Task 2: `queryCrossings`: limits, bodies, merge and cap

**Files:** `query_crossings.dart`, `astro_core.dart`, `bodies_port.dart`, `query_crossings_test.dart`.

**Interfaces:**
- Consumes: Task 1's types; `splitIntoSegments(port, body, UtcRange)`, `findDegreeCrossings(port, split, degrees:, leapSeconds:)`, `crossingsFrom(success)`, `SupportedRangeEphemeris(port)`, `SupportedDateRange.range/start/end`.
- Produces: `CrossingQueryResult queryCrossings(EphemerisPort port, CrossingQuery query, {LeapSecondTable? leapSeconds})`; test support `BodiesPort`.

- [ ] **Step 1: Test support** in `bodies_port.dart`, over `function_port.dart`'s `FunctionPort`:

```dart
/// A port with one synthetic motion per body that records what it is asked.
/// A body without a motion is a test error: [position] throws [StateError].
final class BodiesPort implements EphemerisPort {
  BodiesPort(this.motions, {UtcRange? covered});
  final Map<Body, FunctionPort> motions;
  final asked = <(Body, DateTime)>[];
  // coveredRange: `covered`, else 1800 to 2400.
  // position: records, then takes
  //   motions[body] ?? (throw StateError('no motion for ${body.name}'))
  //   and answers its position(body, utc).
  // meanAscendingNode: throws UnsupportedError.
}

/// Motion at [speed] degrees a day from [start] degrees at day 0.
FunctionPort linear(double start, double speed, {bool Function(DateTime utc)? failWhen});

/// Ten distinct motions, one for each body except the Moon: body number `i` of
/// `AllExceptMoon().included` starts at `10.25 + 3 * i` degrees and moves
/// `0.3 + 0.07 * i` degrees a day; the node moves `-0.05`.
BodiesPort tenBodies();
```

- [ ] **Step 2: Write the failing tests** in `query_crossings_test.dart`. Local helpers: `CrossingQuery between(CrossingBodies bodies, double from, double to, {...})` using `day`; `CrossingQuerySuccess succeed(port, query)` expecting success; and the oracle, which calls only the existing functions. `expectedRows` always gets a fresh port (such as a second `tenBodies()`), never the one whose `asked` is asserted:

```dart
/// Every body's rows from the existing functions, merged by time then body.
List<Crossing> expectedRows(EphemerisPort port, CrossingQuery query) {
  final rows = [
    for (final body in query.bodies.included)
      ...crossingsFrom(
        findDegreeCrossings(
              port,
              splitDays(port, body, daysOf(query.start), daysOf(query.end)),
              degrees: query.degrees,
            )
            as CrossingSearchSuccess,
      ),
  ];
  return rows..sort((a, b) {
    final byTime = a.timeUtc.compareTo(b.timeUtc);
    return byTime != 0 ? byTime : a.body.index.compareTo(b.body.index);
  });
}
```

`group('rows')`:

| Test | Setup | Assertions |
|---|---|---|
| `'one body gives its own rows'` | `tenBodies()`, `SingleBody(Body.mars)`, days 0 to 100 | rows equal `expectedRows`; not empty; every body is mars; `total == rows.length`; every `asked` body is mars |
| `'all except the Moon merges every body by time'` | `tenBodies()` (no Moon motion), days 0 to 100 | rows equal `expectedRows`; total equal; precondition: the first ten rows are not grouped by body; `asked` bodies, as a set, equal `AllExceptMoon().included.toSet()`; none is the Moon |
| `'the Moon is computed when it is the one body'` | `BodiesPort({Body.moon: linear(0.5, 13)})`, days 0 to 3 | 39 rows, all Moon |
| `'bodies at one instant are in Body order'` | sun, venus and mars all `linear(10.25, 1)`, the other seven of `AllExceptMoon` `linear(200.5, 0.001)`; days 0 to 40, `sign: ZodiacSign.aries` | rows come in groups of three equal `timeUtc`, bodies `[sun, venus, mars]` in each; 19 groups (degrees 11 to 29) |
| `'a filter asks the solver for those degrees only'` | `SingleBody(Body.sun)`, `linear(0.5, 1)`, days 0 to 360; for `(sign: leo)`, `(degreeInSign: 15)`, `(leo, 15)`, none | degrees of the rows are, in order, `120..149`; `[15, 45, …, 345]`; `[135]`; `[1..359, 0]` |
| `'a range with no crossing is an empty success'` | `SingleBody(Body.sun)`, `linear(10.25, 0.001)`, days 0 to 1 | rows empty, total 0 |
| `'a single instant on a degree is one row'` | `SingleBody(Body.sun)`, `linear(40, 1)`, `start == end == day(0)` | one row, degree 40, `timeUtc == day(0)`, total 1 |
| `'the rows cannot be changed'` | `BodiesPort({Body.sun: linear(0.5, 1)})`, `SingleBody(Body.sun)`: days 0 to 100 (100 rows), and days 0 to 2600 (2,600 found, 2,500 returned) | `rows.clear` throws `UnsupportedError`, also when capped |
| `'the leap-second table reaches the solver'` | `steppedPort` motion and `testTable` of `crossing_failures_test.dart`'s `'a jump with no known cause'` case, wrapped as the Moon of a `BodiesPort`, `SingleBody(Body.moon)`, `degreeInSign` 16 with `sign: gemini` (degree 76), days 2 to 4 | with `leapSeconds: testTable([(1, 10)])` the result is `CrossingQueryFailed` holding `CrossingUnexplainedJump`; with `leapSeconds: testTable([(1, 10), (2.5, 11)])` it is a success with one row of degree 76 |

`group('row cap')`, port `BodiesPort({Body.moon: linear(0.5, 10)})`, `SingleBody(Body.moon)`, days `0` to `n / 10` (exactly `n` crossings):

| Test | Assertions |
|---|---|
| `'2499 and 2500 crossings are all returned'` | rows `n`, total `n` |
| `'past 2500 the first rows by time are returned with the true total'` | `n` 2501 and 2600: rows 2500, total `n`, rows equal `expectedRows(...).take(2500)` |
| `'all rows returns everything'` | `n` 2600, `allRows: true`: rows and total 2600, equal `expectedRows` |
| `'the cap applies to the merged rows'` | `tenBodies()`, days 0 to 700: precondition `expectedRows.length > 2500`; rows equal its first 2500, total its length |

`group('limits')`: each rejection asserts `CrossingQueryRejected` with the reason **and** `port.asked` empty. `const us = Duration(microseconds: 1)`. The request is `SingleBody(Body.sun)` on a `BodiesPort({Body.sun: linear(10.25, 0.001)})` with `covered` 1700 to 2500, so a bare port would answer outside the supported range.

| Test | Request | Expected |
|---|---|---|
| `'3660 days is allowed, a microsecond more is not'` | from `DateTime.utc(2000)`, `to = from + maxSpan`, then `+ us` | success; `rangeTooLong` |
| `'the end before the start is rejected'` | `end = start - us` | `endBeforeStart` |
| `'the supported range ends are included'` | `start == SupportedDateRange.start`, one day long; and one day ending at `SupportedDateRange.end` | both success |
| `'a microsecond outside either end is rejected'` | two requests: `start = SupportedDateRange.start - us`, the end one day inside; `end = SupportedDateRange.end + us`, the start one day inside | `outsideSupportedRange` |
| `'ten years from the end of 2090 passes 2100'` | `start = DateTime.utc(2090, 12, 31)`, `end = start + maxSpan` | `outsideSupportedRange` (precondition: `end` is after `SupportedDateRange.end`) |
| `'one reason, in order'` | reversed and before 1900; before 1900 and longer than 3660 days; reversed with a 4000-day gap | `endBeforeStart`; `outsideSupportedRange`; `endBeforeStart` |

`group('range ends')`, a bare `BodiesPort` (covered 1700 to 2500) with the Sun on a motion that is exactly 40 degrees at one end of the test's range:

| Test | Setup | Assertions |
|---|---|---|
| `'the port is never asked past the last supported instant'` | `FunctionPort(longitude: (d) => 40 + 0.5 * (d - daysOf(SupportedDateRange.end)), speed: (_) => 0.5)`, one day ending there | precondition: the motion's longitude at `SupportedDateRange.end` is exactly 40; one row, degree 40, at the end; no `asked` instant is after `SupportedDateRange.end` |
| `'the port is never asked before the first supported instant'` | `FunctionPort(longitude: (d) => 40 + 0.5 * (d - daysOf(SupportedDateRange.start)), speed: (_) => 0.5)`, one day from there | precondition: the motion's longitude at `SupportedDateRange.start` is exactly 40; one row, degree 40, at the start; no `asked` instant is before `SupportedDateRange.start` |
| `'inside the supported range the solver still looks past the end'` | `FunctionPort(longitude: (d) => 40 + 0.5 * (d - 100), speed: (_) => 0.5)`, days 99 to 100 | one row, degree 40; some `asked` instant is after `day(100)` |

- [ ] **Step 3: Run to verify they fail**

Run: `cd packages/astro_core && dart test test/crossings/query_crossings_test.dart`
Expected: FAIL, does not compile (`queryCrossings` not defined).

- [ ] **Step 4: Implement `queryCrossings`** in `query_crossings.dart` and export it.

1. Reject, in this order: `query.end` before `query.start`; either instant not `SupportedDateRange.range.contains`; `end.difference(start) > CrossingQuery.maxSpan`.
2. `final guarded = SupportedRangeEphemeris(port);` and pass only `guarded` on.
3. For each body of `query.bodies.included`, in order: split; a `SegmentSplitFailure` returns `CrossingQueryFailed(body:, failure: CrossingEphemerisFailure(split.failure))`. Search with `query.degrees` and `leapSeconds`; any `CrossingSearchFailure` returns `CrossingQueryFailed` with it unchanged. Else add `crossingsFrom`.
4. Sort by `timeUtc`, then `body.index` (`List.sort` is not stable). `total` is the length; rows are all of them if `query.allRows`, else the first `CrossingQuery.maxRows`.

The doc comment states: the limits and the order of the reasons; "all or nothing" for failures; that the given port is wrapped so it is never asked outside the supported range, while the solver looks up to about a day past the range ends inside it; that it keeps no state and can run in a background isolate, where the port must be built.

- [ ] **Step 5: Run** the file, then `dart test` in the package, then from the root `dart test test/architecture`. Expected: all pass. The port-binding guard must accept the wrap without any allowlist change.

- [ ] **Step 6: Mutation proofs.** First `git add` `query_crossings.dart` and `crossing_query.dart`. Apply each alone, run `query_crossings_test.dart` and `crossing_query_test.dart`, see the named test fail, restore; afterwards `git diff --exit-code` on both prints nothing and the files pass.

| Mutation | Must fail |
|---|---|
| `AllExceptMoon` includes the Moon | all-except-Moon merge |
| `AllExceptMoon` leaves out the node | the included list |
| `maxSpan` compared with `>=` | 3660 days is allowed |
| The span check removed | 3660 days is allowed |
| The supported-range check removed | a microsecond outside; ten years from 2090 |
| The span check moved before the supported-range check | one reason, in order |
| `port` passed on instead of `guarded` | never asked past; never asked before |
| Rows not sorted | all-except-Moon merge |
| Ties broken by reversed `Body` order | bodies at one instant |
| The cap taken before sorting | the cap applies to the merged rows |
| `total` set to the returned length | past 2500 |
| `allRows` ignored | all rows returns everything |
| `degrees` not passed to the solver | a filter asks the solver |
| `leapSeconds` not passed to the solver | the leap-second table |
| Sign offset `sign.index * 30` replaced by `sign.index` | a sign is its thirty degrees |
| The end-before-start check removed | the end before the start is rejected |
| `maxRows` set to 2499 | 2499 and 2500 crossings |
| The success rows not copied (the given list kept) | success keeps an unchangeable copy |
| The UTC check removed | a local instant throws |
| The degree-in-sign check removed | a degree in sign outside 0 to 29 throws |

- [ ] **Step 7: Commit** the Task 2 files: `feat(ZOD-CRS-004): query degree crossings with the product limits`, with the mutation results in the body.

---

### Task 3: Failures and isolate use

**Files:** `query_crossings_failures_test.dart`.

**Interfaces:**
- Consumes: Tasks 1 and 2; `BodiesPort`, `linear`.
- Produces: nothing for later tasks.

- [ ] **Step 1: Tests.** In every failure test the request is `AllExceptMoon`, so the failing body is a later one; the other bodies are `linear(10.25, 0.5)`.

| Test | Venus motion, range | Assertions |
|---|---|---|
| `'a split failure names the body and ends the query'` | `linear(10.25, 1, failWhen: (_) => true)`, days 0 to 2 | `CrossingQueryFailed`, body venus, failure `CrossingEphemerisFailure` whose `OutOfCoveredRange.requested` is `day(0)`; `asked` holds sun, mercury and venus only |
| `'a failure while solving is the same kind'` | `linear(10.25, 1, failWhen:)` failing off the 12-hour grid from `epoch`, days 0 to 2 | body venus, `CrossingEphemerisFailure`, requested `day(0.75)` |
| `'an unshown reversal is passed on'` | the `ripple` motion of `find_degree_crossings_test.dart` (straight lines `(0, 39.9)`, `(0.5, 40.0000001)`, `(1, 39.9999999)`, `(1.5, 40.1)`, `(2, 40.2)`, speed 0.2), days 0 to 2 | body venus, failure is `CrossingUnshownReversal` with degree 40 |
| `'an unexplained jump is passed on'` | Mars (not Venus) has the jump motion of `crossing_failures_test.dart`; `leapSeconds: testTable([(1, 10)])`, days 2 to 4, `sign: gemini`, `degreeInSign: 16` | body mars, `CrossingUnexplainedJump` with degree 76 |
| `'the first failing body in order wins'` | venus and mars both failing everywhere, days 0 to 2 | body venus |

`group('isolate')`. The port is built inside the isolate, by a top-level helper so the closure captures only the request:

```dart
Future<CrossingQueryResult> _away(CrossingQuery query) =>
    Isolate.run(() => queryCrossings(_port(), query));
```

where `_port()` is a top-level function returning `tenBodies()` plus `Body.moon: linear(0.5, 13)`, with Venus failing everywhere after `day(100)`.

| Test | Request | Assertions |
|---|---|---|
| `'a success crosses isolates'` | `AllExceptMoon` days 0 to 50; `SingleBody(Body.moon)` days 0 to 3 | rows and total equal the direct call's; rows not empty |
| `'a rejection crosses isolates'` | end before start | `CrossingQueryRejected` with `endBeforeStart` |
| `'a failure crosses isolates'` | `AllExceptMoon` days 99 to 102 | body venus, `CrossingEphemerisFailure` with `OutOfCoveredRange` |

- [ ] **Step 2: Run** `cd packages/astro_core && dart test test/crossings/query_crossings_failures_test.dart`. Expected: PASS (they verify Task 2; Step 3 shows they can fail).

- [ ] **Step 3: Mutation proofs**, each alone on `query_crossings.dart`, then restored (`git diff --exit-code` prints nothing):

| Mutation | Must fail |
|---|---|
| A failed body is skipped and the others returned | every failure test |
| A split failure treated as no rows | a split failure |
| Failures collected and the last one returned | the first failing body |
| `body:` set to `query.bodies.included.first` | every failure test with `AllExceptMoon` |

- [ ] **Step 4: Commit** `test(ZOD-CRS-004): cover query failures and isolate use`, with the mutation results in the body.

---

### Task 4: Phone test, written and not yet run

**Files:** `apps/astro_mobile/integration_test/crossing_query_test.dart`.

**Interfaces:**
- Consumes: `queryCrossings`; the setup of `crossing_solver_test.dart` (`SupportedRangeEphemeris(SwissEphemeris(source: NativeSwissCalculationSource(binding)))`, `installTestSwissData`).
- Produces: the timings recorded in Task 5.

- [ ] **Step 1: Write the test.** Header comment: ZOD-CRS-004; it runs only under the phone rules of `docs/superpowers/specs/2026-11-29-zod-crs-002-crossing-solver-design.md`, section 9; the 20-second limit is "2 seconds a year" over 3,660 days, held for "all" as a whole; it is not T-CRS-2 and not the mid-range measurement (ZOD-NFR-004).

Constants: `final from = DateTime.utc(2020); final to = from.add(CrossingQuery.maxSpan); const budget = Duration(seconds: 20);`. A helper times one `queryCrossings` call with a `Stopwatch`, requires `CrossingQuerySuccess` and prints `QUERY <label>: <total> crossings, <rows> rows, <ms> ms`, with `// ignore: avoid_print` above the `print` as in `crossing_solver_test.dart`. Each test has `timeout: const Timeout(Duration(minutes: 10))`.

| Test | Assertions |
|---|---|
| `'all except the Moon, ten years, every degree'` | `allRows: true`; elapsed < `budget`; no row is the Moon; the bodies present equal `AllExceptMoon().included.toSet()`; `total == rows.length`; `total > CrossingQuery.maxRows`; instants never decrease |
| `'the Moon, ten years, every degree, capped'` | capped query timed < `budget`; rows `2500`; `total > 2500`; then the same with `allRows: true`: equal `total`, its rows' length equals `total`, and its first 2500 equal the capped rows |
| `'ten years ending at the last supported instant'` | `end = SupportedDateRange.end`, `start = end - maxSpan`, `AllExceptMoon`, no filter: success, not empty, timed < `budget` |
| `'the default filter'` | `AllExceptMoon`, `degreeInSign: 0`, `from` to `from + 365 days`: success, rows not empty, timed < `budget`; every degree is a multiple of 30; `total == rows.length` |
| `'a range past the supported end is rejected'` | `start = DateTime.utc(2095)`, `end = start + maxSpan`: `outsideSupportedRange` |

- [ ] **Step 2:** `dart run melos run lint`. Expected: exit 0. **Do not run the test here.**

- [ ] **Step 3: Commit** `test(ZOD-CRS-004): add the crossing query device test`.

---

### Task 5: Review, verification and records

- [ ] **Step 1: Gates.** From the root, `dart run melos run lint` (exit 0) and `dart run melos run test` (all pass; earlier total 2,775 passed and 4 skipped, plus the new tests). Record the counts and the code head.
- [ ] **Step 2: Review.** REQUIRED SUB-SKILL: `superpowers:requesting-code-review`, one fresh reviewer over `0b45861..HEAD`, implementation only. Fix important findings test-first, then repeat Step 1.

- [ ] **Step 3: Phone run**, on the reviewed code head.

**Ask the owner first.** The test app `com.zodiann.app.devicetest` of an earlier run may still be installed, and a new run needs it gone (ZOD-CRS-002 design §9 rules 4 and 9). Ask the owner to remove it on the phone, or to approve removing that one package, and wait. Without that, or without a device, the run stays outstanding: record it, leave criterion 2 unticked, and go on to Step 4.

Then follow ZOD-CRS-002 design §9 rules 2 to 8:

1. From `apps/astro_mobile`, pinned Flutter: `flutter build apk --debug --target-platform android-arm64 -PzodiannDeviceTest=true -t integration_test/crossing_query_test.dart`.
2. `aapt2 dump packagename <apk>` prints `com.zodiann.app.devicetest`, else stop.
3. Record `com.zodiann.app`'s version, install and update times and signature (read-only).
4. Only if the owner approved the removal instead of doing it: `adb -s <device id> uninstall com.zodiann.app.devicetest`, this exact package, the one exception to rule 8. In both cases confirm it is absent for every user of the device, else stop.
5. `adb -s <device id> install -R -t <apk>`; `adb -s <device id> shell am start -n com.zodiann.app.devicetest/com.zodiann.app.MainActivity`; read the process log until the tests end. Do not clear the log.
6. The recorded facts of `com.zodiann.app` are unchanged. The test app stays installed.

Expected: all 5 tests pass. A timing at or over 20 seconds is a failed criterion: stop, report the printed timings, and do not raise the limit. Any other failing test: stop, report the output, leave criteria 1, 2 and 3 unticked, fix test-first, and repeat Steps 1 to 3. A later change under any `lib/` means this step is repeated before criterion 2 is ticked.

- [ ] **Step 4: Records** (REQUIRED SUB-SKILL: `superpowers:verification-before-completion`).

| File | Change |
|---|---|
| ZOD-CRS-004 task file | Status **In Progress**. Tick criteria 1 and 3, and 2 only if the phone run passed; leave 4 unticked. Notes: what was verified and at which head; criterion 2 measured here, the mid-range check being ZOD-NFR-004's (the criterion's ZOD-NFR-003 measures the Square); criterion 4 closes with ZOD-TST-007, which then sets this task Done. The shared-instant duplicate notes from ZOD-CRS-002 and 003 do not arise inside one query, which never cuts its range; the duty passes to callers that join queries (ZOD-NFR-001, ZOD-TST-007) |
| `docs/development/TASKS.md` | ZOD-CRS-004: In Progress |
| ZOD-TST-007 task file, Notes | Compare against `queryCrossings` with `allRows: true`; it closes ZOD-CRS-004 criterion 4 as well as ZOD-CRS-003 criterion 2; set both Done. Start condition: ZOD-CRS-004 host tests and code review passed. `queryCrossings` rejects a span over 3,660 days, so a longer tested range is several queries: start each at the previous one's end instant and remove each row repeated on that shared instant, matched on body, degree and instant. Leave no gap between queries (such as a start one microsecond later): a degree passed in it would be reported by neither |
| ZOD-NFR-001 task file, Notes | Call `queryCrossings` inside the isolate and build the port there; `Isolate.run` takes the request and returns the result; progress and Stop are its own; if it cuts the range it must remove shared-instant duplicates and show the rows match; `Isolate.run` returns no isolate handle, so stopping a running computation (criterion 2) needs another mechanism; an optional per-body progress callback can be added to the query without breaking callers |
| ZOD-NFR-004 task file, Notes | The timings of the phone run, labelled with device, debug build and range; if the run is outstanding, say that no timing exists yet |
| ZOD-WHL-020 task file, Notes | Read `CrossingQuery.maxSpan`; the span is elapsed time, so local dates 3,660 calendar days apart can be an hour over across a clock change: adjust the end instant; handle each `CrossingQueryRejectionReason`, `outsideSupportedRange` using the `rangeOutsideSupported` message (FND-011 record, section 10); the default "today to one year ahead" is clamped near 2100 (FND-011 record, section 11) |
| ZOD-WHL-021 task file, Notes | Show `total`, not the row count; never show `CrossingQueryRejected` or `CrossingQueryFailed` as an empty table; a failure holding `OutsideSupportedRange` or `OutOfCoveredRange` uses the FND-011 messages; under filters that always set a degree the cap is not reached (estimate, about 1,600 rows at most) |
| ZOD-XLS-013 task file, Notes | Ask for `allRows: true` |
| `docs/PROGRESS.md` | Project Status, Current Task (and note that PRs #70 and #71 are merged), Next Recommended Task (ZOD-TST-007), Blockers (criterion 4; the phone run if outstanding), Architecture Conventions under "Degree crossings" (features call `queryCrossings`, not the three functions), Technical Decisions (design §4), Verification, Git State |

Acceptance criteria and requirement text are not edited.

- [ ] **Step 5: Commit, push, pull request** (workflow Section 8): `docs(ZOD-CRS-004): record verification and hand-offs`; before each push, search `git log -p origin/main..HEAD` for device identifiers and other personal data and stop if any is found; `git push -u origin task/ZOD-CRS-004-crossing-query-api`; `gh pr create` into `main`, saying the task stays In Progress until ZOD-TST-007; then `docs(ZOD-CRS-004): record PR link` and push. No merge.

## Acceptance criteria

| Criterion | Evidence |
|---|---|
| 1. "All" never computes the Moon | Task 2 (the recording port; no Moon motion exists); the phone run |
| 2. A 3,660-day query within the budget | Task 4's timed tests, under 20 s each, run on a physical device (Task 5 Step 3). Open if the run does not happen or fails |
| 3. The cap and the true total past the cap | Task 2 `row cap`; the phone run's Moon test |
| 4. T-CRS-2 end to end through this API | **Stays open** until ZOD-TST-007 |

## Risks

- A solver or splitter failure on real data would fail a whole "all" query; ZOD-CRS-002 found none with the primary source from 1900 to 2100 for every body but the Moon, and for the Moon over three sampled periods of up to 3,660 days.
- Timing was estimated at about 1.5 s ("all") and 2 s (Moon) on the same phone from ZOD-CRS-002's measurements; the test is the evidence, not the estimate.
- Not verified by this task: the astronomy-engine backup, iOS, a mid-range phone.

## Execution

Native, sequential, in the current session: each task consumes the one before, and the phone run needs the owner.

## Open items

None. The phone run asks the owner before the device is touched (Task 5 Step 3).

## Plan review

### Round 1 (`d85515d`)

**Verdict:** approve after corrections. The reviewer ran the planned algorithm and most test motions against the real splitter and solver in scratch scripts.

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | The three range-end tests expected one row; their motions give two | Applied: 0.5 degrees a day |
| I1 | Important | The TST-007 hand-off lacked the span limit and the shared-instant duplicate | Applied |
| M1 | Minor | Some tests did not name their bodies, requests or range | Applied |
| M2 | Minor | The device test's `print` fails lint; the default-filter test passed with no rows | Applied |
| M3 | Minor | `BodiesPort` promised a `StateError` it would not throw | Applied |
| M4 | Minor | The oracle could add calls to the recording port | Applied |
| M5 | Minor | Five rules had no mutation proof | Applied |
| M6 | Minor | Review Focus omitted likely failures | Applied |
| M7 | Minor | The risk overstated the Moon's coverage in ZOD-CRS-002 | Applied |
| M8 | Minor | No stop rule for other failing device tests | Applied |
| M9 | Minor | No lint before the earlier commits | Applied |
| M10 | Minor | Three hand-offs were incomplete | Applied |

### Round 2 (`d85515d..2a3f72e`)

**Verdict:** approve; no Critical or Important finding. Every round 1 correction was confirmed except as listed here.

| ID | Severity | Finding | Done |
|---|---|---|---|
| R2-M1 | Minor | Stale wording above the range-end tests | Applied |
| R2-M2 | Minor | One test still lacked its motion and range | Applied |
| R2-M3 | Minor | "The duplicate row" was ambiguous for several bodies | Applied |

**Open items:** none.
