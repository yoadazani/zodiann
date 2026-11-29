// ZOD-CRS-002: turning points near a whole degree. Every motion is analytic, so
// whether it reaches the degree, and when, is known exactly.
import 'dart:math';

import 'package:astro_core/astro_core.dart';
import 'package:astro_core/src/crossings/turn_search.dart';
import 'package:astro_core/src/crossings/walk_points.dart';
import 'package:test/test.dart';

import 'crossing_support.dart';
import 'function_port.dart';

/// A highest point `delta` past 40 degrees at day [t0], with the speed reaching
/// zero [offset] days later.
FunctionPort _peak(
  double delta, {
  double t0 = 1.1,
  double offset = 0,
  bool Function(DateTime utc)? failWhen,
}) => FunctionPort(
  longitude: (t) => 40 + delta - 0.1 * (t - t0) * (t - t0),
  speed: (t) => -0.2 * (t - t0 - offset),
  failWhen: failWhen,
);

/// The mirror image: a lowest point `delta` past 40 degrees, going down.
FunctionPort _trough(double delta, {double t0 = 1.1, double offset = 0}) =>
    FunctionPort(
      longitude: (t) => 40 - delta + 0.1 * (t - t0) * (t - t0),
      speed: (t) => 0.2 * (t - t0 - offset),
    );

List<CrossingEvent> _at40(
  EphemerisPort port, [
  double from = 0,
  double to = 2,
]) => eventsOf(port, Body.mercury, from, to, degrees: {40});

List<bool> _directions(List<CrossingEvent> events) => [
  for (final event in events) event.retrograde,
];

LongitudeSample Function(DateTime) _sampler(FunctionPort port) => (utc) {
  final position =
      (port.position(Body.mercury, utc) as EphemerisSuccess).position;
  return LongitudeSample(
    timeUtc: utc,
    longitude: position.longitude,
    speed: position.speed,
  );
};

({List<LongitudeSample> turns, Set<DateTime> runEnds}) _turnsOf(
  FunctionPort port,
  Body body,
  double from,
  double to, {
  LeapSecondTable? table,
  int degree = 40,
}) {
  final split = splitDays(port, body, from, to);
  final used = table ?? LeapSecondTable.bundled;
  final sample = _sampler(port);
  return findTurns(sample, split, walkPoints(split, used, sample), used, {
    degree,
  }, beyond: sample);
}

