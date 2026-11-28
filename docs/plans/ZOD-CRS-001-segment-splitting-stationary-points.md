# ZOD-CRS-001 Segment Splitting at Stationary Points: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential: every task builds on the previous one in the same two files) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A pure function in `astro_core` that cuts a UTC range for one body into one-direction segments and returns the stationary points.

**Architecture:** Walk the range on a per-body base step through the `EphemerisPort`; halve an interval where the longitude moved too far or the speed can reach zero; bisect each speed sign change to one second; drop reversals below the solver's precision. The output keeps its samples, so ZOD-CRS-002 can bracket whole degrees without asking the port again.

**Tech Stack:** Dart (pure, `package:test`), `integration_test` for the Android device run.

**Spec:** [design](../superpowers/specs/2026-11-28-zod-crs-001-segment-splitting-design.md). Measurements: [spike note](../spikes/ZOD-CRS-001-station-scan.md). Task: [ZOD-CRS-001](../development/computation-engine/ZOD-CRS-001-implement-segment-splitting-at-stationary-points.md). Product specification: "Degree crossings", CRS-A1, CRS-A2, CRS-A4, R-1.

## Global Constraints

* `astro_core` stays pure Dart (ARCH-2); synchronous, no mutable global state, the port passed in (isolate-safe).
* Only `EphemerisPort.position()` is called, the node included; the raw mean-node API is never named in `lib/` (node-bypass guard).
* Retrograde is `speed < 0`; zero and -0.0 are direct. The speed is never differenced from positions.
* A port failure is returned unchanged; it is never skipped or approximated.
* The product's date limits are not restated (`SupportedRangeEphemeris` owns them).
* No node moves more than **0.7°** between neighbouring samples (plus 0.01″ across an ignored reversal).
* Intervals are halved down to **1 minute**; stations are bisected to **1 second**; reversals under **0.01″** are ignored.
* Base step and near-station acceleration bound (deg/day²): Moon 1 h, 0; Mercury 6 h, 0.3; Venus 12 h, 0.065; Sun 12 h, 0; Mars 12 h, 0.023; Jupiter 1 day, 0.0055; Saturn 1 day, 0.003; Uranus 1 day, 0.0015; Neptune 1 day, 0.001; Pluto 1 day, 0.001; node 1 day, 0.
* Derived results are never persisted. No new dependencies.
* Test expectations are independent: analytic formulas on the host, JPL Horizons literals and the hourly scan counts on the device.

Shell setup for every command below (Git Bash, repository root):

```bash
export PATH=/c/Users/user/fvm/versions/3.50.0/bin:$PATH
```

## Review Focus

1. A range that starts or ends exactly on a station: well-formed segments, a sliver or single-sample segment allowed, no crash (Task 2).
2. A grid sample falling inside, or outside, a reversal under 0.01″: the same stations either way (Task 4).
3. A port failure on a halved or bisected instant, not only on a grid instant: the failure is returned (Tasks 2 and 3).
4. A range running past the product's supported end: `OutsideSupportedRange`, no partial result (Task 2).
5. The largest query, the Moon over 3,660 days: one call per hour, nothing extra, and a result that can leave an isolate (Task 2).

## File Structure

| File | Responsibility |
|---|---|
| `packages/astro_core/lib/src/ephemeris/angles.dart` (modify) | add `signedDegreesBetween` |
| `packages/astro_core/lib/src/crossings/motion_segment.dart` (create) | the result types |
| `packages/astro_core/lib/src/crossings/split_into_segments.dart` (create) | the algorithm and its constants |
| `packages/astro_core/lib/astro_core.dart` (modify) | export both |
| `packages/astro_core/test/crossings/function_port.dart` (create) | analytic port and shared invariants |
| `packages/astro_core/test/crossings/motion_segment_test.dart` (create) | type invariants |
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
  bool get isRetrograde; // speed < 0
}

final class MotionSegment {
  /// Throws ArgumentError if [samples] is empty. Keeps an unmodifiable copy.
  MotionSegment({required bool retrograde, required List<LongitudeSample> samples});
  LongitudeSample get start; // samples.first
  LongitudeSample get end; // samples.last
}

final class StationaryPoint {
  /// Throws ArgumentError if [timeUtc] is not UTC.
  StationaryPoint({required DateTime timeUtc, required double longitude, required bool turnsRetrograde});
}

