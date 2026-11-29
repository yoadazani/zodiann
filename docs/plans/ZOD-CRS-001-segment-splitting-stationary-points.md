# ZOD-CRS-001 Segment Splitting: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential: every task builds on the previous one in the same files) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A pure function in `astro_core` that cuts a UTC range for one body into segments that move in one direction and cross each whole degree at most once, bounded by stationary points and completed revolutions.

**Architecture:** Walk the range on a per-body base step through the `EphemerisPort`; halve an interval where the longitude moved too far or the speed can reach zero; bisect each speed sign change to a `StationaryBoundary`, dropping a reversal below the solver's precision only when it contains no whole degree; cut a segment with a `FullRevolutionBoundary` just before it returns to its start longitude. The output keeps its samples, so ZOD-CRS-002 can bracket whole degrees without asking the port again.

**Tech Stack:** Dart (pure, `package:test`), `integration_test` for the Android device run.

**Spec:** [design](../superpowers/specs/2026-11-28-zod-crs-001-segment-splitting-design.md). Measurements: [spike note](../spikes/ZOD-CRS-001-station-scan.md). Task: [ZOD-CRS-001](../development/computation-engine/ZOD-CRS-001-implement-segment-splitting-at-stationary-points.md). Product specification: "Degree crossings", CRS-A1, CRS-A2, CRS-A4, R-1.

## Global Constraints

* `astro_core` stays pure Dart (ARCH-2); synchronous, no mutable global state, the port passed in (isolate-safe).
* Only `EphemerisPort.position()` is called, the node included; the raw mean-node API is never named in `lib/` (node-bypass guard).
* Retrograde is `speed < 0`; zero and -0.0 are direct. The speed is never differenced from positions.
* A port failure is returned unchanged; it is never skipped or approximated.
* The product's date limits are not restated (`SupportedRangeEphemeris` owns them).
* **CRS-A2:** every segment moves in one direction over **less than 360°**, so it crosses each whole degree at most once. This is a property of the whole segment, not of neighbouring samples. Acceptance criterion 4 names the only exceptions: the two resolution limits and the sampling limit (design section 6).
* A segment owns its instants up to, **not including**, its closing boundary; the last segment also owns the range end. Neighbouring segments share the boundary sample.
* A `FullRevolutionBoundary` is never a stationary point: it does not change the direction, and it is never part of an ignored reversal.
* No body moves more than **0.7°** between neighbouring samples (plus 0.01″ across an ignored reversal).
* Intervals are halved down to **1 minute**; both boundary kinds are bisected to **1 second**; a reversal is ignored only when the body travels under **0.01″** in it **and no whole degree lies between its two stations** (both ends included).
* Base step and near-station acceleration bound (deg/day²): Moon 1 h, 0; Mercury 6 h, 0.3; Venus 12 h, 0.065; Sun 12 h, 0; Mars 12 h, 0.023; Jupiter 1 day, 0.0055; Saturn 1 day, 0.003; Uranus 1 day, 0.0015; Neptune 1 day, 0.001; Pluto 1 day, 0.001; node 1 day, 0.
* Derived results are never persisted. No new dependencies.
* Test expectations are independent of what they check: analytic formulas on the host; on the device, JPL Horizons literals (independent of the library) and the host scan counts (independent of the algorithm, same library).
* Before every commit, from the repository root, one process at a time: `dart run melos run lint` and `dart run melos run test` exit 0.

Shell setup for every command below (Git Bash, repository root). `dart` and `flutter` below are the pinned SDK on `PATH`, the same as `fvm dart` / `fvm flutter`:

```bash
export PATH=/c/Users/user/fvm/versions/3.50.0/bin:$PATH
```

## Review Focus

1. A station just before, just after, or within 0.01″ of a completed revolution, and an ignored reversal around one: correct boundary kinds, nothing dropped (Task 5).
2. A whole degree lying on a shared boundary: counted once by the later segment, neither twice nor not at all (Task 5).
3. A port failure on a halved or bisected instant, not only on a grid instant: the failure is returned (Tasks 2, 3 and 5).
4. A reversal under 0.01″: kept when a whole degree lies in it (across 0° too), otherwise ignored with the same stations whether a grid sample falls inside it or not (Task 4).
5. A range that starts or ends exactly on a station or a completed revolution: well-formed segments, a sliver or single-sample segment allowed, no crash (Tasks 2 and 5).

## File Structure

| File | Responsibility |
|---|---|
| `packages/astro_core/lib/src/ephemeris/angles.dart` (modify) | add `signedDegreesBetween` |
| `packages/astro_core/lib/src/crossings/motion_segment.dart` (create) | samples, boundaries, segments, results |
| `packages/astro_core/lib/src/crossings/split_into_segments.dart` (create) | the algorithm and its constants |
| `packages/astro_core/lib/astro_core.dart` (modify) | export both |
| `packages/astro_core/test/crossings/function_port.dart` (create) | analytic port, shared invariants, crossing oracle |
| `packages/astro_core/test/crossings/motion_segment_test.dart` (create) | type invariants and ownership |
| `packages/astro_core/test/crossings/split_into_segments_test.dart` (create) | host behaviour |
| `apps/astro_mobile/integration_test/segment_splitting_test.dart` (create) | the production port on Android |

---

### Task 1: Angle helper and result types

**Files:** Modify `angles.dart`, `astro_core.dart`; create `motion_segment.dart`; test `test/ephemeris/angles_test.dart` (add a group), `test/crossings/motion_segment_test.dart`.

**Interfaces (produces):**

