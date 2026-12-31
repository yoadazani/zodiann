// ZOD-L10-004 (L-5): the wheel screen's Hebrew layout mirrors the English one;
// the drawing itself does not (ZOD-WHL-001).
import 'package:feature_wheel/feature_wheel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/load_wheel_fonts.dart';
import 'support/mirror_probe.dart';
import 'support/screen_harness.dart';

void main() {
  setUpAll(() async {
    await loadWheelTextFonts();
    await loadWheelMediumFonts();
  });

  for (final width in [390.0, 834.0, 1440.0]) {
    testWidgets('the wheel screen at $width mirrors', (tester) async {
      await expectMirrored(
        tester,
        width: width,
        pump: (locale) =>
            pumpWheelScreen(tester, size: Size(width, 2400), locale: locale),
        probes: {
          'wheel panel': Probe(
            panelAround(find.byType(WheelDragModeBar)),
            Mirror.exact,
          ),
          'readout panel': Probe(find.byType(WheelReadoutPanel), Mirror.exact),
          'time panel': Probe(
            panelAround(find.byType(WheelTimeField)),
            Mirror.exact,
          ),
          'positions panel': Probe(
            panelAround(find.byType(WheelPositionsTable)),
            Mirror.exact,
          ),
          // The drawing sits in its panel, so it moves with it; what must not
          // change is its own direction (below).
          'wheel drawing': Probe(find.byType(WheelCanvas), Mirror.exact),
        },
      );
      expect(
        Directionality.of(
          tester.element(
            find
                .descendant(
                  of: find.byType(WheelCanvas),
                  matching: find.byType(CustomPaint),
                )
                .first,
          ),
        ),
        TextDirection.ltr,
        reason: 'the drawing is left to right in both languages',
      );
    });
  }
}
