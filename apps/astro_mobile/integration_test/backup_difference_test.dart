// ZOD-EPH-006 criterion 5: how far apart the two sources' longitudes are, per
// body, once they convert time the same way. A measurement with a printed line
// per body, run on an Android phone as part of backup_suite_test.dart.
//
// * from1972: the two production adapters at the same UTC instant. Both use the
//   same Terrestrial Time, so this is the two libraries' astronomical models.
// * before1972: the two adapters at the same UTC instant, each with its own
//   library's delta T, so the delta T gap is included.
// * before1972-sameTT: Swiss Ephemeris asked at the TT of the backup's UT path:
//   the models alone.
//
// The 60 arcsecond assertion is a sanity ceiling, not an ACC-2 bound and not a
// bound of criterion 5. The primary source applies gravitational deflection of
// light and the backup does not, so differences near solar conjunction include
// it.
import 'package:astro_core/astro_core.dart';
import 'package:ephemeris_astronomy/ephemeris_astronomy.dart';
import 'package:ephemeris_astronomy/ephemeris_astronomy_native.dart';
import 'package:ephemeris_swiss/ephemeris_swiss.dart';
import 'package:ephemeris_swiss/ephemeris_swiss_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/backup_reference.dart';
import 'support/swiss_data.dart';

const _native = NativeBodyStateSource();

/// Smallest angle between two longitudes, in arcseconds.
double _arcseconds(double a, double b) {
  var difference = (a - b).abs() % 360;
  if (difference > 180) difference = 360 - difference;
  return difference * 3600;
}

/// The largest difference seen, where, and how many were seen.
final class _Worst {
  double arcseconds = 0;
  DateTime? at;
  int samples = 0;

  void add(double value, DateTime utc) {
    samples++;
    if (at == null || value > arcseconds) {
      arcseconds = value;
      at = utc;
    }
  }

  @override
  String toString() =>
      '${arcseconds.toStringAsFixed(3)} at ${at?.toIso8601String()}';
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  test(
    'the two sources\' longitudes, per body, before and from 1972',
    () async {
      final directory = await installTestSwissData();
      final binding = SwissEphemerisBinding()..setEphePath(directory.path);
      final primary = SwissEphemeris(
        source: NativeSwissCalculationSource(binding),
      );
      final backup = AstronomyEphemeris(source: _native);

      final last = DateTime.utc(2100);
      final grid = [
        for (
          var t = DateTime.utc(1900);
          !t.isAfter(last);
          t = t.add(const Duration(days: 5))
        )
          t,
      ];
      expect(grid, hasLength(14610));
      final instants = {
        for (final row in backupReference()) DateTime.parse(row.utc),
        ...grid,
      }.toList()..sort();

      double longitude(EphemerisPort port, Body body, DateTime utc) {
        final result = port.position(body, utc);
        if (result is! EphemerisSuccess) {
          fail('${port.runtimeType} ${body.name} at $utc: $result');
        }
        return result.position.longitude;
      }

      final from1972 = {for (final b in shimBodyIds.keys) b: _Worst()};
      final before = {for (final b in shimBodyIds.keys) b: _Worst()};
      final sameTt = {for (final b in shimBodyIds.keys) b: _Worst()};
      final start = DateTime.utc(1972);
      for (var i = 0; i < instants.length; i++) {
        // Let the app answer Android, and the timeout act.
        if (i % 100 == 0) await Future<void>.delayed(Duration.zero);
        final utc = instants[i];
        final tt = utc.isBefore(start) ? _native.timeForTesting(utc)[1] : null;
        for (final body in shimBodyIds.keys) {
          final ours = longitude(backup, body, utc);
          final difference = _arcseconds(ours, longitude(primary, body, utc));
          if (tt == null) {
            from1972[body]!.add(difference, utc);
            continue;
          }
          before[body]!.add(difference, utc);
          final swiss = binding.calcTt(
            julianDayTt(tt),
            swissBodyIds[body]!,
            flags: swissAdapterFlags,
          );
          if (!swiss.usedSwissEphemerisFiles) {
            fail('Swiss data files not used for ${body.name} at $utc');
          }
          sameTt[body]!.add(_arcseconds(ours, swiss.longitude), utc);
        }
      }

      for (final body in shimBodyIds.keys) {
        // ignore: avoid_print
        print(
          'DIFF ${body.name.padRight(8)} from1972 ${from1972[body]}; '
          'before1972 ${before[body]}; '
          'before1972-sameTT ${sameTt[body]} (arcsec)',
        );
      }
      final earlier = instants.where((t) => t.isBefore(start)).length;
      // ignore: avoid_print
      print(
        'DIFF samples per body: ${instants.length - earlier} from 1972, '
        '$earlier before',
      );
      for (final body in shimBodyIds.keys) {
        expect(from1972[body]!.samples, instants.length - earlier);
        expect(before[body]!.samples, earlier);
        expect(sameTt[body]!.samples, earlier);
        for (final worst in [from1972[body]!, before[body]!, sameTt[body]!]) {
          expect(
            worst.arcseconds,
            lessThanOrEqualTo(backupToleranceArcseconds),
            reason: '${body.name}: $worst',
          );
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 20)),
  );
}