```dart
/// The shortest signed angle from [from] to [to], in [-180, 180).
double signedDegreesBetween(double from, double to);

final class LongitudeSample {
  /// Throws ArgumentError if [timeUtc] is not UTC.
  LongitudeSample({required DateTime timeUtc, required double longitude, required double speed});
  /// Direction of motion by speed sign, used for splitting. The app's
  /// retrograde flag is ZOD-EPH-005's; for the node it comes from
  /// Body.hasConstantMeanRetrograde.
  bool get isRetrograde; // speed < 0
}

/// Why one segment ends and the next begins.
sealed class SegmentBoundary {
  DateTime get timeUtc; // UTC, or ArgumentError
  double get longitude;
}

/// A significant direction reversal: a stationary point (CRS-A4).
final class StationaryBoundary extends SegmentBoundary {
  StationaryBoundary({required DateTime timeUtc, required double longitude, required bool turnsRetrograde});
  final bool turnsRetrograde;
}

/// A completed 360° of unwrapped longitude. Not a stationary point.
final class FullRevolutionBoundary extends SegmentBoundary {
  FullRevolutionBoundary({required DateTime timeUtc, required double longitude});
}

final class MotionSegment {
  /// Throws ArgumentError if [samples] is empty, or if [closingBoundary] is
  /// not at the last sample's instant. Keeps an unmodifiable copy.
  MotionSegment({required bool retrograde, required List<LongitudeSample> samples, SegmentBoundary? closingBoundary});
  final SegmentBoundary? closingBoundary; // null: closed by the range end
  LongitudeSample get start; // samples.first
  LongitudeSample get end; // samples.last
  /// Whether a crossing at [utc] belongs to this segment: [start, end) when a
  /// boundary closes it, [start, end] otherwise. ArgumentError if not UTC.
  bool owns(DateTime utc);
}

sealed class SegmentSplitResult {}

final class SegmentSplitSuccess extends SegmentSplitResult {
  /// [segments] in time order, copied. Throws ArgumentError unless it is not
  /// empty and exactly the last segment has no closing boundary.
  SegmentSplitSuccess({required Body body, required List<MotionSegment> segments});
  List<SegmentBoundary> get boundaries; // closing boundaries, in time order
  List<StationaryBoundary> get stationaryPoints; // the stationary ones only
}

final class SegmentSplitFailure extends SegmentSplitResult {
  const SegmentSplitFailure(EphemerisFailure failure);
}
```

