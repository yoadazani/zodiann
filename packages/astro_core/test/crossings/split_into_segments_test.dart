// ZOD-CRS-001: splitting a range into segments of motion in one direction.
// Expected values come from the analytic motions themselves.
import 'dart:isolate';
import 'dart:math';

import 'package:astro_core/astro_core.dart';
import 'package:test/test.dart';

import 'function_port.dart';

const _second = Duration(seconds: 1);

// The reference loop: direct, retrograde between days 10.1 and 30.3, direct.
const _a = 10.1;
const _b = 30.3;
const _k = 0.005;

double _loopSpeed(double t) => _k * (t - _a) * (t - _b);

double _loopLongitude(double t) =>
    40.5 + _k * (t * t * t / 3 - (_a + _b) * t * t / 2 + _a * _b * t);

FunctionPort _loop({bool Function(DateTime)? failWhen}) => FunctionPort(
  longitude: _loopLongitude,
  speed: _loopSpeed,
  failWhen: failWhen,
);

/// Motion at a constant [speed] from 10 degrees.
FunctionPort _steady(double speed, {bool Function(DateTime)? failWhen}) =>
    FunctionPort(
      longitude: (t) => 10 + speed * t,
      speed: (_) => speed,
      failWhen: failWhen,
    );

/// Whether [utc] is off the six-hour grid that starts at the epoch.
bool _offSixHourGrid(DateTime utc) =>
    utc.difference(epoch).inMicroseconds %
        const Duration(hours: 6).inMicroseconds !=
    0;

/// A V-shaped speed `amplitude * (|s| - w)` with `s = t - c`: retrograde for
/// `|s| < w`, reversing `amplitude * w * w` degrees, with its stations at
/// `centre +/- amplitude * w * w / 2`.
double _vLongitude(
  double t, {
  required double amplitude,
  required double c,
  required double w,
  double centre = 40.5,
}) {
  final s = t - c;
  return centre + amplitude * (s * s.abs() / 2 - w * s);
}

FunctionPort _vLoop({
  required double amplitude,
  required double c,
  required double w,
  double centre = 40.5,
  bool Function(DateTime)? failWhen,
}) => FunctionPort(
  longitude: (t) =>
      _vLongitude(t, amplitude: amplitude, c: c, w: w, centre: centre),
  speed: (t) => amplitude * ((t - c).abs() - w),
  failWhen: failWhen,
);

List<bool> _directions(SegmentSplitSuccess result) => [
  for (final segment in result.segments) segment.retrograde,
];

List<DateTime> _instants(SegmentSplitSuccess result) => [
  for (final segment in result.segments)
    for (final sample in segment.samples) sample.timeUtc,
];

Matcher _within(Duration tolerance, DateTime instant) => predicate<DateTime>(
  (actual) => actual.difference(instant).abs() <= tolerance,
  'within $tolerance of $instant',
);

/// The mean node, formula-based, as every real source answers it.
final class _NodePort with MeanAscendingNodeFormula implements EphemerisPort {
  @override
  UtcRange get coveredRange => UtcRange(DateTime.utc(1800), DateTime.utc(2400));

  @override
  EphemerisResult position(Body body, DateTime utc) =>
      EphemerisSuccess(meanAscendingNode(utc));
}

