// T-CRS-3 (ZOD-TST-008): across the 359.9999 to 0 boundary the reported degree
// is 0, never 360 and never negative.
//
// How the boundary is handled (CRS-A5):
// * the degree of a longitude is its floor, so 359.9999 degrees is in degree
//   359 (Pisces 29);
// * a crossing at the boundary is reported as degree 0, forward and retrograde;
// * 360 and negative degrees never appear.
//
// A degree passed inside a leap second is included: T-CRS-3 judges the degree of
// every row, while only T-CRS-1 excludes a `DegreeJump`.
//
// The boundary cases are constructed on synthetic motions, and each states the
// longitude it starts from or passes. Run from `packages/astro_core`.
import 'dart:math';

import 'package:astro_core/astro_core.dart'
    show
        Body,
        Crossing,
        CrossingQuery,
        CrossingQuerySuccess,
        CrossingSearchSuccess,
        DegreeCrossing,
        DegreeJump,
        EphemerisSuccess,
        LeapSecondTable,
        SingleBody,
        ZodiacPosition,
        ZodiacSign,
        crossingsFrom,
        findDegreeCrossings,
        queryCrossings;
import 'package:test/test.dart';

import '../crossings/crossing_support.dart';
import '../crossings/function_port.dart';

/// The largest double below 360.
const _lastBelow360 = 359.99999999999994;

FunctionPort _linear(double start, double speed) =>
    FunctionPort(longitude: (d) => start + speed * d, speed: (_) => speed);

/// The rows of a search over `[from, to]` days, after checking that no row has a
/// degree outside 0 to 359.
List<Crossing> _rows(
  FunctionPort port,
  Body body,
  double from,
  double to, {
  Set<int>? degrees,
  LeapSecondTable? leapSeconds,
}) {
  final result = findDegreeCrossings(
    port,
    splitDays(port, body, from, to),
    degrees: degrees,
    leapSeconds: leapSeconds,
  );
  expect(result, isA<CrossingSearchSuccess>(), reason: '$result');
  final rows = crossingsFrom(result as CrossingSearchSuccess);
  for (final row in rows) {
    expect(row.degree, inInclusiveRange(0, 359));
  }
  return rows;
}

List<(int, bool)> _marks(List<Crossing> rows) => [
  for (final row in rows) (row.degree, row.retrograde),
];

void _expectAt(Crossing row, double d) => expect(
  row.timeUtc.difference(day(d)).abs(),
  lessThanOrEqualTo(const Duration(seconds: 1)),
  reason: '$row',
);

