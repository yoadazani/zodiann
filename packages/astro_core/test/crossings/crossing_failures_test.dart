// ZOD-CRS-002: a search that cannot be completed returns why, and no events.
import 'dart:isolate';
import 'dart:math';

import 'package:astro_core/astro_core.dart';
import 'package:test/test.dart';

import 'crossing_support.dart';
import 'function_port.dart';

/// Degrees 11 and 12 are reached at days 0.75 and 1.75.
FunctionPort _linear({bool Function(DateTime utc)? failWhen}) => FunctionPort(
  longitude: (t) => 10.25 + t,
  speed: (_) => 1,
  failWhen: failWhen,
);

/// Whether [utc] is off the twelve-hour grid the Sun is sampled on.
bool _offGrid(DateTime utc) =>
    utc.difference(epoch).inMicroseconds %
        const Duration(hours: 12).inMicroseconds !=
    0;

/// A direct, retrograde, direct loop around 100 degrees.
double _loop(double t) =>
    100 + 0.1 * (pow(t - 5, 3) / 3 - 4 * (t - 5)).toDouble();

double _loopSpeed(double t) => 0.1 * (pow(t - 5, 2).toDouble() - 4);

void main() {
  test('a failure while solving is returned, with no events', () {
    final split = splitDays(_linear(), Body.sun, 0, 2);
    final failing = _linear(failWhen: _offGrid);

    final result = findDegreeCrossings(failing, split);

    expect(
      result,
      isA<CrossingEphemerisFailure>().having(
        (r) => r.failure,
        'failure',
        isA<OutOfCoveredRange>().having(
          (f) => f.requested,
          'requested',
          day(0.75),
        ),
      ),
    );
  });

  test('a failure after earlier crossings still returns no events', () {
    final split = splitDays(_linear(), Body.sun, 0, 2);
    final failing = _linear(
      failWhen: (utc) => _offGrid(utc) && utc.isAfter(day(1.5)),
    );

    final result = findDegreeCrossings(failing, split);

    expect(result, isA<CrossingEphemerisFailure>());
  });

  test('a jump with no known cause names the degree and both sides', () {
    const start = 76 - 13 * (2.5 + 0.5 / 86400);
    final port = steppedPort((d) => start + 13 * d, (_) => 13, [(2.5, 1.0)]);

    final result = findDegreeCrossings(
      port,
      splitDays(port, Body.moon, 2, 4),
      degrees: {76},
      leapSeconds: testTable([(1, 10)]),
    );

    final jump = result as CrossingUnexplainedJump;
    expect(jump.body, Body.moon);
    expect(jump.degree, 76);
    expect(jump.before.longitude, lessThan(76));
    expect(jump.after.longitude, greaterThan(76));
    expect(
      jump.after.timeUtc.difference(jump.before.timeUtc),
      lessThanOrEqualTo(const Duration(microseconds: 1)),
    );
  });

  test('the search runs in an isolate', () async {
    final port = FunctionPort(longitude: _loop, speed: _loopSpeed);
    final split = splitDays(port, Body.mercury, 0, 10);
    final direct = eventsIn(findDegreeCrossings(port, split));

    final away = eventsIn(
      await Isolate.run(() => findDegreeCrossings(port, split)),
    );

    List<(int, DateTime, bool)> facts(List<CrossingEvent> events) => [
      for (final event in events)
        (event.degree, event.instant, event.retrograde),
    ];
    expect(away, hasLength(7));
    expect(facts(away), facts(direct));
  });
}