Doc comments state one direction per segment, ownership, the two resolution limits of design section 6, as measured and not guaranteed by construction (up to 0.0011″ between the zero of the speed and the true turning point, the largest of all bodies (on Venus), sampled, host build, 1900 to 2100; and the 46 ms backward TT step at 1972-01-01, Moon 0.027″), and that the types are derived and never persisted. The small-reversal rule (acceptance criterion 3's exception) is added in Task 4, and "travel under 360°, at most one crossing of any whole degree for every reversal the sampling detects, except within those two limits" in Task 5, when each becomes true. The comment of `owns` adds: "It answers for an exact instant. A solver assigns a crossing by the samples that bracket it, and must not use this to discard a converged result of the segment's own bracket."

These types check only what is listed, and define no `==`, `hashCode` or `toString`: their longitude and speed come only from an already validated `EclipticPosition`, and nothing compares or prints them.

- [ ] **Step 1: Write the failing tests**

```dart
// angles_test.dart
test('the signed angle takes the short way, across zero too', () {
  expect(signedDegreesBetween(359.5, 0.5), closeTo(1, 1e-12));
  expect(signedDegreesBetween(0.5, 359.5), closeTo(-1, 1e-12));
  expect(signedDegreesBetween(10, 10), 0);
  expect(signedDegreesBetween(0, 180), -180);
  expect(() => signedDegreesBetween(0, double.nan), throwsArgumentError);
});
```

`motion_segment_test.dart`:
* `'a sample and a boundary reject a local instant'`: `DateTime(2000)` for a sample and for both boundary kinds → `throwsArgumentError`.
* `'zero and -0.0 speed are direct, a negative speed is retrograde'`: speeds `0.0`, `-0.0`, `-1e-12` → `false, false, true`.
* `'a segment rejects no samples and a boundary away from its last sample'`.
* `'a segment closed by a boundary does not own its end'`: samples at hours 0 and 2: `owns` hour 0, and hour 2 minus 1 µs: true; hour 2, and hour 0 minus 1 µs: false; a local instant: `throwsArgumentError`.
* `'the last segment owns its end'`: no boundary: `owns` the end: true; 1 µs later: false.
* `'a result needs exactly the last segment open'`: empty list, a last segment with a boundary, and an earlier segment without one each `throwsArgumentError`.
* `'stationary points leave revolution boundaries out'`: segments closed by a revolution boundary, then a stationary one, then open: `boundaries` has 2, `stationaryPoints` has the stationary one.
* `'the lists are copies that cannot be changed'`: mutating the source lists leaves segment and result unchanged; `segment.samples.add` and `success.segments.add` throw `UnsupportedError`.

- [ ] **Step 2: Run** `cd packages/astro_core && dart test test/ephemeris/angles_test.dart test/crossings/motion_segment_test.dart`. Expected: FAIL, names undefined.
- [ ] **Step 3: Implement** the interfaces. `signedDegreesBetween` is `normalizeDegrees(to - from + 180) - 180`.
- [ ] **Step 4: Run** the same command: PASS. Then `dart analyze --fatal-infos .`: no issues.
- [ ] **Step 5: Commit** `feat(ZOD-CRS-001): add the segment result types`.

---

### Task 2: Walk the range and find stationary boundaries

**Files:** Create `split_into_segments.dart`, `test/crossings/function_port.dart`, `test/crossings/split_into_segments_test.dart`; modify `astro_core.dart`.

**Interfaces:**
* Consumes: Task 1.
* Produces:

```dart
/// [maxStep] caps the body's base step (a larger value changes nothing).
/// Throws ArgumentError if [maxStep] is zero or negative.
SegmentSplitResult splitIntoSegments(EphemerisPort port, Body body, UtcRange range, {Duration? maxStep});
```

Test support (`function_port.dart`):

```dart
final epoch = DateTime.utc(2000);
DateTime day(double d) => epoch.add(Duration(microseconds: (d * Duration.microsecondsPerDay).round()));
double daysOf(DateTime t) => t.difference(epoch).inMicroseconds / Duration.microsecondsPerDay;

/// A port made of two functions of days since [epoch]; [longitude] may leave
/// [0, 360): the port answers `normalizeDegrees(longitude(daysOf(utc)))`.
final class FunctionPort implements EphemerisPort {
  FunctionPort({required this.longitude, required this.speed, this.failWhen});
  final double Function(double d) longitude;
  final double Function(double d) speed;
  final bool Function(DateTime utc)? failWhen; // answers OutOfCoveredRange
  int calls = 0; // position() calls
  // coveredRange: 1800 to 2400; meanAscendingNode throws UnsupportedError.
}

/// Runs the split and requires success.
SegmentSplitSuccess split(EphemerisPort port, Body body, double from, double to, {Duration? maxStep});

/// The invariants every success must satisfy.
void expectWellFormed(SegmentSplitSuccess result, UtcRange range);

/// The segment's travel in its own direction, in degrees: the sum of
/// signedDegreesBetween over neighbouring samples, negated when retrograde.
double travelOf(MotionSegment segment);

/// The whole degrees (0 to 359) the segment crosses, in order: unwrap each
/// sample as its own longitude plus a whole number of turns (never a running
/// sum, which would blur exact degrees), and between neighbours count each whole
/// degree from the earlier longitude up to, not including, the later one; the
/// range's last sample (no closing boundary) is included too.
List<int> crossedDegrees(MotionSegment segment);

/// Asserts that no segment lists a degree twice, and that the segments' lists
/// joined in order equal the crossings found by walking [longitude] (unwrapped,
/// analytic) from [from] to [to] days in steps of [step]. [step] must be finer
/// than any reversal in the motion, or the walk cannot see its crossings.
void expectEveryCrossingOnce(SegmentSplitSuccess result, double Function(double) longitude, double from, double to, {double step = 0.01});
```

`expectWellFormed` asserts:
* the first segment starts at `range.start`, the last ends at `range.end`;
* segment `i` ends and segment `i + 1` starts at boundary `i`'s instant and longitude;
* sample instants strictly increase within a segment (a single-sample last segment is allowed);
* a `StationaryBoundary` has opposite directions on its two sides and `turnsRetrograde` equal to the later one; a `FullRevolutionBoundary` has the same direction on both sides;
* every sample except a closing station has `isRetrograde == segment.retrograde`;
* neighbouring samples differ by at most `0.7 + 0.01 / 3600` degrees;
* **`travelOf(segment) < 360`**, and a segment closed by a revolution has travel above `359.999`;
* every sample instant is owned by exactly one segment, a boundary instant by the later one.

The reference loop used by several tests (`a = 10.1`, `b = 30.3`, `k = 0.005`):

```dart
double loopSpeed(double t) => k * (t - a) * (t - b);
double loopLongitude(double t) => 40.5 + k * (t * t * t / 3 - (a + b) * t * t / 2 + a * b * t);
```

- [ ] **Step 1: Write the failing tests** (each successful split also calls `expectWellFormed`):

| Test | Setup | Assertions |
|---|---|---|
| `'one direction gives one segment that spans the range'` | `l = 10 + 0.5t`, `v = 0.5`, `jupiter`, days 0 to 2.5 | one direct segment, no boundaries, samples at days 0, 1, 2, 2.5 |
| `'each body is walked at its base step'` | `l = 10 + 0.5t`, `v = 0.5`, every `Body`, days 0 to 2 | the gap between the first two samples is: moon 1 h; mercury 6 h; sun, venus, mars 12 h; jupiter, saturn, uranus, neptune, pluto, node 24 h |
| `'a triple crossing is split at both stations'` | reference loop, `mercury`, days 0 to 40 | directions `[false, true, false]`; both boundaries are `StationaryBoundary` with `turnsRetrograde` `[true, false]`, within 1 s of `day(10.1)`, `day(30.3)`; longitudes `closeTo(loopLongitude(a or b), 1e-9)`; each segment's `crossedDegrees` contains 44 once; `expectEveryCrossingOnce`; `port.calls < 400` |
| `'motion across 360 stays small'` | `l = 359 + t`, `v = 1`, `mars`, days 0 to 2 | one direct segment; first longitude 359, last 1; `crossedDegrees` `[359, 0, 1]` |
| `'retrograde motion across 0 is one segment'` | `l = 1 - 0.3t`, `v = -0.3`, `mars`, days 0 to 8 | one retrograde segment; `crossedDegrees` `[1, 0, 359]` |
| `'a fast body is halved until no step exceeds 0.7 degrees'` | `l = 10 + 3t`, `v = 3`, `jupiter`, days 0 to 2 | well-formed; more than 3 samples |
| `'a zero speed is direct'` | longitude 10, speed `0.0`, then `-0.0`, `sun`, days 0 to 1 | one direct segment, no boundaries |
| `'a range starting on a station'` | reference loop, `mercury`, days 10.1 to 35 | directions `[false, true, false]`; the first segment lasts at most 1 s |
| `'a range ending on a station'` | reference loop, `mercury`, days 0 to 30.3 | two stationary points; the last segment is direct with exactly one sample at `range.end` |
| `'a single instant gives one segment and one call'` | reference loop, `mercury`, days 5 to 5 | one segment, one sample, `calls == 1` |
| `'maxStep shortens the step and finds the same stations'` | reference loop, `mercury`, days 0 to 40, `maxStep` 1 h, then 10 days | with 1 h: first sample gap 1 h, stations within 1 s of the default run's; with 10 days: the same sample instants as the default run |
| `'maxStep must be positive'` | reference loop, `mercury`, days 0 to 40, `maxStep` `Duration.zero`, then `Duration(hours: -1)` | `throwsArgumentError` |
| `'a failure on a grid instant is returned'` | `l = 10 + 0.5t`, `v = 0.5`, `jupiter`, days 0 to 10, `failWhen: !utc.isBefore(day(5))` | `SegmentSplitFailure` whose failure is `OutOfCoveredRange` with `requested == day(5)` |
| `'a failure while bisecting is returned'` | reference loop, `sun` (no dense sampling, so the failing instant is a bisection instant), days 0 to 40; `failWhen`: the instant is not a whole multiple of 6 h from `epoch` | `SegmentSplitFailure` |
| `'past the supported end the failure is returned'` | `SupportedRangeEphemeris(port)` with `l = 10 + 0.5t`, `v = 0.5`, `jupiter`, `SupportedDateRange.end - 2 days` to `+ 2 days` | failure `isA<OutsideSupportedRange>()` |
| `'the node is one retrograde segment'` | a test port `with MeanAscendingNodeFormula` whose `position` returns `meanAscendingNode`, days 0 to 30 | one retrograde segment, no boundaries; its `retrograde` equals `Body.node.hasConstantMeanRetrograde` |
| `'a time-scale step adds no boundary'` | `v = 1`, `l = 10 + t + (t >= 1 ? j : 0)` for `j = 1e-5` and `-1e-5`, `mars`, days 0 to 2 | one direct segment, no boundaries |
| `'the result can leave an isolate'` | `final result = await Isolate.run(() => splitIntoSegments(FunctionPort(longitude: loopLongitude, speed: loopSpeed), Body.mercury, UtcRange(day(0), day(40))));` (no `expect` inside the isolate) | on the test isolate: `SegmentSplitSuccess` with two stationary points, then `expectWellFormed` |

- [ ] **Step 2: Run** `dart test test/crossings` in `packages/astro_core`. Expected: FAIL, `splitIntoSegments` undefined.
- [ ] **Step 3: Implement.** A private `_Splitter` holding the port, body, the body's `({Duration step, double accelerationBound})` from one exhaustive `switch` (bounds are used from Task 3), the open segment's samples and the closed segments. A port failure is thrown as a private exception and returned as `SegmentSplitFailure`. The grid starts at `range.start`; its last instant is `range.end`. The core, which the tests do not fully determine:

```dart
void _advance(LongitudeSample a, LongitudeSample b) {
  final length = b.timeUtc.difference(a.timeUtc);
  if (length > _minimumInterval && _needsHalving(a, b, length)) {
    final middle = _sample(a.timeUtc.add(length ~/ 2));
    _advance(a, middle);
    _advance(middle, b);
    return;
  }
  if (a.isRetrograde != b.isRetrograde) {
    // The upper sample: the first one with b's direction.
    final (_, station) = _bisect(a, b, (m) => m.isRetrograde == a.isRetrograde);
    _extend(station);
    _turn(station);
    if (station.timeUtc == b.timeUtc) return;
  }
  _extend(b);
}

void _extend(LongitudeSample next) => _open.add(next);

/// [station] is already the open segment's last sample.
void _turn(LongitudeSample station) => _close(
  StationaryBoundary(timeUtc: station.timeUtc, longitude: station.longitude, turnsRetrograde: station.isRetrograde),
  station,
);

void _close(SegmentBoundary boundary, LongitudeSample sample) {
  _closed.add(MotionSegment(retrograde: _open.first.isRetrograde, samples: _open, closingBoundary: boundary));
  _open = [sample];
}
```

`_needsHalving` is only the motion rule in this task: `signedDegreesBetween(a.longitude, b.longitude).abs() > _maxMotionDegrees`. `_bisect(a, b, isBefore)` halves `[a, b]` while it is longer than `_boundaryTolerance` (1 s), moving the lower end when `isBefore(middle)`, and returns `(lower, upper)`. After the walk the open samples become the last segment. The doc comment of `splitIntoSegments` states the grid, the rules, the boundary conventions and the failure behaviour.

- [ ] **Step 4: Run** `dart test` and `dart analyze --fatal-infos .` in the package, then `dart test test/architecture` at the root. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-CRS-001): split a range into segments at stationary points`.

---

### Task 3: Dense sampling where the speed can reach zero (R-1)

**Files:** Modify `split_into_segments.dart`, `split_into_segments_test.dart`.

**Interfaces:** no new names. `_needsHalving` becomes: the motion rule, or `a.speed.abs() + b.speed.abs() <= accelerationBound * length in days`. A comment records why: if a speed with `|dv/dt| <= bound` is zero anywhere in the interval, the sum cannot exceed `bound * length`. It also records that with bound 0 only exactly-zero speeds at both ends are halved, which no real body produces.

The V-shaped loop (`s = t - c`): speed `A * (s.abs() - w)`, longitude `L + A * (s * s.abs() / 2 - w * s)`, with `L = 40.5` unless a test says otherwise (no whole degree near it). It is retrograde for `|s| < w`, reverses `A * w²` degrees, and its stations are at `L ± A * w² / 2`.

- [ ] **Step 1: Write the failing tests:**

  * `'a loop narrower than the base step is found'`: `mercury`, `A = 0.2`, `c = 1.125`, `w = 1 / 24`, days 0 to 3. Directions `[false, true, false]`, stationary points within 1 s of `day(c - w)` and `day(c + w)`, `calls < 200`; for each station, the sample just before it (in the segment it closes) and the sample just after it (in the segment it opens) are within 60 s of it.
  * `'every planet's loop is found at its measured acceleration'`, one case per row: `h` is the base step, `c = 1 + 0.3 * h`, `w = sqrt(0.05 / 3600 / A)`, days 0 to 3; two stationary points within 1 s of `day(c ∓ w)`.

    | Body | A (measured, spike section 1) | h (days) |
    |---|---|---|
    | mercury | 0.19699 | 0.25 |
    | venus | 0.042446 | 0.5 |
    | mars | 0.015133 | 0.5 |
    | jupiter | 0.0035248 | 1 |
    | saturn | 0.0019164 | 1 |
    | uranus | 0.00097482 | 1 |
    | neptune | 0.00060297 | 1 |
    | pluto | 0.00062534 | 1 |

  * `'a failure on a halved instant is returned'`: the first loop with `failWhen`: the instant is not a whole multiple of 6 h from `epoch`. `SegmentSplitFailure`.