sealed class SegmentSplitResult {}

final class SegmentSplitSuccess extends SegmentSplitResult {
  // body, segments, stationaryPoints; both lists unmodifiable copies.
  SegmentSplitSuccess({required Body body, required List<MotionSegment> segments, required List<StationaryPoint> stationaryPoints});
}

final class SegmentSplitFailure extends SegmentSplitResult {
  const SegmentSplitFailure(EphemerisFailure failure);
}
```

Doc comments state the segment's promise and its three limits, copied from design section 5, and that the types are derived and never persisted.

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

`motion_segment_test.dart`: `'a sample and a station reject a local instant'` (`DateTime(2000)` → `throwsArgumentError`); `'zero and -0.0 speed are direct, a negative speed is retrograde'` (speeds `0.0`, `-0.0`, `-1e-12` → `false, false, true`); `'a segment rejects no samples'`; `'the lists are copies that cannot be changed'` (mutating the source list leaves the segment unchanged; `segment.samples.add` and `success.segments.add` throw `UnsupportedError`).

- [ ] **Step 2: Run** `cd packages/astro_core && dart test test/ephemeris/angles_test.dart test/crossings/motion_segment_test.dart`. Expected: FAIL, names undefined.
- [ ] **Step 3: Implement** the interfaces. `signedDegreesBetween` is `normalizeDegrees(to - from + 180) - 180`.
- [ ] **Step 4: Run** the same command: PASS. Then `dart analyze --fatal-infos .`: no issues.
- [ ] **Step 5: Commit** `feat(ZOD-CRS-001): add the segment result types`.

---

### Task 2: Walk the range and find sign changes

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

/// A port made of two functions of days since [epoch]; [longitude] may leave [0, 360).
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
```

`expectWellFormed` asserts: the first segment starts at `range.start` and the last ends at `range.end`; `segments.length == stationaryPoints.length + 1`; segment `i` ends and segment `i + 1` starts at station `i`'s instant; sample instants strictly increase within a segment; neighbouring segments have opposite directions; every sample except a closing station has `isRetrograde == segment.retrograde`; neighbouring samples differ by at most `0.7 + 0.01 / 3600` degrees by `signedDegreesBetween`.

The reference loop used by several tests (`a = 10.1`, `b = 30.3`, `k = 0.005`):

```dart
double loopSpeed(double t) => k * (t - a) * (t - b);
double loopLongitude(double t) => 40.5 + k * (t * t * t / 3 - (a + b) * t * t / 2 + a * b * t);
```

- [ ] **Step 1: Write the failing tests** (each also calls `expectWellFormed`):

