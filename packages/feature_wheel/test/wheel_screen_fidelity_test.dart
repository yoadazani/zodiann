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

import 'support/repo_root.dart';
import 'support/screen_harness.dart';

/// The tolerance in pixels for x and width (as the positions table's fidelity
/// test).
const _tolerance = 4.0;

/// The tolerance for y and height, which add up the small differences above
/// them (the wheel panel's head is 4 px taller than the kit's, ZOD-WHL-010).
const _verticalTolerance = 5.0;

/// The widths where the readout is narrower than its position line: the kit's
/// line overflows its column there and keeps the kit's height, while ours wraps
/// the sign name onto a second line, so the wheel panel is taller and what sits
/// below it moves down (about 36 px at 1180, 59 px at 1101). Their wheel panel
/// heights and the crossings panel's y are not compared.
const _wrapped = {'w1180', 'w1101'};

/// At 1101 the drag-mode hint does not fit beside the control in the 563 px
/// wheel panel and wraps below it (ZOD-WHL-010, as on a phone), so the head is
/// 7 px taller than the kit's one line and the drawing's y is not compared.
const _headWraps = {'w1101'};

typedef _Box = Map<String, Object?>;

double _n(_Box box, String key) => (box[key]! as num).toDouble();

void main() {
  final file = File(
    '${repoRoot().path}/packages/feature_wheel/test/fixtures/wheel_screen/'
    'wheel_screen.json',
  );
  final kit = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;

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
        height: !_wrapped.contains(name),
      );
      check(
        'drawing',
        rel(find.byType(WheelCanvas)),
        expected['drawing'],
        top: !_headWraps.contains(name),
      );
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
        top: !_wrapped.contains(name),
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
