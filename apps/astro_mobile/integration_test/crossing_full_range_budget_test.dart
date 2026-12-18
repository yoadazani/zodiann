// ZOD-CRS-004 criterion 2: how long the product's own crossing search takes for
// a query over the full 3,660-day limit (2 seconds a year, scaled: 20 s).
//
// It starts every query through `wheelCrossingSearchProvider` as the app binds
// it (the ZOD-NFR-001 isolate), with no UI, and times the call to the arrival of
// `CrossingRun.result`: isolate start-up, the computation and the transfer of
// the rows are in the figure; drawing the rows is not. It PRINTS the times and
// asserts only what was computed (success, rows inside the range, at most
// `CrossingQuery.maxRows` rows, `total` not below the row count, time order);
// the 20-second verdict is made from the printed figures, so one slow run
// cannot hide the others.
//
// Per start year and body: every degree (the most crossings the API can be
// asked for) and degree 0 (the panel's own filter), six runs each; then all
// bodies but the Moon, every degree and degree 0. Only the first query of a
// launch is labeled `cold`.
//
// A profile build, on the phone, under the no-data-loss rules of
// docs/superpowers/specs/2026-11-29-zod-crs-002-crossing-solver-design.md,
// section 9. From apps/astro_mobile, with the pinned Flutter:
//   flutter build apk --profile --target-platform android-arm64
//     -PzodiannDeviceTest=true -t integration_test/crossing_full_range_budget_test.dart
// Optional compile-time defines narrow a run: FULLRANGE_BODIES (comma-separated
// body names) and FULLRANGE_YEARS (comma-separated integer years; a year
// outside the supported range makes the query rejected, so the test must fail
// on the 'success' assertion: that is the Red check).
// Then install, start com.zodiann.app.devicetest with the phone awake and the
// app in front, and read `adb logcat -d -s flutter`:
//   FULLRANGE <year> <body> <kind> <cold|runN> <ms> ms <rows> rows <total> total
//   FULLRANGE summary <year> <body> <kind> min <ms> median <ms> max <ms>
// The active source is the app's own 'zodiann ephemeris source:' line.
import 'package:astro_core/astro_core.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_storage/shared_storage.dart';

const _runsPerCell = 6;
const _bodiesDefine = String.fromEnvironment('FULLRANGE_BODIES');
const _yearsDefine = String.fromEnvironment('FULLRANGE_YEARS');

void _print(String line) {
  // ignore: avoid_print
  print('FULLRANGE $line');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  test(
    'full-range crossing query through the production search',
    timeout: const Timeout(Duration(minutes: 30)),
    () async {
      final overrides = await bootstrapOverrides(
        store: PrefsSettingsStore(SharedPreferencesAsync()),
        deviceLocales: const [Locale('en')],
        ephemeris: productionEphemerisDependencies(),
      );
      final container = ProviderContainer(overrides: overrides);
      addTearDown(container.dispose);
      final search = container.read(wheelCrossingSearchProvider);

      final years = _yearsDefine.isEmpty
          ? const [2026, 2000]
          : [for (final y in _yearsDefine.split(',')) int.parse(y.trim())];
      final bodies = _bodiesDefine.isEmpty
          ? Body.values
          : [
              for (final name in _bodiesDefine.split(','))
                Body.values.byName(name.trim()),
            ];

      var first = true;
      var runs = 0;

      // Times one query: the call that starts the run to its result.
      Future<double> timed(
        String cell,
        String label,
        CrossingQuery query,
      ) async {
        final watch = Stopwatch()..start();
        final run = search(query, (_) {});
        final result = await run.result;
        watch.stop();
        expect(
          result,
          isA<CrossingQuerySuccess>(),
          reason: '$cell $label: $result',
        );
        final success = result as CrossingQuerySuccess;
        expect(success.rows.length, lessThanOrEqualTo(CrossingQuery.maxRows));
        expect(success.total, greaterThanOrEqualTo(success.rows.length));
        DateTime? previous;
        for (final row in success.rows) {
          expect(
            row.timeUtc.isBefore(query.start) || row.timeUtc.isAfter(query.end),
            isFalse,
            reason: '$cell $label: ${row.timeUtc} is outside the range',
          );
          if (previous != null) {
            expect(
              row.timeUtc.isBefore(previous),
              isFalse,
              reason: '$cell $label: rows are not in time order',
            );
          }
          previous = row.timeUtc;
        }
        runs++;
        if (cell.endsWith(' moon all-degrees')) {
          expect(success.rows.length, CrossingQuery.maxRows, reason: cell);
          expect(success.total, greaterThan(CrossingQuery.maxRows));
        }
        if (cell.endsWith('all-except-moon all-degrees')) {
          expect(success.total, greaterThan(success.rows.length));
        }
        final ms = watch.elapsedMicroseconds / 1000;
        _print(
          '$cell $label ${ms.toStringAsFixed(1)} ms '
          '${success.rows.length} rows ${success.total} total',
        );
        return ms;
      }

      // Six runs of one cell, then its summary line.
      Future<void> cell(String name, CrossingQuery Function() query) async {
        final times = <double>[];
        for (var n = 1; n <= _runsPerCell; n++) {
          final label = first ? 'cold' : 'run$n';
          first = false;
          times.add(await timed(name, label, query()));
        }
        final sorted = [...times]..sort();
        final median =
            (sorted[sorted.length ~/ 2 - 1] + sorted[sorted.length ~/ 2]) / 2;
        _print(
          'summary $name min ${sorted.first.toStringAsFixed(1)} '
          'median ${median.toStringAsFixed(1)} '
          'max ${sorted.last.toStringAsFixed(1)}',
        );
      }

      _print('start');
      try {
        for (final year in years) {
          final start = DateTime.utc(year);
          final end = start.add(CrossingQuery.maxSpan);
          for (final body in bodies) {
            await cell(
              '$year ${body.name} all-degrees',
              () => CrossingQuery(
                bodies: SingleBody(body),
                start: start,
                end: end,
              ),
            );
            await cell(
              '$year ${body.name} degree0',
              () => CrossingQuery(
                bodies: SingleBody(body),
                start: start,
                end: end,
                degreeInSign: 0,
              ),
            );
          }
          // The default 'all except the Moon', every degree and degree 0.
          await cell(
            '$year all-except-moon all-degrees',
            () => CrossingQuery(
              bodies: const AllExceptMoon(),
              start: start,
              end: end,
            ),
          );
          await cell(
            '$year all-except-moon degree0',
            () => CrossingQuery(
              bodies: const AllExceptMoon(),
              start: start,
              end: end,
              degreeInSign: 0,
            ),
          );
        }
        _print('done $runs runs');
      } on Object catch (error) {
        _print('FAILED $error');
        rethrow;
      }
    },
  );
}
