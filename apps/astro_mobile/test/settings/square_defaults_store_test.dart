// ZOD-SET-004: the square defaults are saved under three keys, loaded field by
// field with a fallback to the factory value, and written one key at a time.
import 'dart:async';

import 'package:astro_mobile/src/settings/square_defaults_store.dart';
import 'package:astro_mobile/src/storage/settings_store_provider.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:shared_storage/shared_storage.dart';

import '../localization/support/memory_settings_store.dart';

/// Fails reads of one key only.
class _KeyReadFailsStore extends MemorySettingsStore {
  _KeyReadFailsStore(this.failing, [super.initial]);

  final String failing;

  @override
  Future<T?> read<T>(SettingsKey<T> key) async {
    if (key.name == failing) {
      throw StorageException(StorageFailureKind.unavailable, 'test failure');
    }
    return super.read(key);
  }
}

/// Holds the first write until released.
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
    completed.add('${key.name}=$value');
  }
}

Future<void> _flush() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

ProviderContainer _container({SettingsStore? store, SquareDefaults? initial}) {
  final container = ProviderContainer(
    overrides: [
      settingsStoreProvider.overrideWithValue(store),
      if (initial != null)
        initialSquareDefaultsProvider.overrideWithValue(initial),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('the keys are the documented names', () {
    expect(squareDefaultModeKey.name, 'squareDefaultMode');
    expect(squareDefaultSizeKey.name, 'squareDefaultSize');
    expect(squareDefaultStepHoursKey.name, 'squareDefaultStepHours');
  });

  group('loadSquareDefaults', () {
    test(
      'an empty store is the factory defaults and nothing is written',
      () async {
        final store = MemorySettingsStore();
        expect(await loadSquareDefaults(store), squareFactoryDefaults);
        expect(store.writes, 0);
      },
    );

    test('saved values load exactly', () async {
      final store = MemorySettingsStore({
        'squareDefaultMode': 'numbers',
        'squareDefaultSize': 9,
        'squareDefaultStepHours': 6,
      });
      expect(
        await loadSquareDefaults(store),
        const SquareDefaults(mode: SquareMode.numbers, size: 9, stepHours: 6),
      );
    });

    test('every mode and preset name round-trips', () async {
      for (final mode in SquareMode.values) {
        for (final size in squareSizePresets) {
          final store = MemorySettingsStore({
            'squareDefaultMode': squareModeName(mode),
            'squareDefaultSize': size,
            'squareDefaultStepHours': 24,
          });
          expect(
            await loadSquareDefaults(store),
            SquareDefaults(mode: mode, size: size, stepHours: 24),
          );
        }
      }
    });

    test('a bad mode falls back for the mode only', () async {
      for (final bad in ['', 'Numbers', 'week', ' dates']) {
        final store = MemorySettingsStore({
          'squareDefaultMode': bad,
          'squareDefaultSize': 9,
          'squareDefaultStepHours': 6,
        });
        expect(
          await loadSquareDefaults(store),
          const SquareDefaults(mode: SquareMode.dates, size: 9, stepHours: 6),
          reason: bad,
        );
      }
    });

    test('a non-preset size falls back for the size only', () async {
      for (final bad in [0, 3, 10, 25, 61, -9]) {
        final store = MemorySettingsStore({
          'squareDefaultMode': 'numbers',
          'squareDefaultSize': bad,
          'squareDefaultStepHours': 6,
        });
        expect(
          await loadSquareDefaults(store),
          const SquareDefaults(
            mode: SquareMode.numbers,
            size: 17,
            stepHours: 6,
          ),
          reason: '$bad',
        );
      }
    });

    test('a step outside 1 to 24 falls back for the step only', () async {
      for (final bad in [0, -1, 25, 100]) {
        final store = MemorySettingsStore({
          'squareDefaultMode': 'numbers',
          'squareDefaultSize': 9,
          'squareDefaultStepHours': bad,
        });
        expect(
          await loadSquareDefaults(store),
          const SquareDefaults(mode: SquareMode.numbers, size: 9, stepHours: 4),
          reason: '$bad',
        );
      }
    });

    test('a wrong-typed value falls back for that field only', () async {
      final store = MemorySettingsStore({
        'squareDefaultMode': 3,
        'squareDefaultSize': '9',
        'squareDefaultStepHours': 6,
      });
      expect(
        await loadSquareDefaults(store),
        const SquareDefaults(mode: SquareMode.dates, size: 17, stepHours: 6),
      );
      expect(store.writes, 0);
    });

    test('a failed read of one key leaves the others', () async {
      final store = _KeyReadFailsStore('squareDefaultSize', {
        'squareDefaultMode': 'numbers',
        'squareDefaultSize': 9,
        'squareDefaultStepHours': 6,
      });
      expect(
        await loadSquareDefaults(store),
        const SquareDefaults(mode: SquareMode.numbers, size: 17, stepHours: 6),
      );
    });

    test('other errors are bugs and propagate', () async {
      final store = MemorySettingsStore()..readError = StateError('bug');
      await expectLater(loadSquareDefaults(store), throwsStateError);
    });
  });

  group('SquareDefaultsController', () {
    test('starts on the initial defaults, factory by default', () {
      expect(
        _container().read(squareDefaultsSettingProvider),
        squareFactoryDefaults,
      );
      const initial = SquareDefaults(
        mode: SquareMode.numbers,
        size: 21,
        stepHours: 8,
      );
      expect(
        _container(initial: initial).read(squareDefaultsSettingProvider),
        initial,
      );
    });

    test('each setter updates the state and writes only its own key', () async {
      final store = MemorySettingsStore();
      final container = _container(store: store);
      final c = container.read(squareDefaultsSettingProvider.notifier);

      c.setMode(SquareMode.datetime);
      await _flush();
      expect(store.values, {'squareDefaultMode': 'datetime'});

      c.setSize(13);
      await _flush();
      expect(store.values['squareDefaultSize'], 13);
      expect(store.values.length, 2);

      c.setStepHours(6);
      await _flush();
      expect(store.values['squareDefaultStepHours'], 6);
      expect(store.values.length, 3);

      expect(
        container.read(squareDefaultsSettingProvider),
        const SquareDefaults(mode: SquareMode.datetime, size: 13, stepHours: 6),
      );
    });

    test('choosing the current value writes nothing', () async {
      final store = MemorySettingsStore();
      final container = _container(store: store);
      final c = container.read(squareDefaultsSettingProvider.notifier)
        ..setMode(SquareMode.dates)
        ..setSize(17)
        ..setStepHours(4);
      await _flush();
      expect(store.writes, 0);
      expect(c, isNotNull);
    });

    test('invalid arguments throw and change nothing', () async {
      final store = MemorySettingsStore();
      final container = _container(store: store);
      final c = container.read(squareDefaultsSettingProvider.notifier);
      for (final size in [3, 10, 25, 61]) {
        expect(() => c.setSize(size), throwsArgumentError, reason: '$size');
      }
      for (final step in [0, -1, 25]) {
        expect(
          () => c.setStepHours(step),
          throwsArgumentError,
          reason: '$step',
        );
      }
      await _flush();
      expect(
        container.read(squareDefaultsSettingProvider),
        squareFactoryDefaults,
      );
      expect(store.writes, 0);
    });

    test('with no store the values still change', () {
      final container = _container();
      container.read(squareDefaultsSettingProvider.notifier).setStepHours(8);
      expect(container.read(squareDefaultsSettingProvider).stepHours, 8);
    });

    for (final kind in StorageFailureKind.values) {
      test('a $kind write failure keeps the new value', () async {
        final store = MemorySettingsStore()
          ..writeError = StorageException(kind, 'test failure');
        final container = _container(store: store);
        container.read(squareDefaultsSettingProvider.notifier).setSize(9);
        await _flush();
        expect(container.read(squareDefaultsSettingProvider).size, 9);
      });
    }

    test('a later write still happens after a failed one', () async {
      final store = MemorySettingsStore()
        ..writeError = StorageException(
          StorageFailureKind.unavailable,
          'test failure',
        );
      final container = _container(store: store);
      final c = container.read(squareDefaultsSettingProvider.notifier)
        ..setSize(9);
      await _flush();
      store.writeError = null;
      c.setStepHours(6);
      await _flush();
      expect(store.values['squareDefaultStepHours'], 6);
    });

    test('other write errors are not swallowed', () async {
      final store = MemorySettingsStore()..writeError = StateError('bug');
      final container = _container(store: store);
      final uncaught = <Object>[];
      await runZonedGuarded(() async {
        container.read(squareDefaultsSettingProvider.notifier).setSize(9);
        await _flush();
      }, (e, _) => uncaught.add(e));
      expect(uncaught.single, isA<StateError>());
      expect(container.read(squareDefaultsSettingProvider).size, 9);
    });

    test('writes land in order even when the first is slow', () async {
      final store = _SlowFirstWriteStore();
      final container = _container(store: store);
      container.read(squareDefaultsSettingProvider.notifier)
        ..setStepHours(6)
        ..setStepHours(8);
      await _flush();
      expect(store.completed, isEmpty);
      store.releaseFirst();
      await _flush();
      expect(store.completed, [
        'squareDefaultStepHours=6',
        'squareDefaultStepHours=8',
      ]);
      expect(store.values['squareDefaultStepHours'], 8);
    });
  });
}
