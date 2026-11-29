// ZOD-CRS-004: the degree-crossing query's request and result types.
import 'package:astro_core/astro_core.dart';
import 'package:test/test.dart';

void main() {
  final from = DateTime.utc(2026);
  final to = DateTime.utc(2027);

  CrossingQuery query({ZodiacSign? sign, int? degreeInSign}) => CrossingQuery(
    bodies: const AllExceptMoon(),
    start: from,
    end: to,
    sign: sign,
    degreeInSign: degreeInSign,
  );

  group('bodies', () {
    test('all except the Moon is every other body, the node included, in '
        'order', () {
      expect(const AllExceptMoon().included, [
        Body.sun,
        Body.mercury,
        Body.venus,
        Body.mars,
        Body.jupiter,
        Body.saturn,
        Body.uranus,
        Body.neptune,
        Body.pluto,
        Body.node,
      ]);
    });

    test('one body is that body, the Moon included', () {
      for (final body in Body.values) {
        expect(SingleBody(body).included, [body]);
      }
    });

    test('the included bodies cannot be changed', () {
      for (final bodies in const [AllExceptMoon(), SingleBody(Body.sun)]) {
        expect(bodies.included.clear, throwsUnsupportedError);
      }
    });
  });

  group('request', () {
    test('the limits are the product limits', () {
      expect(CrossingQuery.maxSpan, const Duration(days: 3660));
      expect(CrossingQuery.maxRows, 2500);
    });

    test('the cap applies unless all rows are asked for', () {
      expect(query().allRows, isFalse);
    });

    test('no filter asks for every degree', () {
      expect(query().degrees, isNull);
    });

    test('a sign is its thirty degrees', () {
      expect(query(sign: ZodiacSign.leo).degrees, {
        for (var degree = 120; degree < 150; degree++) degree,
      });
    });

    test('a degree in sign is that degree of all twelve', () {
      expect(query(degreeInSign: 15).degrees, {
        15,
        45,
        75,
        105,
        135,
        165,
        195,
        225,
        255,
        285,
        315,
        345,
      });
    });

    test('a sign and a degree are one degree', () {
      expect(query(sign: ZodiacSign.aries, degreeInSign: 0).degrees, {0});
      expect(query(sign: ZodiacSign.taurus, degreeInSign: 0).degrees, {30});
      expect(query(sign: ZodiacSign.pisces, degreeInSign: 29).degrees, {359});
    });

    test('a degree in sign outside 0 to 29 throws', () {
      expect(() => query(degreeInSign: -1), throwsArgumentError);
      expect(() => query(degreeInSign: 30), throwsArgumentError);
      expect(query(degreeInSign: 0).degreeInSign, 0);
      expect(query(degreeInSign: 29).degreeInSign, 29);
    });

    test('a local instant throws', () {
      expect(
        () => CrossingQuery(
          bodies: const AllExceptMoon(),
          start: DateTime(2026),
          end: to,
        ),
        throwsArgumentError,
      );
      expect(
        () => CrossingQuery(
          bodies: const AllExceptMoon(),
          start: from,
          end: DateTime(2027),
        ),
        throwsArgumentError,
      );
    });

    test('a reversed or long range is not a programming error', () {
      final reversed = CrossingQuery(
        bodies: const AllExceptMoon(),
        start: to,
        end: from,
      );
      final long = CrossingQuery(
        bodies: const AllExceptMoon(),
        start: from,
        end: from.add(const Duration(days: 20000)),
      );

      expect(reversed.end, from);
      expect(long.start, from);
    });
  });

  group('result', () {
    test('success keeps an unchangeable copy of the rows', () {
      final row = Crossing(
        timeUtc: from,
        body: Body.sun,
        degree: 10,
        retrograde: false,
      );
      final given = [row];

      final success = CrossingQuerySuccess(rows: given, total: 1);
      given.add(row);

      expect(success.rows, [row]);
      expect(success.rows.clear, throwsUnsupportedError);
    });
  });
}
