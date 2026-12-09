// ZOD-WHL-025: the assembled wheel screen, per breakpoint.
import 'package:feature_wheel/feature_wheel.dart';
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
  group('tablet (700 to 1099)', () {
    for (final width in [700.0, 834.0, 1099.0]) {
      testWidgets('arranges the panels at $width', (tester) async {
        await pumpWheelScreen(tester, size: Size(width, 900));
        final content = width - 48;
        final wheel = _rect(tester, _wheelPanel());
        final readoutColumn = _rect(
          tester,
          find.byKey(const ValueKey('wheel-readout-column')),
        );
        final time = _rect(tester, _timePanel());
        final positions = _rect(tester, _positionsPanel());
        final crossings = _rect(tester, _crossingsPanel());

        // The wheel panel is full width with a 250 column at its end side.
        expect(wheel.left, 24);
        expect(wheel.width, content);
        expect(readoutColumn.width, 250);
        expect(readoutColumn.right, wheel.right - 1);
        final canvas = _rect(tester, find.byType(WheelCanvas));
        expect(canvas.right, lessThanOrEqualTo(readoutColumn.left));
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('wheel-readout-column')),
            matching: find.byType(WheelReadoutPanel),
          ),
          findsOneWidget,
        );

        // Time is full width, the step control beside the field, the
        // transport row below both.
        expect(time.left, 24);
        expect(time.width, content);
        final field = _rect(tester, find.byType(WheelTimeField));
        final step = _rect(tester, find.byType(WheelStepControl));
        final transport = _rect(tester, find.byType(WheelTransportRow));
        expect(step.left, greaterThan(field.right));
        expect(step.top, lessThan(field.bottom));
        expect(transport.top, greaterThanOrEqualTo(field.bottom));
        expect(transport.top, greaterThanOrEqualTo(step.bottom));

        // Positions and crossings sit side by side, equal widths.
        expect(positions.top, crossings.top);
        expect(positions.width, closeTo(crossings.width, 0.01));
        expect(positions.left, 24);
        expect(crossings.right, closeTo(width - 24, 0.01));
        expect(positions.right + 20, closeTo(crossings.left, 0.01));

        expect(wheel.bottom, lessThanOrEqualTo(time.top));
        expect(time.bottom, lessThanOrEqualTo(positions.top));
        expect(horizontalScrollables(), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    for (final width in [1099.0, 1050.0]) {
      testWidgets('caps the drawing at 680, centred in its stage at $width', (
        tester,
      ) async {
        await pumpWheelScreen(tester, size: Size(width, 900));
        final canvas = _rect(tester, find.byType(WheelCanvas));
        final wheel = _rect(tester, _wheelPanel());
        final column = _rect(
          tester,
          find.byKey(const ValueKey('wheel-readout-column')),
        );
        expect(canvas.width, 680);
        final stageLeft = wheel.left + 1;
        expect(canvas.center.dx, closeTo((stageLeft + column.left) / 2, 0.5));
      });
    }

    testWidgets('a resize across the tablet layout keeps a typed date', (
      tester,
    ) async {
      await pumpWheelScreen(tester);
      final field = find.descendant(
        of: find.byType(WheelTimeField),
        matching: find.byType(EditableText),
      );
      await tester.enterText(field, '09/11/2026 1');
      await tester.pump();
      tester.view.physicalSize = const Size(834, 844);
      await tester.pump();
      expect(
        tester.widget<EditableText>(field).controller.text,
        '09/11/2026 1',
      );
      tester.view.physicalSize = const Size(390, 844);
      await tester.pump();
      expect(
        tester.widget<EditableText>(field).controller.text,
        '09/11/2026 1',
      );
    });
  });
}
