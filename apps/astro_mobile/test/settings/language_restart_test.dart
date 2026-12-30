// ZOD-L10-003 / ZOD-SET-002 Task 5: the language chosen in one run is the
// language of the next (one store stands in for the device's storage across two
// real startups), `system` follows the device at each launch (O2), and a switch
// made while the wheel is held mid-drag neither throws nor leaves the old
// language on screen.
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/localization/language_choice.dart';
import 'package:astro_mobile/src/localization/language_choice_provider.dart';
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/restore/last_state_codec.dart';
import 'package:feature_wheel/feature_wheel.dart' show WheelDragSurface;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../di/support/fake_ephemeris_dependencies.dart';
import '../localization/support/memory_settings_store.dart';

/// Starts the app the way `main()` does, on [route], over [store], the device
/// speaking [device].
Future<ProviderContainer> _start(
  WidgetTester tester,
  MemorySettingsStore store, {
  required List<Locale> device,
  AppRoute route = AppRoute.settings,
}) async {
  store.values[lastScreenKey.name] = route.name;
  final overrides = await tester.runAsync(
    () => bootstrapOverrides(
      store: store,
      deviceLocales: device,
      ephemeris: FakeEphemerisDependencies().dependencies,
    ),
  );
  await tester.pumpWidget(
    ProviderScope(overrides: overrides!, child: const ZodiannApp()),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(ZodiannApp)),
    listen: false,
  );
}

void _bigView(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1200, 900);
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('Hebrew chosen in one run is the language of the next', (
    tester,
  ) async {
    _bigView(tester);
    final store = MemorySettingsStore();
    final c = await _start(tester, store, device: const [Locale('en')]);
    expect(find.text('Language and region'), findsOneWidget);

    c.read(languageChoiceProvider.notifier).choose(LanguageChoice.hebrew);
    await tester.pumpAndSettle();
    expect(find.text('שפה ואזור'), findsOneWidget);
    await tester.pump();

    // The app is gone; only the store remains. The device still says English.
    await tester.pumpWidget(const SizedBox());
    final next = await _start(tester, store, device: const [Locale('en')]);
    expect(find.text('שפה ואזור'), findsOneWidget, reason: 'restored');
    expect(next.read(languageChoiceProvider), LanguageChoice.hebrew);
  });

  testWidgets('system follows the device at each launch', (tester) async {
    _bigView(tester);
    final store = MemorySettingsStore();
    final c = await _start(tester, store, device: const [Locale('en')]);
    c.read(languageChoiceProvider.notifier).choose(LanguageChoice.system);
    await tester.pumpAndSettle();
    expect(find.text('Language and region'), findsOneWidget);
    await tester.pump();

    await tester.pumpWidget(const SizedBox());
    final next = await _start(tester, store, device: const [Locale('he')]);
    expect(next.read(languageChoiceProvider), LanguageChoice.system);
    expect(find.text('שפה ואזור'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await _start(tester, store, device: const [Locale('en')]);
    expect(find.text('Language and region'), findsOneWidget);
    expect(store.values['language'], 'system');
  });

  testWidgets('a switch while the wheel is held mid-drag does not throw', (
    tester,
  ) async {
    _bigView(tester);
    final store = MemorySettingsStore({'language': 'en'});
    final c = await _start(
      tester,
      store,
      device: const [Locale('en')],
      route: AppRoute.wheel,
    );
    expect(find.text('Zodiac wheel'), findsWidgets);

    final surface = find.byType(WheelDragSurface);
    expect(surface, findsOneWidget);
    final gesture = await tester.startGesture(tester.getCenter(surface));
    await gesture.moveBy(const Offset(40, 10));
    await tester.pump();

    c.read(languageChoiceProvider.notifier).choose(LanguageChoice.hebrew);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);

    await gesture.moveBy(const Offset(20, 5));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('גלגל המזלות'), findsWidgets);
    expect(find.text('Zodiac wheel'), findsNothing);
  });
}
