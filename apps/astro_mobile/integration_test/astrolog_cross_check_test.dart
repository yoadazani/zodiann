// ZOD-TST-006 (ACC-3): the app's Swiss Ephemeris adapter, running the real
// library through FFI, against Astrolog 8.00 at the same TT
// (packages/astro_core/test/fixtures/astrolog_reference.json, copied to
// astrolog_reference.dart) for all ten bodies at every instant of the shared
// date set, within one arcsecond. Build for a device as in the phone procedure
// of docs/plans/ZOD-TST-006-astrolog-cross-check.md; record:
// docs/decisions/ZOD-TST-006-astrolog-cross-check.md.
//
// The same comparison runs in CI over the library compiled on the host
// (packages/ephemeris_swiss/test/accuracy/astrolog_cross_check_test.dart);
// this one covers the Android build, the FFI binding and the lock. The lunar
// node is formula-based and is compared in CI only.
//
// The adapter is tested bare, without the supported-range wrapper: the first
// reference instant is 1899-12-31T12:00Z, which the wrapper rejects.
//
// Astrolog uses the same library version, so this is no independent check of
// the astronomy (T-EPH-1 / ACC-1 is).
import 'package:astro_core/astro_core.dart';
import 'package:ephemeris_swiss/ephemeris_swiss.dart';
import 'package:ephemeris_swiss/ephemeris_swiss_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'astrolog_reference.dart';
import 'support/swiss_data.dart';

/// Smallest angle between two longitudes, in arcseconds.
double arcsecondsBetween(double a, double b) {
  var difference = (a - b).abs() % 360;
  if (difference > 180) difference = 360 - difference;
  return difference * 3600;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final binding = SwissEphemerisBinding();
  final port = SwissEphemeris(source: NativeSwissCalculationSource(binding));

  setUpAll(() async {
    final data = await installTestSwissData();
    binding.setEphePath(data.path);
  });

  test('the comparison itself', () {
    expect(
      arcsecondsBetween(10, 10 + 1.01 / 3600),
      greaterThan(astrologToleranceArcseconds),
    );
    expect(
      arcsecondsBetween(10, 10 + 0.99 / 3600),
      lessThan(astrologToleranceArcseconds),
    );
    expect(arcsecondsBetween(359.99, 0.01), closeTo(72, 1e-6));
    expect(astrologToleranceArcseconds, 1);
  });

  test('ACC-3: the adapter on this device within 1 arcsecond of Astrolog at '
      'the same TT', () {
    final errors = <String, List<(String, double)>>{};
    for (final reference in astrologReference) {
      final result = port.position(
        Body.fromJson(reference.body),
        DateTime.parse(reference.utc),
      );
      expect(
        result,
        isA<EphemerisSuccess>(),
        reason: '${reference.body} ${reference.utc}',
      );
      errors.putIfAbsent(reference.body, () => []).add((
        reference.utc,
        arcsecondsBetween(
          (result as EphemerisSuccess).position.longitude,
          reference.longitudeDegrees,
        ),
      ));
    }

    var rows = 0;
    final over = <String>[];
    errors.forEach((body, list) {
      rows += list.length;
      final worst = list.reduce((a, b) => b.$2 > a.$2 ? b : a);
      // ignore: avoid_print
      print(
        'device adapter vs Astrolog $body: worst ${worst.$2} arcsec at '
        '${worst.$1} (${list.length} instants)',
      );
      over.addAll([
        for (final (utc, off) in list)
          if (off > astrologToleranceArcseconds) '$body $utc $off',
      ]);
    });
    expect(errors, hasLength(10));
    expect(rows, 640);
    expect(over, isEmpty);
  });
}
