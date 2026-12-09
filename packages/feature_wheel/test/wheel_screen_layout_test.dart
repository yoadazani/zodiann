// ZOD-WHL-025: the assembled wheel screen, per breakpoint.
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/screen_harness.dart';

Rect _rect(WidgetTester tester, Finder f) => tester.getRect(f);

Finder _wheelPanel() => panelAround(find.byType(WheelDragModeBar));
Finder _timePanel() => panelAround(find.byType(WheelTimeField));
Finder _positionsPanel() => panelAround(find.byType(WheelPositionsTable));
Finder _crossingsPanel() => find.byType(WheelCrossingsPanel);

void main() {
  group('phone (390)', () {
    testWidgets('the five regions stack in the kit order at full width', (
      tester,
    ) async {
      await pumpWheelScreen(tester, size: const Size(390, 844));
      final wheel = _rect(tester, _wheelPanel());
      final readout = _rect(tester, find.byType(WheelReadoutPanel));
      final time = _rect(tester, _timePanel());
      final positions = _rect(tester, _positionsPanel());
      final crossings = _rect(tester, _crossingsPanel());
      expect(wheel.top, lessThan(readout.top));
      expect(readout.top, greaterThan(wheel.top));
      expect(readout.bottom, lessThanOrEqualTo(wheel.bottom));
      expect(wheel.bottom, lessThanOrEqualTo(time.top));
      expect(time.bottom, lessThanOrEqualTo(positions.top));
      expect(positions.bottom, lessThanOrEqualTo(crossings.top));
      for (final r in [wheel, time, positions, crossings]) {
        expect(r.left, 16);
        expect(r.width, 390 - 32);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('the page starts under the top bar', (tester) async {
      await pumpWheelScreen(tester);
      // The top padding of the shell plus the phone's 12.
      expect(_rect(tester, _wheelPanel()).top, shellTopPadding + 12);
    });

    testWidgets('the drawing fills the panel and the bar adds one border', (
      tester,
    ) async {
      await pumpWheelScreen(tester);
      final panel = _rect(tester, _wheelPanel());
      final canvas = _rect(tester, find.byType(WheelCanvas));
      expect(canvas.width, panel.width - 2);
      final bar = _rect(tester, find.byType(WheelDragModeBar));
      expect(bar.top - panel.top, 1);
    });

    testWidgets('a chip and the table rows appear on the assembled screen', (
      tester,
    ) async {
      await pumpWheelScreen(tester);
      expect(
        find.descendant(
          of: find.byType(WheelReadoutPanel),
          matching: find.text('Sun'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(WheelPositionsTable),
          matching: find.text('Moon'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('no sideways scroll and no overflow at 390 and 320', (
      tester,
    ) async {
      for (final width in [390.0, 320.0]) {
        await pumpWheelScreen(tester, size: Size(width, 800));
        expect(horizontalScrollables(), findsNothing, reason: '$width');
        expect(tester.takeException(), isNull, reason: '$width');
      }
    });

    testWidgets('a pointer move rebuilds the drawing but not the screen', (
      tester,
    ) async {
      await pumpWheelScreen(tester);
      var screens = 0;
      var drawings = 0;
      final previous = debugOnRebuildDirtyWidget;
      debugOnRebuildDirtyWidget = (element, _) {
        if (element.widget is WheelScreen) screens++;
        if (element.widget is WheelDrawing) drawings++;
      };
      addTearDown(() => debugOnRebuildDirtyWidget = previous);
      screenContainer(tester).read(wheelStateProvider.notifier).turnBy(1);
      await tester.pump();
      expect(drawings, greaterThan(0));
      expect(screens, 0);
    });

    testWidgets('a resize and back keeps a typed date', (tester) async {
      await pumpWheelScreen(tester);
      final field = find.descendant(
        of: find.byType(WheelTimeField),
        matching: find.byType(EditableText),
      );
      await tester.enterText(field, '09/11/2026 1');
      await tester.pump();
      tester.view.physicalSize = const Size(699, 844);
      await tester.pump();
      tester.view.physicalSize = const Size(390, 844);
      await tester.pump();
      expect(
        tester.widget<EditableText>(field).controller.text,
        '09/11/2026 1',
      );
    });
  });
}
