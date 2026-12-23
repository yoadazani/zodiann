// ZOD-SET-001: the app's router shows the real Settings screen at /settings.
import 'package:astro_mobile/src/about/about_screen.dart';
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/navigation/active_route.dart';
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/navigation/screen_stub.dart';
import 'package:astro_mobile/src/saved/saved_squares_screen.dart';
import 'package:astro_mobile/src/settings/settings_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Size;
import 'package:shared_ui/shared_ui.dart' show ZodiannTopBar;

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  required String initialLocation,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appRouterProvider.overrideWith((ref) {
          final router = buildAppRouter(
            initialLocation: initialLocation,
            screenBuilder: appScreenFor,
          );
          ref.onDispose(router.dispose);
          return router;
        }),
      ],
      child: const ZodiannApp(),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(ZodiannApp)),
    listen: false,
  );
}

void main() {
  testWidgets('/settings shows the Settings screen, not the stub', (
    tester,
  ) async {
    final container = await _pump(tester, initialLocation: '/settings');
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.byType(ScreenStub), findsNothing);
    for (final title in const [
      'Language and region',
      'Appearance',
      'Square defaults',
      'Your data',
      'Wheel and computation',
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    expect(container.read(activeRouteProvider), AppRoute.settings);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the top bar names the screen, and the page starts below it', (
    tester,
  ) async {
    await _pump(tester, initialLocation: '/settings');
    expect(
      find.descendant(
        of: find.byType(ZodiannTopBar),
        matching: find.text('Settings'),
      ),
      findsOneWidget,
    );
    final bar = tester.getBottomLeft(find.byType(ZodiannTopBar)).dy;
    final panel = tester.getTopLeft(find.text('Language and region')).dy;
    expect(panel, greaterThan(bar));
  });

  testWidgets('Saved and About show their screens', (tester) async {
    final container = await _pump(tester, initialLocation: '/settings');
    container.read(appRouterProvider).go('/saved');
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsNothing);
    expect(find.byType(SavedSquaresScreen), findsOneWidget);
    container.read(appRouterProvider).go('/about');
    await tester.pumpAndSettle();
    expect(find.byType(AboutScreen), findsOneWidget);
    expect(find.byType(ScreenStub), findsNothing);
  });
}
