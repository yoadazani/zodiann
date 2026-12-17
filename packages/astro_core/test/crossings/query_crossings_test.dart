// ZOD-CRS-004: the degree-crossing query over synthetic motions: its rows, the
// row cap, the limits and what it asks near the ends of a range.
import 'package:astro_core/astro_core.dart';
import 'package:test/test.dart';

import 'bodies_port.dart';
import 'crossing_support.dart';
import 'function_port.dart';

const _us = Duration(microseconds: 1);

CrossingQuery _between(
  CrossingBodies bodies,
  double from,
  double to, {
  ZodiacSign? sign,
  int? degreeInSign,
  bool allRows = false,
}) => CrossingQuery(
  bodies: bodies,
  start: day(from),
  end: day(to),
  sign: sign,
  degreeInSign: degreeInSign,
  allRows: allRows,
);

CrossingQuerySuccess _succeed(EphemerisPort port, CrossingQuery query) {
  final result = queryCrossings(port, query);
  expect(result, isA<CrossingQuerySuccess>(), reason: '$result');
  return result as CrossingQuerySuccess;
}

/// Every body's rows from the existing functions, merged by time then body.
List<Crossing> _expectedRows(EphemerisPort port, CrossingQuery query) {
  final rows = [
    for (final body in query.bodies.included)
      ...crossingsFrom(
        findDegreeCrossings(
          port,
          splitDays(port, body, daysOf(query.start), daysOf(query.end)),
          degrees: query.degrees,
        ) as CrossingSearchSuccess,
      ),
  ];
  return rows..sort((a, b) {
    final byTime = a.timeUtc.compareTo(b.timeUtc);
    return byTime != 0 ? byTime : a.body.index.compareTo(b.body.index);
  });
}

List<int> _degrees(CrossingQuerySuccess success) => [
  for (final row in success.rows) row.degree,
];