void main() {
  group('the count at a turn', () {
    test('a turn exactly on a degree counts once, with the direction after '
        'it', () {
      final high = _at40(_peak(0));
      expect(high, hasLength(1));
      expectCrossing(high.single, 40, 1.1, retrograde: true, touch: true);

      final low = _at40(_trough(0));
      expect(low, hasLength(1));
      expectCrossing(low.single, 40, 1.1, retrograde: false, touch: true);
    });

    test('the direction does not depend on the stationary sample', () {
      final later = _at40(_peak(0, offset: 0.003)).single;
      expect(later.retrograde, isTrue);
      expect(later.segment.retrograde, isFalse);

      final earlier = _at40(_peak(0, offset: -0.003)).single;
      expect(earlier.retrograde, isTrue);
      expect(earlier.segment.retrograde, isTrue);
    });

    for (final d in [7.2e-15, 1e-12, 1e-9, 1 / 3600]) {
      test('short of a degree by any amount gives nothing: $d', () {
        expect(40 - d, lessThan(40), reason: 'precondition');

        expect(_at40(_peak(-d)), isEmpty);
      });
    }

    for (final d in [7.2e-15, 1e-12, 1e-9, 1e-5]) {
      test('past a degree by any amount gives two: $d', () {
        expect(40 + d, greaterThan(40), reason: 'precondition');

        final events = _at40(_peak(d));

        expect(_directions(events), [false, true]);
        final half = sqrt(d / 0.1);
        expectCrossing(events[0], 40, 1.1 - half, retrograde: false);
        expectCrossing(events[1], 40, 1.1 + half, retrograde: true);
        expect(events[1].instant.isAfter(events[0].instant), isTrue);
        if (d == 1e-9) {
          expect(events[0].segment.retrograde, isFalse);
          expect(events[1].segment.retrograde, isTrue);
        }
      });
    }

    for (final offset in [-0.003, 0.003]) {
      test('a speed zero minutes away from the turn: $offset', () {
        final touch = _at40(_peak(0, offset: offset));
        expect(touch, hasLength(1));
        expectCrossing(touch.single, 40, 1.1, retrograde: true, touch: true);

        expect(_directions(_at40(_peak(5e-7, offset: offset))), [false, true]);
        expect(_at40(_peak(-5e-7, offset: offset)), isEmpty);
      });
    }

    test('a turn on 0 degrees', () {
      List<CrossingEvent> at0(double delta) => eventsOf(
        FunctionPort(
          longitude: (t) => delta - 0.1 * (t - 1.1) * (t - 1.1),
          speed: (t) => -0.2 * (t - 1.1),
        ),
        Body.mercury,
        0,
        2,
        degrees: {0},
      );

      final touch = at0(0);
      expect(touch, hasLength(1));
      expectCrossing(touch.single, 0, 1.1, retrograde: true, touch: true);
      expect(_directions(at0(1e-9)), [false, true]);
      expect(at0(-1e-9), isEmpty);
    });

    test('a tiny reversal on a degree gives three', () {
      const w = 0.01738;
      final port = FunctionPort(
        longitude: (t) {
          final x = t - 1.1;
          return 40 + 0.2 * (x * x * x / 3 - w * w * x);
        },
        speed: (t) => 0.2 * ((t - 1.1) * (t - 1.1) - w * w),
      );

      final events = _at40(port);

      expect(_directions(events), [false, true, false]);
      expectCrossing(events[0], 40, 1.1 - sqrt(3) * w, retrograde: false);
      expectCrossing(events[1], 40, 1.1, retrograde: true);
      expectCrossing(events[2], 40, 1.1 + sqrt(3) * w, retrograde: false);
    });

    test('a speed change without a turn is not a failure', () {
      final port = FunctionPort(
        longitude: (t) => 40 + 0.001 * (t - 1.1),
        speed: (t) => t > 1.09 && t < 1.11 ? -0.001 : 0.001,
      );
      expect(
        splitDays(port, Body.mercury, 0, 2).stationaryPoints,
        hasLength(2),
        reason: 'precondition',
      );

      final events = _at40(port);

      expect(_directions(events), [false]);
    });

    test('a stationary sample 0.3 arcseconds from the degree', () {
      final events = _at40(_peak(0, offset: 0.03));

      expect(events, hasLength(1));
      expectCrossing(events.single, 40, 1.1, retrograde: true, touch: true);
    });

    test('a window stops halfway to the next station', () {
      const w = 0.03;
      final port = FunctionPort(
        longitude: (t) {
          final x = t - 1.1;
          return 40 + 0.2 * (x * x * x / 3 - w * w * x - 2 * w * w * w / 3);
        },
        speed: (t) => 0.2 * ((t - 1.1) * (t - 1.1) - w * w),
      );

      final events = _at40(port);

      expect(events, hasLength(2));
      expectCrossing(events[0], 40, 1.1 - w, retrograde: true, touch: true);
      expectCrossing(events[1], 40, 1.1 + 2 * w, retrograde: false);
    });
  });

  group('turns at the range ends', () {
    for (final (name, build, directions) in [
      ('a highest point', _peak, [false, true]),
      ('a lowest point', _trough, [true, false]),
    ]) {
      for (final (end, offset, from, to) in [
        ('end', 0.0017, 0.5, 1.001),
        ('start', -0.0017, 0.999, 1.5),
      ]) {
        test('a turn just inside a range $end: $name', () {
          final port = build(1e-8, t0: 1, offset: offset);
          expect(
            splitDays(port, Body.mercury, from, to).stationaryPoints,
            isEmpty,
            reason: 'precondition',
          );

          final events = _at40(port, from, to);

          expect(_directions(events), directions);
          expectCrossing(
            events[0],
            40,
            1 - sqrt(1e-7),
            retrograde: directions[0],
          );
          expectCrossing(
            events[1],
            40,
            1 + sqrt(1e-7),
            retrograde: directions[1],
          );
        });
      }
    }

    test('a range-end window stops halfway to the nearest station', () {
      const w = 0.03;
      final port = FunctionPort(
        longitude: (t) {
          final x = t - 1.1;
          return 40 + 0.2 * (x * x * x / 3 - w * w * x + 2 * w * w * w / 3);
        },
        speed: (t) => 0.2 * (t - 1.1 + w) * (t - 1.1 - w - 0.003),
      );
      expect(
        splitDays(port, Body.mercury, 0.5, 1.1 + w + 0.001).stationaryPoints,
        hasLength(1),
        reason: 'precondition',
      );

      final events = _at40(port, 0.5, 1.1 + w + 0.001);

      expect(events, hasLength(2));
      expectCrossing(events[0], 40, 1.1 - 2 * w, retrograde: false);
      expectCrossing(events[1], 40, 1.1 + w, retrograde: false, touch: true);
    });

    test('two searches that find one turn', () {
      // The stationary search and the range-end search both reach the turn: the
      // speed is zero before it, in the range, and again just past the end.
      for (final (delta, count) in [(0.0, 1), (4e-10, 2)]) {
        final port = FunctionPort(
          longitude: (t) => 40 + delta - 0.1 * (t - 1.1018) * (t - 1.1018),
          speed: (t) => (t - 1.1015) * (t - 1.1022),
        );

        final events = _at40(port, 0.5, 1.1019);
        final found = _turnsOf(port, Body.mercury, 0.5, 1.1019);

        expect(events, hasLength(count), reason: '$delta');
        expect(found.turns, hasLength(1), reason: '$delta');
        expect(found.runEnds, {found.turns.single.timeUtc}, reason: '$delta');
      }
    });

    test(
      'a turn a stationary point shows stays shown when a range end finds it '
      'too',
      () {
        // The speed is zero before the turn, so nothing past the end shows it.
        for (final (delta, end, count) in [
          (0.0, 1.1003, 1),
          (4e-10, 1.1001, 2),
          (4e-10, 1.1003, 2),
          (4e-10, 1.1007, 2),
        ]) {
          final port = _peak(delta, offset: -0.001);

          final events = _at40(port, 0.5, end);

          expect(events, hasLength(count), reason: '$delta to $end');
        }
      },
    );

    test('a turn whose stationary instant cannot be asked still counts', () {
      // The port ends before the speed reaches zero.
      final peak = _peak(1e-8, t0: 1, offset: 0.0017);
      final port = FunctionPort(
        longitude: peak.longitude,
        speed: peak.speed,
        covered: UtcRange(DateTime.utc(1800), day(1.001)),
      );

      final events = _at40(port, 0.5, 1.001);

      expect(_directions(events), [false, true]);
    });

    test('a turn the speed does not reach within a day past the end fails '
        'instead of dropping a crossing', () {
      // The speed is zero two days after the turn.
      final port = _peak(1e-8, t0: 1, offset: 2);

      final result = findDegreeCrossings(
        port,
        splitDays(port, Body.mercury, 0.5, 1.001),
        degrees: {40},
      );

      expect(result, isA<CrossingUnshownReversal>());
    });

    test('at a coverage end, a speed that is not slowing shows no turn', () {
      final peak = _peak(1e-8, t0: 1);
      final port = FunctionPort(
        longitude: peak.longitude,
        speed: (_) => 1e-4,
        covered: UtcRange(DateTime.utc(1800), day(1.001)),
      );

      final result = findDegreeCrossings(
        port,
        splitDays(port, Body.mercury, 0.5, 1.001),
        degrees: {40},
      );

      expect(result, isA<CrossingUnshownReversal>());
    });

    test('at a coverage end, a speed slowing too gently shows no turn', () {
      // Slowing so little that zero is far more than a day away.
      final peak = _peak(1e-8, t0: 1);
      final port = FunctionPort(
        longitude: peak.longitude,
        speed: (t) => 1e-4 - 1e-8 * (t - 0.5),
        covered: UtcRange(DateTime.utc(1800), day(1.001)),
      );

      final result = findDegreeCrossings(
        port,
        splitDays(port, Body.mercury, 0.5, 1.001),
        degrees: {40},
      );

      expect(result, isA<CrossingUnshownReversal>());
    });

    test('a failure while checking the speed past a range end is returned', () {
      final split = splitDays(
        _peak(1e-8, t0: 1, offset: 0.0017),
        Body.mercury,
        0.5,
        1.001,
      );

      final result = findDegreeCrossings(
        _peak(
          1e-8,
          t0: 1,
          offset: 0.0017,
          failWhen: (utc) => utc.isAfter(day(1.001)),
        ),
        split,
        degrees: {40},
      );

      expect(result, isA<CrossingEphemerisFailure>());
    });

    test('a range ending or starting at the turn', () {
      for (final (from, to) in const [(0.5, 1.1), (1.1, 1.5), (1.1, 1.1)]) {
        final high = _at40(_peak(0), from, to);
        expect(high, hasLength(1), reason: '$from to $to');
        expectCrossing(high.single, 40, 1.1, retrograde: true, touch: true);

        final low = _at40(_trough(0), from, to);
        expect(low, hasLength(1), reason: '$from to $to');
        expectCrossing(low.single, 40, 1.1, retrograde: false, touch: true);
      }
    });
  });

  group('beside a repeat of time', () {
    final table = testTable([(1, 10)]);

    test('a turn beside a repeating step', () {
      for (final (delta, count) in [(0.0, 1), (1e-9, 2)]) {
        final port = steppedPort(
          (t) => 40 + delta - 0.1 * (t - 1.002) * (t - 1.002),
          (d) => -0.2 * (d - 1.002),
          [(1, -0.046)],
        );

        final events = eventsOf(
          port,
          Body.mercury,
          0,
          2,
          degrees: {40},
          leapSeconds: table,
        );

        expect(events, hasLength(count), reason: '$delta');
      }
    });

    test('a search never crosses a repeat', () {
      const s = 1 / 86400;
      const start = 50 - 13 + 13 * 0.023 * s;
      // The speed turns just past the range end that is near the degree, so a
      // turn found there would count.
      for (final (from, to, speed)
          in <(double, double, double Function(double))>[
            (1 - 3600 * s, 1 + 0.03 * s, (d) => d < 1.0005 ? 13 : -13),
            (1 - 0.04 * s, 1.04, (d) => d < 0.9995 ? -13 : 13),
          ]) {
        final port = steppedPort((d) => start + 13 * d, speed, [(1, -0.046)]);

        final found = _turnsOf(
          port,
          Body.moon,
          from,
          to,
          table: table,
          degree: 50,
        );

        expect(found.turns, isEmpty, reason: '$from to $to');
      }
    });
  });

  group('the cost and failures of a search', () {
    test('no search for a degree not asked for', () {
      final port = _peak(0);
      final split = splitDays(port, Body.mercury, 0, 2);
      final calls = port.calls;

      final events = eventsIn(findDegreeCrossings(port, split, degrees: {39}));

      expect(events, isEmpty);
      expect(port.calls, calls);
    });

    test('a failure during a search is returned', () {
      final split = splitDays(_peak(0), Body.mercury, 0, 2);

      final result = findDegreeCrossings(
        _peak(0, failWhen: (_) => true),
        split,
        degrees: {40},
      );

      expect(result, isA<CrossingEphemerisFailure>());
    });

    test('a search ends within 120 evaluations', () {
      final port = _peak(0);
      final window = [_sampler(port)(day(0.6)), _sampler(port)(day(1.6))];
      final calls = port.calls;

      final turn = searchTurn(_sampler(port), window, highest: true);

      expect(turn!.longitude, 40.0);
      expect(port.calls - calls, lessThanOrEqualTo(120));
    });
  });
}