void main() {
  group('walking the range', () {
    test('one direction gives one segment that spans the range', () {
      final result = split(_steady(0.5), Body.jupiter, 0, 2.5);

      expect(_directions(result), [false]);
      expect(result.boundaries, isEmpty);
      expect(_instants(result), [day(0), day(1), day(2), day(2.5)]);
    });

    test('each body is walked at its base step', () {
      const expected = {
        Body.sun: Duration(hours: 12),
        Body.moon: Duration(hours: 1),
        Body.mercury: Duration(hours: 6),
        Body.venus: Duration(hours: 12),
        Body.mars: Duration(hours: 12),
        Body.jupiter: Duration(hours: 24),
        Body.saturn: Duration(hours: 24),
        Body.uranus: Duration(hours: 24),
        Body.neptune: Duration(hours: 24),
        Body.pluto: Duration(hours: 24),
        Body.node: Duration(hours: 24),
      };
      for (final body in Body.values) {
        final instants = _instants(split(_steady(0.5), body, 0, 2));

        expect(
          instants[1].difference(instants[0]),
          expected[body],
          reason: body.name,
        );
      }
    });

    test('motion across 360 stays small', () {
      final port = FunctionPort(longitude: (t) => 359 + t, speed: (_) => 1);

      final result = split(port, Body.mars, 0, 2);

      expect(_directions(result), [false]);
      expect(result.segments.single.start.longitude, 359);
      expect(result.segments.single.end.longitude, 1);
      expect(crossedDegrees(result.segments.single), [359, 0, 1]);
    });

    test('retrograde motion across 0 is one segment', () {
      final port = FunctionPort(
        longitude: (t) => 1 - 0.3 * t,
        speed: (_) => -0.3,
      );

      final result = split(port, Body.mars, 0, 8);

      expect(_directions(result), [true]);
      expect(crossedDegrees(result.segments.single), [1, 0, 359]);
    });

    test('a fast body is halved until no step exceeds 0.7 degrees', () {
      final result = split(_steady(3), Body.jupiter, 0, 2);

      expect(_instants(result).length, greaterThan(3));
    });

    test('a zero speed is direct', () {
      for (final speed in [0.0, -0.0]) {
        final port = FunctionPort(longitude: (_) => 10, speed: (_) => speed);

        final result = split(port, Body.sun, 0, 1);

        expect(_directions(result), [false], reason: '$speed');
        expect(result.boundaries, isEmpty);
      }
    });

    test('a single instant gives one segment and one call', () {
      final port = _loop();

      final result = split(port, Body.mercury, 5, 5);

      expect(result.segments.single.samples, hasLength(1));
      expect(port.calls, 1);
    });

    test('the node is one retrograde segment', () {
      final result = split(_NodePort(), Body.node, 0, 30);

      expect(result.boundaries, isEmpty);
      expect(_directions(result), [Body.node.hasConstantMeanRetrograde]);
    });

    test('a time-scale step adds no boundary', () {
      for (final jump in [1e-5, -1e-5]) {
        final port = FunctionPort(
          longitude: (t) => 10 + t + (t >= 1 ? jump : 0),
          speed: (_) => 1,
        );

        final result = split(port, Body.mars, 0, 2);

        expect(_directions(result), [false], reason: '$jump');
        expect(result.boundaries, isEmpty);
      }
    });
  });

  group('stationary boundaries', () {
    test('a triple crossing is split at both stations', () {
      final port = _loop();

      final result = split(port, Body.mercury, 0, 40);

      expect(_directions(result), [false, true, false]);
      final stations = result.stationaryPoints;
      expect(result.boundaries, hasLength(2));
      expect([for (final s in stations) s.turnsRetrograde], [true, false]);
      expect(stations[0].timeUtc, _within(_second, day(_a)));
      expect(stations[1].timeUtc, _within(_second, day(_b)));
      expect(stations[0].longitude, closeTo(_loopLongitude(_a), 1e-9));
      expect(stations[1].longitude, closeTo(_loopLongitude(_b), 1e-9));
      for (final segment in result.segments) {
        expect(crossedDegrees(segment).where((d) => d == 44), hasLength(1));
      }
      expectEveryCrossingOnce(result, _loopLongitude, 0, 40);
      expect(port.calls, lessThan(400));
    });

    test('a range starting on a station', () {
      final result = split(_loop(), Body.mercury, _a, 35);

      expect(_directions(result), [false, true, false]);
      final first = result.segments.first;
      expect(
        first.end.timeUtc.difference(first.start.timeUtc),
        lessThanOrEqualTo(_second),
      );
    });

    test('a range ending on a station', () {
      final result = split(_loop(), Body.mercury, 0, _b);

      expect(result.stationaryPoints, hasLength(2));
      final last = result.segments.last;
      expect(last.retrograde, isFalse);
      expect(last.samples, hasLength(1));
      expect(last.start.timeUtc, day(_b));
    });
  });

  group('dense sampling near stationary points', () {
    test('a loop narrower than the base step is found', () {
      const c = 1.125;
      const w = 1 / 24;
      final port = _vLoop(amplitude: 0.2, c: c, w: w);

      final result = split(port, Body.mercury, 0, 3);

      expect(_directions(result), [false, true, false]);
      final stations = result.stationaryPoints;
      expect(stations[0].timeUtc, _within(_second, day(c - w)));
      expect(stations[1].timeUtc, _within(_second, day(c + w)));
      expect(port.calls, lessThan(200));
      for (var i = 0; i < 2; i++) {
        final before = result.segments[i].samples;
        final after = result.segments[i + 1].samples;
        final station = stations[i].timeUtc;
        expect(
          before[before.length - 2].timeUtc,
          _within(const Duration(seconds: 60), station),
        );
        expect(after[1].timeUtc, _within(const Duration(seconds: 60), station));
      }
    });

    // The measured near-station accelerations (spike section 1) and the base
    // step in days.
    const measured = {
      Body.mercury: (0.19699, 0.25),
      Body.venus: (0.042446, 0.5),
      Body.mars: (0.015133, 0.5),
      Body.jupiter: (0.0035248, 1.0),
      Body.saturn: (0.0019164, 1.0),
      Body.uranus: (0.00097482, 1.0),
      Body.neptune: (0.00060297, 1.0),
      Body.pluto: (0.00062534, 1.0),
    };
    for (final MapEntry(key: body, value: (acceleration, step))
        in measured.entries) {
      test("every planet's loop is found at its measured acceleration: "
          '${body.name}', () {
        final c = 1 + 0.3 * step;
        final w = sqrt(0.05 / 3600 / acceleration);

        final result = split(
          _vLoop(amplitude: acceleration, c: c, w: w),
          body,
          0,
          3,
        );

        final stations = result.stationaryPoints;
        expect(stations, hasLength(2));
        expect(stations[0].timeUtc, _within(_second, day(c - w)));
        expect(stations[1].timeUtc, _within(_second, day(c + w)));
      });
    }

    test('a failure on a halved instant is returned', () {
      final result = splitIntoSegments(
        _vLoop(amplitude: 0.2, c: 1.125, w: 1 / 24, failWhen: _offSixHourGrid),
        Body.mercury,
        UtcRange(day(0), day(3)),
      );

      expect(result, isA<SegmentSplitFailure>());
    });
  });

  group('small reversals', () {
    // The V loop with an acceleration of 0.2: a small one lasts 6 minutes and
    // reverses 0.0031 arcseconds; its stations are 4.34e-7 degrees either side
    // of its centre longitude.
    const small = 3 / 1440;
    const oneSecond = 1 / 86400;

    SegmentSplitSuccess splitLoop(
      Body body, {
      double c = 1,
      double w = small,
      double centre = 40.5,
      double from = 0,
      double to = 3,
    }) => split(
      _vLoop(amplitude: 0.2, c: c, w: w, centre: centre),
      body,
      from,
      to,
    );

    void expectCrossings(
      SegmentSplitSuccess result, {
      required double centre,
    }) => expectEveryCrossingOnce(
      result,
      (t) => _vLongitude(t, amplitude: 0.2, c: 1, w: small, centre: centre),
      0,
      3,
      step: oneSecond,
    );

    test('a reversal under 0.01 arcseconds is ignored wherever the grid '
        'falls', () {
      for (final body in [Body.sun, Body.mercury]) {
        for (final c in [1.0, 1.125]) {
          final result = splitLoop(body, c: c);

          final reason = '${body.name}, c = $c';
          expect(_directions(result), [false], reason: reason);
          expect(result.boundaries, isEmpty, reason: reason);
          expect(
            result.segments.single.samples.where((s) => s.isRetrograde),
            isEmpty,
            reason: reason,
          );
        }
      }
    });

    test('the same in retrograde motion', () {
      final port = FunctionPort(
        longitude: (t) => 81 - _vLongitude(t, amplitude: 0.2, c: 1, w: small),
        speed: (t) => -0.2 * ((t - 1).abs() - small),
      );

      final result = split(port, Body.sun, 0, 3);

      expect(_directions(result), [true]);
      expect(result.boundaries, isEmpty);
    });

    test('a reversal over 0.01 arcseconds is kept', () {
      final result = splitLoop(Body.mercury, w: 8 / 1440);

      expect(result.stationaryPoints, hasLength(2));
    });

    test('a range starting inside a small reversal reports its one '
        'station', () {
      final result = splitLoop(Body.sun, from: 1);

      expect(_directions(result), [true, false]);
      expect(
        result.stationaryPoints.single.timeUtc,
        _within(_second, day(1 + small)),
      );
    });

    test('a range ending inside a small reversal reports its one station', () {
      final result = splitLoop(Body.sun, to: 1);

      expect(_directions(result), [false, true]);
      expect(
        result.stationaryPoints.single.timeUtc,
        _within(_second, day(1 - small)),
      );
    });

    test('a small reversal after a real station leaves it', () {
      const t1 = 2 - small / 2;
      double before(double t) => 40 + 0.2 * (t - t * t / 2);
      double bump(double t) {
        final s = t - 3;
        return -0.2 * (s * s.abs() / 2 - small * s);
      }

      final offset = before(t1) - bump(t1);
      final port = FunctionPort(
        longitude: (t) => t < t1 ? before(t) : offset + bump(t),
        speed: (t) => t < t1 ? 0.2 * (1 - t) : -0.2 * ((t - 3).abs() - small),
      );

      final result = split(port, Body.sun, 0, 4);

      expect(_directions(result), [false, true]);
      expect(result.stationaryPoints.single.timeUtc, _within(_second, day(1)));
    });

    test('the ignored size is 0.01 arcseconds', () {
      // 0.009 and 0.011 arcseconds.
      expect(
        splitLoop(Body.mercury, w: 5.0912 / 1440).stationaryPoints,
        isEmpty,
      );
      expect(
        splitLoop(Body.mercury, w: 5.6285 / 1440).stationaryPoints,
        hasLength(2),
      );
    });

    test('a small reversal beside 0 degrees is ignored', () {
      for (final body in [Body.sun, Body.mercury]) {
        for (final centre in [0.001, 359.999]) {
          final result = splitLoop(body, centre: centre);

          expect(
            result.stationaryPoints,
            isEmpty,
            reason: '${body.name}, $centre',
          );
        }
      }
    });

    test('two stations almost a revolution apart are both kept', () {
      const k = 6 * 359.999999 / (390 * 390 * 390);
      double longitude(double t) {
        final s = t - 20;
        return 100.3 + k * (390 * s * s / 2 - s * s * s / 3);
      }

      final port = FunctionPort(
        longitude: longitude,
        speed: (t) => k * (t - 20) * (410 - t),
      );

      final result = split(port, Body.mercury, 0, 430);

      expect(_directions(result), [true, false, true]);
      expect(result.stationaryPoints, hasLength(2));
      expectEveryCrossingOnce(result, longitude, 0, 430);
    });

    test('a small reversal containing a whole degree is kept', () {
      for (final body in [Body.sun, Body.mercury]) {
        for (final degree in [40, 0]) {
          final centre = degree.toDouble();

          final result = splitLoop(body, centre: centre);

          final reason = '${body.name}, $degree';
          expect(_directions(result), [false, true, false], reason: reason);
          expect(result.stationaryPoints, hasLength(2), reason: reason);
          for (final segment in result.segments) {
            expect(
              crossedDegrees(segment).where((d) => d == degree),
              hasLength(1),
              reason: reason,
            );
          }
          expectCrossings(result, centre: centre);
        }
      }
    });

    test('a station exactly on a whole degree keeps the reversal', () {
      const centre = 40 + 0.2 * small * small / 2;
      double f(double t) =>
          _vLongitude(t, amplitude: 0.2, c: 1, w: small, centre: centre);
      double g(double t) => 2 * centre - f(t);
      // Exactly 40.0 next to the station at [station]; the loop elsewhere.
      double Function(double) pinned(
        double Function(double) longitude,
        double station,
      ) =>
          (t) => (t - station).abs() < 1e-4 && (longitude(t) - 40).abs() < 1e-9
          ? 40.0
          : longitude(t);

      final directLongitude = pinned(f, 1 + small);
      final mirroredLongitude = pinned(g, 1 - small);

      for (final body in [Body.sun, Body.mercury]) {
        final direct = split(
          FunctionPort(
            longitude: directLongitude,
            speed: (t) => 0.2 * ((t - 1).abs() - small),
          ),
          body,
          0,
          3,
        );
        final mirrored = split(
          FunctionPort(
            longitude: mirroredLongitude,
            speed: (t) => -0.2 * ((t - 1).abs() - small),
          ),
          body,
          0,
          3,
        );

        expect(_directions(direct), [false, true, false], reason: body.name);
        expect(direct.stationaryPoints, hasLength(2), reason: body.name);
        expect(direct.stationaryPoints[1].longitude, 40.0);
        expect(_directions(mirrored), [true, false, true], reason: body.name);
        expect(mirrored.stationaryPoints, hasLength(2), reason: body.name);
        expect(mirrored.stationaryPoints[0].longitude, 40.0);
        // The degree on a station is counted once by the segments that share
        // it. The walk follows the pinned motion, which holds exactly 40.0.
        expectEveryCrossingOnce(direct, directLongitude, 0, 3, step: oneSecond);
        expectEveryCrossingOnce(
          mirrored,
          mirroredLongitude,
          0,
          3,
          step: oneSecond,
        );
      }
    });

    test('only a degree between the two stations keeps a reversal', () {
      for (final (centre, stations) in [
        (40 + 3e-7, 2),
        (40 - 3e-7, 2),
        (40 + 6e-7, 0),
        (40 - 6e-7, 0),
      ]) {
        final result = splitLoop(Body.mercury, centre: centre);

        expect(result.stationaryPoints, hasLength(stations), reason: '$centre');
        expectCrossings(result, centre: centre);
      }
    });
  });

  group('full revolutions', () {
    List<String> kinds(SegmentSplitSuccess result) => [
      for (final boundary in result.boundaries)
        switch (boundary) {
          FullRevolutionBoundary() => 'revolution',
          StationaryBoundary(turnsRetrograde: true) => 'turns retrograde',
          StationaryBoundary() => 'turns direct',
        },
    ];

    /// Splits steady motion from [start] degrees at [speed] over [days] days.
    SegmentSplitSuccess splitSteady(
      Body body,
      double start,
      double speed,
      double days,
    ) {
      double longitude(double t) => start + speed * t;
      final result = split(
        FunctionPort(longitude: longitude, speed: (_) => speed),
        body,
        0,
        days,
      );
      expectEveryCrossingOnce(result, longitude, 0, days);
      return result;
    }

    test('the Moon is cut at every revolution', () {
      final port = FunctionPort(
        longitude: (t) => 10.25 + 13 * t,
        speed: (_) => 13,
      );

      final result = split(port, Body.moon, 0, 3660);

      expect(result.segments, hasLength(133));
      expect(_directions(result), everyElement(isFalse));
      expect(kinds(result), List.filled(132, 'revolution'));
      expect(result.stationaryPoints, isEmpty);
      // Each cut is at most one second early, measured from the one before.
      for (var k = 1; k <= 132; k++) {
        expect(
          result.boundaries[k - 1].timeUtc,
          _within(Duration(seconds: k), day(k * 360 / 13)),
        );
      }
      // One call an hour, and at most twelve to bisect each cut.
      expect(port.calls, lessThanOrEqualTo(87841 + 132 * 12));
      expectEveryCrossingOnce(result, port.longitude, 0, 3660);
    });

    test('the Sun is cut at every revolution', () {
      final result = splitSteady(Body.sun, 10.25, 0.9856, 800);

      expect(result.segments, hasLength(3));
      expect(kinds(result), ['revolution', 'revolution']);
    });

    test('the node is cut at every revolution, retrograde', () {
      final result = split(_NodePort(), Body.node, 0, 15000);

      expect(_directions(result), [true, true, true]);
      expect(kinds(result), ['revolution', 'revolution']);
      // The mean node's formula, with T from 2000-01-01 12:00 UTC.
      expectEveryCrossingOnce(
        result,
        (t) => 125.04452 - 1934.136261 * (t - 0.5) / 36525,
        0,
        15000,
      );
    });

    test('a fast retrograde body is cut at every revolution', () {
      final result = splitSteady(Body.jupiter, 0.5, -3, 300);

      expect(_directions(result), [true, true, true]);
      expect(kinds(result), ['revolution', 'revolution']);
    });

    test('loops longer than a revolution have both boundary kinds in '
        'order', () {
      double longitude(double t) =>
          10.25 + t + 450 / pi * (1 - cos(pi * t / 300));
      final port = FunctionPort(
        longitude: longitude,
        speed: (t) => 1 + 1.5 * sin(pi * t / 300),
      );

      final result = split(port, Body.mercury, 0, 1200);

      expect(kinds(result), [
        'revolution',
        'turns retrograde',
        'turns direct',
        'revolution',
        'turns retrograde',
        'turns direct',
      ]);
      expect(_directions(result), [
        false,
        false,
        true,
        false,
        false,
        true,
        false,
      ]);
      final d = 300 * asin(2 / 3) / pi;
      final stations = [300 + d, 600 - d, 900 + d, 1200 - d];
      for (var i = 0; i < 4; i++) {
        expect(
          result.stationaryPoints[i].timeUtc,
          _within(_second, day(stations[i])),
        );
      }
      expectEveryCrossingOnce(result, longitude, 0, 1200);
    });

    test('a degree on a shared boundary belongs to one segment', () {
      final result = splitSteady(Body.sun, 10, 1, 400);

      final boundary = result.boundaries.single;
      final remaining = signedDegreesBetween(boundary.longitude, 10);
      expect(remaining, greaterThan(0));
      expect(remaining, lessThanOrEqualTo(0.001));
      for (final segment in result.segments) {
        expect(crossedDegrees(segment).where((d) => d == 10), hasLength(1));
      }
    });

    test('a revolution completing at the range end', () {
      final port = FunctionPort(longitude: (t) => 10.25 + t, speed: (_) => 1);

      final result = split(port, Body.sun, 0, 360);

      expect(result.segments, hasLength(2));
      expect(kinds(result), ['revolution']);
      expect(result.segments.last.end.timeUtc, day(360));
    });

    // The body turns on day 60.01, having travelled `travel` degrees.
    for (final (travel, boundaries, directions) in [
      (360.5, ['revolution', 'turns retrograde'], [false, false, true]),
      // 0.0036 arcseconds past a revolution.
      (360.000001, ['revolution', 'turns retrograde'], [false, false, true]),
      // 0.0036 arcseconds short of one.
      (359.999999, ['turns retrograde'], [false, true]),
    ]) {
      test('a station near a completed revolution: $travel', () {
        const turn = 60.01;
        final k = 2 * travel / (turn * turn);
        double longitude(double t) => 10.25 + k * (turn * t - t * t / 2);
        final port = FunctionPort(
          longitude: longitude,
          speed: (t) => k * (turn - t),
        );

        final result = split(port, Body.moon, 0, 90);

        expect(kinds(result), boundaries);
        expect(_directions(result), directions);
        expectEveryCrossingOnce(result, longitude, 0, 90);
      });
    }

    // The centre of a small reversal at a completed revolution, then half a
    // degree before it.
    for (final offset in [0.0, -0.5]) {
      test('an ignored reversal around a completed revolution: $offset', () {
        const w = 3 / 1440;
        const q = 1 + w;
        final lc = 370.25 + offset;
        final c = q + (lc - 10.25) / 0.2 - (q * q / 2 - w * q);
        double longitude(double t) {
          final s = t - c;
          if (s > q) return lc + 0.2 * (q * q / 2 - w * q) + 0.2 * (s - q);
          if (s < -q) return lc - 0.2 * (q * q / 2 - w * q) + 0.2 * (s + q);
          return lc + 0.2 * (s * s.abs() / 2 - w * s);
        }

        final port = FunctionPort(
          longitude: longitude,
          speed: (t) => min(0.2, 0.2 * ((t - c).abs() - w)),
        );

        final result = split(port, Body.mercury, 0, c + 5);

        expect(_directions(result), [false, false]);
        expect(kinds(result), ['revolution']);
        expectEveryCrossingOnce(result, longitude, 0, c + 5);
      });
    }

    test('half a circle from the start is not a revolution', () {
      // Depends on rounding: on day 150 the summed travel is just over 180 and
      // the start is exactly antipodal.
      final port = FunctionPort(
        longitude: (t) => 1.5782 + 1.2 * t,
        speed: (_) => 1.2,
      );

      final result = split(port, Body.sun, 0, 200);

      expect(_directions(result), [false]);
      expect(result.boundaries, isEmpty);
    });

    test('a revolution completing just after a sample', () {
      // The revolution completes 0.43 seconds after the sample of day 360.
      final result = splitSteady(Body.sun, 10.25, 360 / 360.000005, 400);

      expect(result.segments, hasLength(2));
      expect(kinds(result), ['revolution']);
      expect(result.boundaries.single.timeUtc, day(360));
    });

    // The motion starts a hair past 10 degrees and is pinned to exactly 10.0
    // where it comes back, so the cut lies exactly on a whole degree.
    for (final (name, direction) in [('direct', 1.0), ('retrograde', -1.0)]) {
      test('a whole degree exactly on a revolution cut belongs to the later '
          'segment: $name', () {
        final start = 10 + direction * 5e-6;
        final back = 10 + direction * 360;
        double longitude(double t) {
          final value = start + direction * t;
          return (value - back).abs() <= 1e-5 ? back : value;
        }

        final port = FunctionPort(
          longitude: longitude,
          speed: (_) => direction,
        );

        final result = split(port, Body.sun, 0, 400);

        expect(kinds(result), ['revolution']);
        expect(result.boundaries.single.longitude, 10.0);
        final [before, after] = result.segments;
        expect(crossedDegrees(before), isNot(contains(10)));
        expect(crossedDegrees(after).where((d) => d == 10), hasLength(1));
        expectEveryCrossingOnce(result, longitude, 0, 400);
      });
    }

    test('a failure while cutting a revolution is returned', () {
      final port = FunctionPort(
        longitude: (t) => 10.25 + t,
        speed: (_) => 1,
        failWhen: (utc) =>
            utc.difference(epoch).inMicroseconds %
                const Duration(hours: 12).inMicroseconds !=
            0,
      );

      final result = splitIntoSegments(
        port,
        Body.sun,
        UtcRange(day(0), day(400)),
      );

      expect(result, isA<SegmentSplitFailure>());
    });
  });

  group('maxStep', () {
    test('maxStep shortens the step and finds the same stations', () {
      final usual = split(_loop(), Body.mercury, 0, 40);
      final fine = split(
        _loop(),
        Body.mercury,
        0,
        40,
        maxStep: const Duration(hours: 1),
      );
      final coarse = split(
        _loop(),
        Body.mercury,
        0,
        40,
        maxStep: const Duration(days: 10),
      );

      final instants = _instants(fine);
      expect(instants[1].difference(instants[0]), const Duration(hours: 1));
      expect(fine.stationaryPoints, hasLength(2));
      for (var i = 0; i < 2; i++) {
        expect(
          fine.stationaryPoints[i].timeUtc,
          _within(_second, usual.stationaryPoints[i].timeUtc),
        );
      }
      expect(_instants(coarse), _instants(usual));
    });

    test('maxStep must be positive', () {
      for (final step in [Duration.zero, const Duration(hours: -1)]) {
        expect(
          () => splitIntoSegments(
            _loop(),
            Body.mercury,
            UtcRange(day(0), day(40)),
            maxStep: step,
          ),
          throwsArgumentError,
          reason: '$step',
        );
      }
    });
  });

  group('failures', () {
    test('a failure on a grid instant is returned', () {
      final port = _steady(0.5, failWhen: (utc) => !utc.isBefore(day(5)));

      final result = splitIntoSegments(
        port,
        Body.jupiter,
        UtcRange(day(0), day(10)),
      );

      expect(
        result,
        isA<SegmentSplitFailure>().having(
          (r) => r.failure,
          'failure',
          isA<OutOfCoveredRange>().having(
            (f) => f.requested,
            'requested',
            day(5),
          ),
        ),
      );
    });

    test('a failure while bisecting is returned', () {
      // The Sun is never sampled densely, so the failing instant is one the
      // bisection asks for.
      final result = splitIntoSegments(
        _loop(failWhen: _offSixHourGrid),
        Body.sun,
        UtcRange(day(0), day(40)),
      );

      expect(result, isA<SegmentSplitFailure>());
    });

    test('past the supported end the failure is returned', () {
      final end = SupportedDateRange.end;
      const twoDays = Duration(days: 2);

      final result = splitIntoSegments(
        SupportedRangeEphemeris(_steady(0.5)),
        Body.jupiter,
        UtcRange(end.subtract(twoDays), end.add(twoDays)),
      );

      expect(
        result,
        isA<SegmentSplitFailure>().having(
          (r) => r.failure,
          'failure',
          isA<OutsideSupportedRange>(),
        ),
      );
    });
  });

  test('the result can leave an isolate', () async {
    final result = await Isolate.run(
      () => splitIntoSegments(
        FunctionPort(longitude: _loopLongitude, speed: _loopSpeed),
        Body.mercury,
        UtcRange(day(0), day(40)),
      ),
    );

    expect(result, isA<SegmentSplitSuccess>());
    final success = result as SegmentSplitSuccess;
    expect(success.stationaryPoints, hasLength(2));
    expectWellFormed(success, UtcRange(day(0), day(40)));
  });
}