- [ ] **Step 2: Run** `dart test test/crossings`. Expected: all three new tests FAIL: both loop tests (every row of the planet table) find no stations, and `'a failure on a halved instant is returned'` gets a success instead of `SegmentSplitFailure`.
- [ ] **Step 3: Implement** the second rule.
- [ ] **Step 4: Run** `dart test`: PASS, including Task 2's call bounds.
- [ ] **Step 5: Commit** `feat(ZOD-CRS-001): sample densely where the speed can reach zero`.

---

### Task 4: Ignore small reversals that contain no whole degree

**Files:** Modify `split_into_segments.dart`, `split_into_segments_test.dart`, `motion_segment.dart` (doc comment).

**Interfaces:** from this task `_Splitter` keeps `_travel`, the open segment's travel in its own direction. `_extend` adds `_directed(_open.last, next)` before it appends, `_close` resets it to 0, and the rejoin below sets it to the sum of `_directed` over the rejoined samples.

```dart
double _directed(LongitudeSample from, LongitudeSample to) =>
    (_open.first.isRetrograde ? -1 : 1) * signedDegreesBetween(from.longitude, to.longitude);
```

The size of a reversal is that travel between the two stations, **never the difference of their longitudes**, which is just as small for a leg of almost a full circle. `_turn` first checks it, **only when the boundary that opened the open segment is stationary**, and drops the pair only if no whole degree lies between the two stations. Dropping such a pair cannot change how often any degree is crossed (within the turning-point limit of design section 6); a pair with a degree in it is kept, so each of its three segments crosses that degree at most once (once each when it lies strictly between the two stations).

```dart
final previous = _closed.isEmpty ? null : _closed.last;
final opened = previous?.closingBoundary;
if (opened is StationaryBoundary &&
    _travel.abs() < _negligibleReversalDegrees &&
    !_containsWholeDegree(opened.longitude, station.longitude)) {
  // Undo the last turn: rejoin the segment before it, without the samples that moved the other way.
  _closed.removeLast();
  _open = [...previous!.samples.sublist(0, previous.samples.length - 1), station];
  _travel = 0;
  for (var i = 1; i < _open.length; i++) {
    _travel += _directed(_open[i - 1], _open[i]);
  }
  return;
}
```

