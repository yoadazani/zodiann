// ZOD-CRS-002: time steps. A repeat of time reports a degree once; a leap second
// that passes a degree is a jump; any other jump fails. The clocks are
// synthetic, so the expected instants are known.
import 'package:astro_core/astro_core.dart';
import 'package:astro_core/src/crossings/walk_points.dart';
import 'package:test/test.dart';

import 'crossing_support.dart';
import 'function_port.dart';

/// The Moon-like speed of these motions, in degrees per day.
const _v = 13.0;

/// One second, in days.
const _s = 1 / 86400;

const _microsecond = Duration(microseconds: 1);

/// The 1972-like step: at day 1 time goes back 46 ms, and 50 degrees is reached
/// 23 ms before and 23 ms after it.
const _repeatStart = 50 - _v + _v * 0.023 * _s;

FunctionPort _repeat() =>
    steppedPort((d) => _repeatStart + _v * d, (_) => _v, [(1, -0.046)]);

final _repeatTable = testTable([(1, 10)]);

/// A leap second at day 3 after the repeat at day 1.
final _leapTable = testTable([(1, 10), (3, 11)]);

/// The port of a motion at [speed] whose longitude just before the step at day 3
/// is [before], where the step moves time by [seconds].
FunctionPort _leap(
  double before, {
  double speed = _v,
  double seconds = 1,
  bool Function(DateTime utc)? failWhen,
}) {
  final start = before - speed * (3 - 0.046 * _s);
  return steppedPort((d) => start + speed * d, (_) => speed, [
    (1, -0.046),
    (3, seconds),
  ], failWhen: failWhen);
}

CrossingSearchResult _search(
  FunctionPort port,
  double from,
  double to,
  Set<int> degrees, {
  LeapSecondTable? table,
}) => findDegreeCrossings(
  port,
  splitDays(port, Body.moon, from, to),
  degrees: degrees,
  leapSeconds: table ?? _leapTable,
);

