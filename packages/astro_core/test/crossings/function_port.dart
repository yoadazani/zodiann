// ZOD-CRS-001 test support: a port made of analytic functions, the invariants
// every split must satisfy, and an independent oracle of degree crossings.
import 'package:astro_core/astro_core.dart';
import 'package:test/test.dart';

/// Day 0 of the analytic functions.
final epoch = DateTime.utc(2000);

/// The instant [d] days after [epoch].
DateTime day(double d) => epoch.add(
  Duration(microseconds: (d * Duration.microsecondsPerDay).round()),
);

/// Days from [epoch] to [t].
double daysOf(DateTime t) =>
    t.difference(epoch).inMicroseconds / Duration.microsecondsPerDay;

/// A port made of two functions of days since [epoch]; [longitude] may leave
/// [0, 360): the port answers `normalizeDegrees(longitude(daysOf(utc)))`.
final class FunctionPort implements EphemerisPort {
  FunctionPort({
    required this.longitude,
    required this.speed,
    this.failWhen,
    this.covered,
  });

  final double Function(double d) longitude;
  final double Function(double d) speed;

  /// Instants answered with [OutOfCoveredRange].
  final bool Function(DateTime utc)? failWhen;

  /// The [coveredRange] to claim, 1800 to 2400 when null.
  final UtcRange? covered;

  /// The number of [position] calls.
  int calls = 0;

  @override
  UtcRange get coveredRange =>
      covered ?? UtcRange(DateTime.utc(1800), DateTime.utc(2400));

  @override
  EphemerisResult position(Body body, DateTime utc) {
    if (!utc.isUtc) {
      throw ArgumentError.value(utc, 'utc', 'must be a UTC DateTime');
    }
    calls++;
    if (failWhen?.call(utc) ?? false) {
      return OutOfCoveredRange(requested: utc, covered: coveredRange);
    }
    final d = daysOf(utc);
    return EphemerisSuccess(
      EclipticPosition(
        longitude: normalizeDegrees(longitude(d)),
        speed: speed(d),
      ),
    );
  }

  @override
  EclipticPosition meanAscendingNode(DateTime utc) =>
      throw UnsupportedError('not used');
}

/// Splits `[from, to]` days, requires success and checks the invariants.
SegmentSplitSuccess split(
  EphemerisPort port,
  Body body,
  double from,
  double to, {
  Duration? maxStep,
}) {
  final range = UtcRange(day(from), day(to));
  final result = splitIntoSegments(port, body, range, maxStep: maxStep);
  expect(result, isA<SegmentSplitSuccess>());
  final success = result as SegmentSplitSuccess;
  expectWellFormed(success, range);
  return success;
}

/// The segment's travel in its own direction, in degrees: the sum of the signed
/// angles between neighbouring samples, negated when retrograde.
double travelOf(MotionSegment segment) {
  var sum = 0.0;
  for (var i = 1; i < segment.samples.length; i++) {
    sum += signedDegreesBetween(
      segment.samples[i - 1].longitude,
      segment.samples[i].longitude,
    );
  }
  return segment.retrograde ? -sum : sum;
}

