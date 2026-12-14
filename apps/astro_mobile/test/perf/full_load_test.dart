// ZOD-NFR-002: the load the frame-time measurement draws is the heaviest the
// wheel can show, so a lighter wheel is never measured by mistake.
import 'package:astro_core/astro_core.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/support/full_load.dart';

void main() {
  test('the full load is 11 markers and all 45 chords', () async {
    final container = ProviderContainer.test(
      overrides: await ephemerisOverrides(fullLoadDependencies()),
    );
    final results = computeWheelPositions(
      container.read(wheelEphemerisProvider),
      DateTime.utc(2026, 12, 14),
    );
    expect(wheelFailedBodies(results), isEmpty);
    expect(wheelAspectChords(results), hasLength(45));
    final markers = wheelMarkers(
      results,
      separation: BodySpread.compactSeparation,
    );
    expect(markers, hasLength(11));
    expect(
      markers.where((m) => m.motion == BodyMotion.retrograde),
      hasLength(10),
    );
  });
}
