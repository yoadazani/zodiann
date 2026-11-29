// ZOD-CRS-004: the degree-crossing query against the production port (Swiss
// Ephemeris behind the product-range guard).
//
// Run only under the no-data-loss rules of
// docs/superpowers/specs/2026-11-29-zod-crs-002-crossing-solver-design.md,
// section 9: build it with the `zodiannDeviceTest` Gradle property, which gives
// the APK its own application id, and install and start that with adb. No
// Flutter tool command touches the device.
//
// The 20-second limit is "2 seconds a year" over 3,660 days, held for all the
// bodies together as well as for one. This is not the dense-scan comparison
// T-CRS-2 (ZOD-TST-007), and not the mid-range phone measurement (ZOD-NFR-004).
import 'package:astro_core/astro_core.dart';
import 'package:ephemeris_swiss/ephemeris_swiss.dart';
import 'package:ephemeris_swiss/ephemeris_swiss_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/swiss_data.dart';

const _budget = Duration(seconds: 20);

const _limit = Timeout(Duration(minutes: 10));

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final binding = SwissEphemerisBinding();
  final EphemerisPort port = SupportedRangeEphemeris(
    SwissEphemeris(source: NativeSwissCalculationSource(binding)),
  );

  setUpAll(() async {
    final data = await installTestSwissData();
    binding.setEphePath(data.path);
  });

  final from = DateTime.utc(2020);
  final to = from.add(CrossingQuery.maxSpan);

  /// Runs [query], which must succeed within the budget, with every row inside
  /// its range.
  CrossingQuerySuccess timed(String label, CrossingQuery query) {
    final watch = Stopwatch()..start();
    final result = queryCrossings(port, query);
    watch.stop();
    expect(result, isA<CrossingQuerySuccess>(), reason: '$label: $result');
    final success = result as CrossingQuerySuccess;
    // ignore: avoid_print
    print(
      'QUERY $label: ${success.total} crossings, ${success.rows.length} rows, '
      '${watch.elapsedMilliseconds} ms',
    );
    expect(
      [
        for (final row in success.rows)
          if (row.timeUtc.isBefore(query.start) ||
              row.timeUtc.isAfter(query.end))
            row,
      ],
      isEmpty,
      reason: '$label: rows outside ${query.start} to ${query.end}',
    );
    expect(watch.elapsed, lessThan(_budget), reason: label);
    return success;
  }

  test('all except the Moon, ten years, every degree', () {
    final success = timed(
      'all except the Moon',
      CrossingQuery(
        bodies: const AllExceptMoon(),
        start: from,
        end: to,
        allRows: true,
      ),
    );

    expect({
      for (final row in success.rows) row.body,
    }, const AllExceptMoon().included.toSet());
    expect(success.total, success.rows.length);
    expect(success.total, greaterThan(CrossingQuery.maxRows));
    for (var i = 1; i < success.rows.length; i++) {
      if (success.rows[i].timeUtc.isBefore(success.rows[i - 1].timeUtc)) {
        fail('${success.rows[i]} is before ${success.rows[i - 1]}');
      }
    }
  }, timeout: _limit);

  test('the Moon, ten years, every degree, capped', () {
    CrossingQuery moon({required bool allRows}) => CrossingQuery(
      bodies: const SingleBody(Body.moon),
      start: from,
      end: to,
      allRows: allRows,
    );

    final capped = timed('the Moon, capped', moon(allRows: false));

    expect(capped.rows, hasLength(CrossingQuery.maxRows));
    expect(capped.total, greaterThan(CrossingQuery.maxRows));

    final all = timed('the Moon, all rows', moon(allRows: true));

    expect(all.total, capped.total);
    expect(all.rows, hasLength(all.total));
    expect(all.rows.sublist(0, CrossingQuery.maxRows), capped.rows);
  }, timeout: _limit);

  test('ten years ending at the last supported instant', () {
    final success = timed(
      'to the supported end',
      CrossingQuery(
        bodies: const AllExceptMoon(),
        start: SupportedDateRange.end.subtract(CrossingQuery.maxSpan),
        end: SupportedDateRange.end,
      ),
    );

    expect(success.rows, isNotEmpty);
  }, timeout: _limit);

  test('the default filter', () {
    final success = timed(
      'default filter, one year',
      CrossingQuery(
        bodies: const AllExceptMoon(),
        start: from,
        end: from.add(const Duration(days: 365)),
        degreeInSign: 0,
      ),
    );

    expect(success.rows, isNotEmpty);
    expect(success.total, success.rows.length);
    expect({for (final row in success.rows) row.degree % 30}, {0});
  }, timeout: _limit);

  test('a range past the supported end is rejected', () {
    final start = DateTime.utc(2095);

    final result = queryCrossings(
      port,
      CrossingQuery(
        bodies: const AllExceptMoon(),
        start: start,
        end: start.add(CrossingQuery.maxSpan),
      ),
    );

    expect(
      result,
      isA<CrossingQueryRejected>().having(
        (r) => r.reason,
        'reason',
        CrossingQueryRejectionReason.outsideSupportedRange,
      ),
    );
  }, timeout: _limit);
}