| Test | Setup | Assertions |
|---|---|---|
| `'one direction gives one segment that spans the range'` | `l = 10 + 0.5t`, `v = 0.5`, `jupiter`, days 0 to 2.5 | one direct segment, no stations, samples at days 0, 1, 2, 2.5 |
| `'each body is walked at its base step'` | `v = 0.5`, every `Body`, days 0 to 2 | the gap between the first two samples is: moon 1 h; mercury 6 h; sun, venus, mars 12 h; jupiter, saturn, uranus, neptune, pluto, node 24 h |
| `'a triple crossing is split at both stations'` | reference loop, `mercury`, days 0 to 40 | directions `[false, true, false]`; `turnsRetrograde` `[true, false]`; stations within 1 s of `day(10.1)`, `day(30.3)`; station longitudes `closeTo(loopLongitude(a or b), 1e-9)`; in each segment exactly one neighbouring pair straddles 44°; `port.calls < 400` |
| `'motion across 360 stays small'` | `l = 359 + t`, `v = 1`, `mars`, days 0 to 2 | one direct segment; first longitude 359, last 1 |
| `'retrograde motion across 0 is one segment'` | `l = 1 - 0.3t`, `v = -0.3`, `mars`, days 0 to 8 | one retrograde segment |
| `'a fast body is halved until no step exceeds 0.7 degrees'` | `v = 3`, `jupiter`, days 0 to 2 | well-formed; more than 3 samples |
| `'a zero speed is direct'` | constant longitude, speed `0.0`, then `-0.0`, `sun`, days 0 to 1 | one direct segment, no stations |
| `'a range starting on a station'` | reference loop, days 10.1 to 35 | directions `[false, true, false]`; the first segment lasts at most 1 s |
| `'a range ending on a station'` | reference loop, days 0 to 30.3 | two stations; the last segment is direct with exactly one sample at `range.end` |
| `'a single instant gives one segment and one call'` | reference loop, days 5 to 5 | one segment, one sample, `calls == 1` |
| `'maxStep shortens the step and finds the same stations'` | reference loop, `maxStep` 1 h, then 10 days | with 1 h: first sample gap 1 h, stations within 1 s of the default run's; with 10 days: the same sample instants as the default run |
| `'maxStep must be positive'` | `Duration.zero`, `Duration(hours: -1)` | `throwsArgumentError` |
| `'a failure on a grid instant is returned'` | `failWhen: !utc.isBefore(day(5))` | `SegmentSplitFailure` whose failure is `OutOfCoveredRange` with `requested == day(5)` |
| `'a failure while bisecting is returned'` | reference loop; `failWhen`: the instant is not a whole multiple of 6 h from `epoch` | `SegmentSplitFailure` |
| `'past the supported end the failure is returned'` | `SupportedRangeEphemeris(port)`, `SupportedDateRange.end - 2 days` to `+ 2 days` | failure `isA<OutsideSupportedRange>()` |
| `'the node is one retrograde segment'` | a test port `with MeanAscendingNodeFormula` whose `position` returns `meanAscendingNode`, days 0 to 30 | one retrograde segment, no stations |
| `'a time-scale step adds no station'` | `v = 1`, `l = 10 + t + (t >= 1 ? j : 0)` for `j = 1e-5` and `-1e-5`, `mars`, days 0 to 2 | one direct segment, no stations |
| `'the largest query asks once per hour'` | `v = 13`, `moon`, days 0 to 3660 | `calls == 87841` |
| `'the result can leave an isolate'` | `await Isolate.run(() => split(<loop port built inside>, ...))` | two stations |

- [ ] **Step 2: Run** `dart test test/crossings` in `packages/astro_core`. Expected: FAIL, `splitIntoSegments` undefined.
- [ ] **Step 3: Implement.** A private `_Splitter` holding the port, body, the body's `({Duration step, double accelerationBound})` from one exhaustive `switch` (bounds are used from Task 3), the open segment's samples, the closed segments and the stations. A port failure is thrown as a private exception and returned as `SegmentSplitFailure`. The grid starts at `range.start`; its last instant is `range.end`. The core, which the tests do not fully determine:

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
    final station = _bisect(a, b); // the first sample with b's direction
    _turn(station);
    if (station.timeUtc == b.timeUtc) return;
  }
  _open.add(b);
}

void _turn(LongitudeSample station) {
  _closed.add(MotionSegment(retrograde: _open.first.isRetrograde, samples: [..._open, station]));
  _stations.add(StationaryPoint(timeUtc: station.timeUtc, longitude: station.longitude, turnsRetrograde: station.isRetrograde));
  _open = [station];
}
```

In this task `_needsHalving` is only the motion rule: `signedDegreesBetween(a.longitude, b.longitude).abs() > _maxMotionDegrees`. `_bisect` halves `[a, b]` while it is longer than `_stationTolerance` and returns the upper sample. The doc comment of `splitIntoSegments` states the grid, the three rules, the station convention and the failure behaviour.

- [ ] **Step 4: Run** `dart test` and `dart analyze --fatal-infos .` in the package, then `dart test test/architecture` at the root. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-CRS-001): split a range into segments at speed sign changes`.

---

### Task 3: Dense sampling where the speed can reach zero (R-1)

**Files:** Modify `split_into_segments.dart`, `split_into_segments_test.dart`.

**Interfaces:** no new names. `_needsHalving` becomes: the motion rule, or `a.speed.abs() + b.speed.abs() <= accelerationBound * length in days`. A comment records why: if a speed with `|dv/dt| <= bound` is zero anywhere in the interval, the sum cannot exceed `bound * length`.

The V-shaped loop (`s = t - c`): speed `A * (s.abs() - w)`, longitude `40 + A * (s * s.abs() / 2 - w * s)`. It is retrograde for `|s| < w` and reverses `A * w²` degrees.

