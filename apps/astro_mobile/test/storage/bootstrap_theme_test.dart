// ZOD-SET-003: main() reads the saved theme before the first frame and binds
// the settings store, so the app starts in the saved theme and a panel can
// write through it.
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/storage/settings_store_provider.dart';
import 'package:astro_mobile/src/storage/storage_failure.dart';
import 'package:astro_mobile/src/theme/theme_mode_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';

import '../di/support/fake_ephemeris_dependencies.dart';
import '../localization/support/memory_settings_store.dart';

/// Fails only reads of [themeKey], reporting the failure first as the real
/// stores do; the language read succeeds.
class _ThemeReadFailsStore extends MemorySettingsStore {
  _ThemeReadFailsStore(this.reporter, [super.initial]);

  final StorageFailureReporter reporter;
  StorageException? themeError;

  @override
  Future<T?> read<T>(SettingsKey<T> key) async {
    try {
      if (key.name == themeKey.name && themeError != null) throw themeError!;
      return await super.read(key);
    } on StorageException catch (e) {
      reporter.report(e);
      rethrow;
    }
  }
}

Future<ProviderContainer> _bootstrap(
  MemorySettingsStore store,
  StorageFailureReporter reporter,
) async {
  final overrides = await bootstrapOverrides(
    store: store,
    reporter: reporter,
    deviceLocales: const [Locale('en')],
    ephemeris: FakeEphemerisDependencies().dependencies,
  );
  final container = ProviderContainer(overrides: overrides);
  addTearDown(container.dispose);
  return container;
}

void main() {
  late StorageFailureReporter reporter;

  setUp(() {
    reporter = StorageFailureReporter();
    addTearDown(reporter.dispose);
  });

  test('starts in the saved theme and binds the store', () async {
    final store = MemorySettingsStore({'language': 'en', 'theme': 'light'});
    final container = await _bootstrap(store, reporter);
    expect(container.read(themeModeProvider), ThemeMode.light);
    expect(container.read(settingsStoreProvider), same(store));
  });

  test('an empty store starts on system and writes no theme', () async {
    final store = MemorySettingsStore();
    final container = await _bootstrap(store, reporter);
    expect(container.read(themeModeProvider), ThemeMode.system);
    expect(store.values.containsKey('theme'), isFalse);
  });

  test('an invalid saved value starts on system and is left alone', () async {
    final store = MemorySettingsStore({'language': 'en', 'theme': 'sepia'});
    final container = await _bootstrap(store, reporter);
    expect(container.read(themeModeProvider), ThemeMode.system);
    expect(store.values['theme'], 'sepia');
  });

  test('an unreadable theme starts on system and reaches the banner', () async {
    final store = _ThemeReadFailsStore(reporter, {'language': 'en'})
      ..themeError = StorageException(StorageFailureKind.unavailable, 'test');
    final container = await _bootstrap(store, reporter);
    expect(container.read(themeModeProvider), ThemeMode.system);
    expect(container.read(earlyStorageFailuresProvider), hasLength(1));
    expect(
      container.read(earlyStorageFailuresProvider).single.kind,
      StorageFailureKind.unavailable,
    );
    expect(
      container.read(storageBannerProvider),
      StorageBannerKind.unavailable,
    );
  });

  test('a wrong-typed theme starts on system with no banner', () async {
    final store = _ThemeReadFailsStore(reporter, {
      'language': 'en',
      'theme': 3,
    });
    final container = await _bootstrap(store, reporter);
    expect(container.read(themeModeProvider), ThemeMode.system);
    expect(container.read(storageBannerProvider), isNull);
  });

  test('a change after startup is written through the bound store', () async {
    final store = MemorySettingsStore({'language': 'en'});
    final container = await _bootstrap(store, reporter);
    container.read(themeModeProvider.notifier).set(ThemeMode.dark);
    await Future<void>.delayed(Duration.zero);
    expect(store.values['theme'], 'dark');
  });
}
