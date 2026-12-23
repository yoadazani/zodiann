// ZOD-DAT-007: reopening the app returns to the last screen and to what it
// showed (DATA-2, NAV-5, T-UI-1).
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/restore/last_state_codec.dart';
import 'package:feature_square/feature_square.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show OffsetDateTime, SquareMode;

import '../localization/support/memory_settings_store.dart';
import 'support/relaunch_support.dart';

final _moment = DateTime.utc(2024, 3, 9, 14, 30);

String _wheelRecord() => encodeWheel(
  WheelState(
    moment: _moment,
    dragMode: WheelDragMode.changeDate,
    step: WheelStep.week,
  ),
);

final _anchor = OffsetDateTime(DateTime.utc(2025, 3, 2, 4, 30), 330);

String _squareRecord() => encodeSquare(
  SquareState(
    anchor: _anchor,
    mode: SquareMode.datetime,
    size: 21,
    stepHours: 6,
    customSize: true,
  ),
);

void main() {
  group('the last screen', () {
    for (final route in AppRoute.values) {
      testWidgets('starts on ${route.name} when it was the last', (t) async {
        final c = await startApp(
          t,
          MemorySettingsStore({lastScreenKey.name: route.name}),
        );
        expect(locationOf(c), route.path);
      });
    }

    testWidgets('no saved screen starts on the wheel', (t) async {
      final c = await startApp(t, MemorySettingsStore());
      expect(locationOf(c), '/wheel');
    });

    testWidgets('an unknown saved screen starts on the wheel', (t) async {
      final c = await startApp(
        t,
        MemorySettingsStore({lastScreenKey.name: 'gone'}),
      );
      expect(locationOf(c), '/wheel');
    });

    testWidgets('a wrong-typed saved screen starts on the wheel', (t) async {
      final c = await startApp(t, MemorySettingsStore({lastScreenKey.name: 7}));
      expect(locationOf(c), '/wheel');
    });

    testWidgets('a cold-start deep link wins over the saved screen', (t) async {
      addTearDown(t.platformDispatcher.clearDefaultRouteNameTestValue);
      t.platformDispatcher.defaultRouteNameTestValue = 'zodiann://square';
      final c = await startApp(
        t,
        MemorySettingsStore({lastScreenKey.name: 'settings'}),
      );
      expect(locationOf(c), '/square');
    });
  });

  group('the wheel', () {
    testWidgets('restores the moment, drag mode and step', (t) async {
      final c = await startApp(
        t,
        MemorySettingsStore({
          lastScreenKey.name: 'wheel',
          lastWheelStateKey.name: _wheelRecord(),
        }),
      );
      final state = c.read(wheelStateProvider);
      expect(state.moment, _moment);
      expect(state.dragMode, WheelDragMode.changeDate);
      expect(state.step, WheelStep.week);
      expect(state.playing, isFalse);
    });

    testWidgets('a corrupt record gives the first-launch wheel', (t) async {
      final c = await startApp(
        t,
        MemorySettingsStore({lastWheelStateKey.name: '{"v":1,"moment":"x"}'}),
      );
      final state = c.read(wheelStateProvider);
      expect(state.dragMode, WheelDragMode.rotateWheel);
      expect(state.moment.isAfter(_moment), isTrue);
    });

    testWidgets('is used on the first visit after starting elsewhere', (
      t,
    ) async {
      final c = await startApp(
        t,
        MemorySettingsStore({
          lastScreenKey.name: 'settings',
          lastWheelStateKey.name: _wheelRecord(),
        }),
      );
      c.read(appRouterProvider).go(AppRoute.wheel.path);
      await t.pumpAndSettle();
      expect(c.read(wheelStateProvider).moment, _moment);
    });

    testWidgets('is read once: a rebuild starts fresh', (t) async {
      final c = await startApp(
        t,
        MemorySettingsStore({lastWheelStateKey.name: _wheelRecord()}),
      );
      expect(c.read(wheelStateProvider).moment, _moment);
      c.invalidate(wheelStateProvider);
      expect(c.read(wheelStateProvider).moment.isAfter(_moment), isTrue);
    });
  });

  group('the square', () {
    testWidgets('restores the mode, anchor with its offset, size and step', (
      t,
    ) async {
      final c = await startApp(
        t,
        MemorySettingsStore({
          lastScreenKey.name: 'square',
          lastSquareStateKey.name: _squareRecord(),
        }),
      );
      final state = c.read(squareStateProvider);
      expect(state.mode, SquareMode.datetime);
      expect(state.anchor, _anchor);
      expect(state.anchor.offsetMinutes, 330);
      expect(state.size, 21);
      expect(state.stepHours, 6);
      expect(state.customSize, isTrue);
    });

    testWidgets('a corrupt record gives the saved defaults', (t) async {
      final c = await startApp(
        t,
        MemorySettingsStore({
          lastScreenKey.name: 'square',
          lastSquareStateKey.name: '{"v":1,"size":4}',
        }),
      );
      expect(c.read(squareStateProvider).size, 17);
    });

    testWidgets(
      'a record with an anchor far outside the supported years starts the '
      'screen on the defaults and does not throw',
      (t) async {
        final record = _squareRecord().replaceFirst(
          RegExp(r'"anchor":"[^"]*"'),
          '"anchor":"+275760-09-01T00:00:00Z"',
        );
        expect(record, contains("+275760"));
        final c = await startApp(
          t,
          MemorySettingsStore({
            lastScreenKey.name: 'square',
            lastSquareStateKey.name: record,
          }),
        );
        expect(t.takeException(), isNull);
        expect(c.read(squareStateProvider).size, 17);
        expect(c.read(squareStateProvider).anchor.instant.year, lessThan(3000));
      },
    );

    testWidgets('is used on the first visit after starting elsewhere', (
      t,
    ) async {
      final c = await startApp(
        t,
        MemorySettingsStore({
          lastScreenKey.name: 'settings',
          lastSquareStateKey.name: _squareRecord(),
        }),
      );
      c.read(appRouterProvider).go(AppRoute.square.path);
      await t.pumpAndSettle();
      expect(c.read(squareStateProvider).size, 21);
    });
  });
}
