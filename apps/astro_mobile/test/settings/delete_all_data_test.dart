// ZOD-DAT-010: "Delete all data" clears the settings and the saved squares and
// returns the running app to its first-launch state, each in-memory state
// following its own operation's actual result.
import 'dart:async';
import 'dart:io';

import 'package:astro_core/astro_core.dart';
import 'package:astro_mobile/src/localization/app_locale_provider.dart';
import 'package:astro_mobile/src/localization/device_locales_provider.dart';
import 'package:astro_mobile/src/settings/delete_all_data.dart';
import 'package:astro_mobile/src/settings/square_defaults_store.dart';
import 'package:astro_mobile/src/storage/settings_store_provider.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:astro_mobile/src/storage/storage_failure.dart';
import 'package:astro_mobile/src/theme/theme_mode_provider.dart';
import 'package:feature_square/feature_square.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, SquareConfig;
import 'package:material_ui/material_ui.dart' show Locale, ThemeMode;
import 'package:shared_storage/shared_storage.dart';

import '../localization/support/memory_settings_store.dart';
import 'support/saved_square.dart';

class _Port implements EphemerisPort {
  @override
  UtcRange get coveredRange => UtcRange(DateTime.utc(1800), DateTime.utc(2400));

  @override
  EphemerisResult position(Body body, DateTime utc) => EphemerisSuccess(
    EclipticPosition(longitude: body.index * 30.0, speed: 1),
  );

  @override
  EclipticPosition meanAscendingNode(DateTime utc) =>
      throw UnimplementedError();
}

/// A saved-squares store that keeps its list and counts, and can fail.
class _Squares implements SquareStore {
  _Squares(Iterable<SquareConfig> initial) : items = [...initial];
  final List<SquareConfig> items;
  int deleteAllCalls = 0;
  Object? deleteAllError;

  @override
  Future<void> deleteAll() async {
    deleteAllCalls++;
    if (deleteAllError != null) throw deleteAllError!;
    items.clear();
  }

  @override
  Future<List<SquareConfig>> list() async => [...items];
  @override
  Future<SquareConfig?> get(String id) async => null;
  @override
  Future<void> save(SquareConfig config) async => items.add(config);
  @override
  Future<void> delete(String id) async {}
  @override
  Future<void> close() async {}
}

/// A settings store whose clear waits until released.
class _GatedClear extends MemorySettingsStore {
  _GatedClear(super.initial);
  final Completer<void> clearGate = Completer<void>();
  final Completer<void> clearStarted = Completer<void>();

  @override
  Future<void> clear() async {
    if (!clearStarted.isCompleted) clearStarted.complete();
    await clearGate.future;
    await super.clear();
  }
}

StorageException _unavailable() =>
    StorageException(StorageFailureKind.unavailable, 'test failure');

class _Rig {
  _Rig({
    MemorySettingsStore? settings,
    bool bindSettings = true,
    SquareStore? squares,
    List<Locale> device = const [Locale('en')],
  }) : settings = settings ?? MemorySettingsStore({'language': 'he'}),
       reporter = StorageFailureReporter() {
    reporter.failures.listen(failures.add);
    container = ProviderContainer.test(
      overrides: [
        if (bindSettings)
          settingsStoreProvider.overrideWithValue(this.settings),
        if (squares != null) squareStoreProvider.overrideWithValue(squares),
        storageFailureReporterProvider.overrideWithValue(reporter),
        deviceLocalesProvider.overrideWithValue(device),
        initialAppLocaleProvider.overrideWithValue(const Locale('he')),
        wheelClockProvider.overrideWithValue(() => now),
        wheelEphemerisProvider.overrideWithValue(_Port()),
        wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
        squareClockProvider.overrideWithValue(() => now),
        squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
      ],
    );
    addTearDown(reporter.dispose);
  }

  final MemorySettingsStore settings;
  final StorageFailureReporter reporter;
  final List<StorageException> failures = [];
  late final ProviderContainer container;
  DateTime now = DateTime.utc(2026, 6, 1, 12);