void main() {
  group('T-CRS-3', () {
    test('from 359.9999 forward into 0', () {
      final port = _linear(359.9999, 1);
      expect(
        (port.position(
          Body.sun,
          day(0),
        ) as EphemerisSuccess).position.longitude,
        359.9999,
      );
      final rows = _rows(port, Body.sun, 0, 0.5);
      expect(_marks(rows), [(0, false)]);
      _expectAt(rows.single, 0.0001);
      final fromSpec = _rows(_linear(359.9, 1), Body.sun, 0, 0.5);
      expect(_marks(fromSpec), [(0, false)]);
      _expectAt(fromSpec.single, 0.1);
    });

    test('from 0.0001 backward through 0 into 359.9999', () {
      final rows = _rows(_linear(0.0001, -1), Body.sun, 0, 0.0002);
      expect(_marks(rows), [(0, true)]);
      _expectAt(rows.single, 0.0001);
    });

    test('backward past 0 the next degree is 359', () {
      final rows = _rows(_linear(0.0001, -1), Body.sun, 0, 1.5);
      expect(_marks(rows), [(0, true), (359, true)]);
      _expectAt(rows[1], 1.0001);
    });

    test('ending at 359.9999 reports nothing', () {
      final port = _linear(359.9998, 1);
      expect(_rows(port, Body.sun, 0, 0.0001), isEmpty);
    });

    test('the largest longitude below 360', () {
      final port = FunctionPort(
        longitude: straightLines([(0, _lastBelow360), (1, 361)]),
        speed: (_) => 1,
      );
      expect(
        (port.position(
          Body.sun,
          day(0),
        ) as EphemerisSuccess).position.longitude,
        _lastBelow360,
      );
      final rows = _rows(port, Body.sun, 0, 0.5);
      expect(_marks(rows), [(0, false)]);
      _expectAt(rows.single, 0);
    });

    for (final (name, start, speed) in [
      ('forward', 359.5, 1.0),
      ('backward', 0.5, -1.0),
    ]) {
      for (final (range, from, to) in [
        ('inside the range', 0.0, 1.0),
        ('ending on it', 0.0, 0.5),
        ('starting on it', 0.5, 1.0),
      ]) {
        test('a sample exactly on 0, $name, $range', () {
          final port = _linear(start, speed);
          expect(
            (port.position(
              Body.sun,
              day(0.5),
            ) as EphemerisSuccess).position.longitude,
            0.0,
          );
          final rows = _rows(port, Body.sun, from, to);
          expect(_marks(rows), [(0, speed < 0)]);
          expect(rows.single.timeUtc, day(0.5));
        });
      }
    }

    for (final (name, start, speed) in [
      ('forward', 359.9999, 13.0),
      ('backward', 0.0001, -13.0),
    ]) {
      test('0 reached on three turns, $name', () {
        final port = _linear(start, speed);
        final rows = _rows(port, Body.moon, 0, 60);
        expect([
          for (final row in rows) row.degree,
        ], degreesAlongWalk((d) => start + speed * d, 0, 60));
        final zeros = [
          for (final row in rows)
            if (row.degree == 0) row,
        ];
        expect(zeros, hasLength(3));
        for (var turn = 0; turn < 3; turn++) {
          _expectAt(zeros[turn], (turn * 360 + 0.0001) / 13);
          expect(zeros[turn].retrograde, speed < 0);
        }
      });
    }

    test('a retrograde loop across 0 reaches it three times', () {
      double longitude(double d) =>
          360 + 0.1 * (pow(d - 5, 3) / 3 - 4 * (d - 5)).toDouble();
      final port = FunctionPort(
        longitude: longitude,
        speed: (d) => 0.1 * (pow(d - 5, 2).toDouble() - 4),
      );
      final rows = _rows(port, Body.mercury, 0, 10);
      expect([
        for (final row in rows) row.degree,
      ], degreesAlongWalk(longitude, 0, 10));
      final zeros = [
        for (final row in rows)
          if (row.degree == 0) row,
      ];
      expect([for (final row in zeros) row.retrograde], [false, true, false]);
      _expectAt(zeros[0], 5 - sqrt(12));
      _expectAt(zeros[1], 5);
      _expectAt(zeros[2], 5 + sqrt(12));
    });

    for (final (name, sign) in [('highest', -1.0), ('lowest', 1.0)]) {
      test('a turn exactly on 0, its $name point', () {
        final port = FunctionPort(
          longitude: (d) => sign * 0.1 * (d - 1) * (d - 1),
          speed: (d) => sign * 0.2 * (d - 1),
        );
        final result = findDegreeCrossings(
          port,
          splitDays(port, Body.mercury, 0, 2),
          degrees: {0},
        );
        final events = eventsIn(result);
        expect(events, hasLength(1));
        // Highest: leaves downward. Lowest: leaves upward.
        final crossing = events.single as DegreeCrossing;
        expect(crossing.degree, 0);
        expect(crossing.retrograde, sign < 0);
        expect(crossing.touch, isTrue);
        expect(
          crossing.timeUtc.difference(day(1)).abs(),
          lessThanOrEqualTo(const Duration(seconds: 1)),
        );
        // Wrapped by hand: no production angle helper judges the result.
        expect((crossing.longitude + 180) % 360 - 180, closeTo(0, 0.01 / 3600));
      });
    }

    test('the degree filter and the query: 0 is Aries 0, 359 is Pisces 29', () {
      final port = _linear(359.9999, 1);
      expect(_marks(_rows(port, Body.sun, 0, 0.5, degrees: {0})), [(0, false)]);
      expect(_rows(port, Body.sun, 0, 0.5, degrees: {359}), isEmpty);

      CrossingQuerySuccess query(FunctionPort port, ZodiacSign sign, int d) =>
          queryCrossings(
            port,
            CrossingQuery(
              bodies: const SingleBody(Body.sun),
              start: day(0),
              end: day(1.5),
              sign: sign,
              degreeInSign: d,
            ),
          ) as CrossingQuerySuccess;

      expect(_marks(query(port, ZodiacSign.aries, 0).rows), [(0, false)]);
      expect(query(port, ZodiacSign.pisces, 29).rows, isEmpty);
      final back = _linear(0.0001, -1);
      expect(_marks(query(back, ZodiacSign.aries, 0).rows), [(0, true)]);
      expect(_marks(query(back, ZodiacSign.pisces, 29).rows), [(359, true)]);
    });

    for (final (name, sign) in [('highest', -1.0), ('lowest', 1.0)]) {
      test('a turn just past 0, its $name point', () {
        List<Crossing> at(double past) => _rows(
          FunctionPort(
            longitude: (d) => -sign * past + sign * 0.1 * (d - 1.1) * (d - 1.1),
            speed: (d) => sign * 0.2 * (d - 1.1),
          ),
          Body.mercury,
          0,
          2,
          degrees: {0},
        );
        expect(_marks(at(1e-12)), [(0, sign > 0), (0, sign < 0)]);
        expect(at(-1e-12), isEmpty);
      });
    }

    for (final (name, shortOf, isJump) in [
      ('as a jump', 13 * 0.5 / 86400, true),
      ('within the tolerance', 1e-7, false),
    ]) {
      test('a leap second passing 0, $name', () {
        final port = steppedPort((d) => -shortOf + 13 * (d - 3), (_) => 13, [
          (3, 1),
        ]);
        final table = testTable([(1, 10), (3, 11)]);
        final events = eventsIn(
          findDegreeCrossings(
            port,
            splitDays(port, Body.moon, 2.5, 3.5),
            degrees: {0},
            leapSeconds: table,
          ),
        );
        expect(
          events.single,
          isJump ? isA<DegreeJump>() : isA<DegreeCrossing>(),
        );
        expect(events.single.degree, 0);
        final rows = _rows(
          port,
          Body.moon,
          2.5,
          3.5,
          degrees: {0},
          leapSeconds: table,
        );
        expect(_marks(rows), [(0, false)]);
      });
    }

    test('the degree of a longitude is its floor', () {
      final below = ZodiacPosition.fromLongitude(359.9999);
      expect((below.sign, below.degree), (ZodiacSign.pisces, 29));
      for (final longitude in [0.0, 360.0, -1e-15]) {
        final at = ZodiacPosition.fromLongitude(longitude);
        expect(
          (at.sign, at.degree),
          (ZodiacSign.aries, 0),
          reason: '$longitude',
        );
      }
    });
  });
}
