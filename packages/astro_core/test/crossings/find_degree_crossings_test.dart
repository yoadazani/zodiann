// ZOD-CRS-002: finding every degree crossing of a split range. Expected values
// come from the analytic motions themselves.
import 'dart:math';

import 'package:astro_core/astro_core.dart';
import 'package:test/test.dart';

import 'crossing_support.dart';
import 'function_port.dart';

FunctionPort _linear(double start, double speed) =>
    FunctionPort(longitude: (t) => start + speed * t, speed: (_) => speed);

/// A direct, retrograde, direct loop around 100 degrees, with stations at days 3
/// and 7.
double _loop(double t) =>
    100 + 0.1 * (pow(t - 5, 3) / 3 - 4 * (t - 5)).toDouble();

FunctionPort _loopPort({bool Function(DateTime utc)? failWhen}) => FunctionPort(
  longitude: _loop,
  speed: (t) => 0.1 * (pow(t - 5, 2).toDouble() - 4),
  failWhen: failWhen,
);

/// A turn exactly on 40 degrees at day [at]: a highest point, or a lowest one
/// when [lowest].
FunctionPort _turn({
  double at = 1,
  bool lowest = false,
  bool Function(DateTime utc)? failWhen,
  UtcRange? covered,
}) {
  final sign = lowest ? 1 : -1;
  return FunctionPort(
    longitude: (t) => 40 + sign * 0.1 * (t - at) * (t - at),
    speed: (t) => sign * 0.2 * (t - at),
    failWhen: failWhen,
    covered: covered,
  );
}

List<int> _degrees(List<CrossingEvent> events) => [
  for (final event in events) event.degree,
];

List<bool> _directions(List<CrossingEvent> events) => [
  for (final event in events) event.retrograde,
];