`bool _containsWholeDegree(double a, double b)`: `a.floor() != b.floor() || a == a.floorToDouble() || b == b.floorToDouble()` (both ends included, across 0° too). It is evaluated only after the travel check, so the two stations are under 0.01″ apart. Do not form `a + signedDegreesBetween(a, b)`, which can round an exactly whole end below itself. The exact-value clauses are pinned by `'a station exactly on a whole degree keeps the reversal'`. The rounding hazard of `a + signedDegreesBetween` is excluded by this rule's form, not by a test.

`_negligibleReversalDegrees = 0.01 / 3600`. The doc comments record the rule and why a degree keeps a reversal, the Neptune 1920-08-03 case, that the check uses the station longitudes (so the turning-point limit of design section 6 applies to it), and that a range starting or ending inside such a reversal reports the one station it contains.

- [ ] **Step 1: Write the failing tests** (V-shaped loop, `A = 0.2`, `L = 40.5`, days 0 to 3; "small" is `w = 3 / 1440`, which reverses 0.0031″). Every success calls `expectWellFormed`:

  * `'a reversal under 0.01 arcseconds is ignored wherever the grid falls'`: small; bodies `sun` (no dense sampling) and `mercury`; `c = 1` (on the grid) and `c = 1.125` (between samples). Every case: one direct segment, no boundaries, no retrograde sample.
  * `'the same in retrograde motion'`: speed negated and longitude `81 - l`, `c = 1`, `sun`: one retrograde segment, no boundaries.
  * `'a reversal over 0.01 arcseconds is kept'`: `w = 8 / 1440` (0.022″), `mercury`, `c = 1`: two stationary points.
  * `'a range starting inside a small reversal reports its one station'`: small, `sun`, `c = 1`, days 1 to 3: directions `[true, false]`, one station within 1 s of `day(c + w)`.
  * `'a small reversal after a real station leaves it'`: `sun`, small `w`, days 0 to 4. With `t1 = 2 - w / 2` and `s = t - 3`: for `t < t1`, speed `0.2 * (1 - t)` and longitude `40 + 0.2 * (t - t * t / 2)`; from `t1`, speed `-0.2 * (s.abs() - w)` and longitude `C - 0.2 * (s * s.abs() / 2 - w * s)`, with `C` making the longitude continuous at `t1`. One station within 1 s of `day(1)`, directions `[false, true]`.
  * `'the ignored size is 0.01 arcseconds'`: `mercury`, `c = 1`. `w = 5.0912 / 1440` (0.009″): no stations. `w = 5.6285 / 1440` (0.011″): two stations.
  * `'a small reversal beside 0 degrees is ignored'`: small, `sun` and `mercury`, `c = 1`, `L = 0.001`, then `L = 359.999`: no stations.
  * `'a range ending inside a small reversal reports its one station'`: small, `sun`, `c = 1`, days 0 to 1: directions `[false, true]`, one station within 1 s of `day(c - w)`.
  * `'two stations almost a revolution apart are both kept'`: `mercury`, `k = 6 * 359.999999 / (390 * 390 * 390)`, `s = t - 20`, speed `k * (t - 20) * (410 - t)`, longitude `100.3 + k * (390 * s * s / 2 - s * s * s / 3)`, days 0 to 430: directions `[true, false, true]`, two stationary points; `expectEveryCrossingOnce`.
  * `'a small reversal containing a whole degree is kept'`: small, `sun` and `mercury`, `c = 1`, `L = 40`, then `L = 0`: directions `[false, true, false]`, two stationary points; each of the three segments lists the degree (40, then 0) exactly once; `expectEveryCrossingOnce` with `step: 1 / 86400` (the walk must be finer than the reversal).
  * `'a station exactly on a whole degree keeps the reversal'`: small, `c = 1`, `L = 40 + 0.2 * w * w / 2`, `sun` and `mercury`; `f` is the V-shaped loop longitude. Direct case: the port longitude is exactly `40.0` where `(t - (c + w)).abs() < 1e-4` and `(f(t) - 40).abs() < 1e-9`, else `f(t)`: directions `[false, true, false]`, two stationary points, the second one's longitude `== 40.0`. Mirrored case: `g(t) = 2 * L - f(t)`, speed negated; the port longitude is exactly `40.0` where `(t - (c - w)).abs() < 1e-4` and `(g(t) - 40).abs() < 1e-9`, else `g(t)` (clamp after mirroring): directions `[true, false, true]`, two stationary points, the first one's longitude `== 40.0`. No `expectEveryCrossingOnce` here.
  * `'only a degree between the two stations keeps a reversal'`: small (its stations are `L ± 4.34e-7`), `mercury`, `c = 1`: `L = 40 + 3e-7` and `40 - 3e-7` give two stationary points; `L = 40 + 6e-7` and `40 - 6e-7` give none. Each with `expectEveryCrossingOnce`, `step: 1 / 86400`.

- [ ] **Step 2: Run** `dart test test/crossings`. Expected: these FAIL with two extra stations: ignored wherever the grid falls, the same in retrograde motion, after a real station, the 0.009″ case, beside 0 degrees, and the `± 6e-7` cases. The others already pass.
- [ ] **Step 3: Implement** the rule.
- [ ] **Step 4: Run** `dart test`, `dart analyze --fatal-infos .`, and `dart test test/architecture` at the root. Expected: PASS.
- [ ] **Step 5: Mutation proof.** Stage the Task 4 work (`git add packages/astro_core`). Apply one mutation at a time, observe the named failure, and restore with `git restore packages/astro_core/lib` (it restores the staged version); after each restore `git diff --stat` prints nothing. Mutations: remove the motion rule (the fast-body test); remove the near-zero rule (the loop tests); set Neptune's bound to 0.0003 (its case); remove the reversal rule (the small-reversal tests); remove the whole-degree condition (the containing-a-degree test and the `± 3e-7` cases); drop `b == b.floorToDouble()` (the exactly-on-a-degree direct case); drop `a == a.floorToDouble()` (its mirrored case); compare the two station longitudes instead of `_travel` (the almost-a-revolution test); `_negligibleReversalDegrees` to 0.005″ (the 0.009″ case) and to 0.02″ (the 0.011″ case); `_minimumInterval` to 5 minutes (the 60 s assertion); `speed <= 0` in `isRetrograde` (zero speed is direct); return the lower sample for the station (the direction checks of `expectWellFormed`).
- [ ] **Step 6: Commit** `feat(ZOD-CRS-001): ignore small reversals that contain no whole degree`, listing the mutations and results in the body.

---

### Task 5: Full-revolution boundaries (CRS-A2)