- [ ] **Step 1: Write the failing tests:**

  * `'a loop narrower than the base step is found'`: `mercury`, `A = 0.2`, `c = 1.125`, `w = 1 / 24`, days 0 to 3. Directions `[false, true, false]`, stations within 1 s of `day(c - w)` and `day(c + w)`, `calls < 200`.
  * `'every planet's loop is found at its measured acceleration'`, one case per row: `h` is the base step, `c = 1 + 0.3 * h`, `w = sqrt(0.05 / 3600 / A)`, days 0 to 3; two stations within 1 s of `day(c ∓ w)`.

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

- [ ] **Step 2: Run** `dart test test/crossings`. Expected: the two loop tests FAIL (no stations found).
- [ ] **Step 3: Implement** the second rule.
- [ ] **Step 4: Run** `dart test`: PASS, including Task 2's call bounds.
- [ ] **Step 5: Commit** `feat(ZOD-CRS-001): sample densely where the speed can reach zero`.

---

### Task 4: Ignore reversals under 0.01″

**Files:** Modify `split_into_segments.dart`, `split_into_segments_test.dart`.

**Interfaces:** `_turn` first compares the new station with the one that opened the current segment:

```dart
if (_stations.isNotEmpty &&
    signedDegreesBetween(_stations.last.longitude, station.longitude).abs() < _negligibleReversalDegrees) {
  // Undo the last turn: rejoin the segment before it, without the samples that moved the other way.
  final before = _closed.removeLast().samples;
  _stations.removeLast();
  _open = [...before.sublist(0, before.length - 1), station];
  return;
}
```

`_negligibleReversalDegrees = 0.01 / 3600`. The doc comment records the rule, the Neptune 1920-08-03 case, and that a range starting or ending inside such a reversal reports the one station it contains.

- [ ] **Step 1: Write the failing tests** (V-shaped loop, `A = 0.2`, days 0 to 3; "small" is `w = 3 / 1440`, which reverses 0.0031″):

  * `'a reversal under 0.01 arcseconds is ignored wherever the grid falls'`: small; bodies `sun` (no dense sampling) and `mercury`; `c = 1` (on the grid) and `c = 1.125` (between samples). Every case: one direct segment, no stations, no retrograde sample.
  * `'the same in retrograde motion'`: speed and longitude negated about 40, `c = 1`, `sun`: one retrograde segment, no stations.
  * `'a reversal over 0.01 arcseconds is kept'`: `w = 8 / 1440` (0.022″), `mercury`, `c = 1`: two stations.
  * `'a range starting inside a small reversal reports its one station'`: small, `c = 1`, days 1 to 3: directions `[true, false]`, one station within 1 s of `day(c + w)`.
  * `'a small reversal after a real station leaves it'`: `sun`, small `w`, days 0 to 4. With `t1 = 2 - w / 2` and `s = t - 3`: for `t < t1`, speed `0.2 * (1 - t)` and longitude `40 + 0.2 * (t - t * t / 2)`; from `t1`, speed `-0.2 * (s.abs() - w)` and longitude `C - 0.2 * (s * s.abs() / 2 - w * s)`, with `C` making the longitude continuous at `t1`. One station within 1 s of `day(1)`, directions `[false, true]`.

- [ ] **Step 2: Run** `dart test test/crossings`. Expected: the first, second and fifth tests FAIL with two extra stations.
- [ ] **Step 3: Implement** the rule.
- [ ] **Step 4: Run** `dart test`, `dart analyze --fatal-infos .`, and `dart test test/architecture` at the root. Expected: PASS.
- [ ] **Step 5: Mutation proof** (one at a time, observe the named failure, restore; `git diff --stat` shows no change afterwards): remove the motion rule (the fast-body test); remove the near-zero rule (the loop tests); set Neptune's bound to 0.0003 (its case); remove the reversal rule (the small-reversal tests); `speed <= 0` in `isRetrograde` (zero speed is direct); return `b` from `_bisect` (station instants).
- [ ] **Step 6: Commit** `feat(ZOD-CRS-001): ignore reversals below the solver precision`, listing the mutations and results in the body.

---

### Task 5: The production port on Android

**Files:** Create `apps/astro_mobile/integration_test/segment_splitting_test.dart`.

**Interfaces:** consumes `splitIntoSegments`, `installTestSwissData()` (`support/swiss_data.dart`), and the production composition `SupportedRangeEphemeris(SwissEphemeris(source: NativeSwissCalculationSource(binding)))` after `binding.setEphePath`, as in `swiss_mean_node_test.dart`. The header comment states the run command and that the expectations come from the spike note sections 1, 4 and 7.

