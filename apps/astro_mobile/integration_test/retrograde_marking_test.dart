// T-EPH-3 (ZOD-TST-003, ZOD-EPH-005): retrograde marking from the production
// port (Swiss Ephemeris behind the product-range guard) against the published
// table in support/retrograde_windows.dart.
//
// The same judgement runs in CI (`Full suite`) over the library compiled on the
// host (packages/ephemeris_swiss/test/accuracy/swiss_host_accuracy_test.dart,
// ZOD-TST-017); this phone test covers the Android build, the FFI binding and
// the lock, which CI does not. Run it only under the no-data-loss rules of
// docs/superpowers/specs/2026-11-29-zod-crs-002-crossing-solver-design.md,
// section 9: build it with the `zodiannDeviceTest` Gradle property, which gives
// the APK its own application id, and install and start that with adb. No
// Flutter tool command touches the device.
import 'package:astro_core/astro_core.dart';
import 'package:ephemeris_swiss/ephemeris_swiss.dart';
import 'package:ephemeris_swiss/ephemeris_swiss_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/retrograde_windows.dart';
import 'support/swiss_data.dart';

/// Samples and retrograde samples of each published window.
const _counts = [(102, 42), (83, 23), (82, 22)];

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

  for (final (i, window) in publishedRetrogradeWindows.indexed) {
    final day = window.retrogradeDay.toIso8601String().substring(0, 10);
    test('${window.body.name} retrograde from $day', () {
      final judgement = judgeRetrogradeWindow(port, window);
      // ignore: avoid_print
      print(
        'RETRO ${window.body.name} $day: ${judgement.asserted} samples, '
        '${judgement.retrograde} retrograde, '
        '${judgement.mismatches.length} mismatches',
      );
      expect(judgement.mismatches, isEmpty);
      expect((judgement.asserted, judgement.retrograde), _counts[i]);
    });
  }

  test('the node is mean retrograde on the real port', () {
    final result = port.position(Body.node, DateTime.utc(2023, 8, 1, 12));

    expect(result, isA<EphemerisSuccess>());
    expect(
      motionOf(Body.node, (result as EphemerisSuccess).position),
      BodyMotion.meanRetrograde,
    );
  });
}
