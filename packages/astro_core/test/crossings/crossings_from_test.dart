// ZOD-CRS-003: the `Crossing` records built from a search. Expected values come
// from hand-built events and from the analytic motions themselves.
import 'dart:math';

import 'package:astro_core/astro_core.dart';
import 'package:test/test.dart';

import 'crossing_support.dart';
import 'function_port.dart';

CrossingSearchSuccess _search(
  FunctionPort port,
  Body body,
  double from,
  double to, {
  Set<int>? degrees,
  LeapSecondTable? table,
}) {
  final result = findDegreeCrossings(
    port,
    splitDays(port, body, from, to),
    degrees: degrees,
    leapSeconds: table,
  );
  expect(result, isA<CrossingSearchSuccess>(), reason: '$result');
  return result as CrossingSearchSuccess;
}

/// A highest point on 40 degrees at day 1.1, the speed reaching zero [offset]
/// days later.
FunctionPort _peak({double offset = 0}) => FunctionPort(
  longitude: (t) => 40 - 0.1 * (t - 1.1) * (t - 1.1),
  speed: (t) => -0.2 * (t - 1.1 - offset),
);

/// The mirror image: a lowest point.
FunctionPort _trough({double offset = 0}) => FunctionPort(
  longitude: (t) => 40 + 0.1 * (t - 1.1) * (t - 1.1),
  speed: (t) => 0.2 * (t - 1.1 - offset),
);

/// Direct, retrograde, direct around 100 degrees, stations at days 3 and 7.
FunctionPort _loop() => FunctionPort(
  longitude: (t) => 100 + 0.1 * (pow(t - 5, 3) / 3 - 4 * (t - 5)).toDouble(),
  speed: (t) => 0.1 * (pow(t - 5, 2).toDouble() - 4),
);

FunctionPort _linear(double start, double speed) =>
    FunctionPort(longitude: (t) => start + speed * t, speed: (_) => speed);

/// The Moon-like speed, in degrees per day, and one second in days.
const _v = 13.0;
const _s = 1 / 86400;

/// A leap second at day 3 (and the 1972-like step at day 1), with the longitude
/// [before] just before day 3.
FunctionPort _leap(double before, double speed) {
  final start = before - speed * (3 - 0.046 * _s);
  return steppedPort((d) => start + speed * d, (_) => speed, [
    (1, -0.046),
    (3, 1),
  ]);
}

final _leapTable = testTable([(1, 10), (3, 11)]);

