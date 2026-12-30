// ZOD-DAT-010: the theme and square-defaults controllers write through the
// shared settings write queue, and can reset in place without writing.
import 'package:astro_mobile/src/localization/app_locale_provider.dart';
import 'package:astro_mobile/src/localization/language_choice.dart';
import 'package:astro_mobile/src/localization/language_choice_provider.dart';
import 'package:astro_mobile/src/settings/date_order_store.dart';
import 'package:astro_mobile/src/settings/square_defaults_store.dart';
import 'package:astro_mobile/src/storage/settings_store_provider.dart';
import 'package:astro_mobile/src/storage/settings_write_queue.dart';
import 'package:astro_mobile/src/theme/theme_mode_provider.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart' show DateOrder;

import '../localization/support/memory_settings_store.dart';

ProviderContainer _container(MemorySettingsStore store) =>
    ProviderContainer.test(
      overrides: [settingsStoreProvider.overrideWithValue(store)],
    );

void main() {
  group('ThemeModeController', () {
    test('a change is written through the queue', () async {
      final store = MemorySettingsStore();
      final container = _container(store);
      container.read(themeModeProvider.notifier).set(ThemeMode.dark);
      await container.read(settingsWriteQueueProvider).idle();
      expect(store.values['theme'], 'dark');
    });

    test(
      'a change made while the queue is held waits for the release',
      () async {
        final store = MemorySettingsStore();
        final container = _container(store);
        final queue = container.read(settingsWriteQueueProvider);
        await queue.hold();
        container.read(themeModeProvider.notifier).set(ThemeMode.dark);
        await queue.idle();
        expect(store.writes, 0);
        queue.release(discard: false);
        await queue.idle();
        expect(store.values['theme'], 'dark');
      },
    );

    test('reset goes back to system and writes nothing', () async {
      final store = MemorySettingsStore();
      final container = _container(store);
      container.read(themeModeProvider.notifier).set(ThemeMode.dark);
      await container.read(settingsWriteQueueProvider).idle();
      final writes = store.writes;
      container.read(themeModeProvider.notifier).reset();
      expect(container.read(themeModeProvider), ThemeMode.system);
      await container.read(settingsWriteQueueProvider).idle();
      expect(store.writes, writes);
    });

    test('reset on the default is a no-op', () {
      final container = _container(MemorySettingsStore());
      container.read(themeModeProvider.notifier).reset();
      expect(container.read(themeModeProvider), ThemeMode.system);
    });
  });

  group('SquareDefaultsController', () {
    test(
      'a change made while the queue is held is dropped on a discard',
      () async {
        final store = MemorySettingsStore();
        final container = _container(store);
        final queue = container.read(settingsWriteQueueProvider);
        await queue.hold();
        container
            .read(squareDefaultsSettingProvider.notifier)
            .setSize(squareSizePresets.last);
        queue.release(discard: true);
        await queue.idle();
        expect(store.writes, 0);
      },
    );

    test(
      'reset goes back to the factory defaults and writes nothing',
      () async {
        final store = MemorySettingsStore();
        final container = _container(store);
        container
            .read(squareDefaultsSettingProvider.notifier)
            .setSize(squareSizePresets.last);
        await container.read(settingsWriteQueueProvider).idle();
        final writes = store.writes;
        container.read(squareDefaultsSettingProvider.notifier).reset();
        expect(
          container.read(squareDefaultsSettingProvider),
          squareFactoryDefaults,
        );
        await container.read(settingsWriteQueueProvider).idle();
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

  group('DateOrderController', () {
    test('a change is written through the queue', () async {
      final store = MemorySettingsStore();
      final container = _container(store);
      container.read(dateOrderProvider.notifier).set(DateOrder.monthDayYear);
      await container.read(settingsWriteQueueProvider).idle();
      expect(store.values['dateOrder'], 'mdy');
    });

    test(
      'a change made while the queue is held waits for the release',
      () async {
        final store = MemorySettingsStore();
        final container = _container(store);
        final queue = container.read(settingsWriteQueueProvider);
        await queue.hold();
        container.read(dateOrderProvider.notifier).set(DateOrder.monthDayYear);
        await queue.idle();
        expect(store.writes, 0);
        queue.release(discard: false);
        await queue.idle();
        expect(store.values['dateOrder'], 'mdy');
      },
    );

    test('reset goes back to day/month/year and writes nothing', () async {
      final store = MemorySettingsStore();
      final container = _container(store);
      container.read(dateOrderProvider.notifier).set(DateOrder.monthDayYear);
      await container.read(settingsWriteQueueProvider).idle();
      final writes = store.writes;
      container.read(dateOrderProvider.notifier).reset();
      expect(container.read(dateOrderProvider), DateOrder.dayMonthYear);
      expect(store.writes, writes);
    });
  });

  group('LanguageChoiceController', () {
    test('a change is written through the queue', () async {
      final store = MemorySettingsStore();
      final container = _container(store);
      container
          .read(languageChoiceProvider.notifier)
          .choose(LanguageChoice.hebrew);
      await container.read(settingsWriteQueueProvider).idle();
      expect(store.values['language'], 'he');
    });

    test(
      'a change made while the queue is held waits for the release',
      () async {
        final store = MemorySettingsStore();
        final container = _container(store);
        final queue = container.read(settingsWriteQueueProvider);
        await queue.hold();
        container
            .read(languageChoiceProvider.notifier)
            .choose(LanguageChoice.hebrew);
        await queue.idle();
        expect(store.writes, 0);
        queue.release(discard: false);
        await queue.idle();
        expect(store.values['language'], 'he');
      },
    );

    test('reset sets choice and locale and writes nothing', () async {
      final store = MemorySettingsStore();
      final container = _container(store);
      container
          .read(languageChoiceProvider.notifier)
          .reset(LanguageChoice.english, const Locale('en'));
      expect(container.read(languageChoiceProvider), LanguageChoice.english);
      expect(container.read(appLocaleProvider), const Locale('en'));
      expect(store.writes, 0);
    });
  });
}
