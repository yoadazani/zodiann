// ZOD-SET-003: the theme choice is saved under `themeKey`, loaded at startup,
// and written through the settings store on every change.
import 'dart:async';

import 'package:astro_mobile/src/storage/settings_store_provider.dart';
import 'package:astro_mobile/src/theme/theme_mode_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';

import '../localization/support/memory_settings_store.dart';

/// A store whose first write waits until [releaseFirst] is called, so a later
/// write finishes before it unless the controller chains them.
class _SlowFirstWriteStore extends MemorySettingsStore {
  final Completer<void> _gate = Completer<void>();
  final List<String> completed = [];
  bool _first = true;

  void releaseFirst() => _gate.complete();

  @override
  Future<void> write<T>(SettingsKey<T> key, T value) async {
    final wait = _first;
    _first = false;
    if (wait) await _gate.future;
    await super.write(key, value);
    completed.add('$value');
  }
}

Future<void> _flush() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

ProviderContainer _container({
  SettingsStore? store,
  ThemeMode? initial,
}) {
  final container = ProviderContainer(
    overrides: [
      settingsStoreProvider.overrideWithValue(store),
      if (initial != null) initialThemeModeProvider.overrideWithValue(initial),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

StorageException _failure(StorageFailureKind kind) =>
    StorageException(kind, 'test failure');

void main() {
  group('themeModeFromName', () {
    test('maps each saved name', () {
      expect(themeModeFromName('system'), ThemeMode.system);
      expect(themeModeFromName('dark'), ThemeMode.dark);
      expect(themeModeFromName('light'), ThemeMode.light);
    });

    test('anything else is system', () {
      for (final bad in [null, '', 'DARK', 'sepia', ' dark']) {
        expect(themeModeFromName(bad), ThemeMode.system, reason: '$bad');
      }
    });

    test('names round-trip through themeModeName', () {
      for (final mode in ThemeMode.values) {
        expect(themeModeFromName(themeModeName(mode)), mode);
      }
    });
  });

  group('loadThemeMode', () {
    test('returns the saved mode', () async {
      final store = MemorySettingsStore({'theme': 'dark'});
      expect(await loadThemeMode(store), ThemeMode.dark);
    });

    test('an unset key is system and nothing is written', () async {
      final store = MemorySettingsStore();
      expect(await loadThemeMode(store), ThemeMode.system);
      expect(store.writes, 0);
    });

    test('an invalid saved value is system and nothing is written', () async {
      final store = MemorySettingsStore({'theme': 'sepia'});
      expect(await loadThemeMode(store), ThemeMode.system);
      expect(store.writes, 0);
    });

    for (final kind in StorageFailureKind.values) {
      test('a $kind failure is system and nothing is written', () async {
        final store = MemorySettingsStore()..readError = _failure(kind);
        expect(await loadThemeMode(store), ThemeMode.system);
        expect(store.writes, 0);
      });
    }

    test('a wrong-typed value (corrupt) is system', () async {
      final store = MemorySettingsStore({'theme': 3});
      expect(await loadThemeMode(store), ThemeMode.system);
    });

    test('other errors are bugs and propagate', () async {
      final store = MemorySettingsStore()..readError = StateError('bug');
      await expectLater(loadThemeMode(store), throwsStateError);
    });
  });

  group('ThemeModeController', () {
    test('starts on the initial mode', () {
      final container = _container(initial: ThemeMode.light);
      expect(container.read(themeModeProvider), ThemeMode.light);
    });

    test('defaults to following the device', () {
      final container = _container();
      expect(container.read(themeModeProvider), ThemeMode.system);
    });

    test('set switches the mode and stores its name', () async {
      final store = MemorySettingsStore();
      final container = _container(store: store);
      container.read(themeModeProvider.notifier).set(ThemeMode.dark);
      expect(container.read(themeModeProvider), ThemeMode.dark);
      await _flush();
      expect(store.values['theme'], 'dark');
    });

    test('set(current) does not write', () async {
      final store = MemorySettingsStore();
      final container = _container(store: store, initial: ThemeMode.dark);
      container.read(themeModeProvider.notifier).set(ThemeMode.dark);
      await _flush();
      expect(store.writes, 0);
    });

    test('with no store the mode still switches and nothing is written', () {
      final container = _container();
      container.read(themeModeProvider.notifier).set(ThemeMode.light);
      expect(container.read(themeModeProvider), ThemeMode.light);
    });

    for (final kind in StorageFailureKind.values) {
      test('a $kind write failure keeps the chosen mode', () async {
        final store = MemorySettingsStore()..writeError = _failure(kind);
        final container = _container(store: store);
        container.read(themeModeProvider.notifier).set(ThemeMode.dark);
        await _flush();
        expect(container.read(themeModeProvider), ThemeMode.dark);
      });
    }

    test('a later write still happens after a failed one', () async {
      final store = MemorySettingsStore()
        ..writeError = _failure(StorageFailureKind.unavailable);
      final container = _container(store: store);
      final controller = container.read(themeModeProvider.notifier)
        ..set(ThemeMode.dark);
      await _flush();
      store.writeError = null;
      controller.set(ThemeMode.light);
      await _flush();
      expect(store.values['theme'], 'light');
    });

    test('other write errors are not swallowed', () async {
      final store = MemorySettingsStore()..writeError = StateError('bug');
      final container = _container(store: store);
      final uncaught = <Object>[];
      await runZonedGuarded(() async {
        container.read(themeModeProvider.notifier).set(ThemeMode.dark);
        await _flush();
      }, (e, _) => uncaught.add(e));
      expect(uncaught, hasLength(1));
      expect(uncaught.single, isA<StateError>());
      expect(container.read(themeModeProvider), ThemeMode.dark);
    });

    test('rapid switching ends on the last choice, shown and stored', () async {
      final store = MemorySettingsStore();
      final container = _container(store: store);
      container.read(themeModeProvider.notifier)
        ..set(ThemeMode.dark)
        ..set(ThemeMode.light)
        ..set(ThemeMode.system);
      await _flush();
      expect(container.read(themeModeProvider), ThemeMode.system);
      expect(store.values['theme'], 'system');
    });

    test('a slow first write cannot overwrite a later one', () async {
      final store = _SlowFirstWriteStore();
      final container = _container(store: store);
      container.read(themeModeProvider.notifier)
        ..set(ThemeMode.dark)
        ..set(ThemeMode.light);
      await _flush();
      expect(store.completed, isEmpty, reason: 'the first write is held');
      store.releaseFirst();
      await _flush();
      expect(store.completed, ['dark', 'light']);
      expect(store.values['theme'], 'light');
    });
  });
}
