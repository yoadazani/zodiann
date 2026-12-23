// ZOD-DAT-007: the last screen and its state are saved as they change (D5).
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/restore/last_state_codec.dart';
import 'package:astro_mobile/src/restore/last_state_saver.dart';
import 'package:astro_mobile/src/settings/delete_all_data.dart';
import 'package:astro_mobile/src/storage/settings_store_provider.dart';
import 'package:astro_mobile/src/storage/settings_write_queue.dart';
import 'package:feature_square/feature_square.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show OffsetDateTime, SquareMode;
import 'package:shared_storage/shared_storage.dart';

import '../localization/support/memory_settings_store.dart';
import 'support/relaunch_support.dart';

/// Counts the writes of one key.
final class _Recording extends MemorySettingsStore {
  _Recording([super.initial]);
  final Map<String, int> writesOf = {};

  @override
  Future<void> write<T>(SettingsKey<T> key, T value) {
    writesOf[key.name] = (writesOf[key.name] ?? 0) + 1;
    return super.write(key, value);
  }
}

Future<void> _settle(WidgetTester t, [Duration d = lastStateSaveDelay]) async {
  await t.pump(d + const Duration(milliseconds: 1));
  await t.pump();
}

Future<void> _go(WidgetTester t, ProviderContainer c, AppRoute route) async {
  c.read(appRouterProvider).go(route.path);
  await t.pumpAndSettle();
}

