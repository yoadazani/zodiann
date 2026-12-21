// ZOD-DAT-010: the theme and square-defaults controllers can settle their
// queued writes and reset in place without writing.
import 'dart:async';

import 'package:astro_mobile/src/settings/square_defaults_store.dart';
import 'package:astro_mobile/src/storage/settings_store_provider.dart';
import 'package:astro_mobile/src/theme/theme_mode_provider.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../localization/support/memory_settings_store.dart';

ProviderContainer _container(MemorySettingsStore store) =>
    ProviderContainer.test(
      overrides: [settingsStoreProvider.overrideWithValue(store)],
    );

void main() {
  group('ThemeModeController', () {
    test('settled waits for a write in flight', () async {
      final store = MemorySettingsStore()..writeGate = Completer<void>();
      final container = _container(store);
      final theme = container.read(themeModeProvider.notifier)
        ..set(ThemeMode.dark);
      var done = false;
      unawaited(theme.settled().then((_) => done = true));
      await Future<void>.delayed(Duration.zero);
      expect(done, isFalse);
      store.writeGate!.complete();
      await theme.settled();
      expect(done, isTrue);
      expect(store.values['theme'], 'dark');
    });

    test('reset goes back to system and writes nothing', () async {
      final store = MemorySettingsStore();
      final container = _container(store);
      final theme = container.read(themeModeProvider.notifier)
        ..set(ThemeMode.dark);
      await theme.settled();
      final writes = store.writes;
      theme.reset();
      expect(container.read(themeModeProvider), ThemeMode.system);
      await theme.settled();
      expect(store.writes, writes);
    });

    test('reset on the default is a no-op', () {
      final container = _container(MemorySettingsStore());
      container.read(themeModeProvider.notifier).reset();
      expect(container.read(themeModeProvider), ThemeMode.system);
    });
  });

  group('SquareDefaultsController', () {
    test('settled waits for a write in flight', () async {
      final store = MemorySettingsStore()..writeGate = Completer<void>();
      final container = _container(store);
      final defaults = container.read(squareDefaultsSettingProvider.notifier)
        ..setSize(squareSizePresets.last);
      var done = false;
      unawaited(defaults.settled().then((_) => done = true));
      await Future<void>.delayed(Duration.zero);
      expect(done, isFalse);
      store.writeGate!.complete();
      await defaults.settled();
      expect(done, isTrue);
    });

    test(
      'reset goes back to the factory defaults and writes nothing',
      () async {
        final store = MemorySettingsStore();
        final container = _container(store);
        final defaults = container.read(squareDefaultsSettingProvider.notifier)
          ..setSize(squareSizePresets.last);
        await defaults.settled();
        final writes = store.writes;
        defaults.reset();
        expect(
          container.read(squareDefaultsSettingProvider),
          squareFactoryDefaults,
        );
        await defaults.settled();
        expect(store.writes, writes);
      },
    );

    test('reset on the factory defaults is a no-op', () {
      final container = _container(MemorySettingsStore());
      container.read(squareDefaultsSettingProvider.notifier).reset();
      expect(
        container.read(squareDefaultsSettingProvider),
        squareFactoryDefaults,
      );
    });
  });
}
