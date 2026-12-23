// ZOD-SET-003: the theme chosen on the Settings screen survives a restart. One
// store stands in for the device's storage across two real startups
// (`bootstrapOverrides`, then the app).
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/settings/appearance_panel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../di/support/fake_ephemeris_dependencies.dart';
import '../localization/support/memory_settings_store.dart';

/// Starts the app the way `main()` does, on the Settings screen, over [store].
Future<void> _start(WidgetTester tester, MemorySettingsStore store) async {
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
              initialLocation: AppRoute.settings.path,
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
}

Brightness _brightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(AppearancePanel))).brightness;

void main() {
  testWidgets('Dark chosen in one run is the theme of the next', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final store = MemorySettingsStore();
    final handle = tester.ensureSemantics();

    await _start(tester, store);
    expect(_brightness(tester), Brightness.light, reason: 'follows the device');
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(_brightness(tester), Brightness.dark);
    await tester.pump();

    // The app is gone; only the store remains.
    await tester.pumpWidget(const SizedBox());
    await _start(tester, store);
    expect(_brightness(tester), Brightness.dark, reason: 'restored');
    expect(
      tester.getSemantics(find.text('Dark')),
      isSemantics(isSelected: true),
    );
    handle.dispose();
  });
}