void main() {
  _changedElsewhereTests();
  _routeDuringHoldTests();
  testWidgets('a first launch writes no screen; a change writes it', (t) async {
    final store = _Recording();
    final c = await startApp(t, store);
    await t.pump();
    expect(store.values.containsKey(lastScreenKey.name), isFalse);
    await _go(t, c, AppRoute.settings);
    await t.pump();
    expect(store.values[lastScreenKey.name], 'settings');
  });

  testWidgets('starting from a deep link saves that screen', (t) async {
    addTearDown(t.platformDispatcher.clearDefaultRouteNameTestValue);
    t.platformDispatcher.defaultRouteNameTestValue = 'zodiann://about';
    final store = _Recording({lastScreenKey.name: 'settings'});
    await startApp(t, store);
    await t.pump();
    expect(store.values[lastScreenKey.name], 'about');
  });

  testWidgets('the screen it started on is not written again', (t) async {
    final store = _Recording({lastScreenKey.name: 'settings'});
    await startApp(t, store);
    await t.pump();
    expect(store.writesOf[lastScreenKey.name], isNull);
  });

  testWidgets('a burst of wheel changes writes once with the last value', (
    t,
  ) async {
    final store = _Recording();
    final c = await startApp(t, store);
    final wheel = c.read(wheelStateProvider.notifier);
    for (var i = 0; i < 20; i++) {
      wheel.stepBy(1);
      await t.pump(const Duration(milliseconds: 110));
    }
    expect(store.writesOf[lastWheelStateKey.name], isNull);
    await _settle(t);
    expect(store.writesOf[lastWheelStateKey.name], 1);
    final saved = decodeWheel(store.values[lastWheelStateKey.name] as String)!;
    expect(saved.moment, c.read(wheelStateProvider).moment);
  });

  testWidgets('leaving the wheel flushes a pending write at once', (t) async {
    final store = _Recording();
    final c = await startApp(t, store);
    c.read(wheelStateProvider.notifier).setStep(WheelStep.week);
    await t.pump(const Duration(milliseconds: 50));
    expect(store.values.containsKey(lastWheelStateKey.name), isFalse);
    // Not settled: the 500 ms delay must not be what saves it.
    c.read(appRouterProvider).go(AppRoute.settings.path);
    await t.pump(const Duration(milliseconds: 10));
    expect(
      decodeWheel(store.values[lastWheelStateKey.name] as String)!.step,
      WheelStep.week,
    );
  });

  testWidgets('a lifecycle pause during playback flushes the latest moment', (
    t,
  ) async {
    final store = _Recording();
    final c = await startApp(t, store);
    final wheel = c.read(wheelStateProvider.notifier);
    final start = c.read(wheelStateProvider).moment;
    wheel.play();
    // A few playback steps, each restarting the save delay.
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 110));
    }
    expect(c.read(wheelStateProvider).moment, isNot(start));
    expect(store.writesOf[lastWheelStateKey.name], isNull);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump();
    final saved = decodeWheel(store.values[lastWheelStateKey.name] as String)!;
    expect(saved.moment, c.read(wheelStateProvider).moment);
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
  });

  testWidgets('the square is saved while on the square screen only', (t) async {
    final store = _Recording();
    final c = await startApp(t, store);
    // Not listened to while on the wheel: nothing is written.
    c.read(squareStateProvider.notifier).setMode(SquareMode.numbers);
    await _settle(t);
    expect(store.values.containsKey(lastSquareStateKey.name), isFalse);
    await _go(t, c, AppRoute.square);
    c.read(squareStateProvider.notifier).setSize(21);
    await _settle(t);
    final saved = decodeSquare(
      store.values[lastSquareStateKey.name] as String,
    )!;
    expect(saved.size, 21);
    expect(saved.mode, SquareMode.numbers);
    // On another screen again: not listened to.
    await _go(t, c, AppRoute.settings);
    c.read(squareStateProvider.notifier).setSize(25);
    await _settle(t);
    expect(
      decodeSquare(store.values[lastSquareStateKey.name] as String)!.size,
      21,
    );
  });

  testWidgets('the wheel record has no playing flag and restores paused', (
    t,
  ) async {
    final store = _Recording();
    final c = await startApp(t, store);
    c.read(wheelStateProvider.notifier).play();
    await t.pump(const Duration(milliseconds: 300));
    c.read(wheelStateProvider.notifier).setStep(WheelStep.week);
    await _go(t, c, AppRoute.settings);
    await t.pump();
    expect(store.values[lastWheelStateKey.name], isNot(contains('playing')));
  });

  testWidgets('a pointer-only change writes nothing', (t) async {
    final store = _Recording();
    final c = await startApp(t, store);
    c.read(wheelStateProvider.notifier).setPointerLongitude(77);
    await _settle(t);
    expect(store.writesOf[lastWheelStateKey.name], isNull);
  });

  testWidgets('a failed write does not stop later ones', (t) async {
    final store = _Recording();
    final c = await startApp(t, store);
    store.writeError = StorageException(StorageFailureKind.unavailable, 'down');
    c.read(wheelStateProvider.notifier).setStep(WheelStep.week);
    await _settle(t);
    store.writeError = null;
    c.read(wheelStateProvider.notifier).setStep(WheelStep.thirtyDays);
    await _settle(t);
    expect(
      decodeWheel(store.values[lastWheelStateKey.name] as String)!.step,
      WheelStep.thirtyDays,
    );
  });

  testWidgets('with no store bound nothing is written and nothing throws', (
    t,
  ) async {
    final container = ProviderContainer(
      overrides: [
        settingsStoreProvider.overrideWithValue(null),
        appRouterProvider.overrideWith(
          (ref) => buildAppRouter(
            initialLocation: AppRoute.settings.path,
            screenBuilder: appScreenFor,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const ZodiannApp(),
      ),
    );
    await t.pumpAndSettle();
    await _go(t, container, AppRoute.square);
    container.read(squareStateProvider.notifier).setSize(21);
    await _go(t, container, AppRoute.settings);
    await _settle(t);
    expect(t.takeException(), isNull);
  });

  testWidgets('disposing the app leaves no pending timer', (t) async {
    final store = _Recording();
    final c = await startApp(t, store);
    c.read(wheelStateProvider.notifier).setStep(WheelStep.week);
    await t.pumpWidget(const SizedBox());
    c.dispose();
  });
}

// A route change made while a wipe or an import holds the settings write queue
// is held, and a successful one drops what it held: the saver writes the
// screen it is on again, so the disk holds where the user is.
void _routeDuringHoldTests() {
  testWidgets('a screen change during a held queue that is discarded is '
      'written again', (t) async {
    final store = _Recording();
    final c = await startApp(t, store);
    await _go(t, c, AppRoute.settings);
    await t.pump();
    expect(store.values[lastScreenKey.name], 'settings');
    final queue = c.read(settingsWriteQueueProvider);
    await queue.hold();
    await _go(t, c, AppRoute.about);
    await t.pump();
    queue.release(discard: true);
    await t.pump();
    await t.pump();
    expect(store.values[lastScreenKey.name], 'about');
  });

  testWidgets('a wipe that clears the store while the user changes screen '
      'leaves the screen they are on', (t) async {
    final store = _Recording({lastScreenKey.name: 'settings', 'theme': 'dark'});
    final c = await startApp(t, store);
    final queue = c.read(settingsWriteQueueProvider);
    await queue.hold();
    await _go(t, c, AppRoute.about);
    await store.clear();
    queue.release(discard: true);
    await t.pump();
    await t.pump();
    expect(store.values[lastScreenKey.name], 'about');
  });

  testWidgets('a discarded write that is not the screen does not write the '
      'screen', (t) async {
    final store = _Recording();
    final c = await startApp(t, store);
    final queue = c.read(settingsWriteQueueProvider);
    await queue.hold();
    queue.enqueue(() => store.write(const SettingsKey<String>('x'), 'y'));
    queue.release(discard: true);
    await t.pump();
    expect(store.values.containsKey(lastScreenKey.name), isFalse);
  });

  testWidgets('after Delete all data the saver writes only what changes next', (
    t,
  ) async {
    final moment = DateTime.utc(2024, 3, 9, 14, 30);
    final store = _Recording({
      lastScreenKey.name: 'settings',
      lastWheelStateKey.name: encodeWheel(WheelState(moment: moment)),
    });
    final c = await startApp(t, store);
    await c.read(deleteAllDataProvider)();
    await t.pump();
    expect(store.values.keys.toSet().intersection(lastStateKeyNames), isEmpty);
    await _go(t, c, AppRoute.wheel);
    await _settle(t);
    // The wheel is fresh, not the saved moment, and it is not pinned.
    expect(c.read(wheelStateProvider).moment.isAfter(moment), isTrue);
    expect(store.values[lastScreenKey.name], 'wheel');
    expect(store.values.containsKey(lastWheelStateKey.name), isFalse);
  });

  testWidgets('a held queue that is released with its writes kept needs no '
      'second write', (t) async {
    final store = _Recording();
    final c = await startApp(t, store);
    final queue = c.read(settingsWriteQueueProvider);
    await queue.hold();
    await _go(t, c, AppRoute.about);
    queue.release(discard: false);
    await t.pump();
    await t.pump();
    expect(store.values[lastScreenKey.name], 'about');
    expect(store.writesOf[lastScreenKey.name], 1);
  });
}

// A state changed while its screen was not shown (Open on Saved squares loads
// the square, then goes to it) is saved when the screen is entered.
void _changedElsewhereTests() {
  testWidgets('a square loaded while on another screen is saved on entering '
      'the square', (t) async {
    final store = _Recording({
      lastScreenKey.name: 'saved',
      lastSquareStateKey.name: encodeSquare(
        SquareState(
          anchor: OffsetDateTime(DateTime.utc(2025, 1, 1), 0),
          size: 9,
        ),
      ),
    });
    final c = await startApp(t, store);
    final opened = SquareState(
      anchor: OffsetDateTime(DateTime.utc(2026, 5, 6, 7), 120),
      mode: SquareMode.datetime,
      size: 25,
      stepHours: 3,
    );
    // What Open does: set the state, then go to the screen.
    c
        .read(squareStateProvider.notifier)
        .load(
          squareConfigFromState(
            opened,
            id: 'x',
            name: 'x',
            nowUtc: DateTime.utc(2026),
          ),
        );
    await _go(t, c, AppRoute.square);
    await _settle(t);
    final saved = decodeSquare(
      store.values[lastSquareStateKey.name] as String,
    )!;
    expect(saved.size, 25);
    expect(saved.anchor, opened.anchor);
  });

  testWidgets('entering a screen whose state is unchanged writes nothing', (
    t,
  ) async {
    final store = _Recording();
    final c = await startApp(t, store);
    await _go(t, c, AppRoute.settings);
    await _go(t, c, AppRoute.wheel);
    await _settle(t);
    expect(store.writesOf[lastWheelStateKey.name], isNull);
  });
}
