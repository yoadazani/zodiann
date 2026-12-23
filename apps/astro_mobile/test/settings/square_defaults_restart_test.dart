// ZOD-SET-004: the Square defaults chosen on the Settings screen survive a
// restart and seed a fresh Square screen; a Square screen that already exists
// keeps its own values. One store stands in for the device's storage across
// real startups (`bootstrapOverrides`, then the app).
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../di/support/fake_ephemeris_dependencies.dart';
import '../localization/support/memory_settings_store.dart';

/// Starts the app the way `main()` does, on [route], over [store].
Future<ProviderContainer> _start(
  WidgetTester tester,
  MemorySettingsStore store,
  AppRoute route,
) async {
  final overrides = await tester.runAsync(
    () => bootstrapOverrides(
      store: store,
      deviceLocales: const [Locale('en')],
      ephemeris: FakeEphemerisDependencies().dependencies,
    ),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides!,
      // A nested scope: the startup already binds the router to the saved
      // screen (ZOD-DAT-007), and a scope cannot override a provider twice.
      child: ProviderScope(
        overrides: [
          appRouterProvider.overrideWith((ref) {
            final router = buildAppRouter(
              initialLocation: route.path,
              screenBuilder: appScreenFor,
            );
            ref.onDispose(router.dispose);
            return router;
          }),
        ],
        child: const ZodiannApp(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(ZodiannApp)),
    listen: false,
  );
}

Future<void> _go(
  WidgetTester tester,
  ProviderContainer container,
  AppRoute route,
) async {
  container.read(appRouterProvider).go(route.path);
  await tester.pumpAndSettle();
}

/// Chooses in the three rows of the Square defaults panel, by their text.
Future<void> _choose(
  WidgetTester tester, {
  required String mode,
  required String size,
  required int stepClicks,
}) async {
  await tester.tap(find.text(mode));
  await tester.pump();
  await tester.tap(find.text(size));
  await tester.pump();
  for (var i = 0; i < stepClicks; i++) {
    await tester.tap(find.bySemanticsLabel('Increase step by one hour'));
    await tester.pump();
  }
  // Let the chained writes finish.
  for (var i = 0; i < 5; i++) {
    await tester.pump();
  }
}

Finder _modeSegment(String label) => find.descendant(
  of: find.byType(ZodiannSegmentedControl<SquareMode>),
  matching: find.text(label),
);

void main() {
  late MemorySettingsStore store;
  late SemanticsHandle handle;

  setUp(() {
    store = MemorySettingsStore();
  });

  void sizeView(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 1000);
    addTearDown(tester.view.reset);
    handle = tester.ensureSemantics();
  }

  testWidgets('chosen defaults seed the Square screen after a restart', (
    tester,
  ) async {
    sizeView(tester);
    var container = await _start(tester, store, AppRoute.settings);
    await _choose(tester, mode: 'Date and time', size: '9×9', stepClicks: 2);
    expect(store.values['squareDefaultMode'], 'datetime');
    expect(store.values['squareDefaultSize'], 9);
    expect(store.values['squareDefaultStepHours'], 6);

    // The app is gone; only the store remains.
    await tester.pumpWidget(const SizedBox());
    container = await _start(tester, store, AppRoute.square);

    final state = container.read(squareStateProvider);
    expect(state.mode, SquareMode.datetime);
    expect(state.size, 9);
    expect(state.stepHours, 6);
    expect(
      tester.getSemantics(_modeSegment('Date and time')),
      isSemantics(isSelected: true),
    );
    final canvas = tester.widget<SquareCanvas>(find.byType(SquareCanvas));
    expect(canvas.mode, SquareMode.datetime);
    expect(canvas.side, 9);
    expect(canvas.stepHours, 6);
    handle.dispose();
  });

  testWidgets('a Square screen not yet opened takes a change at once', (
    tester,
  ) async {
    sizeView(tester);
    final container = await _start(tester, store, AppRoute.settings);
    await _choose(tester, mode: 'Numbers', size: '21×21', stepClicks: 0);
    await _go(tester, container, AppRoute.square);
    final state = container.read(squareStateProvider);
    expect(state.mode, SquareMode.numbers);
    expect(state.size, 21);
    handle.dispose();
  });

  testWidgets('a Square screen that exists keeps its values', (tester) async {
    sizeView(tester);
    final container = await _start(tester, store, AppRoute.square);
    final before = container.read(squareStateProvider);
    expect(before.mode, SquareMode.dates);
    expect(before.size, 17);
    expect(before.stepHours, 4);

    await _go(tester, container, AppRoute.settings);
    await _choose(tester, mode: 'Numbers', size: '9×9', stepClicks: 3);
    await _go(tester, container, AppRoute.square);

    expect(container.read(squareStateProvider), same(before));
    expect(
      tester.getSemantics(_modeSegment('Dates')),
      isSemantics(isSelected: true),
    );
    expect(store.values['squareDefaultStepHours'], 7);
    handle.dispose();
  });
}
