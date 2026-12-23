// ZOD-NAV-003 (NAV-4, WH-12): switching screens lands the new screen at the
// top, and every switch is announced through `activeRouteProvider`.
// ZOD-WHL-017: the app pauses the wheel's playback when the user leaves the
// wheel or the app is hidden.
import 'package:astro_core/astro_core.dart'
    show
        Body,
        EclipticPosition,
        EphemerisPort,
        EphemerisResult,
        EphemerisSuccess,
        UtcRange;
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/restore/last_state_saver.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/navigation/app_shell.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;

final _en = lookupZodiannLocalizations(const Locale('en'));

final _now = DateTime.utc(2026, 11, 9, 10);

/// Every body at one longitude: the wheel's state opens on the Sun, so it needs
/// a source (ZOD-WHL-023). Not `FakePort`, which is feature_wheel's own test
/// code.
final class _FixedPort implements EphemerisPort {
  @override
  UtcRange get coveredRange => UtcRange(DateTime.utc(1800), DateTime.utc(2400));

  @override
  EphemerisResult position(Body body, DateTime utc) =>
      EphemerisSuccess(EclipticPosition(longitude: 40, speed: 1));

  @override
  EclipticPosition meanAscendingNode(DateTime utc) =>
      throw UnimplementedError();
}

/// Every screen is the same widget type with no per-route key, so scroll state
/// could only survive a switch through a shared page.
Widget _longScreen(AppRoute route) => ListView(
  children: [
    for (var i = 0; i < 60; i++) SizedBox(height: 80, child: Text('row $i')),
  ],
);

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  Size size = const Size(1440, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: [
      wheelClockProvider.overrideWithValue(() => _now),
      wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
      wheelEphemerisProvider.overrideWithValue(_FixedPort()),
      // These screens are stubs, so nothing else builds the wheel's state; the
      // saver (ZOD-DAT-007) listens to it on the wheel route and would. The
      // tests here are about the playback guard, not the saver.
      lastStateSaverProvider.overrideWith((ref) {}),
      appRouterProvider.overrideWith((ref) {
        final router = buildAppRouter(screenBuilder: _longScreen);
        ref.onDispose(router.dispose);
        return router;
      }),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const ZodiannApp()),
  );
  await tester.pumpAndSettle();
  return container;
}

GoRouter _router(ProviderContainer c) => c.read(appRouterProvider);

double _offset(WidgetTester tester) {
  expect(find.byType(Scrollable), findsOneWidget, reason: 'drawer closed');
  return tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;
}

Future<void> _scroll(WidgetTester tester) async {
  await tester.drag(find.byType(Scrollable), const Offset(0, -800));
  await tester.pumpAndSettle();
  expect(_offset(tester), greaterThan(0));
}