  /// Moves everything away from its first-launch value.
  Future<void> makeDirty() async {
    container.read(themeModeProvider.notifier).set(ThemeMode.dark);
    container.read(squareDefaultsSettingProvider.notifier).setSize(21);
    container.read(appLocaleProvider.notifier).set(const Locale('he'));
    container.read(squareStateProvider.notifier)
      ..setSize(21)
      ..select(5);
    container.read(wheelStateProvider.notifier)
      ..play()
      ..setStep(WheelStep.week);
    await container.read(themeModeProvider.notifier).settled();
    await container.read(squareDefaultsSettingProvider.notifier).settled();
    now = DateTime.utc(2026, 7, 1, 9);
  }

  /// Runs the wipe, then lets the reporter's stream deliver (a broadcast
  /// stream delivers after the event is added).
  Future<void> wipe() async {
    try {
      await container.read(deleteAllDataProvider)();
    } finally {
      await Future<void>.delayed(Duration.zero);
    }
  }

  void expectDirty() {
    expect(container.read(themeModeProvider), ThemeMode.dark);
    expect(container.read(squareDefaultsSettingProvider).size, 21);
    expect(container.read(appLocaleProvider), const Locale('he'));
    expect(container.read(squareStateProvider).size, 21);
    expect(container.read(squareStateProvider).pickedCell, 5);
    expect(container.read(wheelStateProvider).playing, isTrue);
    expect(container.read(wheelStateProvider).step, WheelStep.week);
  }

  void expectReset({Locale language = const Locale('en')}) {
    expect(container.read(themeModeProvider), ThemeMode.system);
    expect(
      container.read(squareDefaultsSettingProvider),
      squareFactoryDefaults,
    );
    expect(container.read(appLocaleProvider), language);
    final square = container.read(squareStateProvider);
    expect(square.size, squareFactoryDefaults.size);
    expect(square.pickedCell, isNull);
    final wheel = container.read(wheelStateProvider);
    expect(wheel.playing, isFalse);
    expect(wheel.step, WheelStep.day);
    expect(wheel.moment, now);
  }
}

