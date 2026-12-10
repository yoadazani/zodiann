// ZOD-WHL-025: the assembled screen's panels against the design kit's layout,
// measured by headless Chrome (test/fixtures/wheel_screen, regenerate with
// tool/wheel/render_wheel_screen_references.dart; the README there records
// the differences).
//
// Compared, in CSS pixels from the wheel panel's top-start corner: each
// panel's x, y and width, the wheel, Time and Positions panels' heights, the
// drawing's x, y and width, and on the tablet the readout column. The kit's own
// page overflows at 701 and 390 (its readout and legend have a minimum width),
// so those two widths are not compared; 699 stands for the phone layout. The
// cases stay off the kit's breakpoints, 1100 and 700: the app follows MASTER
// §6, which puts 1100 in the desktop layout and 700 in the tablet layout.
import 'dart:convert';
import 'dart:io';

import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/load_wheel_fonts.dart';
import 'support/repo_root.dart';
import 'support/screen_harness.dart';

/// The tolerance in pixels for x and width (as the positions table's fidelity
/// test).
const _tolerance = 4.0;

/// The tolerance for y and height, which add up the small differences above
/// them (the wheel panel's head is 4 px taller than the kit's, ZOD-WHL-010).
const _verticalTolerance = 5.0;

typedef _Box = Map<String, Object?>;

double _n(_Box box, String key) => (box[key]! as num).toDouble();

void main() {
  final file = File(
    '${repoRoot().path}/packages/feature_wheel/test/fixtures/wheel_screen/'
    'wheel_screen.json',
  );
  final kit = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;

  // The kit was measured with its real fonts; the app side needs them too, or the
  // test font (about 1 em a glyph) wraps lines the real face does not.
  setUpAll(() async {
    await loadWheelTextFonts();
    await loadWheelMediumFonts();
  });

  for (final name in ['w1440', 'w1180', 'w1101', 'w1000', 'w834', 'w699']) {
    testWidgets('layout at $name matches the kit', (tester) async {
      final width = double.parse(name.substring(1));
      final expected = kit[name]! as Map<String, Object?>;
      await pumpWheelScreen(tester, size: Size(width, 1400));

      final wheelRect = tester.getRect(
        panelAround(find.byType(WheelDragModeBar)),
      );
      Rect rel(Finder f) => tester.getRect(f).shift(-wheelRect.topLeft);

      void check(
        String what,
        Rect actual,
        Object? kitBox, {
        bool height = false,
        bool top = true,
      }) {
        final box = kitBox! as _Box;
        expect(
          actual.left,
          closeTo(_n(box, 'x'), _tolerance),
          reason: '$what x',
        );
        if (top) {
          expect(
            actual.top,
            closeTo(_n(box, 'y'), _verticalTolerance),
            reason: '$what y',
          );
        }
        expect(
          actual.width,
          closeTo(_n(box, 'w'), _tolerance),
          reason: '$what width',
        );
        if (height) {
          expect(
            actual.height,
            closeTo(_n(box, 'h'), _verticalTolerance),
            reason: '$what height',
          );
        }
      }

      check(
        'wheel panel',
        rel(panelAround(find.byType(WheelDragModeBar))),
        expected['wheel'],
      );
      check('drawing', rel(find.byType(WheelCanvas)), expected['drawing']);
      check(
        'time panel',
        rel(panelAround(find.byType(WheelTimeField))),
        expected['time'],
        height: true,
      );
      check(
        'positions panel',
        rel(panelAround(find.byType(WheelPositionsTable))),
        expected['positions'],
        height: true,
      );
      check(
        'crossings panel',
        rel(find.byType(WheelCrossingsPanel)),
        expected['crossings'],
      );
      final column = find.byKey(const ValueKey('wheel-readout-column'));
      if (column.evaluate().isNotEmpty) {
        final readout = expected['readout']! as _Box;
        final actual = rel(column);
        expect(actual.width, closeTo(_n(readout, 'w'), _tolerance));
        expect(actual.left, closeTo(_n(readout, 'x'), _tolerance));
      }
    });
  }
}
