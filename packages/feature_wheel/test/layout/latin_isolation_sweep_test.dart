// ZOD-L10-006 (L-7, MASTER §13): every Latin run, date and time inside Hebrew
// text on the wheel screen is isolated and drawn in order. The other screens
// are swept in `apps/astro_mobile/test/localization/`.
import 'package:astro_core/astro_core.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/crossing_run_fakes.dart';
import '../support/latin_isolation_probe.dart';
import '../support/load_wheel_fonts.dart';
import '../support/screen_harness.dart';

void main() {
  setUpAll(() async {
    await loadWheelTextFonts();
    await loadWheelMediumFonts();
  });

  testWidgets('the probe flags an unisolated zone name (control)', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Align(
            alignment: Alignment.topLeft,
            child: Text('שעון המכשיר, Asia/Jerusalem (+02:00)'),
          ),
        ),
      ),
    );
    expect(scanLatinIsolation(tester).unisolated, isNotEmpty);
  });

  void sweep(
    String name, {
    required double width,
    WheelCrossingSearch? search,
  }) {
    testWidgets('L-7: the Hebrew wheel screen isolates every run ($name)', (
      tester,
    ) async {
      await pumpWheelScreen(
        tester,
        size: Size(width, 2400),
        locale: const Locale('he'),
        search: search,
        deltaTForecast: (_) => true,
      );
      await tester.pumpAndSettle();
      final report = scanLatinIsolation(tester);
      expect(report.unisolated, isEmpty);
      expect(report.scrambled, isEmpty);
      // A floor, not an exact count: it stops a sweep that read nothing.
      // The forecast banner holds a ΔT (plan: the static sentences).
      expect(report.runs, greaterThanOrEqualTo(1));
      expect(report.kinds, contains('word'));
    });
  }

  for (final width in [390.0, 834.0, 1440.0]) {
    sweep('$width wide', width: width);
  }
}