void main() {
  group('rows', () {
    test('one body gives its own rows', () {
      final port = tenBodies();
      final query = _between(const SingleBody(Body.mars), 0, 100);

      final success = _succeed(port, query);

      expect(success.rows, _expectedRows(tenBodies(), query));
      expect(success.rows, isNotEmpty);
      expect({for (final row in success.rows) row.body}, {Body.mars});
      expect(success.total, success.rows.length);
      expect({for (final (body, _) in port.asked) body}, {Body.mars});
    });

    test('all except the Moon merges every body by time', () {
      final port = tenBodies();
      final query = _between(const AllExceptMoon(), 0, 100);

      final success = _succeed(port, query);

      final expected = _expectedRows(tenBodies(), query);
      expect(
        {for (final row in expected.take(10)) row.body}.length,
        greaterThan(1),
        reason: 'precondition',
      );
      expect(success.rows, expected);
      expect(success.total, expected.length);
      final askedBodies = {for (final (body, _) in port.asked) body};
      expect(askedBodies, const AllExceptMoon().included.toSet());
      expect(askedBodies, isNot(contains(Body.moon)));
    });

    test('the Moon is computed when it is the one body', () {
      final port = BodiesPort({Body.moon: linear(0.5, 13)});

      final success = _succeed(
        port,
        _between(const SingleBody(Body.moon), 0, 3),
      );

      expect(success.rows, hasLength(39));
      expect({for (final row in success.rows) row.body}, {Body.moon});
    });

    test('bodies at one instant are in Body order', () {
      const together = [Body.sun, Body.venus, Body.mars];
      final port = BodiesPort({
        for (final body in const AllExceptMoon().included)
          body: together.contains(body)
              ? linear(10.25, 1)
              : linear(200.5, 0.001),
      });

      final success = _succeed(
        port,
        _between(const AllExceptMoon(), 0, 40, sign: ZodiacSign.aries),
      );

      expect(success.rows, hasLength(19 * together.length));
      for (var i = 0; i < success.rows.length; i += together.length) {
        final group = success.rows.sublist(i, i + together.length);
        expect({for (final row in group) row.timeUtc}, hasLength(1));
        expect([for (final row in group) row.body], together);
      }
    });

    test('a filter asks the solver for those degrees only', () {
      List<int> degreesFor({ZodiacSign? sign, int? degreeInSign}) => _degrees(
        _succeed(
          BodiesPort({Body.sun: linear(0.5, 1)}),
          _between(
            const SingleBody(Body.sun),
            0,
            360,
            sign: sign,
            degreeInSign: degreeInSign,
          ),
        ),
      );

      expect(degreesFor(sign: ZodiacSign.leo), [
        for (var degree = 120; degree < 150; degree++) degree,
      ]);
      expect(degreesFor(degreeInSign: 15), [
        for (var degree = 15; degree < 360; degree += 30) degree,
      ]);
      expect(degreesFor(sign: ZodiacSign.leo, degreeInSign: 15), [135]);
      expect(degreesFor(), [
        for (var degree = 1; degree < 360; degree++) degree,
        0,
      ]);
    });

    test('a range with no crossing is an empty success', () {
      final success = _succeed(
        BodiesPort({Body.sun: linear(10.25, 0.001)}),
        _between(const SingleBody(Body.sun), 0, 1),
      );

      expect(success.rows, isEmpty);
      expect(success.total, 0);
    });

    test('a single instant on a degree is one row', () {
      final success = _succeed(
        BodiesPort({Body.sun: linear(40, 1)}),
        _between(const SingleBody(Body.sun), 0, 0),
      );

      expect(success.rows.single.degree, 40);
      expect(success.rows.single.timeUtc, day(0));
      expect(success.total, 1);
    });

    test('the rows cannot be changed', () {
      for (final (to, shown) in const [(100.0, 100), (2600.0, 2500)]) {
        final success = _succeed(
          BodiesPort({Body.sun: linear(0.5, 1)}),
          _between(const SingleBody(Body.sun), 0, to),
        );

        expect(success.rows, hasLength(shown));
        expect(success.total, to);
        expect(success.rows.clear, throwsUnsupportedError);
      }
    });

    test('the leap-second table reaches the solver', () {
      // A second the port's clock gains at day 2.5, passing 76 degrees.
      const start = 76 - 13 * (2.5 + 0.5 / 86400);
      CrossingQueryResult query(LeapSecondTable table) => queryCrossings(
        BodiesPort({
          Body.moon: steppedPort((d) => start + 13 * d, (_) => 13, [
            (2.5, 1.0),
          ]),
        }),
        _between(
          const SingleBody(Body.moon),
          2,
          4,
          sign: ZodiacSign.gemini,
          degreeInSign: 16,
        ),
        leapSeconds: table,
      );

      final without = query(testTable([(1, 10)]));
      final with_ = query(testTable([(1, 10), (2.5, 11)]));

      expect(
        without,
        isA<CrossingQueryFailed>().having(
          (r) => r.failure,
          'failure',
          isA<CrossingUnexplainedJump>(),
        ),
      );
      expect(with_, isA<CrossingQuerySuccess>(), reason: '$with_');
      expect(_degrees(with_ as CrossingQuerySuccess), [76]);
    });
  });

  group('row cap', () {
    BodiesPort moon() => BodiesPort({Body.moon: linear(0.5, 10)});

    /// A range holding exactly [crossings] crossings of the Moon.
    CrossingQuery holding(int crossings, {bool allRows = false}) => _between(
      const SingleBody(Body.moon),
      0,
      crossings / 10,
      allRows: allRows,
    );

    test('2499 and 2500 crossings are all returned', () {
      for (final crossings in [2499, 2500]) {
        final success = _succeed(moon(), holding(crossings));

        expect(success.rows, hasLength(crossings));
        expect(success.total, crossings);
      }
    });

    test('past 2500 the first rows by time are returned with the true '
        'total', () {
      for (final crossings in [2501, 2600]) {
        final success = _succeed(moon(), holding(crossings));

        expect(success.rows, hasLength(2500));
        expect(success.total, crossings);
        expect(
          success.rows,
          _expectedRows(moon(), holding(crossings)).take(2500).toList(),
        );
      }
    });

    test('all rows returns everything', () {
      final success = _succeed(moon(), holding(2600, allRows: true));

      expect(success.rows, hasLength(2600));
      expect(success.total, 2600);
      expect(success.rows, _expectedRows(moon(), holding(2600)));
    });

    test('the cap applies to the merged rows', () {
      final query = _between(const AllExceptMoon(), 0, 700);

      final success = _succeed(tenBodies(), query);

      final expected = _expectedRows(tenBodies(), query);
      expect(expected.length, greaterThan(2500), reason: 'precondition');
      expect(success.rows, expected.take(2500).toList());
      expect(success.total, expected.length);
    });
  });

  group('limits', () {
    BodiesPort port() => BodiesPort({
      Body.sun: linear(10.25, 0.001),
    }, covered: UtcRange(DateTime.utc(1700), DateTime.utc(2500)));

    CrossingQuery range(DateTime start, DateTime end) => CrossingQuery(
      bodies: const SingleBody(Body.sun),
      start: start,
      end: end,
    );

    void expectRejected(
      DateTime start,
      DateTime end,
      CrossingQueryRejectionReason reason,
    ) {
      final asked = port();

      final result = queryCrossings(asked, range(start, end));

      expect(
        result,
        isA<CrossingQueryRejected>().having((r) => r.reason, 'reason', reason),
        reason: '$start to $end',
      );
      expect(asked.asked, isEmpty);
    }

    const aDay = Duration(days: 1);

    test('3660 days is allowed, a microsecond more is not', () {
      final from = DateTime.utc(2000);
      final to = from.add(CrossingQuery.maxSpan);

      _succeed(port(), range(from, to));
      expectRejected(
        from,
        to.add(_us),
        CrossingQueryRejectionReason.rangeTooLong,
      );
    });

    test('the end before the start is rejected', () {
      final start = DateTime.utc(2000);

      expectRejected(
        start,
        start.subtract(_us),
        CrossingQueryRejectionReason.endBeforeStart,
      );
    });

    test('the supported range ends are included', () {
      _succeed(
        port(),
        range(SupportedDateRange.start, SupportedDateRange.start.add(aDay)),
      );
      _succeed(
        port(),
        range(SupportedDateRange.end.subtract(aDay), SupportedDateRange.end),
      );
    });

    test('a microsecond outside either end is rejected', () {
      expectRejected(
        SupportedDateRange.start.subtract(_us),
        SupportedDateRange.start.add(aDay),
        CrossingQueryRejectionReason.outsideSupportedRange,
      );
      expectRejected(
        SupportedDateRange.end.subtract(aDay),
        SupportedDateRange.end.add(_us),
        CrossingQueryRejectionReason.outsideSupportedRange,
      );
    });

    test('ten years from the end of 2090 passes 2100', () {
      final start = DateTime.utc(2090, 12, 31);
      final end = start.add(CrossingQuery.maxSpan);
      expect(
        end.isAfter(SupportedDateRange.end),
        isTrue,
        reason: 'precondition',
      );

      expectRejected(
        start,
        end,
        CrossingQueryRejectionReason.outsideSupportedRange,
      );
    });

    test('one reason, in order', () {
      expectRejected(
        DateTime.utc(1800, 1, 2),
        DateTime.utc(1800),
        CrossingQueryRejectionReason.endBeforeStart,
      );
      expectRejected(
        DateTime.utc(1880),
        DateTime.utc(1900),
        CrossingQueryRejectionReason.outsideSupportedRange,
      );
      expectRejected(
        DateTime.utc(2011),
        DateTime.utc(2000),
        CrossingQueryRejectionReason.endBeforeStart,
      );
    });
  });

  group('range ends', () {
    /// The Sun on 40 degrees at [instant], moving half a degree a day.
    FunctionPort on40At(double instant) => FunctionPort(
      longitude: (d) => 40 + 0.5 * (d - instant),
      speed: (_) => 0.5,
    );

    BodiesPort bare(FunctionPort motion) => BodiesPort({
      Body.sun: motion,
    }, covered: UtcRange(DateTime.utc(1700), DateTime.utc(2500)));

    void expectOneRowAt(DateTime instant, DateTime start, DateTime end) {
      final motion = on40At(daysOf(instant));
      expect(
        (motion.position(
          Body.sun,
          instant,
        ) as EphemerisSuccess).position.longitude,
        40,
        reason: 'precondition',
      );
      final port = bare(motion);

      final success = _succeed(
        port,
        CrossingQuery(
          bodies: const SingleBody(Body.sun),
          start: start,
          end: end,
        ),
      );

      expect(success.rows.single.degree, 40);
      expect(success.rows.single.timeUtc, instant);
      expect([
        for (final (_, utc) in port.asked)
          if (!SupportedDateRange.range.contains(utc)) utc,
      ], isEmpty);
    }

    test('the port is never asked past the last supported instant', () {
      final end = SupportedDateRange.end;

      expectOneRowAt(end, end.subtract(const Duration(days: 1)), end);
    });

    test('the port is never asked before the first supported instant', () {
      final start = SupportedDateRange.start;

      expectOneRowAt(start, start, start.add(const Duration(days: 1)));
    });

    test('inside the supported range the solver still looks past the end', () {
      final port = bare(on40At(100));

      final success = _succeed(
        port,
        _between(const SingleBody(Body.sun), 99, 100),
      );

      expect(success.rows.single.degree, 40);
      expect(port.asked.any((call) => call.$2.isAfter(day(100))), isTrue);
    });
  });

  group('progress', () {
    test('every body reports once, in order, and the rows are unchanged', () {
      final port = tenBodies();
      final query = _between(const AllExceptMoon(), 0, 30);
      final calls = <(int, int)>[];

      final result = queryCrossings(
        port,
        query,
        onBodyDone: (done, total) => calls.add((done, total)),
      );

      expect(calls, [for (var done = 1; done <= 10; done++) (done, 10)]);
      expect(result, isA<CrossingQuerySuccess>());
      expect(
        (result as CrossingQuerySuccess).rows,
        _succeed(tenBodies(), query).rows,
      );
    });

    test('a rejected range reports nothing', () {
      final calls = <(int, int)>[];

      final result = queryCrossings(
        tenBodies(),
        _between(const AllExceptMoon(), 10, 0),
        onBodyDone: (done, total) => calls.add((done, total)),
      );

      expect(result, isA<CrossingQueryRejected>());
      expect(calls, isEmpty);
    });
  });
}