- [ ] **Step 1: Write the tests:**

  * `'Mercury 2023: three segments around a degree passed three times'`: 2023-03-25 to 2023-06-10. Directions `[false, true, false]`; stations within 5 minutes of `2023-04-21T08:34:56Z` and `2023-05-15T03:16:43Z`, longitudes within `0.0003` of `45.621300` and `35.849769`; each segment has exactly one neighbouring pair straddling 40°.
  * `'Mercury 2023: no segment turns inside'`: every 10 minutes across each segment, skipping instants within 10 minutes of a station: the port's speed sign and the sign of `signedDegreesBetween` to the next instant both equal the segment's direction.
  * `'Neptune behind the Sun, 1920: the reversal is ignored'`: first assert the port's speed at `1920-08-03T23:31:18Z` is negative; then for ranges `1920-07-02T23:31:00Z` to `1920-09-01T23:31:00Z` (a grid sample lands inside) and `1920-07-01` to `1920-09-01`: one direct segment, no stations.
  * `'station counts over the supported range equal the hourly scan'` (timeout 20 minutes): `SupportedDateRange.start` to `.end`: sun 0, mercury 1266, venus 252, mars 188, jupiter 368, saturn 388, uranus 398, neptune 400, pluto 400, node 0; the Moon over 3,660 days from 2000-01-01: 0. For each result: stations alternate direction, every sample but a closing station matches its segment, neighbouring samples within `0.7 + 0.01 / 3600`. Print per body the samples, stations and milliseconds per simulated year.

- [ ] **Step 2: Run** from `apps/astro_mobile` on the `Pixel_9_Pro_API_36` emulator: `flutter test integration_test/segment_splitting_test.dart -d <id>`. Expected: PASS. A failure here is a finding: use `superpowers:systematic-debugging`; do not change an expected value or a constant without the owner.
- [ ] **Step 3: Check the test can fail:** temporarily remove the reversal rule and run the Neptune test (fails with two stations on 1920-08-03); restore.
- [ ] **Step 4: Run** `dart format --output=none --set-exit-if-changed apps/astro_mobile/integration_test` and `flutter analyze` in `apps/astro_mobile`: clean.
- [ ] **Step 5: Commit** `test(ZOD-CRS-001): check segment splitting against the production port`.

---

### Task 6: Review, verification and documentation

- [ ] **Step 1:** Independent whole-branch code review by a fresh reviewer (`superpowers:requesting-code-review`) of the implementation; resolve important findings test-first.
- [ ] **Step 2:** `superpowers:verification-before-completion`, from the root: `dart run melos run lint`, `dart run melos run test`, the device test of Task 5, `git status --short` (only `grep.exe.stackdump` untracked). Record commands, counts and the commit.
- [ ] **Step 3:** Tick the three acceptance criteria and set the status in the task file (criteria text unchanged; the Notes say how 1 and 3 are read), update `TASKS.md`, and update `docs/PROGRESS.md`: completed task and evidence, the Architecture Convention "split ranges with `splitIntoSegments`; never re-derive stations", the Technical Decisions of design sections 4.4 and 6, the hand-offs of design section 8, the measured time per simulated year (for ZOD-NFR-004), and the next recommendation.
- [ ] **Step 4:** Commit, push, open the PR, record its link (workflow Section 8).

## Acceptance Criteria Coverage

| Criterion | Evidence |
|---|---|
| All three crossings of a degree passed three times | Three segments (direct, retrograde, direct) each containing the degree: Task 2 triple-crossing test; Task 5 Mercury 2023. The crossing moments are ZOD-CRS-002's |
| Stationary points stored and retrievable | `SegmentSplitSuccess.stationaryPoints` (Tasks 1, 2, 5) |
| No segment contains an internal speed-sign change | `expectWellFormed` (Tasks 2 to 4); Task 5 ten-minute check and whole-range scan; reversals under 0.01″ excepted (task Notes) |

## Risks

* The acceleration bounds come from Swiss Ephemeris on a host build. The backup source was not measured; Task 5's counts cover the primary source only. iOS is not verified.
* A reversal shorter than the base step whose acceleration exceeds the bound would be missed. The only one found from 1900 to 2100 is below the ignored size.
* The whole-range device scan makes about 1.3 million port calls; if the emulator exceeds the timeout, report it (it also informs ZOD-NFR-004) instead of narrowing the range.