Future<void> _viaDrawer(WidgetTester tester, AppRoute route) async {
  await tester.tap(
    find
        .descendant(
          of: find.byType(ZodiannTopBar),
          matching: find.byType(ZodiannIconButton),
        )
        .first,
  );
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byType(ZodiannDrawer),
      matching: find.text(route.title(_en)),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _viaGo(
  WidgetTester tester,
  ProviderContainer c,
  AppRoute route,
) async {
  _router(c).go(route.path);
  await tester.pumpAndSettle();
}

void main() {
  group('every screen switch lands at the top', () {
    for (final (label, size) in [
      ('desktop', const Size(1440, 900)),
      ('phone', const Size(390, 844)),
    ]) {
      for (final scrolled in [
        AppRoute.wheel,
        AppRoute.square,
        AppRoute.settings,
      ]) {
        testWidgets('$label: leaving a scrolled ${scrolled.name} by the drawer '
            'and by go, then returning', (tester) async {
          final c = await _pump(tester, size: size);
          final other = scrolled == AppRoute.about
              ? AppRoute.wheel
              : AppRoute.about;

          await _viaGo(tester, c, scrolled);
          await _scroll(tester);
          await _viaDrawer(tester, other);
          await _viaDrawer(tester, scrolled);
          expect(_offset(tester), 0, reason: 'back via the drawer');

          await _scroll(tester);
          await _viaGo(tester, c, other);
          await _viaGo(tester, c, scrolled);
          expect(_offset(tester), 0, reason: 'back via go');
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('$label: a scrolled settings → wheel shows the wheel at 0', (
        tester,
      ) async {
        final c = await _pump(tester, size: size);
        await _viaGo(tester, c, AppRoute.settings);
        await _scroll(tester);
        await _viaDrawer(tester, AppRoute.wheel);
        expect(_offset(tester), 0);
      });
    }
  });

  group('leaving the wheel stops playback (WH-12)', () {
    Future<void> ticks(WidgetTester tester, int n) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(WheelController.playbackInterval);
      }
    }

    WheelState wheel(ProviderContainer c) => c.read(wheelStateProvider);
    WheelController controller(ProviderContainer c) =>
        c.read(wheelStateProvider.notifier);

    /// Starts playback and runs it a few steps.
    Future<void> startPlaying(WidgetTester tester, ProviderContainer c) async {
      controller(c).play();
      await ticks(tester, 3);
      expect(wheel(c).moment.difference(_now).inDays, greaterThanOrEqualTo(3));
      expect(wheel(c).playing, isTrue);
    }

    Future<void> expectStoppedAfterLeaving(
      WidgetTester tester,
      Future<void> Function(ProviderContainer) leave,
    ) async {
      final c = await _pump(tester);
      await startPlaying(tester, c);

      await leave(c);
      final atLeave = wheel(c).moment;
      expect(wheel(c).playing, isFalse);
      await ticks(tester, 3);
      expect(wheel(c).moment, atLeave, reason: 'no tick after leaving');

      await _viaGo(tester, c, AppRoute.wheel);
      await ticks(tester, 3);
      expect(wheel(c).playing, isFalse, reason: 'back on the wheel: idle');
      expect(wheel(c).moment, atLeave, reason: 'not advancing');
    }

    testWidgets('by the drawer', (tester) async {
      await expectStoppedAfterLeaving(
        tester,
        (_) => _viaDrawer(tester, AppRoute.settings),
      );
    });

    testWidgets('by router.go', (tester) async {
      await expectStoppedAfterLeaving(
        tester,
        (c) => _viaGo(tester, c, AppRoute.settings),
      );
    });

    testWidgets('by a warm deep link', (tester) async {
      await expectStoppedAfterLeaving(tester, (_) async {
        await tester.binding.handlePushRoute('zodiann://settings');
        await tester.pumpAndSettle();
      });
    });

    testWidgets('staying on the wheel keeps it playing', (tester) async {
      final c = await _pump(tester);
      await startPlaying(tester, c);
      try {
        // A refresh and a go to the same screen are not a switch.
        _router(c).refresh();
        await _viaGo(tester, c, AppRoute.wheel);
        final before = wheel(c).moment;
        await ticks(tester, 2);
        expect(wheel(c).playing, isTrue);
        expect(wheel(c).moment.isAfter(before), isTrue);
      } finally {
        controller(c).pause();
      }
    });

    testWidgets('the open drawer is not a screen change', (tester) async {
      final c = await _pump(tester);
      await startPlaying(tester, c);
      try {
        await tester.tap(
          find
              .descendant(
                of: find.byType(ZodiannTopBar),
                matching: find.byType(ZodiannIconButton),
              )
              .first,
        );
        await tester.pumpAndSettle();
        expect(find.byType(ZodiannDrawer), findsOneWidget);
        await ticks(tester, 2);
        expect(wheel(c).playing, isTrue);
        await tester.tap(find.bySemanticsLabel(_en.closeMenu));
        await tester.pumpAndSettle();
        expect(find.byType(ZodiannDrawer), findsNothing);
        expect(wheel(c).playing, isTrue);
      } finally {
        controller(c).pause();
      }
    });

    testWidgets('hiding the app pauses, and it does not resume', (
      tester,
    ) async {
      final c = await _pump(tester);
      void send(AppLifecycleState state) =>
          tester.binding.handleAppLifecycleStateChanged(state);
      send(AppLifecycleState.resumed);
      await startPlaying(tester, c);
      send(AppLifecycleState.inactive);
      await ticks(tester, 1);
      expect(wheel(c).playing, isTrue, reason: 'inactive alone');
      send(AppLifecycleState.hidden);
      expect(wheel(c).playing, isFalse);
      final atHide = wheel(c).moment;
      send(AppLifecycleState.paused);
      await ticks(tester, 3);
      send(AppLifecycleState.hidden);
      send(AppLifecycleState.inactive);
      send(AppLifecycleState.resumed);
      await ticks(tester, 3);
      expect(wheel(c).playing, isFalse);
      expect(wheel(c).moment, atHide);
    });

    testWidgets('switching screens does not create the wheel state', (
      tester,
    ) async {
      final c = await _pump(tester);
      await _viaGo(tester, c, AppRoute.settings);
      await _viaGo(tester, c, AppRoute.about);
      expect(c.read(wheelStateProvider.exists), isFalse);
    });

    testWidgets('the wheel state is kept while another route is shown', (
      tester,
    ) async {
      final c = await _pump(tester);
      final opened = c.read(wheelStateProvider);
      expect(opened.pointerLongitude, 40, reason: 'opens on the Sun');
      expect(opened.moment, _now);
      final later = _now.add(const Duration(days: 3));
      controller(c)
        ..setMoment(later)
        ..setPointerLongitude(77);
      await _viaGo(tester, c, AppRoute.settings);
      await _viaGo(tester, c, AppRoute.wheel);
      expect(wheel(c).moment, later);
      expect(wheel(c).pointerLongitude, 77);
    });
  });
}
