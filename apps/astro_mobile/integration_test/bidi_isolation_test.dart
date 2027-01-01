// ZOD-L10-006 (L-7): the Hebrew screens on a phone, with the real font: every
// Latin run, date and time inside Hebrew text is isolated and drawn in order
// (the glyph-position probe of the host sweeps, run on the device), and each
// screen is held for a few seconds so it can be captured and compared with the
// `_he_` design screenshots.
//
// From apps/astro_mobile, with the pinned Flutter, under the no-data-loss rules
// (the side-by-side application id only; check with `aapt dump badging` that the
// package is com.zodiann.app.devicetest before installing):
//   flutter build apk --debug -PzodiannDeviceTest=true \
//     -t integration_test/bidi_isolation_test.dart
//   adb -s <device id> install -r build/app/outputs/flutter-apk/app-debug.apk
// then start the app and read the result from `adb logcat -d -s flutter`.
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_ui/shared_ui.dart';

import '../test/localization/support/memory_settings_store.dart';
import '../test/support/latin_isolation_probe.dart';

void _mark(String line) {
  // ignore: avoid_print
  print('L10006 $line');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the Hebrew screens isolate every run on the phone', (
    tester,
  ) async {
    final overrides = await bootstrapOverrides(
      // An in-memory store: nothing of the installed test app is touched.
      store: MemorySettingsStore(),
      deviceLocales: const [Locale('he')],
      ephemeris: productionEphemerisDependencies(),
    );
    await tester.pumpWidget(
      ProviderScope(overrides: overrides, child: const ZodiannApp()),
    );
    await tester.pump(const Duration(seconds: 1));

    for (final route in [
      AppRoute.wheel,
      AppRoute.square,
      AppRoute.settings,
      AppRoute.about,
    ]) {
      GoRouter.of(tester.element(find.byType(ZodiannTopBar))).go(route.path);
      // Long enough for the page transition to end, so the frame on the
      // screen is the final one.
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      final r = scanLatinIsolation(tester);
      _mark(
        '${route.name} runs ${r.runs} kinds ${r.kinds.toList()..sort()} '
        'unisolated ${r.unisolated.length} scrambled ${r.scrambled.length}',
      );
      for (final u in r.unisolated) {
        _mark('${route.name} UNISOLATED $u');
      }
      for (final s in r.scrambled) {
        _mark('${route.name} SCRAMBLED $s');
      }
      expect(r.unisolated, isEmpty, reason: route.name);
      expect(r.scrambled, isEmpty, reason: route.name);
      // Held so the screen can be captured.
      _mark('${route.name} HOLD');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 14)),
      );
      if (route == AppRoute.about) {
        // The sources table, then the licences note, each scrolled into view.
        final l = ZodiannLocalizations.of(
          tester.element(find.byType(ZodiannTopBar)),
        );
        for (final (name, text) in [
          ('about-sources', l.aboutSourcesTitle),
          ('about-licenses', l.aboutLicensesTitle),
        ]) {
          await tester.ensureVisible(find.text(text));
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 500));
          }
          _mark('$name HOLD');
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(seconds: 14)),
          );
        }
      }
    }
    expect(tester.takeException(), isNull);
    _mark('done');
  });
}