void main() {
  group('crossings between samples', () {
    test('linear motion, forward and backward', () {
      final forward = eventsOf(_linear(10.25, 1), Body.sun, 0, 2);
      expect(forward, hasLength(2));
      expectCrossing(forward[0], 11, 0.75, retrograde: false);
      expectCrossing(forward[1], 12, 1.75, retrograde: false);

      final backward = eventsOf(_linear(12.25, -1), Body.sun, 0, 2);
      expect(backward, hasLength(2));
      expectCrossing(backward[0], 12, 0.25, retrograde: true);
      expectCrossing(backward[1], 11, 1.25, retrograde: true);
    });

    test('T-CRS-3: forward through 0 reports degree 0', () {
      final events = eventsOf(_linear(359.7, 1), Body.sun, 0, 1);

      expect(events, hasLength(1));
      expectCrossing(events.single, 0, 0.3, retrograde: false);
    });

    test('T-CRS-3: backward through 0 reports degree 0', () {
      final events = eventsOf(_linear(0.3, -1), Body.sun, 0, 1);

      expect(events, hasLength(1));
      expectCrossing(events.single, 0, 0.3, retrograde: true);
    });

    test('T-CRS-1: a slow body is accurate to the second', () {
      final port = FunctionPort(
        longitude: (t) => 40 + 0.001 * (t - 1.3),
        speed: (_) => 0.001,
      );

      final events = eventsOf(port, Body.pluto, 0, 2);

      expect(events, hasLength(1));
      expectCrossing(events.single, 40, 1.3, retrograde: false);
    });

    test('a degree passed three times is found three times', () {
      final events = eventsOf(_loopPort(), Body.mercury, 0, 10);

      expect(_degrees(events), [98, 99, 100, 100, 100, 101, 102]);
      expect(_degrees(events), degreesAlongWalk(_loop, 0, 10));
      expect(_directions(events), [
        false,
        false,
        false,
        true,
        false,
        false,
        false,
      ]);
      expectCrossing(events[2], 100, 5 - sqrt(12), retrograde: false);
      expectCrossing(events[3], 100, 5, retrograde: true);
      expectCrossing(events[4], 100, 5 + sqrt(12), retrograde: false);
    });

    test('the splitting step changes nothing', () {
      final first = eventsOf(_loopPort(), Body.mercury, 0, 10);
      for (final maxStep in const [
        Duration(hours: 1),
        Duration(hours: 7, minutes: 13),
      ]) {
        final events = eventsOf(
          _loopPort(),
          Body.mercury,
          0,
          10,
          maxStep: maxStep,
        );

        expect(_degrees(events), _degrees(first), reason: '$maxStep');
        expect(_directions(events), _directions(first), reason: '$maxStep');
        for (var i = 0; i < events.length; i++) {
          expect(
            events[i].instant.difference(first[i].instant).abs(),
            lessThanOrEqualTo(const Duration(seconds: 1)),
            reason: '$maxStep, event $i',
          );
        }
      }
    });

    // Up past 40, back below it and up again, while the speed says forward.
    FunctionPort ripple({UtcRange? covered}) => FunctionPort(
      longitude: straightLines([
        (0, 39.9),
        (0.5, 40.0000001),
        (1, 39.9999999),
        (1.5, 40.1),
        (2, 40.2),
      ]),
      speed: (_) => 0.2,
      covered: covered,
    );

    for (final (from, to) in const [
      (0.0, 2.0),
      (0.0, 0.75),
      (0.0, 0.9),
      (0.0, 1.0),
      (0.5, 2.0),
      // No sample of this range sees the dip; the search from its start does.
      (0.6, 2.0),
    ]) {
      test('a reversal the speed does not show fails: $from to $to', () {
        final port = ripple();

        final result = findDegreeCrossings(
          port,
          splitDays(port, Body.sun, from, to),
        );

        expect(
          result,
          isA<CrossingUnshownReversal>()
              .having((r) => r.body, 'body', Body.sun)
              .having((r) => r.degree, 'degree', 40)
              .having(
                (r) => r.again.timeUtc.isAfter(r.first),
                'again is later',
                isTrue,
              ),
        );
      });
    }

    test('a reversal that cannot be asked past the range end fails too', () {
      final port = ripple(covered: UtcRange(DateTime.utc(1800), day(0.75)));

      final result = findDegreeCrossings(
        port,
        splitDays(port, Body.sun, 0, 0.75),
      );

      expect(result, isA<CrossingUnshownReversal>());
    });

    test('an unshown reversal beside a degree not asked for is no failure', () {
      final events = eventsOf(ripple(), Body.sun, 0, 2, degrees: {39});

      expect(events, isEmpty);
    });

    test('a short value after 0 degrees and a turn reaches nothing', () {
      const peak = 40.99999999999999;
      const k = (peak + 0.5) / 100;
      final port = FunctionPort(
        longitude: (t) => peak - k * (t - 10) * (t - 10),
        speed: (t) => -2 * k * (t - 10),
      );

      final events = eventsOf(port, Body.mercury, 0, 20);

      expect(_degrees(events), contains(40));
      expect(_degrees(events), isNot(contains(41)));
    });
  });

  group('points exactly on a degree', () {
    test('a sample exactly on a degree is that instant', () {
      final events = eventsOf(_linear(39.5, 1), Body.sun, 0, 1);

      expect(events.single.instant, day(0.5));
      expect((events.single as DegreeCrossing).longitude, 40.0);
      expectCrossing(events.single, 40, 0.5, retrograde: false);
    });

    test('both range ends count', () {
      final events = eventsOf(_linear(39, 1), Body.sun, 0, 1);

      expect(events, hasLength(2));
      expectCrossing(events[0], 39, 0, retrograde: false);
      expectCrossing(events[1], 40, 1, retrograde: false);
    });

    test('a single instant exactly on a degree', () {
      final events = eventsOf(_linear(39, 1), Body.sun, 1, 1);

      expect(events, hasLength(1));
      expectCrossing(events.single, 40, 1, retrograde: false);
    });

    test('a plateau on a degree counts once', () {
      final port = FunctionPort(
        longitude: (t) {
          if ((t - 1).abs() < 0.6) return 40;
          return t < 1 ? 40 + (t - 0.4) : 40 + (t - 1.6);
        },
        speed: (_) => 1,
      );

      final events = eventsOf(port, Body.sun, 0, 2, degrees: {40});

      expect(events.single.instant, day(0.5));
      expect(_directions(events), [false]);
    });

    test(
      'a degree exactly on a revolution cut belongs to the later segment',
      () {
        const start = 10 + 5e-6;
        final port = FunctionPort(
          longitude: (t) {
            final value = start + t;
            return (value - 370).abs() <= 1e-5 ? 370 : value;
          },
          speed: (_) => 1,
        );
        final split = splitDays(port, Body.sun, 0, 400);

        final events = eventsIn(
          findDegreeCrossings(port, split, degrees: {10}),
        );

        final boundary = split.boundaries.single;
        expect(events.single.instant, boundary.timeUtc);
        expect(events.single.segment, same(split.segments.last));
      },
    );

    test('a single-sample last segment on a degree owns it', () {
      final port = FunctionPort(
        longitude: (t) => 40 - 0.5 * (1 - t),
        speed: (_) => 0.5,
      );
      final shared = LongitudeSample(
        timeUtc: day(1),
        longitude: 40,
        speed: -0.0,
      );
      final split = SegmentSplitSuccess(
        body: Body.sun,
        segments: [
          MotionSegment(
            retrograde: false,
            samples: [
              LongitudeSample(timeUtc: day(0), longitude: 39.5, speed: 0.5),
              shared,
            ],
            closingBoundary: StationaryBoundary(
              timeUtc: day(1),
              longitude: 40,
              turnsRetrograde: true,
            ),
          ),
          MotionSegment(retrograde: true, samples: [shared]),
        ],
      );

      final events = eventsIn(findDegreeCrossings(port, split, degrees: {40}));

      expectCrossing(events.single, 40, 1, retrograde: false);
      expect(events.single.segment, same(split.segments.last));
    });
  });

  group('direction and touch at range ends', () {
    for (final (name, lowest) in [('highest', false), ('lowest', true)]) {
      test('a turn on a range end has the answer of a wider range: $name', () {
        for (final (from, to) in const [
          (0.0, 2.0),
          (0.0, 1.0),
          (1.0, 2.0),
          (1.0, 1.0),
        ]) {
          final events = eventsOf(
            _turn(lowest: lowest),
            Body.sun,
            from,
            to,
            degrees: {40},
          );

          expect(events, hasLength(1), reason: '$from to $to');
          expectCrossing(
            events.single,
            40,
            1,
            retrograde: !lowest,
            touch: true,
          );
        }
      });
    }

    test('looking past a range end passes a plateau', () {
      final port = FunctionPort(
        longitude: (t) {
          if (t < 1) return 39 + t;
          return t <= 1.0001 ? 40 : 40 - (t - 1.0001);
        },
        speed: (t) => t <= 1.0001 ? 1 : -1,
      );

      final events = eventsOf(port, Body.sun, 0, 1.00005, degrees: {40});

      expectCrossing(events.single, 40, 1, retrograde: true, touch: true);
    });

    test('a day on the degree leaves the far side unknown', () {
      final port = FunctionPort(
        longitude: (t) => t < 0.5 ? 39.5 + t : 40,
        speed: (_) => 1,
      );

      final events = eventsOf(port, Body.sun, 0, 1, degrees: {40});

      expectCrossing(events.single, 40, 0.5, retrograde: false);
    });

    test('the supported range end is not looked past', () {
      final end = daysOf(SupportedDateRange.end);
      final port = SupportedRangeEphemeris(_turn(at: end));
      final split = splitIntoSegments(
        port,
        Body.sun,
        UtcRange(day(end - 1), SupportedDateRange.end),
      ) as SegmentSplitSuccess;

      final events = eventsIn(findDegreeCrossings(port, split, degrees: {40}));

      expectCrossing(events.single, 40, end, retrograde: false);
    });

    test('nothing outside the port coverage is asked', () {
      final port = _turn(
        covered: UtcRange(DateTime.utc(1800), day(1)),
        failWhen: (utc) => utc.isAfter(day(1)),
      );

      final events = eventsOf(port, Body.sun, 0, 1, degrees: {40});

      expectCrossing(events.single, 40, 1, retrograde: false);
    });

    test('with nothing after it, a point takes the arriving direction', () {
      // A lowest point at the coverage end. The speed turns forward before it,
      // so the owning segment is forward while the longitude arrives falling.
      final port = FunctionPort(
        longitude: (t) => 40 + 0.1 * (t - 1) * (t - 1),
        speed: (t) => 0.2 * (t - 0.997),
        covered: UtcRange(DateTime.utc(1800), day(1)),
      );

      final events = eventsOf(port, Body.mercury, 0, 1, degrees: {40});

      expectCrossing(events.single, 40, 1, retrograde: true);
      expect(events.single.segment.retrograde, isFalse);
    });

    test(
      'a failure past the range end inside the coverage fails the search',
      () {
        final split = splitDays(_turn(), Body.sun, 0, 1);

        final result = findDegreeCrossings(
          _turn(failWhen: (utc) => utc.isAfter(day(1))),
          split,
          degrees: {40},
        );

        expect(result, isA<CrossingEphemerisFailure>());
      },
    );
  });

  group('segments and revolutions', () {
    test('a reversal across a revolution cut is still seen', () {
      final port = FunctionPort(
        longitude: straightLines([
          (0, 10.00005),
          (359.5, 369.9),
          (360, 370.0001),
          (360.5, 369.9999),
          (361, 370.1),
          (362, 371.1),
        ]),
        speed: (_) => 1,
      );
      final split = splitDays(port, Body.sun, 0, 362);
      expect(
        split.boundaries.whereType<FullRevolutionBoundary>(),
        isNotEmpty,
        reason: 'precondition',
      );

      final result = findDegreeCrossings(port, split, degrees: {10});

      expect(result, isA<CrossingUnshownReversal>());
    });

    test('the Moon beside a revolution cut', () {
      final port = _linear(359.999999, 13);
      final split = splitDays(port, Body.moon, 0, 30);
      expect(
        split.boundaries.whereType<FullRevolutionBoundary>(),
        isNotEmpty,
        reason: 'precondition',
      );

      final events = eventsIn(findDegreeCrossings(port, split));

      expect(_degrees(events).where((d) => d == 0), hasLength(2));
      expect(_degrees(events).every((d) => d >= 0 && d < 360), isTrue);
      expect(_directions(events), everyElement(isFalse));
    });
  });

  test('the degree filter', () {
    final port = _linear(10.25, 1);
    final split = splitDays(port, Body.sun, 0, 2);

    expect(
      _degrees(eventsIn(findDegreeCrossings(port, split, degrees: {12}))),
      [12],
    );

    final calls = port.calls;
    expect(eventsIn(findDegreeCrossings(port, split, degrees: {})), isEmpty);
    for (final degree in [-1, 360]) {
      expect(
        () => findDegreeCrossings(port, split, degrees: {degree}),
        throwsArgumentError,
      );
    }
    expect(port.calls, calls);
  });
}