**Files:** Modify `split_into_segments.dart`, `split_into_segments_test.dart`, `motion_segment.dart` (doc comment).

**Interfaces:** `_extend` cuts the open segment before it returns to its start longitude, using `_travel` and `_directed` from Task 4.

```dart
/// Past this travel, a start that is no longer ahead means the body is back.
const _returnCheckDegrees = 270.0;

/// Whether the open segment's start longitude is still ahead of [sample].
bool _startAhead(LongitudeSample sample) => _directed(sample, _open.first) > 0;

void _extend(LongitudeSample next) {
  final from = _open.last;
  final travelled = _travel + _directed(from, next);
  if (travelled > _returnCheckDegrees && !_startAhead(next)) {
    // The lower sample: the last instant before the body is back at the start.
    final (last, _) = _bisect(from, next,
        (m) => m.isRetrograde == _open.first.isRetrograde && _startAhead(m));
    if (last.timeUtc != from.timeUtc) _open.add(last);
    _close(FullRevolutionBoundary(timeUtc: last.timeUtc, longitude: last.longitude), last);
    _extend(next);
    return;
  }
  _travel = travelled;
  _open.add(next);
}
```

A comment records why: the test is on the start longitude itself, so no rounding accumulates; `travelled > 270` tells the return from the start and stays clear of half a circle, where the shortest signed difference changes sign and rounding in the sum could report a return; the direction condition is defensive (it matters only if an interval held more than one sign change), and no test or mutation covers it. The doc comments state that a segment's travel is under 360°, short of it by at most one second of motion, so, for every reversal the sampling detects, it crosses each whole degree at most once, except within the two resolution limits of design section 6; a reversal shorter than 1 minute, or shorter than the body's base step with an acceleration above the body's bound, can be missed.

- [ ] **Step 1: Write the failing tests.** Every success calls `expectWellFormed`; the tests marked (C) also call `expectEveryCrossingOnce` with the analytic longitude.

  * `'the Moon is cut at every revolution'` (C): `l = 10.25 + 13t`, `v = 13`, `moon`, days 0 to 3660. 133 segments, all direct; 132 boundaries, all `FullRevolutionBoundary`; no stationary points; boundary `k` (from 1) within `k` seconds of `day(k * 360 / 13)`; `calls <= 87841 + 132 * 12`.
  * `'the Sun is cut at every revolution'` (C): `l = 10.25 + 0.9856t`, `v = 0.9856`, `sun`, days 0 to 800: 3 segments, 2 revolution boundaries.
  * `'the node is cut at every revolution, retrograde'` (C): the node port of Task 2, days 0 to 15000, analytic longitude `125.04452 - 1934.136261 * (t - 0.5) / 36525`: 3 retrograde segments, 2 revolution boundaries.
  * `'a fast retrograde body is cut at every revolution'` (C): `l = 0.5 - 3t`, `v = -3`, `jupiter`, days 0 to 300: 3 retrograde segments, 2 revolution boundaries.
  * `'loops longer than a revolution have both boundary kinds in order'` (C): `l = 10.25 + t + 450 / pi * (1 - cos(pi * t / 300))`, `v = 1 + 1.5 * sin(pi * t / 300)`, `mercury`, days 0 to 1200. Boundary kinds in order: revolution, stationary (turns retrograde), stationary (turns direct), revolution, stationary (retrograde), stationary (direct). Directions `[false, false, true, false, false, true, false]`. With `d = 300 * asin(2 / 3) / pi`, stationary points within 1 s of days `300 + d`, `600 - d`, `900 + d`, `1200 - d`.
  * `'a degree on a shared boundary belongs to one segment'` (C): `l = 10 + t`, `v = 1`, `sun`, days 0 to 400: one revolution boundary, with `signedDegreesBetween(boundary.longitude, 10)` in `(0, 0.001]`; each of the two segments lists degree 10 exactly once.
  * `'a revolution completing at the range end'`: `l = 10.25 + t`, `v = 1`, `sun`, days 0 to 360: 2 segments, one revolution boundary, the last segment ends at `range.end`.
  * `'a station near a completed revolution'` (C): `moon`, `T = 60.01`, `k = 2 * X / (T * T)`, speed `k * (T - t)`, longitude `10.25 + k * (T * t - t * t / 2)`, days 0 to 90:

    | X (travel at the station) | Boundary kinds | Directions |
    |---|---|---|
    | 360.5 | revolution, stationary | `[false, false, true]` |
    | 360.000001 (0.0036″ past) | revolution, stationary | `[false, false, true]` |
    | 359.999999 (0.0036″ short) | stationary | `[false, true]` |

  * `'an ignored reversal around a completed revolution'` (C): `mercury`, `w = 3 / 1440`, `q = 1 + w`, centre longitude `lc = 370.25 + offset` for `offset` 0 and -0.5, `c = q + (lc - 10.25) / 0.2 - (q * q / 2 - w * q)`, days 0 to `c + 5`, `s = t - c`. Speed `min(0.2, 0.2 * (s.abs() - w))`. Longitude: for `s.abs() <= q`, `lc + 0.2 * (s * s.abs() / 2 - w * s)`; for `s > q`, `lc + 0.2 * (q * q / 2 - w * q) + 0.2 * (s - q)`; for `s < -q`, `lc - 0.2 * (q * q / 2 - w * q) + 0.2 * (s + q)`. Both offsets: 2 direct segments, one revolution boundary, no stationary points.
  * `'half a circle from the start is not a revolution'`: `l = 1.5782 + 1.2t`, `v = 1.2`, `sun`, days 0 to 200: one direct segment, no boundaries. It depends on rounding: at day 150 the summed travel is just over 180 and the start is exactly antipodal. If the 180 mutation survives, change the start longitude, not the threshold.
  * `'a revolution completing just after a sample'` (C): `v = 360 / 360.000005`, `l = 10.25 + v * t`, `sun`, days 0 to 400: two segments, one revolution boundary at day 360.
  * `'a failure while cutting a revolution is returned'`: `l = 10.25 + t`, `v = 1`, `sun`, days 0 to 400; `failWhen`: the instant is not a whole multiple of 12 h from `epoch`. `SegmentSplitFailure`.

