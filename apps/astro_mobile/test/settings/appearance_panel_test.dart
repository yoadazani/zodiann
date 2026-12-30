// ZOD-SET-003: the Appearance panel: the System / Dark / Light theme control
// and the read-only reduced-motion row (NFR-X6).
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/settings/appearance_panel.dart';
import 'package:astro_mobile/src/storage/settings_store_provider.dart';
import 'package:astro_mobile/src/theme/theme_mode_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../localization/support/memory_settings_store.dart';
import '../support/page_harness.dart';

Finder _control() => find.byType(ZodiannSegmentedControl<ThemeMode>);

Future<void> _flush(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump();
  }
}

/// The real app on `/settings` with [store] bound, the device in [device].
Future<ProviderContainer> _pumpApp(
  WidgetTester tester,
  MemorySettingsStore store, {
  Brightness device = Brightness.dark,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1200, 900);
  tester.platformDispatcher.platformBrightnessTestValue = device;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        settingsStoreProvider.overrideWithValue(store),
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
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(ZodiannApp)),
    listen: false,
  );
}

Brightness _brightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(AppearancePanel))).brightness;

void main() {
  group('content', () {
    testWidgets('English: Theme with its three options, and Reduced motion', (
      tester,
    ) async {
      await pumpAt(tester, const AppearancePanel(), width: 1100);
      expect(find.text('Appearance'), findsOneWidget);
      expect(find.text('Theme'), findsOneWidget);
      for (final option in ['System', 'Dark', 'Light']) {
        expect(find.text(option), findsOneWidget);
      }
      expect(find.text('Reduced motion'), findsOneWidget);
      expect(
        find.text('Playback and automatic rotation jump without animation'),
        findsOneWidget,
      );
      expect(find.text('Follows the system setting'), findsOneWidget);
    });

    testWidgets('Hebrew: the design strings, and the panel mirrors', (
      tester,
    ) async {
      await pumpAt(
        tester,
        const AppearancePanel(),
        width: 1100,
        locale: const Locale('he'),
      );
      for (final s in [
        'מראה',
        'ערכת נושא',
        'מערכת',
        'כהה',
        'בהירה',
        'תנועה מופחתת',
        'ניגון וסיבוב אוטומטי קופצים ללא אנימציה',
        'לפי הגדרת המערכת',
      ]) {
        expect(find.text(s), findsOneWidget, reason: s);
      }
      // Start side is the right in Hebrew: the label is right of the control.
      expect(
        tester.getTopLeft(find.text('ערכת נושא')).dx,
        greaterThan(tester.getTopLeft(_control()).dx),
      );
    });

    testWidgets('English: the label is left of the control', (tester) async {
      await pumpAt(tester, const AppearancePanel(), width: 1100);
      expect(
        tester.getTopLeft(find.text('Theme')).dx,
        lessThan(tester.getTopLeft(_control()).dx),
      );
    });

    testWidgets('the control is named Theme and shows the current mode', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpAt(
        tester,
        const AppearancePanel(),
        width: 1100,
        overrides: [initialThemeModeProvider.overrideWithValue(ThemeMode.dark)],
      );
      expect(find.bySemanticsLabel('Theme'), findsWidgets);
      expect(
        tester.getSemantics(find.text('Dark')),
        isSemantics(isSelected: true),
      );
      for (final other in ['System', 'Light']) {
        expect(
          tester.getSemantics(find.text(other)),
          isNot(isSemantics(isSelected: true)),
        );
      }
      handle.dispose();
    });

    testWidgets('the reduced-motion value is read-only', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpAt(tester, const AppearancePanel(), width: 1100);
      final value = find.text('Follows the system setting');
      expect(
        tester.getSemantics(value),
        isNot(isSemantics(hasTapAction: true)),
      );
      expect(tester.getSemantics(value), isNot(isSemantics(isFocusable: true)));
      handle.dispose();
    });
  });

  group('switching', () {
    testWidgets('choosing Light re-themes the app at once and saves it', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final store = MemorySettingsStore();
      final container = await _pumpApp(tester, store);
      expect(_brightness(tester), Brightness.dark);

      await tester.tap(find.text('Light'));
      await tester.pump();
      expect(container.read(themeModeProvider), ThemeMode.light);
      await tester.pumpAndSettle();
      expect(_brightness(tester), Brightness.light);
      expect(
        tester.getSemantics(find.text('Light')),
        isSemantics(isSelected: true),
      );
      await _flush(tester);
      expect(store.values['theme'], 'light');

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(_brightness(tester), Brightness.dark);
      await _flush(tester);
      expect(store.values['theme'], 'dark');
      handle.dispose();
    });

    testWidgets('choosing System follows the device again', (tester) async {
      final store = MemorySettingsStore();
      final container = await _pumpApp(tester, store);
      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      expect(_brightness(tester), Brightness.light);

      await tester.tap(
        find.descendant(
          of: find.byType(AppearancePanel),
          matching: find.text('System'),
        ),
      );
      await tester.pumpAndSettle();
      expect(container.read(themeModeProvider), ThemeMode.system);
      expect(_brightness(tester), Brightness.dark);
      await _flush(tester);
      expect(store.values['theme'], 'system');
    });

    testWidgets('tapping the selected option writes nothing', (tester) async {
      final store = MemorySettingsStore();
      await _pumpApp(tester, store);
      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      await _flush(tester);
      final writes = store.writes;
      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      await _flush(tester);
      expect(store.writes, writes);
    });
  });

  group('layout', () {
    for (final locale in const [Locale('en'), Locale('he')]) {
      for (final width in [1100.0, 834.0, 390.0, 320.0]) {
        for (final scale in [1.0, 2.0]) {
          testWidgets(
            '${locale.languageCode} at $width px, text scale $scale: no '
            'overflow, 44 px targets',
            (tester) async {
              final handle = tester.ensureSemantics();
              await pumpAt(
                tester,
                const AppearancePanel(),
                width: width,
                height: 1400,
                locale: locale,
                textScale: scale,
              );
              expect(tester.takeException(), isNull);
              final names = locale.languageCode == 'he'
                  ? ['מערכת', 'כהה', 'בהירה']
                  : ['System', 'Dark', 'Light'];
              for (final name in names) {
                final size = tester.getSemantics(find.text(name)).rect.size;
                expect(size.height, greaterThanOrEqualTo(minTarget));
                expect(size.width, greaterThanOrEqualTo(minTarget));
              }
              final label = find.text(
                locale.languageCode == 'he' ? 'ערכת נושא' : 'Theme',
              );
              if (width < 700) {
                // A phone: the control sits below its label, at full width.
                expect(
                  tester.getTopLeft(_control()).dy,
                  greaterThanOrEqualTo(tester.getBottomLeft(label).dy),
                );
              }
              handle.dispose();
            },
          );
        }
      }
    }
  });
}
