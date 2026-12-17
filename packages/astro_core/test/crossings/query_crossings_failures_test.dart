// ZOD-CRS-004: a query that cannot compute one body returns why and no rows, and
// the whole query runs in an isolate.
import 'dart:isolate';

import 'package:astro_core/astro_core.dart';
import 'package:test/test.dart';

import 'bodies_port.dart';
import 'crossing_support.dart';
import 'function_port.dart';

/// Every body of "all" on a quiet motion, with [special] ones replaced.
BodiesPort _portWith(Map<Body, FunctionPort> special) => BodiesPort({
  for (final body in const AllExceptMoon().included) body: linear(10.25, 0.5),
  ...special,
});

CrossingQuery _all(
  double from,
  double to, {
  ZodiacSign? sign,
  int? degreeInSign,
}) => CrossingQuery(
  bodies: const AllExceptMoon(),
  start: day(from),
  end: day(to),
  sign: sign,
  degreeInSign: degreeInSign,
);

/// A motion whose position fails everywhere.
FunctionPort _failing() => linear(10.25, 1, failWhen: (_) => true);

/// Whether [utc] is off the twelve-hour grid Venus is sampled on.
bool _offGrid(DateTime utc) =>
    utc.difference(epoch).inMicroseconds %
        const Duration(hours: 12).inMicroseconds !=
    0;

CrossingQueryFailed _failed(CrossingQueryResult result) {
  expect(result, isA<CrossingQueryFailed>(), reason: '$result');
  return result as CrossingQueryFailed;
}

/// A port built where it is used, as a background isolate must: every body, the
/// Moon too, with Venus failing after day 100.
BodiesPort _isolatePort() {
  final port = tenBodies();
  port.motions[Body.moon] = linear(0.5, 13);
  port.motions[Body.venus] = linear(
    16.25,
    0.44,
    failWhen: (utc) => utc.isAfter(day(100)),
  );
  return port;
}

/// Top level, so the closure sent to the isolate holds only the request.
Future<CrossingQueryResult> _away(CrossingQuery query) =>
    Isolate.run(() => queryCrossings(_isolatePort(), query));

void main() {
  group('failures', () {
    test('a split failure names the body and ends the query', () {
      final port = _portWith({Body.venus: _failing()});

      final failed = _failed(queryCrossings(port, _all(0, 2)));

      expect(failed.body, Body.venus);
      expect(
        failed.failure,
        isA<CrossingEphemerisFailure>().having(
          (r) => r.failure,
          'failure',
          isA<OutOfCoveredRange>().having(
            (f) => f.requested,
            'requested',
            day(0),
          ),
        ),
      );
      expect(
        {for (final (body, _) in port.asked) body},
        {Body.sun, Body.mercury, Body.venus},
      );
    });

    test('a failure while solving is the same kind', () {
      final port = _portWith({
        Body.venus: linear(10.25, 1, failWhen: _offGrid),
      });

      final failed = _failed(queryCrossings(port, _all(0, 2)));

      expect(failed.body, Body.venus);
      expect(
        failed.failure,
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

    test('an unshown reversal is passed on', () {
      // Up past 40, back below it and up again, while the speed says forward.
      final port = _portWith({
        Body.venus: FunctionPort(
          longitude: straightLines([
            (0, 39.9),
            (0.5, 40.0000001),
            (1, 39.9999999),
            (1.5, 40.1),
            (2, 40.2),
          ]),
          speed: (_) => 0.2,
        ),
      });

      final failed = _failed(queryCrossings(port, _all(0, 2)));

      expect(failed.body, Body.venus);
      expect(
        failed.failure,
        isA<CrossingUnshownReversal>().having((r) => r.degree, 'degree', 40),
      );
    });

    test('an unexplained jump is passed on', () {
      // A second Mars's clock gains at day 2.5, passing 76 degrees, which the
      // table does not hold.
      const start = 76 - 13 * (2.5 + 0.5 / 86400);
      final port = _portWith({
        Body.mars: steppedPort((d) => start + 13 * d, (_) => 13, [(2.5, 1.0)]),
      });

      final failed = _failed(
        queryCrossings(
          port,
          _all(2, 4, sign: ZodiacSign.gemini, degreeInSign: 16),
          leapSeconds: testTable([(1, 10)]),
        ),
      );

      expect(failed.body, Body.mars);
      expect(
        failed.failure,
        isA<CrossingUnexplainedJump>().having((r) => r.degree, 'degree', 76),
      );
    });

    test('the first failing body in order wins', () {
      final port = _portWith({Body.venus: _failing(), Body.mars: _failing()});

      final failed = _failed(queryCrossings(port, _all(0, 2)));

      expect(failed.body, Body.venus);
    });
  });

  group('isolate', () {
    test('a success crosses isolates', () async {
      for (final query in [
        _all(0, 50),
        CrossingQuery(
          bodies: const SingleBody(Body.moon),
          start: day(0),
          end: day(3),
        ),
      ]) {
        final direct =
            queryCrossings(_isolatePort(), query) as CrossingQuerySuccess;

        final away = await _away(query);

        expect(away, isA<CrossingQuerySuccess>(), reason: '$away');
        expect((away as CrossingQuerySuccess).rows, isNotEmpty);
        expect(away.rows, direct.rows);
        expect(away.total, direct.total);
      }
    });

    test('a rejection crosses isolates', () async {
      final away = await _away(_all(1, 0));

      expect(
        away,
        isA<CrossingQueryRejected>().having(
          (r) => r.reason,
          'reason',
          CrossingQueryRejectionReason.endBeforeStart,
        ),
      );
    });

    test('a failure crosses isolates', () async {
      final failed = _failed(await _away(_all(99, 102)));

      expect(failed.body, Body.venus);
      expect(
        failed.failure,
        isA<CrossingEphemerisFailure>().having(
          (r) => r.failure,
          'failure',
          isA<OutOfCoveredRange>(),
        ),
      );
    });
  });

  group('progress', () {
    test('a failing body ends the reports at the bodies before it', () {
      final calls = <(int, int)>[];

      final result = queryCrossings(
        _portWith({Body.venus: _failing()}),
        _all(0, 2),
        onBodyDone: (done, total) => calls.add((done, total)),
      );

      expect(result, isA<CrossingQueryFailed>());
      // Sun and Mercury come before Venus in Body order; the Moon is not in
      // "all except the Moon".
      expect(calls, [(1, 10), (2, 10)]);
    });
  });
}
