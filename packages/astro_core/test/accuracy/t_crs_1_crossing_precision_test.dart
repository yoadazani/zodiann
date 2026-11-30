// T-CRS-1 (ZOD-TST-008): at every crossing found, the longitude is within 0.01
// arcseconds of the requested degree (CRS-A3).
//
// This is the dedicated suite. The longitude is judged on the analytic motion at
// the reported instant, with a local tolerance and a local angle difference, so
// nothing the solver reports or computes is trusted.
//
// The motions are synthetic, shaped like real bodies. The same check against
// Swiss Ephemeris runs on a device:
// apps/astro_mobile/integration_test/crossing_solver_test.dart.
//
// T-CRS-1 applies to a `DegreeCrossing`. A `DegreeJump` (a degree passed inside
// a leap second) is not a crossing moment; every range here is free of leap
// seconds, and every event must be a `DegreeCrossing`.
//
// Run from `packages/astro_core`.
import 'dart:math';

import 'package:astro_core/astro_core.dart'
    show
        Body,
        CrossingQuery,
        CrossingQuerySuccess,
        CrossingSearchSuccess,
        DegreeCrossing,
        EphemerisSuccess,
        SegmentSplitSuccess,
        SingleBody,
        UtcRange,
        findDegreeCrossings,
        queryCrossings,
        splitIntoSegments;
import 'package:test/test.dart';

import '../crossings/function_port.dart';

/// CRS-A3's 0.01 arcseconds, in degrees.
const _tolerance = 0.01 / 3600;

typedef _Motion = ({
  String name,
  Body body,
  double from,
  double to,
  double Function(double d) longitude,
  double Function(double d) speed,
});

/// `base + rate * d + swing * sin(2 pi d / period)`, with its derivative.
_Motion _wave(
  String name,
  Body body, {
  required double base,
  required double rate,
  required double swing,
  required double period,
  required double from,
  required double to,
}) {
  final w = 2 * pi / period;
  return (
    name: name,
    body: body,
    from: from,
    to: to,
    longitude: (d) => base + rate * d + swing * sin(w * d),
    speed: (d) => rate + swing * w * cos(w * d),
  );
}

final _motions = <_Motion>[
  _wave(
    'Moon',
    Body.moon,
    base: 100.3,
    rate: 13.2,
    swing: 6.3,
    period: 27.55,
    from: 10,
    to: 40,
  ),
  _wave(
    'Sun',
    Body.sun,
    base: 280.4,
    rate: 0.9856,
    swing: 1.9,
    period: 365.25,
    from: 10,
    to: 130,
  ),
  _wave(
    'Mercury, two retrograde loops',
    Body.mercury,
    base: 20.2,
    rate: 0.9856,
    swing: 22,
    period: 115.9,
    from: 10,
    to: 260,
  ),
  _wave(
    'Pluto, slow, with stations',
    Body.pluto,
    base: 358.1,
    rate: 0.004,
    swing: 0.9,
    period: 367,
    from: 10,
    to: 800,
  ),
  _wave(
    'the node, retrograde',
    Body.node,
    base: 5.2,
    rate: -0.053,
    swing: 0,
    period: 1,
    from: 10,
    to: 210,
  ),
];

/// The signed difference `longitude - degree`, the short way round.
double _off(double longitude, int degree) =>
    (longitude - degree + 540) % 360 - 180;

/// Requires the motion itself to be on [degree] at [at].
void _expectOnDegree(_Motion motion, DateTime at, int degree) {
  final off = _off(motion.longitude(daysOf(at)), degree).abs();
  expect(
    off,
    lessThanOrEqualTo(_tolerance),
    reason: '$degree at $at is ${off * 3600}" off',
  );
}

void main() {
  for (final factor in [1.0, 3.0]) {
    // With a speed of the wrong size the corrections cannot help, and the
    // bracket alone has to converge (CRS-A3).
    final suffix = factor == 1 ? '' : ', the speed $factor times';
    for (final motion in _motions) {
      test('T-CRS-1: ${motion.name}$suffix', () {
        final port = FunctionPort(
          longitude: motion.longitude,
          speed: (d) => factor * motion.speed(d),
        );
        // Not vacuous: every degree the motion passes, found by walking it.
        final expected = degreesAlongWalk(
          motion.longitude,
          motion.from,
          motion.to,
          step: 0.001,
        );
        expect(expected, isNotEmpty);

        final split = splitIntoSegments(
          port,
          motion.body,
          UtcRange(day(motion.from), day(motion.to)),
        );
        expect(split, isA<SegmentSplitSuccess>(), reason: '$split');
        final search = findDegreeCrossings(port, split as SegmentSplitSuccess);
        expect(search, isA<CrossingSearchSuccess>(), reason: '$search');
        final events = (search as CrossingSearchSuccess).events;
        expect([for (final event in events) event.degree], expected);
        for (final event in events) {
          expect(event, isA<DegreeCrossing>(), reason: '$event');
          final crossing = event as DegreeCrossing;
          _expectOnDegree(motion, crossing.timeUtc, crossing.degree);
          final asked =
              port.position(motion.body, crossing.timeUtc) as EphemerisSuccess;
          expect(
            crossing.longitude,
            asked.position.longitude,
            reason: '$crossing',
          );
        }

        final result = queryCrossings(
          port,
          CrossingQuery(
            bodies: SingleBody(motion.body),
            start: day(motion.from),
            end: day(motion.to),
            allRows: true,
          ),
        );
        expect(result, isA<CrossingQuerySuccess>(), reason: '$result');
        final rows = (result as CrossingQuerySuccess).rows;
        expect([for (final row in rows) row.degree], expected);
        for (final row in rows) {
          _expectOnDegree(motion, row.timeUtc, row.degree);
        }
      });
    }
  }
}
