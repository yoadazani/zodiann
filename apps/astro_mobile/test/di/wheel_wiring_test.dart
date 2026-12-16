// ZOD-WHL-014: the wheel's port provider and the device zone name are bound at
// startup. The wheel port goes through the same supported-range guard as the
// app's own port (ZOD-FND-011); a failed zone lookup binds null.
import 'dart:ui';

import 'package:astro_core/astro_core.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../localization/support/memory_settings_store.dart';
import 'support/fake_ephemeris_dependencies.dart';

void main() {
  group('wheelEphemerisProvider', () {
    for (final (label, fake) in [
      ('the primary source', FakeEphemerisDependencies(swiss: true)),
      ('the backup source', FakeEphemerisDependencies(backup: true)),
    ]) {
      test('is bound behind the supported range with $label', () async {
        final container = ProviderContainer.test(
          overrides: await ephemerisOverrides(fake.dependencies),
        );
        final port = container.read(wheelEphemerisProvider);
        expect(port, isA<SupportedRangeEphemeris>());
        expect(
          port.position(Body.sun, DateTime.utc(1899, 6, 1)),
          isA<OutsideSupportedRange>(),
        );
        expect(
          port.position(Body.sun, DateTime.utc(2000)),
          isA<EphemerisSuccess>(),
        );
      });
    }
  });

  group('wheelDeltaTForecastProvider (ZOD-NFR-017)', () {
    for (final (label, fake, expected) in [
      ('the primary source', FakeEphemerisDependencies(swiss: true), true),
      ('the backup source', FakeEphemerisDependencies(backup: true), true),
      ('no source', FakeEphemerisDependencies(), false),
    ]) {
      test('is bound from the status with $label', () async {
        final container = ProviderContainer.test(
          overrides: await ephemerisOverrides(fake.dependencies),
        );
        final forecast = container.read(wheelDeltaTForecastProvider);
        expect(forecast(DateTime.utc(2029, 6, 1)), expected);
        expect(forecast(DateTime.utc(2025, 6, 1)), isFalse);
      });
    }
  });

  group('deviceZoneNameProvider', () {
    Future<ProviderContainer> start(Future<String?> Function() resolve) async =>
        ProviderContainer.test(
          overrides: await bootstrapOverrides(
            store: MemorySettingsStore(),
            deviceLocales: const [Locale('en')],
            ephemeris: FakeEphemerisDependencies().dependencies,
            resolveDeviceZoneName: resolve,
          ),
        );

    test('is the resolved name', () async {
      final c = await start(() async => 'Asia/Jerusalem');
      expect(c.read(deviceZoneNameProvider), 'Asia/Jerusalem');
    });

    test(
      'is null when the lookup throws, and startup still completes',
      () async {
        final c = await start(() async => throw StateError('no plugin'));
        expect(c.read(deviceZoneNameProvider), isNull);
      },
    );

    test('is null when the lookup says it does not know', () async {
      final c = await start(() async => null);
      expect(c.read(deviceZoneNameProvider), isNull);
    });
  });
}