void main() {
  group('crossingsFrom', () {
    test('copies each event in order, at full precision', () {
      final first = DateTime.utc(2026, 3, 1, 4, 5, 6, 700, 8);
      final second = DateTime.utc(2026, 3, 2, 9, 10, 11, 120, 13);
      LongitudeSample at(DateTime utc, double longitude, {double speed = 1}) =>
          LongitudeSample(timeUtc: utc, longitude: longitude, speed: speed);
      final segment = MotionSegment(
        retrograde: false,
        samples: [at(first, 359)],
      );
      // Deliberately inconsistent: the jump's segment and sample speeds say
      // retrograde, the event says forward. The row follows the event.
      final before = at(second, 359.9999, speed: -1);
      final back = MotionSegment(retrograde: true, samples: [before]);

      final rows = crossingsFrom(
        CrossingSearchSuccess(
          body: Body.venus,
          events: [
            DegreeCrossing(
              degree: 359,
              retrograde: true,
              segment: segment,
              timeUtc: first,
              longitude: 359,
              touch: false,
            ),
            DegreeJump(
              degree: 0,
              retrograde: false,
              segment: back,
              before: before,
              after: at(
                second.add(const Duration(microseconds: 1)),
                0.0001,
                speed: -1,
              ),
            ),
          ],
        ),
      );

      expect(rows, [
        Crossing(
          timeUtc: first,
          body: Body.venus,
          degree: 359,
          retrograde: true,
        ),
        Crossing(
          timeUtc: second,
          body: Body.venus,
          degree: 0,
          retrograde: false,
        ),
      ]);
    });

    test('the list cannot be changed', () {
      final found = crossingsFrom(_search(_linear(10.25, 1), Body.sun, 0, 2));
      final none = crossingsFrom(
        CrossingSearchSuccess(body: Body.sun, events: const []),
      );

      expect(none, isEmpty);
      expect(found.clear, throwsUnsupportedError);
      expect(none.clear, throwsUnsupportedError);
    });

    test('a degree passed three times is three rows, each marked', () {
      final rows = crossingsFrom(
        _search(_loop(), Body.mercury, 0, 10, degrees: {100}),
      );

      expect([for (final row in rows) row.degree], [100, 100, 100]);
      expect([for (final row in rows) row.retrograde], [false, true, false]);
      final at = [5 - sqrt(12), 5.0, 5 + sqrt(12)];
      for (var i = 0; i < 3; i++) {
        expect(
          rows[i].timeUtc.difference(day(at[i])).abs(),
          lessThanOrEqualTo(const Duration(seconds: 1)),
          reason: '${rows[i]}',
        );
      }
    });

    test("the mark is the event's, not the segment's", () {
      for (final (port, expected) in [
        (_peak(offset: 0.003), true),
        (_trough(offset: 0.003), false),
      ]) {
        final success = _search(port, Body.mercury, 0, 2, degrees: {40});
        expect(
          success.events.single.segment.retrograde,
          !expected,
          reason: 'precondition',
        );

        expect(crossingsFrom(success).single.retrograde, expected);
      }
    });

    test('a touch is one row marked with the direction after the turn', () {
      for (final (port, expected) in [(_peak(), true), (_trough(), false)]) {
        final success = _search(port, Body.mercury, 0, 2, degrees: {40});
        expect(
          (success.events.single as DegreeCrossing).touch,
          isTrue,
          reason: 'precondition',
        );

        final row = crossingsFrom(success).single;

        expect(row.degree, 40);
        expect(row.retrograde, expected);
        expect(
          row.timeUtc.difference(day(1.1)).abs(),
          lessThanOrEqualTo(const Duration(seconds: 1)),
        );
      }
    });

    test('a leap-second jump is one row at the last instant before it', () {
      for (final (port, expected) in [
        (_leap(76 - _v * 0.5 * _s, _v), false),
        (_leap(76 + _v * 0.5 * _s, -_v), true),
      ]) {
        final success = _search(
          port,
          Body.moon,
          2,
          4,
          degrees: {76},
          table: _leapTable,
        );
        expect(
          success.events.single,
          isA<DegreeJump>(),
          reason: 'precondition',
        );

        expect(crossingsFrom(success), [
          Crossing(
            timeUtc: day(3).subtract(const Duration(microseconds: 1)),
            body: Body.moon,
            degree: 76,
            retrograde: expected,
          ),
        ]);
      }
    });

    test('backward through 0 is degree 0, retrograde', () {
      final row = crossingsFrom(_search(_linear(0.3, -1), Body.sun, 0, 1))
          .single;

      expect(row.degree, 0);
      expect(row.retrograde, isTrue);
    });

    test('ranges sharing an instant on a degree give equal rows', () {
      for (final (from, to) in const [(0.0, 1.0), (1.0, 2.0), (1.0, 1.0)]) {
        final rows = crossingsFrom(
          _search(_linear(41, -1), Body.sun, from, to, degrees: {40}),
        );

        expect(rows, [
          Crossing(
            timeUtc: day(1),
            body: Body.sun,
            degree: 40,
            retrograde: true,
          ),
        ], reason: '$from to $to');
      }
    });

    test('every crossing of the mean node is retrograde', () {
      final port = FunctionPort(
        longitude: (d) => meanAscendingNodeAt(day(d)).longitude,
        speed: (_) => meanNodeSpeedDegreesPerDay,
      );

      final rows = crossingsFrom(_search(port, Body.node, 0, 100));

      expect(
        [for (final row in rows) row.degree],
        [125, 124, 123, 122, 121, 120],
      );
      for (final row in rows) {
        expect(
          row.retrograde,
          Body.node.hasConstantMeanRetrograde,
          reason: '$row',
        );
      }
    });
  });
}