/// The invariants every success must satisfy.
void expectWellFormed(SegmentSplitSuccess result, UtcRange range) {
  const maxMotion = 0.7 + 0.01 / 3600;
  final segments = result.segments;
  expect(segments.first.start.timeUtc, range.start);
  expect(segments.last.end.timeUtc, range.end);

  for (var i = 0; i < segments.length; i++) {
    final segment = segments[i];
    final samples = segment.samples;
    final boundary = segment.closingBoundary;
    for (var j = 0; j < samples.length; j++) {
      final sample = samples[j];
      final where = 'segment $i, sample $j at ${sample.timeUtc}';
      if (j > 0) {
        if (!sample.timeUtc.isAfter(samples[j - 1].timeUtc)) {
          fail('$where: instants do not increase');
        }
        final motion = signedDegreesBetween(
          samples[j - 1].longitude,
          sample.longitude,
        ).abs();
        if (motion > maxMotion) fail('$where: moved $motion degrees');
      }
      final closingStation =
          boundary is StationaryBoundary && j == samples.length - 1;
      if (!closingStation && sample.isRetrograde != segment.retrograde) {
        fail('$where: direction differs from the segment');
      }
      final next = i + 1 < segments.length ? segments[i + 1] : null;
      final shared = boundary != null && j == samples.length - 1;
      if (segment.owns(sample.timeUtc) == shared) {
        fail('$where: wrong owner');
      }
      if (shared && !next!.owns(sample.timeUtc)) {
        fail('$where: the later segment does not own the boundary');
      }
    }
    expect(travelOf(segment), lessThan(360), reason: 'segment $i');
    if (boundary == null) {
      expect(i, segments.length - 1);
      continue;
    }
    final next = segments[i + 1];
    expect(next.start.timeUtc, boundary.timeUtc);
    expect(next.start.longitude, boundary.longitude);
    expect(segment.end.longitude, boundary.longitude);
    switch (boundary) {
      case StationaryBoundary():
        expect(next.retrograde, !segment.retrograde, reason: 'segment $i');
        expect(boundary.turnsRetrograde, next.retrograde);
      case FullRevolutionBoundary():
        expect(next.retrograde, segment.retrograde, reason: 'segment $i');
        expect(travelOf(segment), greaterThan(359.999), reason: 'segment $i');
    }
  }
}

/// The whole degrees (0 to 359) passed along [unwrapped] longitudes, in order:
/// between neighbours, from the earlier value up to, not including, the later
/// one; the last value too when [includeLast].
List<int> _degreesAlong(List<double> unwrapped, {required bool includeLast}) {
  final degrees = <int>[];
  for (var i = 1; i < unwrapped.length; i++) {
    final from = unwrapped[i - 1];
    final to = unwrapped[i];
    if (to > from) {
      for (var k = from.ceil(); k < to; k++) {
        degrees.add(k % 360);
      }
    } else if (to < from) {
      for (var k = from.floor(); k > to; k--) {
        degrees.add(k % 360);
      }
    }
  }
  final last = unwrapped.last;
  if (includeLast && last == last.roundToDouble()) {
    degrees.add(last.round() % 360);
  }
  return degrees;
}

/// The whole degrees the segment crosses, in order. Each sample is unwrapped as
/// its own longitude plus a whole number of turns (never a running sum, which
/// would blur exact degrees). The range's last sample (no closing boundary) is
/// included.
List<int> crossedDegrees(MotionSegment segment) {
  final unwrapped = [segment.start.longitude];
  for (var i = 1; i < segment.samples.length; i++) {
    final longitude = segment.samples[i].longitude;
    final estimate =
        unwrapped.last +
        signedDegreesBetween(segment.samples[i - 1].longitude, longitude);
    final turns = ((estimate - longitude) / 360).round();
    unwrapped.add(longitude + 360 * turns);
  }
  return _degreesAlong(unwrapped, includeLast: segment.closingBoundary == null);
}

/// Asserts that no segment lists a degree twice, and that the segments' lists
/// joined in order equal the crossings found by walking [longitude] (unwrapped,
/// analytic) from [from] to [to] days in steps of [step]. [step] must be finer
/// than any reversal in the motion, or the walk cannot see its crossings.
void expectEveryCrossingOnce(
  SegmentSplitSuccess result,
  double Function(double d) longitude,
  double from,
  double to, {
  double step = 0.01,
}) {
  final joined = <int>[];
  for (var i = 0; i < result.segments.length; i++) {
    final degrees = crossedDegrees(result.segments[i]);
    expect(
      degrees.toSet(),
      hasLength(degrees.length),
      reason: 'segment $i crosses a degree twice',
    );
    joined.addAll(degrees);
  }
  expect(joined, degreesAlongWalk(longitude, from, to, step: step));
}

/// The whole degrees passed by walking [longitude] (unwrapped, analytic) from
/// [from] to [to] days in steps of [step].
List<int> degreesAlongWalk(
  double Function(double d) longitude,
  double from,
  double to, {
  double step = 0.01,
}) {
  final steps = ((to - from) / step).ceil();
  return _degreesAlong([
    for (var i = 0; i < steps; i++) longitude(from + i * step),
    longitude(to),
  ], includeLast: true);
}