- [ ] **Step 2: Run** `dart test test/crossings`. Expected: every new test FAILS (no revolution boundaries, travel of 360 or more, or a success where a failure is required), except the 359.999999 case and the half-circle test, which already pass.
- [ ] **Step 3: Implement** the interfaces.
- [ ] **Step 4: Run** `dart test`, `dart analyze --fatal-infos .`, and `dart test test/architecture` at the root. Expected: PASS.
- [ ] **Step 5: Mutation proof**, as in Task 4 Step 5 (stage, mutate, `git restore`): remove the cut in `_extend` (the Moon test); take the upper sample of the revolution bisection (`travelOf < 360`); replace `opened is StationaryBoundary` with `opened != null` (the 360.000001 case); drop the travel recomputation after a rejoined segment (the -0.5 offset case); make `owns` include the end of every segment (the ownership tests); set `_returnCheckDegrees` to 180 (the half-circle test); remove the duplicate-sample guard `last.timeUtc != from.timeUtc` (the just-after-a-sample test).
- [ ] **Step 6: Commit** `feat(ZOD-CRS-001): cut segments at each completed revolution`, listing the mutations and results in the body.

---

### Task 6: The production port on Android

**Files:** Create `apps/astro_mobile/integration_test/segment_splitting_test.dart`.

**Interfaces:** consumes `splitIntoSegments`, `installTestSwissData()` (`support/swiss_data.dart`), and the production composition `SupportedRangeEphemeris(SwissEphemeris(source: NativeSwissCalculationSource(binding)))` (as in `apps/astro_mobile/lib/src/di/ephemeris_wiring.dart`), after `binding.setEphePath` (as in `swiss_mean_node_test.dart`). A shared check in the file asserts, per result: contiguous segments, strictly increasing sample instants within each, the direction rule per boundary kind, every sample but a closing station matching its segment, neighbouring samples within `0.7 + 0.01 / 3600`, and travel under 360°. The header comment states the run command and that the expectations come from the spike note sections 1, 4, 7 and 8.

- [ ] **Step 1: Write the tests:**

  * `'Mercury 2023: three segments around a degree passed three times'`: 2023-03-25 to 2023-06-10. Directions `[false, true, false]`; stationary points within 60 seconds of `2023-04-21T08:34:56Z` and `2023-05-15T03:16:43Z`, longitudes within `0.0003` of `45.621300` and `35.849769`; each segment has exactly one neighbouring pair straddling 40°.
  * `'Mercury 2023: no segment turns inside'`: every 10 minutes across each segment, skipping instants within 10 minutes of a station: the port's speed sign and the sign of `signedDegreesBetween` to the next instant both equal the segment's direction.
  * `'Neptune behind the Sun, 1920: the reversal is ignored'`: first assert the port's speed at `1920-08-03T23:31:18Z` is negative, and that Neptune's longitude then is more than `0.01 / 3600` degrees from a whole degree (why the reversal is ignored); then for ranges `1920-07-02T23:31:00Z` to `1920-09-01T23:31:00Z` (a grid sample lands inside) and `1920-07-01` to `1920-09-01`: one direct segment, no boundaries. Only the first range exercises the reversal rule; the second checks that the result is the same when the grid misses it.
  * `'boundary counts over the supported range equal the host scan'` (timeout 20 minutes): `SupportedDateRange.start` to `.end`, stationary points / revolution boundaries: sun 0/201, mercury 1266/0, venus 252/125, mars 188/93, jupiter 368/0, saturn 388/0, uranus 398/0, neptune 400/0, pluto 400/0, node 0/10; the Moon over 3,660 days from 2000-01-01: 0/133. Also: every stationary longitude is more than `0.0011 / 3600` degrees from a whole degree. Print per body the samples, boundaries and milliseconds per simulated year.
  * `'no whole degree lies in the 1972 time step'`: at `1972-01-01T00:00:00Z` each of the ten physical bodies is more than `0.027 / 3600` degrees from a whole degree.

- [ ] **Step 2: Run.** Start the emulator in the background (`/c/Users/user/AppData/Local/Android/Sdk/emulator/emulator -avd Pixel_9_Pro_API_36 -memory 3072`), take its id from `adb devices` (usually `emulator-5554`), record the AVD, API level and ABI, then from `apps/astro_mobile`: `flutter test integration_test/segment_splitting_test.dart -d <id>`. If `flutter test -d` refuses the device, build a debug APK with `-t` and read logcat. If the run's pub get removed tracked l10n files, `git checkout -- packages/shared_ui/lib/l10n`. Expected: PASS. A failure here is a finding: use `superpowers:systematic-debugging`; do not change an expected value or a constant without the owner.
- [ ] **Step 3: Check the test can fail:** temporarily remove the reversal rule and run with `--plain-name 'Neptune'` (so the long scan is not repeated; with the APK fallback, temporarily `skip:` the long scan instead): the first range fails with two stationary points on 1920-08-03; restore with `git restore packages/astro_core/lib`. Stop the emulator when Task 7's device run is done.
- [ ] **Step 4: Run** `dart format --output=none --set-exit-if-changed apps/astro_mobile/integration_test` and `flutter analyze` in `apps/astro_mobile`: clean.
- [ ] **Step 5: Commit** `test(ZOD-CRS-001): check segment splitting against the production port`.

---

### Task 7: Review, verification and documentation

- [ ] **Step 1:** Independent whole-branch code review by a fresh reviewer (`superpowers:requesting-code-review`) of the implementation; resolve important findings test-first.
- [ ] **Step 2:** `superpowers:verification-before-completion`, from the root, one process at a time: `dart run melos run lint`, `dart run melos run test`, the device test of Task 6, `git status --short` (only `grep.exe.stackdump` untracked). Record commands, counts and the commit.
- [ ] **Step 3:** In the task file tick acceptance criteria 2 to 5 (criteria text unchanged during implementation), leave criterion 1 unticked, which ZOD-CRS-002 closes, and set the status to In Progress, not Done; update `TASKS.md` to match, and update `docs/PROGRESS.md`: under Current Task (not Completed Tasks), the task as implemented and verified with criterion 1 open, and its evidence; the Architecture Convention "split ranges with `splitIntoSegments`; never re-derive stations or revolution cuts; assign a crossing by the samples that bracket it, the later one excluded (design section 9), and use `MotionSegment.owns` only for exact instants"; the Technical Decisions of design sections 3, 4.4, 6 and 7; the hand-offs of design section 9; an open, unassigned item ("the acceleration bounds, boundary counts and resolution margins are unverified on the astronomy-engine backup"); the measured time per simulated year (for ZOD-NFR-004); and the next recommendation, which states that the splitter satisfies ZOD-CRS-002's dependency, that ZOD-CRS-002 closes ZOD-CRS-001, and that the owner chooses between merging this branch first and a stacked branch.
- [ ] **Step 4:** Commit on the task branch. Do not push or open a PR until the owner asks; never merge.

