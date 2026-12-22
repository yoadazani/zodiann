// ZOD-DAT-010: 'Delete all data' clears the settings and the saved squares and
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
import 'package:astro_mobile/src/storage/settings_write_queue.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:astro_mobile/src/storage/storage_failure.dart';
import 'package:astro_mobile/src/theme/theme_mode_provider.dart';
import 'package:feature_square/feature_square.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;
import 'package:material_ui/material_ui.dart' show Locale, ThemeMode;
import 'package:shared_storage/shared_storage.dart';

import '../localization/support/memory_settings_store.dart';
import 'support/fake_square_store.dart';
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

/// A settings store whose clear has taken effect but has not finished until the
/// gate is released: a write made now lands after the clear, as it can on a
/// real store. With [failure] set, the clear then fails (and nothing was
/// cleared).
class _GatedClear extends MemorySettingsStore {
  _GatedClear(super.initial, {this.failure});
  final Object? failure;
  final Completer<void> clearGate = Completer<void>();
  final Completer<void> clearStarted = Completer<void>();

  @override
  Future<void> clear() async {
    clears++;
    if (!clearStarted.isCompleted) clearStarted.complete();
    if (failure == null) values.clear();
    await clearGate.future;
    if (failure != null) throw failure!;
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
    Object? deviceError,
  }) : settings = settings ?? MemorySettingsStore({'language': 'he'}),
       reporter = StorageFailureReporter() {
    reporter.failures.listen(failures.add);
    container = ProviderContainer.test(
      overrides: [
        if (bindSettings)
          settingsStoreProvider.overrideWithValue(this.settings),
        if (squares != null) squareStoreProvider.overrideWithValue(squares),
        storageFailureReporterProvider.overrideWithValue(reporter),
        if (deviceError != null)
          deviceLocalesProvider.overrideWith((ref) => throw deviceError)
        else
          deviceLocalesProvider.overrideWithValue(device),
        initialAppLocaleProvider.overrideWithValue(const Locale('he')),
        wheelClockProvider.overrideWithValue(() => now),
        wheelEphemerisProvider.overrideWithValue(_Port()),
        wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
        // As bootstrap does: a rebuilt Square reads the live defaults setting.
        squareDefaultsProvider.overrideWith(
          (ref) => ref.watch(squareDefaultsSettingProvider),
        ),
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
    await container.read(settingsWriteQueueProvider).idle();
    now = DateTime.utc(2026, 7, 1, 9);
  }

  /// Runs the wipe, then lets the reporter's stream deliver (a broadcast
  /// stream delivers after the event is added).
  Future<DeleteAllResult> wipe() async {
    try {
      return await container.read(deleteAllDataProvider)();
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
  deviceLanguageChangesBetweenWipes();
  wipeRobustness();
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
    'a change made while the clear runs never reaches storage (the reset wins)',
    () async {
      final store = _GatedClear({'language': 'he', 'theme': 'dark'});
      final rig = _Rig(settings: store);
      await rig.makeDirty();
      final wipe = rig.wipe();
      await store.clearStarted.future;
      // The user changes the theme and a default while the clear is running.
      rig.container.read(themeModeProvider.notifier).set(ThemeMode.light);
      rig.container.read(squareDefaultsSettingProvider.notifier).setSize(13);
      store.clearGate.complete();
      await wipe;
      await rig.container.read(settingsWriteQueueProvider).idle();

      expect(store.values, {
        'language': 'en',
      }, reason: 'nothing after the clear');
      rig.expectReset();
    },
  );

  test(
    'when the clear fails, a change made during it is saved and kept',
    () async {
      final store = _GatedClear({'language': 'he'}, failure: _unavailable());
      final rig = _Rig(settings: store);
      final wipe = rig.wipe();
      await store.clearStarted.future;
      rig.container.read(themeModeProvider.notifier).set(ThemeMode.light);
      store.clearGate.complete();
      await wipe;
      await rig.container.read(settingsWriteQueueProvider).idle();

      expect(store.values['theme'], 'light');
      expect(rig.container.read(themeModeProvider), ThemeMode.light);
      expect(rig.failures, hasLength(1));
    },
  );

  group('another operation holds the settings queue (M2)', () {
    test('the wipe says busy, touches nothing, and works once it is free', () async {
      final squares = FakeSquareStore([savedSquare('a')]);
      final rig = _Rig(
        settings: MemorySettingsStore({'language': 'he', 'theme': 'light'}),
        squares: squares,
      );
      rig.container
          .read(themeModeProvider.notifier)
          .replaceWith(ThemeMode.light);
      final queue = rig.container.read(settingsWriteQueueProvider);
      await queue.hold();

      expect(await rig.wipe(), DeleteAllResult.busy);
      expect(rig.settings.clears, 0);
      expect(squares.deleteAllCalls, 0);
      expect(rig.settings.values, {'language': 'he', 'theme': 'light'});
      expect(rig.container.read(themeModeProvider), ThemeMode.light);
      expect(rig.failures, isEmpty);

      // The holder is unaffected: it can still release, and a wipe then works.
      queue.release(discard: false);
      expect(await rig.wipe(), DeleteAllResult.done);
      expect(squares.deleteAllCalls, 1);
      expect(rig.container.read(themeModeProvider), ThemeMode.system);
    });

    test('a busy wipe does not leave a joined call stuck', () async {
      final rig = _Rig(squares: FakeSquareStore([]));
      final queue = rig.container.read(settingsWriteQueueProvider);
      await queue.hold();
      final wipe = rig.container.read(deleteAllDataProvider);
      final results = await Future.wait([wipe(), wipe()]);
      expect(results, [DeleteAllResult.busy, DeleteAllResult.busy]);
      queue.release(discard: false);
      expect(await rig.wipe(), DeleteAllResult.done);
    });
  });

  group('partial failure: each state follows its own operation', () {
    test(
      'settings clear fails: squares still deleted, nothing reset',
      () async {
        final squares = FakeSquareStore([savedSquare('a')]);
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
        final squares = FakeSquareStore([savedSquare('a')])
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
      final squares = FakeSquareStore([savedSquare('a')])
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
          squares: FakeSquareStore([])..deleteAllError = _unavailable(),
        );
        await rig.wipe();
        expect(rig.failures, hasLength(1));
      },
    );

    test('a non-storage error from clear(): squares still attempted, the '
        'error propagates, nothing reset', () async {
      final squares = FakeSquareStore([savedSquare('a')]);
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
        final squares = FakeSquareStore([savedSquare('a')])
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
        final reported = <Object>[];
        late final _Rig rig;
        late final FakeSquareStore squares;
        await runZonedGuarded(() async {
          squares = FakeSquareStore([])
            ..deleteAllError = ArgumentError('squares');
          rig = _Rig(squares: squares);
          await rig.makeDirty();
          rig.settings.clearError = StateError('settings');
          await expectLater(rig.wipe(), throwsStateError);
          await Future<void>.delayed(Duration.zero);
        }, (e, _) => reported.add(e));
        expect(squares.deleteAllCalls, 1);
        rig.expectDirty();
        expect(reported.whereType<ArgumentError>(), hasLength(1));
      },
    );
  });

  test('a bug in the language step still resets the memory '
      '(device language) and then reports it', () async {
    final rig = _Rig(device: const [Locale('fr')]);
    await rig.makeDirty();
    rig.settings.readError = StateError('bug');

    await expectLater(rig.wipe(), throwsStateError);

    expect(
      rig.settings.values,
      isEmpty,
      reason: 'nothing saved after the clear',
    );
    // The language could not be re-detected through the store, so the
    // device language is shown and nothing is half reset.
    rig.expectReset();
  });

  test(
    'nothing bound: no error, memory reset, language detected without a write',
    () async {
      final rig = _Rig(bindSettings: false, device: const [Locale('fr')]);
      await rig.makeDirty();
      await rig.wipe();
      rig.expectReset();
      expect(rig.settings.values, {
        'language': 'he',
      }, reason: 'not bound: untouched');
      expect(rig.settings.clears, 0);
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

/// Review I1: the device languages are read at each wipe, not cached from the
/// first one (the phone's language can change while the app runs).
void deviceLanguageChangesBetweenWipes() {
  testWidgets('the device language is read again at each wipe', (tester) async {
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final settings = MemorySettingsStore();
    final container = ProviderContainer.test(
      overrides: [settingsStoreProvider.overrideWithValue(settings)],
    );
    tester.platformDispatcher.localesTestValue = const [Locale('he')];
    await container.read(deleteAllDataProvider)();
    expect(settings.values['language'], 'he');

    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    await container.read(deleteAllDataProvider)();
    expect(settings.values['language'], 'en');
    expect(container.read(appLocaleProvider), const Locale('en'));
  });
}

/// Review follow-ups: the queue is always released, held writes follow the
/// clear's result whatever else fails, two bugs are both reported, an
/// unreadable device language still resets, and a second wipe joins the first.
void wipeRobustness() {
  test(
    'after a wipe that throws, held writes are saved and later ones too',
    () async {
      final store = _GatedClear({'language': 'he'}, failure: StateError('bug'));
      final rig = _Rig(settings: store);
      final wipe = rig.wipe();
      await store.clearStarted.future;
      rig.container.read(themeModeProvider.notifier).set(ThemeMode.light);
      store.clearGate.complete();
      await expectLater(wipe, throwsStateError);
      final queue = rig.container.read(settingsWriteQueueProvider);
      await queue.idle();
      expect(store.values['theme'], 'light', reason: 'held write was run');

      rig.container.read(themeModeProvider.notifier).set(ThemeMode.dark);
      await queue.idle();
      expect(store.values['theme'], 'dark', reason: 'the queue was released');
    },
  );

  test(
    'held writes are discarded when the clear worked but the squares threw',
    () async {
      final store = _GatedClear({'language': 'he'});
      final squares = FakeSquareStore([])..deleteAllError = StateError('bug');
      final rig = _Rig(settings: store, squares: squares);
      final wipe = rig.wipe();
      await store.clearStarted.future;
      rig.container.read(themeModeProvider.notifier).set(ThemeMode.light);
      store.clearGate.complete();
      await expectLater(wipe, throwsStateError);
      await rig.container.read(settingsWriteQueueProvider).idle();
      expect(store.values.containsKey('theme'), isFalse);
      expect(rig.container.read(themeModeProvider), ThemeMode.system);
    },
  );

  test(
    'two bugs: the first is rethrown and the other is reported too',
    () async {
      final reported = <Object>[];
      await runZonedGuarded(() async {
        final squares = FakeSquareStore([])
          ..deleteAllError = ArgumentError('squares');
        final rig = _Rig(squares: squares, device: const [Locale('en')]);
        await rig.makeDirty();
        rig.settings.readError = StateError('language');
        await expectLater(rig.wipe(), throwsStateError);
        await Future<void>.delayed(Duration.zero);
      }, (e, _) => reported.add(e));
      expect(reported.whereType<ArgumentError>(), hasLength(1));
    },
  );

  test('an unreadable device language still resets, then reports', () async {
    final rig = _Rig(deviceError: StateError('no locales'));
    await rig.makeDirty();
    await expectLater(
      rig.wipe(),
      throwsA(predicate((e) => e.toString().contains('no locales'))),
    );
    rig.expectReset();
  });

  test('a second wipe while one runs joins it', () async {
    final store = _GatedClear({'language': 'he'});
    final rig = _Rig(settings: store);
    final first = rig.wipe();
    await store.clearStarted.future;
    final second = rig.wipe();
    store.clearGate.complete();
    await Future.wait([first, second]);
    expect(store.clears, 1);
  });
}