void main() {
  test('happy path: settings and a real saved square are wiped, the app is '
      'at first launch, and nothing is reported', () async {
    final dir = await Directory.systemTemp.createTemp('zodiann_wipe');
    final squares = await openSquareStore(File('${dir.path}/squares.db'));
    addTearDown(() async {
      await squares.close();
      await dir.delete(recursive: true);
    });
    await squares.save(savedSquare('a'));
    final rig = _Rig(
      settings: MemorySettingsStore({'language': 'he', 'theme': 'dark'}),
      squares: squares,
      device: const [Locale('fr'), Locale('en')],
    );
    await rig.makeDirty();
    rig.expectDirty();

    await rig.wipe();

    expect(await squares.list(), isEmpty);
    // The first launch detects the language and saves it, nothing else.
    expect(rig.settings.values, {'language': 'en'});
    rig.expectReset();
    expect(rig.failures, isEmpty);
  });

  test(
    'a device language the app does not support gives English, saved',
    () async {
      final rig = _Rig(device: const [Locale('fr')]);
      await rig.makeDirty();
      await rig.wipe();
      expect(rig.settings.values, {'language': 'en'});
      expect(rig.container.read(appLocaleProvider), const Locale('en'));
    },
  );

  test('a supported device language is kept (Hebrew stays Hebrew)', () async {
    final rig = _Rig(device: const [Locale('he')]);
    await rig.makeDirty();
    await rig.wipe();
    expect(rig.settings.values, {'language': 'he'});
    rig.expectReset(language: const Locale('he'));
  });

  test('a write in flight when the wipe starts does not come back', () async {
    final rig = _Rig();
    rig.settings.writeGate = Completer<void>();
    rig.container.read(themeModeProvider.notifier).set(ThemeMode.dark);
    final wipe = rig.wipe();
    await Future<void>.delayed(Duration.zero);
    expect(rig.settings.clears, 0, reason: 'the wipe waits for the write');
    rig.settings.writeGate!.complete();
    await wipe;
    expect(rig.settings.values.containsKey('theme'), isFalse);
    expect(rig.container.read(themeModeProvider), ThemeMode.system);
  });

  test(
    'a change made while the clear runs still ends reset in memory',
    () async {
      final store = _GatedClear({'language': 'he'});
      final rig = _Rig(settings: store);
      final wipe = rig.wipe();
      await store.clearStarted.future;
      rig.container.read(themeModeProvider.notifier).set(ThemeMode.dark);
      store.clearGate.complete();
      await wipe;
      expect(rig.container.read(themeModeProvider), ThemeMode.system);
    },
  );

  group('partial failure: each state follows its own operation', () {
    test(
      'settings clear fails: squares still deleted, nothing reset',
      () async {
        final squares = _Squares([savedSquare('a')]);
        final rig = _Rig(squares: squares);
        await rig.makeDirty();
        rig.settings.clearError = _unavailable();

        await rig.wipe(); // must not throw

        expect(squares.items, isEmpty);
        expect(rig.failures, hasLength(1));
        expect(rig.failures.single.kind, StorageFailureKind.unavailable);
        rig.expectDirty();
      },
    );

    test(
      'squares delete fails: settings cleared AND reset, square kept',
      () async {
        final squares = _Squares([savedSquare('a')])
          ..deleteAllError = _unavailable();
        final rig = _Rig(
          settings: MemorySettingsStore({'language': 'he', 'theme': 'dark'}),
          squares: squares,
        );
        await rig.makeDirty();

        await rig.wipe(); // must not throw

        expect(squares.items, hasLength(1));
        expect(rig.settings.values, {'language': 'en'});
        expect(rig.failures, hasLength(1));
        rig.expectReset();
      },
    );

    test('both fail: both attempted, two reports, nothing reset', () async {
      final squares = _Squares([savedSquare('a')])
        ..deleteAllError = _unavailable();
      final rig = _Rig(squares: squares);
      await rig.makeDirty();
      rig.settings.clearError = _unavailable();

      await rig.wipe();

      expect(rig.settings.clears, 1);
      expect(squares.deleteAllCalls, 1);
      expect(rig.failures, hasLength(2));
      rig.expectDirty();
    });

    test(
      'the wipe reports a failure the store did not report itself',
      () async {
        // The fake stores here never touch a reporter: only the wipe can.
        final rig = _Rig(
          squares: _Squares([])..deleteAllError = _unavailable(),
        );
        await rig.wipe();
        expect(rig.failures, hasLength(1));
      },
    );

    test('a non-storage error from clear(): squares still attempted, the '
        'error propagates, nothing reset', () async {
      final squares = _Squares([savedSquare('a')]);
      final rig = _Rig(squares: squares);
      await rig.makeDirty();
      rig.settings.clearError = StateError('bug');

      await expectLater(rig.wipe(), throwsStateError);

      expect(squares.deleteAllCalls, 1);
      rig.expectDirty();
    });

    for (final bound in [true, false]) {
      test('a non-storage error from the squares delete: settings state is '
          'reset, then the error propagates (settings store '
          '${bound ? 'bound' : 'null'})', () async {
        final squares = _Squares([savedSquare('a')])
          ..deleteAllError = StateError('bug');
        final rig = _Rig(squares: squares, bindSettings: bound);
        await rig.makeDirty();

        await expectLater(rig.wipe(), throwsStateError);

        rig.expectReset(language: const Locale('en'));
      });
    }

    test(
      'both non-storage errors: the settings error is the one rethrown',
      () async {
        final squares = _Squares([])..deleteAllError = ArgumentError('squares');
        final rig = _Rig(squares: squares);
        rig.settings.clearError = StateError('settings');
        await expectLater(rig.wipe(), throwsStateError);
        expect(squares.deleteAllCalls, 1);
      },
    );
  });

  test(
    'a bug in the language step leaves the memory unreset and reports it',
    () async {
      final rig = _Rig(device: const [Locale('en')]);
      await rig.makeDirty();
      rig.settings.readError = StateError('bug');

      await expectLater(rig.wipe(), throwsStateError);

      rig.expectDirty();
    },
  );

  test(
    'nothing bound: no error, memory reset, language detected without a write',
    () async {
      final rig = _Rig(bindSettings: false, device: const [Locale('fr')]);
      await rig.makeDirty();
      await rig.wipe();
      rig.expectReset();
      expect(rig.settings.writes, 0);
      expect(rig.failures, isEmpty);
    },
  );

  test(
    'on a fresh install, and twice in a row, it ends in the same state',
    () async {
      final rig = _Rig(settings: MemorySettingsStore());
      await rig.wipe();
      await rig.wipe();
      expect(rig.settings.values, {'language': 'en'});
      expect(rig.container.read(themeModeProvider), ThemeMode.system);
      expect(rig.failures, isEmpty);
    },
  );
}