void main() {
  group('a repeat of time', () {
    for (final (name, from, to, first) in [
      ('a repeated degree is reported once', 0.0, 2.0, true),
      ('a range starting inside the repeat', 1 - 0.01 * _s, 2.0, false),
      ('a range ending inside the repeat', 0.0, 1 + 0.01 * _s, true),
      ('both ends inside the repeat', 1 - 0.01 * _s, 1 + 0.03 * _s, false),
      ('a long start, ending just after', 1 - 3600 * _s, 1 + 0.03 * _s, true),
      ('starting just before, ending long after', 1 - 0.04 * _s, 1.04, true),
    ]) {
      test(name, () {
        final events = eventsIn(
          _search(_repeat(), from, to, {50}, table: _repeatTable),
        );

        expect(events, hasLength(1));
        expect(events.single, isA<DegreeCrossing>());
        expect(events.single.degree, 50);
        expect(events.single.retrograde, isFalse);
        expect((events.single as DegreeCrossing).touch, isFalse);
        expect(
          events.single.instant.isBefore(day(1)),
          first,
          reason: '${events.single}',
        );
        expect(
          events.single.instant.difference(day(1)).abs(),
          lessThanOrEqualTo(const Duration(seconds: 1)),
        );
      });
    }

    test('a revolution cut near the repeat', () {
      const from = (50 + 1e-6 - 360 - _repeatStart) / _v;
      final port = _repeat();
      final split = splitDays(port, Body.moon, from, 2);
      expect(
        split.boundaries.whereType<FullRevolutionBoundary>(),
        isNotEmpty,
        reason: 'precondition',
      );

      final events = eventsIn(
        findDegreeCrossings(
          port,
          split,
          degrees: {50},
          leapSeconds: _repeatTable,
        ),
      );

      expect(events, hasLength(1));
    });

    /// The repeat port with straight lines in place of its motion between the
    /// first and last of [points]. Samples are hourly.
    FunctionPort bent(List<(double, double)> points) {
      final stepped = steppedPort((d) => _repeatStart + _v * d, (_) => _v, [
        (1, -0.046),
      ]);
      final from = points.first.$1;
      final to = points.last.$1;
      final lines = straightLines([
        (from, stepped.longitude(from)),
        ...points.sublist(1, points.length - 1),
        (to, stepped.longitude(to)),
      ]);
      return FunctionPort(
        longitude: (d) => d > from && d < to ? lines(d) : stepped.longitude(d),
        speed: stepped.speed,
      );
    }

    test('a repeat forgives only the degrees it passes again', () {
      // After the repeat, a reversal the speed does not show crosses 51.
      final port = bent([
        (1.02, 0),
        (1 + 1 / 24, 51.01),
        (1 + 2 / 24, 50.99),
        (1 + 3 / 24, 51.2),
        (1.14, 0),
      ]);

      final result = _search(port, 0, 1.2, {50, 51}, table: _repeatTable);

      expect(
        result,
        isA<CrossingUnshownReversal>().having((r) => r.degree, 'degree', 51),
      );
    });

    test('a repeat forgives one more crossing, not two', () {
      // The repeated degree is crossed again an hour or two after the repeat.
      final port = bent([(1.06, 0), (1 + 2 / 24, 49.9), (1.12, 0)]);

      final result = _search(port, 0, 1.2, {50}, table: _repeatTable);

      expect(result, isA<CrossingUnshownReversal>());
    });

    test('a repeating step too large fails', () {
      const start = 50 - _v + _v * 2.5 * _s;
      final port = steppedPort((d) => start + _v * d, (_) => _v, [(1, -5.0)]);

      final result = _search(port, 1 - 3600 * _s, 1 + 3600 * _s, {
        50,
      }, table: _repeatTable);

      expect(result, isA<CrossingUnexplainedJump>());
    });

    test('a point on a degree beside a repeat takes its direction from the '
        'other steps', () {
      const start = 50 - _v * (1 - 1e-6 * _s);
      final pinned = daysOf(day(1).subtract(_microsecond));
      final stepped = steppedPort((d) => start + _v * d, (_) => _v, [
        (1, -0.046),
      ]);
      final port = FunctionPort(
        longitude: (d) => d == pinned ? 50 : stepped.longitude(d),
        speed: stepped.speed,
      );

      final events = eventsIn(_search(port, 0, 2, {50}, table: _repeatTable));

      expect(events, hasLength(1));
      expect(events.single.instant, day(1).subtract(_microsecond));
      expect(events.single.retrograde, isFalse);
      expect((events.single as DegreeCrossing).touch, isFalse);
    });
  });

  group('a leap second', () {
    test('a degree inside a leap second is a jump', () {
      final events = eventsIn(_search(_leap(76 - _v * 0.5 * _s), 2, 4, {76}));

      final jump = events.single as DegreeJump;
      expect(jump.degree, 76);
      expect(jump.before.timeUtc, day(3).subtract(_microsecond));
      expect(jump.after.timeUtc, day(3));
      expect(jump.retrograde, isFalse);
      expect(jump.before.longitude, lessThan(76));
      expect(jump.after.longitude, greaterThan(76));
      expect(jump.segment.owns(jump.instant), isTrue);
    });

    test('a jump backward through a degree is retrograde', () {
      final port = _leap(76 + _v * 0.5 * _s, speed: -_v);

      final events = eventsIn(_search(port, 2, 4, {76}));

      final jump = events.single as DegreeJump;
      expect(jump.retrograde, isTrue);
      expect(jump.before.longitude, greaterThan(76));
      expect(jump.after.longitude, lessThan(76));
    });

    test('a side within 0.01 arcseconds is a crossing', () {
      for (final (before, instant) in [
        (76 - 1e-6, day(3).subtract(_microsecond)),
        (76 + 1e-6 - _v * _s, day(3)),
      ]) {
        final events = eventsIn(_search(_leap(before), 2, 4, {76}));

        expect(events.single, isA<DegreeCrossing>(), reason: '$before');
        expect(events.single.instant, instant, reason: '$before');
      }
    });

    test('a degree outside the jump is an ordinary crossing', () {
      final events = eventsIn(_search(_leap(76 - _v * 0.5 * _s), 2, 4, {80}));

      expect(events.single, isA<DegreeCrossing>());
    });

    test('a range of only the two instants', () {
      final port = _leap(76 - _v * 0.5 * _s);
      final split = splitIntoSegments(
        port,
        Body.moon,
        UtcRange(day(3).subtract(_microsecond), day(3)),
      ) as SegmentSplitSuccess;

      final events = eventsIn(
        findDegreeCrossings(
          port,
          split,
          degrees: {76},
          leapSeconds: _leapTable,
        ),
      );

      expect(events.single, isA<DegreeJump>());
    });

    test('a jump too large for a leap second fails', () {
      final result = _search(_leap(76 - _v * 0.5 * _s, seconds: 5), 2, 4, {76});

      expect(
        result,
        isA<CrossingUnexplainedJump>().having((r) => r.degree, 'degree', 76),
      );
    });

    test('a jump holding two degrees fails', () {
      // 1.157 degrees in the inserted second.
      final port = _leap(76 - 0.05, speed: 100000);
      for (final degrees in [
        {76, 77},
        {76},
      ]) {
        final result = _search(port, 3 - 2 * _s, 3 + 2 * _s, degrees);

        expect(result, isA<CrossingUnexplainedJump>(), reason: '$degrees');
      }
    });
  });

  group('a leap second starting on a degree', () {
    test('a jump from one degree past the next fails instead of throwing', () {
      // 75 degrees exactly 1 microsecond before the step, and 76 inside it.
      final pinned = daysOf(day(3).subtract(_microsecond));
      final stepped = _leap(75, speed: 100000);
      final port = FunctionPort(
        longitude: (d) => d == pinned ? 75 : stepped.longitude(d),
        speed: stepped.speed,
      );

      for (final degrees in [
        {75, 76},
        {76},
      ]) {
        final result = _search(port, 3 - 2 * _s, 3 + 2 * _s, degrees);

        expect(result, isA<CrossingUnexplainedJump>(), reason: '$degrees');
      }
    });
  });

  group('other jumps', () {
    test('a jump away from the table fails', () {
      const start = 76 - _v * (2.5 + 0.5 * _s);
      final port = steppedPort((d) => start + _v * d, (_) => _v, [(2.5, 1.0)]);

      expect(
        _search(port, 2, 4, {76}, table: _repeatTable),
        isA<CrossingUnexplainedJump>(),
      );
      expect(
        _search(port, 2, 4, {80}, table: _repeatTable),
        isA<CrossingSearchSuccess>(),
      );
    });

    test('an entry the port does not step at drops nothing', () {
      const start = 76 - _v * (3 - 0.5e-6 * _s);
      final port = steppedPort((d) => start + _v * d, (_) => _v, []);
      for (final table in [
        _leapTable,
        testTable([(3, 10)]),
      ]) {
        final events = eventsIn(_search(port, 2, 4, {76}, table: table));

        expect(
          events.single,
          isA<DegreeCrossing>(),
          reason: '${events.single}',
        );
        expect(events.single.instant, day(3).subtract(_microsecond));
      }
    });

    test('a failure at a step instant is returned', () {
      final split = splitDays(_leap(76), Body.moon, 2, 4);
      final failing = _leap(
        76,
        failWhen: (utc) => utc == day(3).subtract(_microsecond),
      );

      final result = findDegreeCrossings(
        failing,
        split,
        leapSeconds: _leapTable,
      );

      expect(result, isA<CrossingEphemerisFailure>());
    });
  });

  group('the table', () {
    test('the bundled table is the default', () {
      const z = 6210.0;
      expect(day(z), DateTime.utc(2017), reason: 'precondition');
      final port = steppedPort(
        (d) => 76 - 13 * (z + 0.5 * _s) + 13 * d,
        (_) => 13,
        [(z, 1.0)],
      );

      final events = eventsOf(port, Body.moon, z - 1, z + 1, degrees: {76});

      expect(events.single, isA<DegreeJump>());
    });

    test(
      'walked points hold both instants of each entry in the range, once',
      () {
        final split = splitDays(_repeat(), Body.moon, 0, 2);
        final port = _repeat();

        final points = walkPoints(
          split,
          _leapTable,
          (utc) => LongitudeSample(
            timeUtc: utc,
            longitude: normalizeDegrees(port.longitude(daysOf(utc))),
            speed: _v,
          ),
        );

        final instants = [for (final point in points) point.timeUtc];
        expect(instants, contains(day(1).subtract(_microsecond)));
        expect(instants.where((t) => t == day(1)), hasLength(1));
        expect(instants, isNot(contains(day(3))));
        for (var i = 1; i < instants.length; i++) {
          expect(instants[i].isAfter(instants[i - 1]), isTrue);
        }
      },
    );
  });
}
