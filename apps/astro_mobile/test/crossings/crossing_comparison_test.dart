// ZOD-TST-007: the query asked in pieces, and its rows compared with the scan,
// on synthetic motion.
import 'dart:math';

import 'package:astro_core/astro_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/support/crossing_comparison.dart';
import '../../integration_test/support/crossing_scan.dart';
import 'synthetic_port.dart';

const _second = Duration(seconds: 1);
const _microsecond = Duration(microseconds: 1);

final List<ScannedCrossing> _scanned = [
  (degree: 10, retrograde: false, after: day(1), until: day(2)),
  (degree: 11, retrograde: true, after: day(3), until: day(4)),
];

Crossing _row(
  DateTime at,
  int degree, {
  required bool retrograde,
  Body body = Body.mercury,
}) => Crossing(timeUtc: at, body: body, degree: degree, retrograde: retrograde);

/// The rows matching [_scanned], each at the edge of its allowed time.
final Crossing _first = _row(day(1).subtract(_second), 10, retrograde: false);
final Crossing _last = _row(day(4).add(_second), 11, retrograde: true);

Iterable<Crossing> _pieces(
  EphemerisPort port,
  Body body,
  double from,
  double to,
) => queryInPieces(port, body, from: day(from), to: day(to));

/// A body crossing 200 degrees 0.0101 degrees a day, on it at day 3660, where
/// the first piece of a longer range ends.
SyntheticPort _sharedInstant() => SyntheticPort(
  longitude: (d) => 200 + 0.0101 * (d - 3660),
  speed: (_) => 0.0101,
);

void main() {
  group('compareCrossings', () {
    test('matching rows, up to a second outside the step, have no '
        'difference', () {
      final result = compareCrossings(Body.mercury, _scanned, [_first, _last]);

      expect(result.difference, isNull);
      expect(result.compared, 2);
      expect(result.retrograde, 1);
    });

    group('reports the first difference', () {
      void reports(String name, List<Crossing> Function() rows, int compared) {
        test(name, () {
          final result = compareCrossings(Body.mercury, _scanned, rows());

          expect(result.difference, contains('mercury'));
          expect(result.compared, compared);
        });
      }

      reports('a missing row', () => [_first], 1);
      reports(
        'an extra row',
        () => [_first, _last, _row(day(5), 10, retrograde: true)],
        2,
      );
      reports(
        'a wrong degree',
        () => [_first, _row(day(3.5), 12, retrograde: true)],
        1,
      );
      reports(
        'a wrong mark',
        () => [_first, _row(day(3.5), 11, retrograde: false)],
        1,
      );
      reports(
        'a wrong body',
        () => [_row(day(1.5), 10, retrograde: false, body: Body.venus), _last],
        0,
      );
      reports(
        'an early row',
        () => [
          _row(day(1).subtract(_second + _microsecond), 10, retrograde: false),
          _last,
        ],
        0,
      );
      reports(
        'a late row',
        () => [
          _first,
          _row(day(4).add(_second + _microsecond), 11, retrograde: true),
        ],
        1,
      );
    });

    group('reports a stop with the pairs matched before it', () {
      void reports(
        String name,
        Iterable<ScannedCrossing> Function() scanned,
        Iterable<Crossing> Function() rows,
        String stop,
      ) {
        test(name, () {
          final result = compareCrossings(Body.mercury, scanned(), rows());

          expect(result.difference, allOf(contains('mercury'), contains(stop)));
          expect(result.compared, 1);
          expect(result.retrograde, 0);
        });
      }

      Iterable<ScannedCrossing> stoppingScan() sync* {
        yield _scanned.first;
        throw ScanStopped('too near a degree');
      }

      Iterable<Crossing> stoppingQuery() sync* {
        yield _first;
        throw QueryStopped('no answer');
      }

      reports(
        'of the scan',
        stoppingScan,
        () => [_first, _last],
        'ScanStopped: too near a degree',
      );
      reports(
        'of the query',
        () => _scanned,
        stoppingQuery,
        'QueryStopped: no answer',
      );
    });
  });

  group('queryInPieces', () {
    test('a crossing on the instant two pieces share is one row', () {
      final port = _sharedInstant();
      for (final (from, to) in [(0.0, 3660.0), (3660.0, 7320.0)]) {
        final half = queryCrossings(
          port,
          CrossingQuery(
            bodies: const SingleBody(Body.saturn),
            start: day(from),
            end: day(to),
          ),
        );
        expect(
          [
            for (final row in (half as CrossingQuerySuccess).rows)
              if (row.degree == 200) row.timeUtc,
          ],
          [day(3660)],
          reason: 'precondition: the half from day $from reports it',
        );
      }

      final rows = _pieces(port, Body.saturn, 0, 7320).toList();

      expect(
        [for (final row in rows) row.degree],
        [for (var degree = 164; degree <= 236; degree++) degree],
      );
      expect(rows.singleWhere((row) => row.degree == 200).timeUtc, day(3660));
    });

    test('the scan and the query agree across pieces', () {
      final port = _sharedInstant();

      final result = compareCrossings(
        Body.saturn,
        scanCrossings(
          port,
          Body.saturn,
          from: day(0),
          to: day(7320),
          step: const Duration(hours: 7),
        ),
        _pieces(port, Body.saturn, 0, 7320),
      );

      expect(result.difference, isNull);
      expect(result.compared, 73);
    });

    test('the scan and the query agree on a retrograde loop', () {
      final port = SyntheticPort(
        longitude: (d) =>
            0.35 + 0.1 * (pow(d - 5, 3) / 3 - 4 * (d - 5)).toDouble(),
        speed: (d) => 0.1 * (pow(d - 5, 2).toDouble() - 4),
      );

      final result = compareCrossings(
        Body.mercury,
        scanCrossings(
          port,
          Body.mercury,
          from: day(0),
          to: day(10),
          step: const Duration(minutes: 10),
        ),
        _pieces(port, Body.mercury, 0, 10),
      );

      expect(result.difference, isNull);
      expect(result.compared, 6);
      expect(result.retrograde, 1);
    });

    test('reports a crossing just after the shared instant, from the second '
        'piece', () {
      final port = SyntheticPort(
        longitude: (d) => 200 - 5e-12 + (d - 3660),
        speed: (_) => 1,
      );

      final rows = _pieces(port, Body.sun, 0, 3661).toList();

      expect(rows, hasLength(3661));
      expect(
        rows.where((row) => row.degree == 200 && row.timeUtc == day(3660)),
        hasLength(1),
      );
    });

    test('asks for every row', () {
      final port = SyntheticPort(
        longitude: (d) => 0.5 + 13 * d,
        speed: (_) => 13,
      );

      expect(_pieces(port, Body.moon, 0, 200), hasLength(2600));
    });

    group('stops when the query is', () {
      Matcher stopsWith(String result) => throwsA(
        isA<QueryStopped>().having(
          (stop) => '$stop',
          'toString',
          contains(result),
        ),
      );

      test('rejected', () {
        expect(
          () => queryInPieces(
            _sharedInstant(),
            Body.sun,
            from: DateTime.utc(1899),
            to: DateTime.utc(1901),
          ).toList(),
          stopsWith('CrossingQueryRejected'),
        );
      });

      test('not answered', () {
        final port = SyntheticPort(longitude: (d) => d, failWhen: (_) => true);

        expect(
          () => _pieces(port, Body.sun, 0, 10).toList(),
          stopsWith('CrossingQueryFailed'),
        );
      });
    });
  });
}
