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
