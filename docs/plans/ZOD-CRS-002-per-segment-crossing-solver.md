# ZOD-CRS-002 Per-Segment Crossing Solver Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Find every moment a body's longitude reaches a whole degree in a split range, to 0.01″ and 1 second, or fail explicitly.

**Architecture:** Pure functions in `astro_core`. One time-ordered list of ephemeris points (splitter samples, leap-table instants, turning points) is walked with exact turn-counted comparisons; each pair that passes a degree is solved by a bracketed search. Results are a sealed list of crossings and jumps, or a sealed failure.

**Tech Stack:** Dart 3.14.0 (Flutter 3.50.0 pinned), `package:test`; no new dependency.

**Spec:** [`docs/superpowers/specs/2026-11-29-zod-crs-002-crossing-solver-design.md`](../superpowers/specs/2026-11-29-zod-crs-002-crossing-solver-design.md), called "design §N" below. It is the authority for behaviour; read it with this plan.

**Task file:** [`ZOD-CRS-002`](../development/computation-engine/ZOD-CRS-002-implement-the-per-segment-crossing-solver-bisection-brent-newton.md). **Branch:** `task/ZOD-CRS-002-per-segment-crossing-solver` (from `main` @ `1b306e4`).

## Global Constraints

- `astro_core` stays pure Dart (ARCH-2); synchronous, no mutable global state, the `EphemerisPort` passed in (ARCH-1). Only `position()` is called. No new dependency; no change to `splitIntoSegments` behaviour.
- A crossing needs port longitudes that reach the degree: one before and one past, or one exactly equal. **No margin.**
- "Before", "equal" and "past" are decided only by `TurnPosition` comparison: never by `l + 360k`, `signedDegreesBetween` or any other shifted difference.
- A converged crossing is within **0.01″** (`0.01 / 3600` degrees) **and** inside a bracket of at most **1 second**; the bracket floor is **1 µs**; the turning-point and range-end search trigger is **1″**; a time step may differ by at most **1.5 ×** one second's motion.
- Corrections use the port's speed. Core instants are never rounded to the second.
- Failures are all-or-nothing. No iteration cap, no weaker fallback result.
- Nothing derived is persisted (DATA-2): no JSON on the new types.
- Doc comments state behaviour and limits, as `motion_segment.dart` does. Prose has no approval history.
- **Device (owner decision, 2026-11-29):** the owner's physical Android device only. No emulator. Nothing uninstalls, overwrites or modifies the installed app or its data without the owner's explicit approval; `com.zodiann.app` is present, so no device command is run without it, and the check of design §9 is not bypassed. No command is given an `integration_test` path.
- **Git:** commit locally with explicit staging after each task; never stage `grep.exe.stackdump`; **no push, pull request or merge**. Every commit message ends with the two attribution lines the session gives.

## Review Focus

| # | Input a person could hit | Expected | Pinned in |
|---|---|---|---|
| 1 | Samples that ripple back and forth across a degree while the body moves one way | One crossing, no failure | Task 4 |
| 2 | The Moon passing 0° right beside a revolution cut | Degree 0 once per revolution, never 360 | Task 4 |
| 3 | A range of a single instant exactly on a degree | One crossing | Task 4 |
| 4 | A range holding only the two instants of a leap-second pair | The jump is reported | Task 5 |
| 5 | A degree filter that leaves out the degree beside a turn | No search, no extra port call | Task 6 |

## Commands

In Git Bash, `export PATH="$HOME/fvm/versions/3.50.0/bin:$PATH"` first (`fvm` is not callable from Git Bash; these are the binaries `fvm dart` runs; never the global Flutter).

- One test file: `cd packages/astro_core && dart test test/crossings/<file>`
- Package: `cd packages/astro_core && dart test`
- Gates, from the repository root: `dart run melos run lint` and `dart run melos run test`

## Files

| File | Responsibility |
|---|---|
| `packages/astro_core/lib/src/crossings/crossing_event.dart` | Events and results (design §7, §8) |
| `.../crossings/turn_position.dart` | Exact turn-counted positions (design §4) |
| `.../crossings/solve_bracket.dart` | The bracketed search (design §5) |
| `.../crossings/walk_points.dart` | Walked points and time-step pairs (design §4, §6) |
| `.../crossings/turn_search.dart` | Turning-point and range-end searches (design §4) |
| `.../crossings/find_degree_crossings.dart` | Entry point: the walk and the events |
| `.../crossings/motion_segment.dart` | Doc comment only |
| `packages/astro_core/lib/astro_core.dart` | Export `crossing_event.dart`, `find_degree_crossings.dart` |
| `packages/astro_core/test/crossings/crossing_support.dart` | Synthetic ports and assertions |
| `apps/astro_mobile/integration_test/crossing_solver_test.dart` | Device checks (written, not run) |

The other four `lib/src` files stay unexported; their tests import `package:astro_core/src/crossings/<file>.dart`.

---

### Task 1: Result types

**Files:** Create `crossing_event.dart`, `test/crossings/crossing_event_test.dart`; modify `motion_segment.dart`, `astro_core.dart`.

**Interfaces — Produces** (later tasks use these names exactly):

```dart
sealed class CrossingEvent {
  int get degree;              // 0..359, else ArgumentError
  bool get retrograde;         // the longitude is decreasing (design §4 table)
  MotionSegment get segment;   // owns(instant)
  DateTime get instant;        // ordering instant
}
final class DegreeCrossing extends CrossingEvent {
  // {degree, retrograde, segment, DateTime timeUtc, double longitude, bool touch}
  // instant == timeUtc; timeUtc must be UTC
}
final class DegreeJump extends CrossingEvent {
  // {degree, retrograde, segment, LongitudeSample before, LongitudeSample after}
  // instant == before.timeUtc; after must be later than before
}
sealed class CrossingSearchResult {}
final class CrossingSearchSuccess extends CrossingSearchResult {
  // {Body body, List<CrossingEvent> events}: unmodifiable copy;
  // ArgumentError unless instants strictly increase
}
sealed class CrossingSearchFailure extends CrossingSearchResult {}
final class CrossingEphemerisFailure extends CrossingSearchFailure {
  // (EphemerisFailure failure)
}
final class CrossingUnexplainedJump extends CrossingSearchFailure {
  // {Body body, int degree, LongitudeSample before, LongitudeSample after}
}
```