## Acceptance Criteria Coverage

| Criterion | Evidence |
|---|---|
| All three crossings of a degree passed three times | Three segments (direct, retrograde, direct) each containing the degree: Task 2 triple-crossing test; Task 6 Mercury 2023. Stays unticked until ZOD-CRS-002 finds the crossing moments |
| Stationary points stored and retrievable | `SegmentSplitSuccess.stationaryPoints` (Tasks 1, 2, 6) |
| No speed-sign change inside a segment (reversals under 0.01″ with no whole degree excepted; subject to the sampling limit in the task Notes) | `expectWellFormed` (Tasks 2 to 5); Task 6 ten-minute check and whole-range scan |
| At most one crossing of any whole degree per segment, with the three named exceptions; two distinct boundary kinds; a revolution is not a stationary point | Travel under 360° in every test; `expectEveryCrossingOnce` (Tasks 2 and 5); the types test; the containing-a-degree reversal tests (Task 4); Task 6 counts and resolution margins |
| No crossing duplicated or lost at a shared boundary | Ownership tests (Tasks 1 and 2); `expectEveryCrossingOnce`; the shared-boundary degree test (Task 5) |

## Risks

* The acceleration bounds come from Swiss Ephemeris on a host build. The backup source was not measured; Task 6 covers the primary source only. iOS is not verified.
* A reversal that the sampling cannot detect (shorter than the base step with an acceleration above the bound, or shorter than 1 minute) can be missed; if it held a whole degree, one segment would cross it three times. The only such reversal found from 1900 to 2100, by sampled scans, holds none.
* The resolution limits of design section 6 are clear of every whole degree by measurement, not by construction.
* The whole-range device scan makes about 1.3 million port calls; if the emulator exceeds the timeout, report it (it also informs ZOD-NFR-004) instead of narrowing the range.

## Plan review

### Round 1 (2026-11-28, `plan-reviewer`): needs user decision; no Critical finding

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | Wrong RED expectation in Task 3 | Applied |
| I2 | Important | The mutation restore check could not pass | Applied |
| I3 | Important | Commits without lint and test | Applied (Global Constraints) |
| I4 | Important | The isolate test would fail with `expect` inside the isolate | Applied |
| I5 | Important | Underspecified test setups; the bisection-failure test lost its path | Applied |
| I6 | Important | The ignored size and the halving floor were not pinned | Applied |
| I7 | Important | Overlap with ZOD-EPH-005 on the retrograde rule unstated | Applied |
| M1 to M8, M10 to M13 | Minor | Wrap and range-end reversal tests, device setup and tolerance, wording | Applied |
| M9 | Minor | Derived types lack validation and equality | Applied differently: the plan states why |
| U1 | Needs user decision | CRS-A2 "at most one crossing" does not hold for segments over one revolution | Decided: full-revolution boundaries, distinct from stationary ones (task Notes, design section 3) |

### Round 2 (2026-11-28, `plan-reviewer`, on `7d58f58..2385ee5`): needs user decision

Round 1's findings were judged resolved. The reviewer simulated the revised algorithm and tests.

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | The reversal rule compared longitudes modulo 360° and could drop a leg of almost a full circle | Applied: judged by the segment's travel; new test and mutation |
| C2 | Critical | A false revolution boundary could appear at half a circle | Applied: the return is checked past 270°; new test and mutation |
| I1 | Important | "Keep a result only if `owns` accepts it" could lose a crossing within tolerance of a boundary | Applied: CRS-002 hand-off, `owns` comment, convention |
| I2 | Important | The device test did not check the ignored reversal's margin | Applied |
| M1 to M6 | Minor | Duplicate-sample guard untested; wording; APK fallback | Applied |
| U1 | Needs user decision | Inside the resolution limits (design section 6) the ephemeris can pass a whole degree more than once within one segment, while acceptance criterion 4 states no exception | Decided: option (b) below |

**U1, decided (2026-11-28): option (b)** (applied in `494f2a3`), with the other two limits named in acceptance criterion 4. Options considered: (a) keep the algorithm and add the exception to criterion 4 (no whole degree lies in any limit for the primary source, 1900 to 2100, by sampled measurement; the backup is unmeasured); (b) also ignore a reversal under 0.01″ only when no whole degree lies between the two stations, which closes that limit by construction and leaves the 0.0011″ and 1972 limits under (a)'s wording; (c) close all three by construction, with stations at the longitude extremum and a further boundary at the 1972 step. The reviewer recommends (b).

### Revision cycle for U1, round 1 (2026-11-29, `plan-reviewer`, on `2385ee5..494f2a3`): approve after corrections

The reviewer simulated the revised algorithm and tests; the previous round's findings were judged resolved.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | The whole-degree check could round an exactly whole station below itself | Applied: compares floors and exact values |
| I2 | Important | Planned doc comments omitted the 1972 limit and used a stale term | Applied |
| M1 to M6 | Minor | Rounding dependence of a fixture, three unqualified statements, a single-sample segment in the CRS-002 hand-off, the travel recomputation in the snippet, a task note | Applied |

### Revision cycle for U1, round 2 (2026-11-29, `plan-reviewer`, on `494f2a3..015cec2`): approve after corrections

| ID | Severity | Finding | Done |
|---|---|---|---|
| R2-I1 | Important | The both-ends-included clauses were called untestable but can be tested | Applied: a test and two mutations |
| R2-M1, R2-M2 | Minor | One unqualified statement; wording of the planned doc comments, including the sampling limit | Applied |

No open items. These two corrections were made after the cycle's last round; the reviewer had simulated the new test's behaviour and its mutations.

### Revision cycle for the approval wording, round 1 (2026-11-29, `plan-reviewer`, on `5c72ff8..5fab9cd`): needs user decision

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | No task was named to close ZOD-CRS-001 | Applied: ZOD-CRS-002 note and design hand-off |
| I2 | Important | The blocker entry presupposed the answer and was incomplete | Applied with D1's decision |
| M1 to M4 | Minor | Stale and unqualified wording; Task 7 details | Applied |
| D1 | Needs user decision | ZOD-CRS-002 depends on ZOD-CRS-001, which it closes | Decided: the implemented, verified and reviewed splitter satisfies the dependency |
| D2 | Needs user decision | A task note applies the sampling limit to criterion 3 | Decided: kept; criterion text unchanged |

### Revision cycle for the approval wording, round 2 (2026-11-29, `plan-reviewer`, on `5fab9cd..0afea74`): approve

No Critical or Important finding. Three Minor wording items, applied. No open items.
