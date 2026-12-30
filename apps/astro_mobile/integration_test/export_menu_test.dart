// The Square screen's Export menu on the phone, with the real font: the three
// items (Excel, PNG, PDF) in order, each inside the screen, and no layout exception, in English and in
// Hebrew. The widget-test font cannot measure text, so this is the check of
// the longest labels against a real phone width.
//
// From apps/astro_mobile, with the pinned Flutter, under the no-data-loss rules
// (the side-by-side application id only; check with `aapt dump badging` that the
// package is com.zodiann.app.devicetest before installing):
//   flutter build apk --debug -PzodiannDeviceTest=true \
//     -t integration_test/export_menu_test.dart
//   adb -s <device id> install -r build/app/outputs/flutter-apk/app-debug.apk
// then start the app and read the result from `adb logcat -d -s flutter`.
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../test/localization/support/memory_settings_store.dart';

void _mark(String line) {
  // ignore: avoid_print
  print('XLS014MENU $line');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  for (final code in ['en', 'he']) {
    testWidgets('the Export menu fits the phone in $code', (tester) async {
      final overrides = await bootstrapOverrides(
        // An in-memory store: the language saved in the installed test app
        // would otherwise beat deviceLocales, and nothing of it is touched.
        store: MemorySettingsStore(),
        deviceLocales: [Locale(code)],
        ephemeris: productionEphemerisDependencies(),
      );
      await tester.pumpWidget(
        ProviderScope(overrides: overrides, child: const ZodiannApp()),
      );
      await tester.pump(const Duration(seconds: 1));
      GoRouter.of(tester.element(find.byType(ZodiannTopBar)))
          .go(AppRoute.square.path);
      await tester.pump(const Duration(seconds: 1));

      final l = ZodiannLocalizations.of(
        tester.element(find.byType(ZodiannTopBar)),
      );
      final control = find.byWidgetPredicate(
        (w) =>
            (w is ZodiannButton && w.label == l.actionExportXlsx) ||
            (w is ZodiannIconButton && w.semanticLabel == l.actionExportXlsx),
      );
      await tester.tap(control);
      await tester.pump(const Duration(milliseconds: 600));

      final view = tester.view;
      final screenWidth = view.physicalSize.width / view.devicePixelRatio;
      _mark('$code screen width ${screenWidth.toStringAsFixed(0)} dp');
      final items = tester
          .widgetList<MenuItemButton>(find.byType(MenuItemButton))
          .toList();
      final labels = [for (final w in items) (w.child! as Text).data!];
      expect(labels, [
        l.actionExportMenuXlsx,
        l.actionExportMenuImagePng,
        l.actionExportMenuPdf,
      ]);
      for (final w in items) {
        final r = tester.getRect(find.byWidget(w));
        final text = (w.child! as Text).data!;
        _mark(
          '$code item "$text" left ${r.left.toStringAsFixed(0)} '
          'right ${r.right.toStringAsFixed(0)} height ${r.height.toStringAsFixed(0)}',
        );
        expect(r.left, greaterThanOrEqualTo(0), reason: text);
        expect(r.right, lessThanOrEqualTo(screenWidth), reason: text);
      }
      expect(tester.takeException(), isNull);
      _mark('$code done');
    });
  }
}