Each event and failure has a `toString` naming degree, instant(s) and direction.

- [ ] **Step 1: Failing tests** in `crossing_event_test.dart` (build a one-segment `MotionSegment` from two samples):
  - `'an event rejects a degree outside 0 to 359'`: -1 and 360 throw `ArgumentError`; 0 and 359 do not.
  - `'a crossing rejects a local instant, a jump an unordered pair'`.
  - `'a jump is ordered by its earlier instant'`: `jump.instant == before.timeUtc`.
  - `'a success needs strictly increasing instants and cannot be changed'`: equal or reversed instants throw; `events.add` throws `UnsupportedError`; changing the source list changes nothing.
  - `'a consumer must handle both kinds'`: an exhaustive `switch` over `CrossingEvent` with only `DegreeCrossing()` and `DegreeJump()` compiles and runs.
- [ ] **Step 2:** Run the file. Expected: compile error, types undefined.
- [ ] **Step 3:** Implement the types and export the file. In the `MotionSegment` doc and the `owns` doc, replace the sentences telling a solver to assign by bracketing samples: `findDegreeCrossings` gives an event to the segment that `owns` its instant (a jump's earlier instant); it adds instants between samples; inside the 0.0011″ turning-point limit one segment can hold two crossings of a degree.
- [ ] **Step 4:** Run the file and the package. Expected: all pass.
- [ ] **Step 5:** Commit `feat(ZOD-CRS-002): add the crossing result types`.

### Task 2: Exact positions

**Files:** Create `turn_position.dart`, `test/crossings/turn_position_test.dart`.

**Interfaces — Produces:**

```dart
final class TurnPosition implements Comparable<TurnPosition> {
  const TurnPosition(int turns, double longitude);
  factory TurnPosition.degree(int degree);        // an unwrapped whole degree
  TurnPosition follow(double longitude);          // design §4: this is the anchor
  int compareTo(TurnPosition other);              // turns, then longitude; ==, hashCode agree
  int? get wholeDegree;                           // unwrapped degree it is exactly on
}
/// Unwrapped whole degrees strictly between, in order from [a] to [b].
List<int> degreesBetween(TurnPosition a, TurnPosition b);
```

- [ ] **Step 1: Failing tests:**

```dart
test('a position short by one unit stays short after passing 0 degrees', () {
  const longitude = 40.99999999999999;
  expect(longitude + 360, 401.0, reason: 'precondition: the sum rounds');
  final p = const TurnPosition(0, 359.5).follow(longitude);
  expect(p.turns, 1);
  expect(p.compareTo(TurnPosition.degree(401)), lessThan(0));
});
test('backward past 0 degrees takes one turn off, without rounding', () {
  const longitude = 100.00000000000001;
  expect(longitude - 360, -260.0, reason: 'precondition: the difference rounds');
  final p = const TurnPosition(-1, 101).follow(longitude);
  expect(p.compareTo(TurnPosition.degree(-260)), greaterThan(0));
});
test('degrees strictly between, in the order of travel', () {
  List<int> between(int t1, double a, int t2, double b) =>
      degreesBetween(TurnPosition(t1, a), TurnPosition(t2, b));
  expect(between(0, 39.5, 0, 41), [40]);
  expect(between(0, 41, 0, 39.5), [40]);
  expect(between(0, 40, 0, 40), isEmpty);
  expect(between(0, 359.5, 1, 1.5), [360, 361]);
  expect(between(0, 0.5, -1, 358.5), [0, -1]);
});
```

  Also: `const TurnPosition(0, 0.5).follow(358.5)` equals `const TurnPosition(-1, 358.5)`; `follow` keeps the turn at a difference of exactly 180; `TurnPosition.degree(-1)` is `(-1, 359.0)` and `degree(360)` is `(1, 0.0)`; `wholeDegree` of `(1, 0.0)` is 360 and of `(0, 40.5)` is null.
- [ ] **Step 2:** Run. Expected: compile error.
- [ ] **Step 3:** Implement. `follow` compares `this.longitude - longitude > 180` (one more turn) and `longitude - this.longitude > 180` (one less).
- [ ] **Step 4:** Run. Expected: pass.
- [ ] **Step 5:** Commit `feat(ZOD-CRS-002): compare longitudes by turn count without rounding`.

### Task 3: The bracketed search

**Files:** Create `solve_bracket.dart`, `test/crossings/solve_bracket_test.dart`.

**Interfaces — Consumes:** `TurnPosition`, `LongitudeSample`, `signedDegreesBetween`. **Produces:**

```dart
typedef Sampler = LongitudeSample Function(DateTime utc);
sealed class BracketOutcome {}
final class BracketFound extends BracketOutcome { /* LongitudeSample at */ }
final class BracketUnresolved extends BracketOutcome { /* LongitudeSample lower, upper */ }
/// [degree] is unwrapped in the turns of [lowerPosition]; it lies strictly
/// between [lower] and [upper].
BracketOutcome solveBracket(
  Sampler sampleAt, {
  required LongitudeSample lower,
  required TurnPosition lowerPosition,
  required LongitudeSample upper,
  required int degree,
});
```

Rules: design §5, in full. Decisions it leaves to the code: the latest point for a probe is by evaluation order, the original ends counting as oldest, and of the two original ends the lower counts as the later; the original lower end is a usable point although the search did not evaluate it; corrections use `signedDegreesBetween(degree % 360, x.longitude)` only as the size of the deviation, never to choose a side; the rounded instant is checked again with `isAfter`/`isBefore`.

- [ ] **Step 1: Failing tests.** A helper builds a recording `Sampler` from `longitude(days)` and `speed(days)` using `day`/`daysOf` from `function_port.dart`, and solves `[day(0), day(1)]`.
  - `'T-CRS-1: a straight motion converges to the root'`: `l = 39.25 + t` → `BracketFound` within 1 s of `day(0.75)` and `0.01/3600` of 40; the same for `l = 40.75 - t`.
  - `'a longitude exactly on the degree ends the search'`: `l = 39.5 + t` → one evaluation, `at.longitude == 40.0`.
  - `'a flat stretch needs the one second bracket too'`: `l = 40 + 1e-7 * (t - 0.3)` (all within 0.01″) → within 1 s of `day(0.3)`.
  - `'every evaluation lies strictly inside the bracket'`: replay the recorded instants against the evolving ends for `l = 40 + 10 * (t - 0.3)^3` with speed `30 * (t - 0.3)^2`; each is strictly inside; result within 1 s of `day(0.3)`.
  - `'a smooth motion needs few evaluations'`: `l = 39.3 + t + 0.01 * t*t`, speed `(1 + 0.02t) * 1.01` → at most 5.
  - `'a correction that does not halve the deviation stops corrections'`: `l = 39.25 + t*t`, speed `200t` → the third evaluation is the middle of the bracket left by the first two.
  - `'an unusable speed falls back to halving'`: with `l = 39.25 + t*t` (speed given as `0`, as `-1`, as `1e-300`, and as `100 * 2t`) → found within 1 s of `day(sqrt(0.75))`, no exception; with speed `0` every evaluation after the estimate is the middle of the current bracket or a probe.
  - `'at most 45 evaluations'`: asserted for every case above.
  - `'a jump leaves the search unresolved'`: `l = t < 0.4 ? 39.9 : 40.1` → `BracketUnresolved`, `upper - lower` ≤ 1 µs, around `day(0.4)`.
  - `'the upper end is never returned'`: a bracket 0.5 s long whose upper end alone is within 0.01″ (`l` jumps from 39.9 to `40 + 1e-9` at the upper instant) → `BracketUnresolved`.
  - `'a port failure passes through'`: a sampler that throws `StateError` → the same error.
- [ ] **Step 2:** Run. Expected: compile error.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run. Expected: pass.
- [ ] **Step 5:** Mutations, one at a time, each must fail a named test: drop the 1-second condition (flat stretch); drop the probe (few evaluations); accept the upper end (upper end); apply an unsafe correction without the inside check (unusable speed); drop the halving rule (does not halve the deviation). Revert each.
- [ ] **Step 6:** Commit `feat(ZOD-CRS-002): add the bracketed search`.

### Task 4: The walk and the entry point

**Files:** Create `find_degree_crossings.dart`, `test/crossings/crossing_support.dart`, `test/crossings/find_degree_crossings_test.dart`; modify `astro_core.dart`, `test/crossings/function_port.dart`.

**Interfaces — Produces:**

```dart
/// The port must be the one that produced [split]. [degrees] null means all;
/// empty gives an empty success without a port call; a value outside 0..359
/// throws ArgumentError before any call. [leapSeconds] defaults to
/// LeapSecondTable.bundled.
CrossingSearchResult findDegreeCrossings(
  EphemerisPort port,
  SegmentSplitSuccess split, {
  Set<int>? degrees,
  LeapSecondTable? leapSeconds,
});
```

Test support: `SegmentSplitSuccess splitDays(port, body, from, to, {maxStep})` (no invariant checks); `List<CrossingEvent> eventsOf(port, body, from, to, {degrees, maxStep, leapSeconds})` expecting success; `expectCrossing(event, degree, atDay, {retrograde, touch = false})` asserting a `DegreeCrossing`, `|instant - day(atDay)| <= 1 s`, `signedDegreesBetween(degree, longitude).abs() <= 0.01/3600`, and `event.segment.owns(instant)`. In `function_port.dart`, add the public `List<int> degreesAlongWalk(longitude, from, to, {step = 0.01})` that `expectEveryCrossingOnce` already computes, and use it there.

This task walks the splitter samples only. Each stationary instant ends a run (design §4 "Once per run"); ownership, direction and touch as in design §4.

- [ ] **Step 1: Failing tests** (`FunctionPort`, ports given as longitude and speed):
  - `'linear motion, forward and backward'`: `10.25 + t`, Sun, 0..2 → 11 at 0.75, 12 at 1.75, forward; `12.25 - t` → 12 at 0.25, 11 at 1.25, retrograde.
  - `'T-CRS-3: forward through 0 reports degree 0'`: `359.7 + t`, 0..1 → one event, degree 0, at 0.3. `'T-CRS-3: backward through 0 reports degree 0'`: `0.3 - t` → degree 0 at 0.3, retrograde.
  - `'T-CRS-1: a slow body is accurate to the second'`: `40 + 0.001 * (t - 1.3)`, Pluto, 0..2 → one event at 1.3.
  - `'a degree exactly on a revolution cut belongs to the later segment'`: with `v = 10 + 5e-6 + t`, longitude `370` where `|v - 370| <= 1e-5`, else `v`; speed 1; Sun, 0..400 → exactly one event of degree 10, at the boundary's instant, in the segment after it.
  - `'a degree passed three times is found three times'`: `100 + 0.1 * ((t-5)^3/3 - 4*(t-5))`, speed `0.1 * ((t-5)^2 - 4)`, Mercury, 0..10 → degrees `[98, 99, 100, 100, 100, 101, 102]`, retrograde `[F, F, F, T, F, F, F]`, the 100s at `5 - sqrt(12)`, `5`, `5 + sqrt(12)`; degrees equal `degreesAlongWalk`.
  - `'the splitting step changes nothing'`: the same with `maxStep` null, 1 h and 7 h 13 min: same degrees and directions, each within 1 s of the first run.
  - `'a sample exactly on a degree is that instant'`: `39.5 + t`, Sun, 0..1 → `instant == day(0.5)`, longitude 40.0, forward, not a touch.
  - `'both range ends count'`: `39 + t`, 0..1 → 39 at `day(0)`, 40 at `day(1)`.
  - `'a single instant exactly on a degree'` (focus 3): `39 + t`, 1..1 → one event, degree 40, forward, not a touch.
  - `'a turn on a range end has the answer of a wider range'`: `40 - 0.1 * (t - 1)^2`, speed `-0.2 * (t - 1)`, Sun, `{40}`, ranges 0..2, 0..1, 1..2 and 1..1 → in each one event at `day(1)`, retrograde, touch. Mirrored (`40 + 0.1 * (t - 1)^2`) → forward, touch.
  - `'looking past a range end passes a plateau'`: longitude `39 + t` below 1, `40` for `1 <= t <= 1.0001`, else `40 - (t - 1.0001)`; speed 1 up to 1.0001, else -1; Sun, 0..1.00005 → one event at `day(1)`, retrograde, touch.
  - `'a day on the degree leaves the far side unknown'`: longitude `39.5 + t` below 0.5, else `40`; speed 1; Sun, 0..1 → one forward event, not a touch.
  - `'the supported range end is not looked past'`: `e = daysOf(SupportedDateRange.end)`; `SupportedRangeEphemeris` over the turn `40 - 0.1 * (t - e)^2`; split `UtcRange(day(e - 1), SupportedDateRange.end)` → success, one event, forward, not a touch.
  - `'nothing outside the port coverage is asked'`: the turn at 1 on a `FunctionPort` with `covered: UtcRange(DateTime.utc(1800), day(1))` and `failWhen` after `day(1)`, 0..1 → success, forward, not a touch. (`FunctionPort` gains an optional `covered` parameter.)
  - `'a failure past the range end inside the coverage fails the search'`: split the turn at 1 over 0..1, solve with the same port failing after `day(1)` → `CrossingEphemerisFailure`.
  - `'a plateau on a degree counts once'`: longitude `40.0` for `|t - 1| < 0.6`, else `40 + (t - 1 ∓ 0.6)`, speed 1, Sun, 0..2 → one forward event of 40, at `day(0.5)`.
  - `'a revolution cut does not end a run'`: straight lines between `(0, 10.00005)`, `(359.5, 369.9)`, `(360, 370.0001)`, `(360.5, 369.9999)`, `(361, 370.1)`, `(362, 371.1)`, speed 1, Sun, 0..362, `{10}` → exactly one event; the split has a `FullRevolutionBoundary`.
  - `'a single-sample last segment on a degree owns it'`: a hand-built split over port `40 - 0.5 * (1 - t)`, speed 0.5: first segment samples `[day 0 (39.5, speed 0.5), day 1 (40, speed -0.0)]` closed by `StationaryBoundary(day(1), 40, turnsRetrograde: true)`; second segment `retrograde: true`, samples `[the day 1 sample]`; `{40}` → one forward event at `day(1)`, not a touch, owned by the second segment.
  - `'samples that ripple across a degree give one crossing'` (focus 1): straight lines between `(0, 39.9)`, `(0.5, 40.0000001)`, `(1, 39.9999999)`, `(1.5, 40.1)`, `(2, 40.2)`, speed 0.2, Sun, 0..2 → 40 once, forward, no failure.
  - `'the Moon beside a revolution cut'` (focus 2): `359.999999 + 13 * t`, Moon, 0..30 → degree 0 exactly twice; the split has a `FullRevolutionBoundary`; no degree is 360.
  - `'a short value after 0 degrees and a turn reaches nothing'`: `M - k * (t - 10)^2` with `M = 40.99999999999999`, `k = (M + 0.5) / 100`, speed `-2k * (t - 10)`, Mercury, 0..20 → no event with degree 41.
  - `'the degree filter'`: `{12}` → only 12; `{}` → empty success and `port.calls` unchanged; `{-1}` and `{360}` → `ArgumentError`, calls unchanged.
- [ ] **Step 2:** Run. Expected: compile error.
- [ ] **Step 3:** Implement. The walk, per point in time order: (a) solve each requested, not yet taken degree of `degreesBetween(previous, current)` and emit it; (b) if the current instant ends a run, clear the taken set; (c) if the point is exactly on a requested, not taken degree and the previous point was not on it, emit it. The taken set holds unwrapped degrees. A port failure travels as a private exception and becomes `CrossingEphemerisFailure`; `BracketUnresolved` becomes `CrossingUnexplainedJump`. Direction and touch of a point on a degree: design §4, including "Looking past a range end": when the walked points hold no step off the degree after it (or before it), probe 2 s, 4 s, 8 s … past the last point (before the first), the last probe at 1 day, anchored at that point; stop with that side unknown outside `port.coveredRange` (no call), on `OutsideSupportedRange`, or after 1 day; any other failure fails the search.
- [ ] **Step 4:** Run the file and the package. Expected: pass.
- [ ] **Step 5:** Mutations: compare unwrapped sums instead of `TurnPosition` (short value); never clear the taken set (three times); drop the taken set (ripple); include a pair's upper end in `degreesBetween` (a sample exactly on a degree); end a run at a revolution cut (a revolution cut does not end a run); never look past the range (a turn on a range end); probe 2 s only (passes a plateau); fail on `OutsideSupportedRange` (the supported range end); probe outside the coverage (outside the port coverage); treat any probe failure as unknown (a failure past the range end). Revert each.
- [ ] **Step 6:** Commit `feat(ZOD-CRS-002): walk the segments and solve each crossing`.

### Task 5: Time steps

**Files:** Create `walk_points.dart`, `test/crossings/time_steps_test.dart`; modify `find_degree_crossings.dart`, `crossing_support.dart`.

**Interfaces — Produces:**

```dart
enum StepKind { repeat, leap }
/// The splitter samples (shared ones once) and, for every table entry, its
/// instant and the one 1 µs before it, inside the range; each instant once.
List<LongitudeSample> walkPoints(
  SegmentSplitSuccess split, LeapSecondTable table, Sampler sampleAt);
/// Null for an ordinary pair, one that is not a table entry's two instants
/// included (design §6).
StepKind? stepKind(
  LongitudeSample before, LongitudeSample after, LeapSecondTable table);
/// Whether the pair differs by more than 1.5 times one second's motion.
bool stepTooLarge(LongitudeSample before, LongitudeSample after);
```

Test support: `LeapSecondTable testTable(List<(double day, int seconds)> entries)` (`validUntil: day(10000)`); `FunctionPort steppedPort(double Function(double d) base, double Function(double d) speed, List<(double day, double seconds)> steps, {bool Function(DateTime utc)? failWhen})` answering longitude `base(d + offset(d))` and speed `speed(d)`, where `offset` sums the `seconds / 86400` of every step with `d >= day`. Task 5 passes a constant speed, `(_) => v`.

- [ ] **Step 1: Failing tests.** Moon, speed `v = 13`, base `l0 + v * t`.
  - Repeat: table `[(1, 10)]`, step `(1, -0.046)`, `l0 = 50 - v + v * 0.023 / 86400`, `s = 1 / 86400`, degrees `{50}`. Each range gives exactly one forward `DegreeCrossing`; "before" means `instant < day(1)`:

    | Test | From, to (days) | Instant |
    |---|---|---|
    | `'a repeated degree is reported once'` | 0, 2 | before |
    | `'a range starting inside the repeat'` | `1 - 0.01s`, 2 | after |
    | `'a range ending inside the repeat'` | 0, `1 + 0.01s` | before |
    | `'both ends inside the repeat'` | `1 - 0.01s`, `1 + 0.03s` | after |
    | `'a long start, ending just after'` | `1 - 3600s`, `1 + 0.03s` | before |
    | `'starting just before, ending long after'` | `1 - 0.04s`, 1.04 | before |

  - `'a revolution cut near the repeat'`: from the day where the base is `50 + 1e-6 - 360`, to 2 → the split has a `FullRevolutionBoundary`; exactly one event of degree 50.
  - Leap: table `[(1, 10), (3, 11)]`, steps `(1, -0.046)`, `(3, 1.0)`, degrees `{76}`, range 2..4, `before(x) => l0 = x - v * (3 - 0.046 / 86400)`:
    - `'a degree inside a leap second is a jump'`: `x = 76 - v * 0.5 / 86400` → one `DegreeJump`, `before.timeUtc == day(3) - 1 µs`, `after.timeUtc == day(3)`, forward, `before.longitude < 76 < after.longitude`.
    - `'a jump backward through a degree is retrograde'`: speed `-13`, mirrored.
    - `'a side within 0.01 arcseconds is a crossing'`: `x = 76 - 1e-6` → crossing at `day(3) - 1 µs`; `x = 76 + 1e-6 - v / 86400` → crossing at `day(3)`.
    - `'a degree outside the jump is an ordinary crossing'`: degrees `{80}`.
    - `'a range of only the two instants'` (focus 4): from `day(3) - 1 µs` to `day(3)` → the jump.
    - `'a jump too large for a leap second fails'`: step `(3, 5.0)` → `CrossingUnexplainedJump`, degree 76.
    - `'a jump holding two degrees fails'`: speed `100000`, `x = 76 - 0.05`, range `3 - 2s`..`3 + 2s`, degrees `{76, 77}` → failure; degrees `{76}` → failure too.
  - `'a repeating step too large fails'`: table `[(1, 10)]`, `l0 = 50 - v + v * 2.5 / 86400`, step `(1, -5.0)`, `1 - 3600s`..`1 + 3600s`, `{50}` → `CrossingUnexplainedJump`.
  - `'a jump away from the table fails'`: table `[(1, 10)]`, port step `(2.5, 1.0)` only, `l0 = 76 - v * (2.5 + 0.5 / 86400)`, range 2..4: `{76}` → failure; `{80}` → success.
  - `'an entry the port does not step at drops nothing'`: no port step, `l0 = 76 - v * (3 - 0.5e-6 / 86400)`, once with table `[(1, 10), (3, 11)]` and once `[(3, 10)]` → one crossing of 76 at `day(3) - 1 µs`.
  - `'a point on a degree beside a repeat takes its direction from the other steps'`: the repeat port with `l0 = 50 - v * (1 - 1e-6 / 86400)` and longitude exactly `50.0` at `day(1) - 1 µs` → one event there, forward, not a touch.
  - `'a failure at a step instant is returned'`: split with a good port, solve with the same port failing at `day(3) - 1 µs` → `CrossingEphemerisFailure`.
  - `'the bundled table is the default'`: `z = 6210` (days from `epoch` to 2017-01-01); `steppedPort((d) => 76 - 13 * (z + 0.5 / 86400) + 13 * d, (_) => 13, [(z, 1.0)])`, Moon, `z - 1`..`z + 1`, `{76}`, no `leapSeconds` → one `DegreeJump`.
- [ ] **Step 2:** Run. Expected: compile error while `testTable` and `steppedPort` are missing; once they exist, the jump, repeating-pair and default-table cases fail.
- [ ] **Step 3:** Implement `walk_points.dart` (`stepKind`: motion against the sign of `before.speed` is `repeat`; else motion with it at an entry whose TAI − UTC exceeds the previous entry's is `leap`). In the walk: a `repeat` pair yields no crossing; a `leap` pair that passes a requested degree takes the usable side (earlier first) or emits `DegreeJump`. Fail when a pair of either kind passes a requested degree and either it is too large, or it is a leap pair holding two or more whole degrees, counted whether requested or not. For a point exactly on a degree: its direction is that of the first non-repeat step at or after it whose two positions differ, else of the last earlier such step, else `segment.retrograde`; `before` is the side of the earlier end of the last non-repeat step before it whose earlier end is off the degree, `after` the side of the later end of the first non-repeat step at or after it whose later end is off the degree; it is a touch only when both exist and are equal.
- [ ] **Step 4:** Run the file and the package. Expected: pass.
- [ ] **Step 5:** Mutations: treat a repeat pair as ordinary (a range starting inside the repeat); omit the step instants (a range starting inside the repeat); skip the size check (too large for a leap second); size-check leap pairs only (a repeating step too large); skip the two-degree check, or count only requested degrees (two degrees); classify by table position, the first entry repeating and later increasing entries leaping (an entry the port does not step at); take `after` from the nearest point (a point beside a repeat); another default table (the bundled table). Each fails the named test. Revert.
- [ ] **Step 6:** Commit `feat(ZOD-CRS-002): handle time-step discontinuities`.

### Task 6: Turning points

**Files:** Create `turn_search.dart`, `test/crossings/turning_points_test.dart`; modify `find_degree_crossings.dart`.

**Interfaces — Produces:**

```dart
/// The highest (or lowest) point of [window] (its samples from the first to the
/// last instant) strictly beyond both ends, or null: no turn (design §4).
LongitudeSample? searchTurn(
  Sampler sampleAt, List<LongitudeSample> window, {required bool highest});
/// The turns near requested degrees, and every instant that ends a run.
({List<LongitudeSample> turns, Set<DateTime> runEnds}) findTurns(
  Sampler sampleAt, SegmentSplitSuccess split,
  List<LongitudeSample> points, LeapSecondTable table, Set<int>? degrees);
```

Trigger, window, search, de-duplication: design §4. A range-end window also stops halfway to the nearest stationary point. When a halfway instant is a window end, `findTurns` samples it. Turns merge into the points by instant.

- [ ] **Step 1: Failing tests.** `peak(delta, {t0 = 1.1, offset = 0})`: longitude `40 + delta - 0.1 * (t - t0)^2`, speed `-0.2 * (t - t0 - offset)`; `trough` mirrors both (`40 - delta + …`). Mercury, 0..2, degrees `{40}` unless said.
  - `'a turn exactly on a degree counts once, with the direction after it'`: `peak(0)` → one event at 1.1, `touch`, `retrograde`; `trough(0)` → `touch`, not retrograde.
  - `'the direction does not depend on the stationary sample'`: `peak(0, offset: 0.003)` → `retrograde` true and `segment.retrograde` false; `offset: -0.003` → both true.
  - `'short of a degree by any amount gives nothing'`: `peak(-d)` for `d` in `7.2e-15, 1e-12, 1e-9, 1/3600`.
  - `'past a degree by any amount gives two'`: `peak(d)` for `d` in `7.2e-15, 1e-12, 1e-9, 1e-5` → two events, `[forward, retrograde]`, no touch, within 1 s of `1.1 ∓ sqrt(d / 0.1)`, instants increasing; for `1e-9` the first is in the forward segment and the second in the retrograde one.
  - `'a speed zero minutes away from the turn'`: offsets `±0.003` with deltas `0` (one touch), `5e-7` (two), `-5e-7` (none).
  - `'a turn on 0 degrees'`: longitude `delta - 0.1 * (t - 1.1)^2`, degrees `{0}`: `0` → one touch, degree 0; `1e-9` → two; `-1e-9` → none.
  - `'a tiny reversal on a degree gives three'`: `40 + 0.2 * ((t-1.1)^3/3 - w^2*(t-1.1))`, speed `0.2 * ((t-1.1)^2 - w^2)`, `w = 0.01738` → `[F, T, F]` at `1.1 - sqrt(3)w`, `1.1`, `1.1 + sqrt(3)w`.
  - `'a speed change without a turn is not a failure'`: longitude `40 + 0.001 * (t - 1.1)`, speed `-0.001` for `1.09 < t < 1.11`, else `0.001` → the split has two stationary points; one forward event.
  - `'a turn just inside a range end'`: `peak(1e-8, t0: 1, offset: 0.0017)`, 0.5..1.001 → no stationary point in the split; two events. `'... a range start'`: offset `-0.0017`, 0.999..1.5 → two.
  - `'a trough just inside a range end'`: `trough(1e-8, t0: 1, offset: 0.0017)`, 0.5..1.001 → two events, `[retrograde, forward]`, at `1 ∓ sqrt(1e-7)`. `'... a range start'`: offset `-0.0017`, 0.999..1.5 → two.
  - `'a stationary sample 0.3 arcseconds from the degree'`: `peak(0, offset: 0.03)` → one retrograde touch at 1.1.
  - `'a window stops halfway to the next station'`: with `x = t - 1.1`, `w = 0.03`, longitude `40 + 0.2 * (x^3/3 - w^2*x - 2*w^3/3)`, speed `0.2 * (x^2 - w^2)` → a retrograde touch at `1.1 - w` and a forward crossing at `1.1 + 2w`.
  - `'a range-end window stops halfway to the nearest station'`: with `x = t - 1.1`, `w = 0.03`, longitude `40 + 0.2 * (x^3/3 - w^2*x + 2*w^3/3)`, speed `0.2 * (x + w) * (x - w - 0.003)`, `0.5`..`1.1 + w + 0.001` → the split has one stationary point; a forward crossing at `1.1 - 2w` and a forward touch at `1.1 + w`.
  - `'two searches that find one turn'`: `peak(d, t0: 1.1018, offset: -0.0003)`, 0.5..1.1019 → `d = 0` one touch; `d = 4e-10` two. For both, `findTurns` (over `walkPoints` with the bundled table, `{40}`) returns exactly one turn and `runEnds == {turns.single.timeUtc}`.
  - `'a range ending or starting at the turn'`: `peak(0)` over 0.5..1.1, 1.1..1.5 and 1.1..1.1 → one event, retrograde, touch; `trough(0)` over the same → forward, touch.
  - `'a turn beside a repeating step'`: `steppedPort` of `40 + delta - 0.1 * (t - 1.002)^2` with table `[(1, 10)]`, step `(1, -0.046)`, speed `-0.2 * (t - 1.002)` → `0` one touch; `1e-9` two.
  - `'a search never crosses a repeat'`: Task 5's repeat port, `findTurns` over `1 - 3600s`..`1 + 0.03s` and `1 - 0.04s`..1.04 → `turns` empty.
  - `'no search for a degree not asked for'` (focus 5): split `peak(0)`, solve `{39}` → no events and `port.calls` unchanged.
  - `'a failure during a search is returned'`: split a good port, solve one that fails at every instant → `CrossingEphemerisFailure`.
  - `'a search ends within 120 evaluations'`: count the calls of one `searchTurn` over a one-day window of `peak(0)`.
- [ ] **Step 2:** Run. Expected: compile error; once stubbed to no turns, the exact-turn and offset cases fail.
- [ ] **Step 3:** Implement. `searchTurn` compares with `TurnPosition` anchored at the window's first sample; each round evaluates the span's ends and three interior instants (quarters, whole microseconds, repeats removed), each instant asked of the port once, keeps the span between the neighbours of the first and last best, and stops at 1 µs or no change; the answer is the best of everything seen, earliest on a tie. `findDegreeCrossings` takes `runEnds` from `findTurns` in place of the stationary instants.
- [ ] **Step 4:** Run the file and the package. Expected: pass.
- [ ] **Step 5:** Mutations: no search (a turn exactly on a degree); search stationary points only (just inside a range end); search only the highest point at range ends (a trough inside a range end); trigger at 0.01″ (0.3 arcseconds); no halfway limit (halfway to the next station); no halfway limit at a range end (a range-end window stops halfway); accept a best at a window end (a search never crosses a repeat); let a window cross a repeat (a search never crosses a repeat); keep both of two turns, and also end a run at a stationary instant whose search found a turn (two searches); take the arriving direction at an exact point (a turn exactly on a degree). Each fails the named test. Revert.
- [ ] **Step 6:** Commit `feat(ZOD-CRS-002): find turning points near a whole degree`.

### Task 7: Failures and isolation

**Files:** Create `test/crossings/crossing_failures_test.dart`.

- [ ] **Step 1: Tests** (they exercise behaviour Tasks 4 to 6 built; each must be shown able to fail by the mutation of Step 3):
  - `'a failure while solving is returned, with no events'`: split `10.25 + t`, solve the same port failing off the 12-hour grid → `CrossingEphemerisFailure` carrying the port's `OutOfCoveredRange` and instant.
  - `'a failure after earlier crossings still returns no events'`: fail from day 1.5 → failure.
  - `'a jump with no known cause names the degree and both sides'`: the port of `'a jump away from the table fails'`, 2..4, `{76}` → `CrossingUnexplainedJump` with body Moon, degree 76, and `before.timeUtc`, `after.timeUtc` at most 1 µs apart.
  - `'the search runs in an isolate'`: `Isolate.run` of Task 4's three-crossing case equals the direct result in degrees, instants and directions.
- [ ] **Step 2:** Run. Expected: pass. The first two tests are shown able to fail by the mutation of Step 3; the others restate behaviour whose mutations are in Tasks 4 and 5.
- [ ] **Step 3:** Mutation: return a success holding the events found before a failure → the first two tests fail. Revert; run the package.
- [ ] **Step 4:** Commit `test(ZOD-CRS-002): cover failures and isolate use`.

### Task 8: Device test file, written and not run

**Files:** Create `apps/astro_mobile/integration_test/crossing_solver_test.dart`.

Same setup as `segment_splitting_test.dart` (production port, `installTestSwissData`). Header comment: it runs only under design §9's phone rules (`-d <device id>`).

- [ ] **Step 1:** Write the tests:
  - `'ZOD-CRS-001 criterion 1: Mercury crosses 40 degrees three times in 2023'`: split 2023-03-25..2023-06-10, degrees `{40}` → three `DegreeCrossing`, retrograde `[false, true, false]`, instants in (04-10 21:08, 21:09], (05-04 00:57, 00:58], (05-25 18:07, 18:08] UTC, each within 0.01″ of the port's longitude there.
  - `'T-CRS-1: every body over 2023'`: every `Body.values`, 2023-01-01..2024-01-01 (Moon to 2023-02-01) → success, only `DegreeCrossing`, each within 0.01″.
  - `'no jump and no failure at the time steps'`: every body, 1971-12-30..1972-01-03 and 2016-12-30..2017-01-03.
  - `'a range ending at a Mercury moment'`: end the range at the first criterion-1 instant → success; degree 40 appears once if the port's longitude there is at least 40, else not at all.
- [ ] **Step 2:** `dart run melos run lint`. Expected: exit 0. **Do not run the test.**
- [ ] **Step 3:** Commit `test(ZOD-CRS-002): add the crossing solver device test`.

### Task 9: Review, verification and records

- [ ] **Step 1:** Independent review of the whole branch by a fresh reviewer (`superpowers:requesting-code-review`, `git merge-base main HEAD`..`HEAD`), with this plan, the design, the Review Focus table and the ledger's rulings. Fix Critical and Important findings test-first.
- [ ] **Step 2:** Gates on the final head. Expected: `dart run melos run lint` exit 0; `dart run melos run test` exit 0, with the 2,643 earlier tests plus the new ones and 4 skipped. Record counts.
- [ ] **Step 3:** Measure port calls per crossing (calls made by `findDegreeCrossings` ÷ events, for Task 4's linear and three-crossing cases) for the NFR-004 hand-off, labelled as synthetic motion (a straight line solves in about one call).
- [ ] **Step 4:** Task files:
  - CRS-002: status In Progress; tick "T-CRS-3 passes" and "Convergence is to 0.01 arcseconds … independent of the initial step size"; leave "T-CRS-1 passes" unticked; Notes: the departures of design §10, the direction table's rule in one sentence, and that device verification is outstanding.
  - CRS-003: Notes: the mark is the event's `retrograde`, not `segment.retrograde`; this supersedes the wording of its first criterion, "inside a backward-moving segment"; a crossing exactly at a turn carries the direction after it and is a touch, wherever the range ends (design §4); a `touch` and a `DegreeJump` need a display decision.
  - CRS-003 and CRS-004: Notes (owner decision, 2026-11-29): they may start once ZOD-CRS-002 has its implementation, host tests and independent code review passed, although it stays In Progress.
  - ZOD-CRS-001 is **not** changed: criterion 1 stays unticked and the task In Progress.
  - `TASKS.md`: CRS-002 In Progress.
- [ ] **Step 5:** `docs/PROGRESS.md`: Current Task; Technical Decisions (design §10); Architecture Conventions ("**Degree crossings:** use `findDegreeCrossings`; handle both event kinds and both failures; take direction from the event"); Blockers (device verification outstanding: the app is on the owner's phone, design §9 forbids the run; CRS-001 criterion 1 waits on it); hand-offs of design §11 with the measured call counts; Verification with commands, counts and commit; Git State (not pushed).
- [ ] **Step 6:** Commit `docs(ZOD-CRS-002): record implementation and host verification`. **Do not push.**

**When the owner approves a device run** on the physical device (design §9): run `crossing_solver_test.dart` once, record the result, then tick T-CRS-1 and ZOD-CRS-001 criterion 1, set ZOD-CRS-001 and ZOD-CRS-002 Done (task files, `TASKS.md`, PROGRESS Completed Tasks). Until then all of those stay open.

## Execution

Sequential, in one session: Tasks 4 to 6 change the same walk and each consumes the previous interfaces, so no work is independent.

## Open items

- Device verification waits for the owner: the app is present on the physical device, and running the test there would overwrite it. ZOD-CRS-002 stays In Progress until it passes (owner decision, 2026-11-29).

## Plan review

### Round 1 (2026-11-29, `85c1cfa`)

Verdict: needs a user decision (the first open item). No Critical findings. The reviewer ran the synthetic tests and mutations on a scratch implementation with the real splitter.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | `steppedPort` could not express a varying speed | Applied |
| I2 | Important | Touch beside a repeating pair undefined | Applied, in the design too |
| I3 | Important | The "drop the probe" mutation failed no test | Applied: the smooth case's speed is 1% off |
| I4 | Important | Two turn rules survived their mutations | Applied: `findTurns` assertions |
| I5 | Important | The default-table test did not test the default | Applied: replaced |
| I6 | Important | Three turn-search rules had no failing test | Applied: four tests, three mutations |
| I7 | Important | Four walk, step and solver rules had no failing test | Applied |
| M1 | Minor | Backward turn count untested in Task 2 | Applied |
| M2 | Minor | The plateau test had one sample on the plateau | Applied |
| M3 | Minor | Usable original ends unstated | Applied, in the design too |
| M4 | Minor | Halfway limit for a range-end window undefined | Applied, in the design too |
| M5 | Minor | Ambiguous mutation; wrong compile expectation | Applied |
| M6 | Minor | Task 7 test without a port; overstated mutation claim | Applied |
| M7 | Minor | No single-sample last segment test | Applied |
| M8 | Minor | `fvm` wording | Applied |
| M9 | Minor | Emulator run convention missing | Applied |
| M10 | Minor | CRS-003 note and synthetic call count | Applied |
| U1 | Needs user decision | CRS-002 Done on host evidence, or wait for a device | Open item; the plan keeps it In Progress |

### Round 2 (2026-11-29, `85c1cfa..cffcea6`)

Verdict: needs a user decision (the same open item). No Critical findings; every round-1 finding resolved except as listed here.

| ID | Severity | Finding | Done |
|---|---|---|---|
| R2-I1 | Important | The range-end halfway limit had no failing test | Applied: the reviewer's test and mutation, which they ran |
| R2-I2 | Important | A Task 5 mutation named a test that does not fail | Applied |
| R2-M1 | Minor | Stale expected output in Task 5 Step 2 | Applied |
| R2-M2 | Minor | Three Task 6 mutations named no test | Applied |
| R2-M3 | Minor | Task 7 Steps 2 and 3 disagreed | Applied |
| U1 | Needs user decision | As in round 1 | Open |

The round-2 corrections were not reviewed again (two rounds per cycle).

### Revision (2026-11-29)

Direction and touch at range ends now look past the end, so they match a wider range (design section 4); device and downstream-task decisions recorded. This revision has no separate plan review; the independent review of the branch (Task 9) covers it.

### After the code review (2026-11-29, `92ddc64`)

A turn found from a range end counts only when the speed shows it (design section 4), so `findTurns` takes the ephemeris past a range end, and the look-past offsets live in `walk_points.dart`. A leap second that starts exactly on a degree and passes the next one fails.
