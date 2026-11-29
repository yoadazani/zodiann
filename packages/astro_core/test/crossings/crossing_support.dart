// ZOD-CRS-002 test support: splitting and solving synthetic motions.
import 'package:astro_core/astro_core.dart';
import 'package:test/test.dart';

import 'function_port.dart';

/// Splits `[from, to]` days and requires success. It checks no invariant: some
/// synthetic motions break those of a real body on purpose.
SegmentSplitSuccess splitDays(
  EphemerisPort port,
  Body body,
  double from,
  double to, {
  Duration? maxStep,
}) {
  final result = splitIntoSegments(
    port,
    body,
    UtcRange(day(from), day(to)),
    maxStep: maxStep,
  );
  expect(result, isA<SegmentSplitSuccess>());
  return result as SegmentSplitSuccess;
}

/// The events of a search that must succeed.
List<CrossingEvent> eventsIn(CrossingSearchResult result) {
  expect(result, isA<CrossingSearchSuccess>(), reason: '$result');
  return (result as CrossingSearchSuccess).events;
}

/// Splits `[from, to]` days and returns the events found.
List<CrossingEvent> eventsOf(
  EphemerisPort port,
  Body body,
  double from,
  double to, {
  Set<int>? degrees,
  Duration? maxStep,
  LeapSecondTable? leapSeconds,
}) => eventsIn(
  findDegreeCrossings(
    port,
    splitDays(port, body, from, to, maxStep: maxStep),
    degrees: degrees,
    leapSeconds: leapSeconds,
  ),
);

/// Requires a crossing of [degree] within a second of [atDay], on the degree and
/// owned by its segment.
void expectCrossing(
  CrossingEvent event,
  int degree,
  double atDay, {
  required bool retrograde,
  bool touch = false,
}) {
  expect(event, isA<DegreeCrossing>(), reason: '$event');
  final crossing = event as DegreeCrossing;
  final reason = '$crossing, expected near ${day(atDay)}';
  expect(crossing.degree, degree, reason: reason);
  expect(
    crossing.timeUtc.difference(day(atDay)).abs(),
    lessThanOrEqualTo(const Duration(seconds: 1)),
    reason: reason,
  );
  expect(
    signedDegreesBetween(degree.toDouble(), crossing.longitude).abs(),
    lessThanOrEqualTo(0.01 / 3600),
    reason: reason,
  );
  expect(crossing.retrograde, retrograde, reason: reason);
  expect(crossing.touch, touch, reason: reason);
  expect(crossing.segment.owns(crossing.timeUtc), isTrue, reason: reason);
}

/// A leap-second table with an entry at each `(day, TAI - UTC)`.
LeapSecondTable testTable(List<(double, int)> entries) => LeapSecondTable(
  steps: [
    for (final (at, seconds) in entries)
      LeapSecondStep(from: day(at), taiMinusUtcSeconds: seconds),
  ],
  validUntil: day(10000),
  source: 'test',
  bulletin: 'test',
);

/// A port whose clock steps: from day `at` on, the motion [base] is read
/// `seconds` later, for each `(at, seconds)` in [steps].
FunctionPort steppedPort(
  double Function(double d) base,
  double Function(double d) speed,
  List<(double, double)> steps, {
  bool Function(DateTime utc)? failWhen,
}) => FunctionPort(
  longitude: (d) {
    var offset = 0.0;
    for (final (at, seconds) in steps) {
      if (d >= at) offset += seconds / 86400;
    }
    return base(d + offset);
  },
  speed: speed,
  failWhen: failWhen,
);

/// Straight lines between `(day, longitude)` points, held flat outside them.
double Function(double d) straightLines(List<(double, double)> points) => (d) {
  if (d <= points.first.$1) return points.first.$2;
  for (var i = 1; i < points.length; i++) {
    final (from, low) = points[i - 1];
    final (to, high) = points[i];
    if (d <= to) return low + (high - low) * ((d - from) / (to - from));
  }
  return points.last.$2;
};
