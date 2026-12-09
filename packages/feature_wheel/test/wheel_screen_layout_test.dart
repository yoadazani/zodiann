// ZOD-WHL-025: the assembled wheel screen, per breakpoint.
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/screen_harness.dart';
import 'support/load_wheel_fonts.dart';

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
  group('desktop (1100 and up)', () {
    for (final width in [1100.0, 1101.0, 1180.0, 1440.0, 1920.0]) {
      testWidgets('arranges the panels at $width', (tester) async {
        await pumpWheelScreen(tester, size: Size(width, 1000));
        // The content box is at most 1440 wide with the gutters inside it.
        final box = width < 1440 ? width : 1440.0;
        final left = (width - box) / 2 + 24;
        final content = box - 48;
        final wheel = _rect(tester, _wheelPanel());
        final end = _rect(
          tester,
          find.byKey(const ValueKey('wheel-end-column')),
        );
        final time = _rect(tester, _timePanel());
        final positions = _rect(tester, _positionsPanel());
        final crossings = _rect(tester, _crossingsPanel());

        expect(end.width, 470);
        expect(wheel.left, closeTo(left, 0.01));
        expect(wheel.width, closeTo(content - 20 - 470, 0.01));
        expect(end.left, closeTo(wheel.right + 20, 0.01));
        expect(end.right, closeTo(left + content, 0.01));
        // Time above Positions in the end column, one gap apart.
        expect(time.left, end.left);
        expect(positions.left, end.left);
        expect(time.width, 470);
        expect(positions.width, 470);
        expect(positions.top, closeTo(time.bottom + 20, 0.01));
        expect(time.top, wheel.top);
        // Degree crossings take the full width below both columns.
        expect(crossings.left, closeTo(left, 0.01));
        expect(crossings.width, closeTo(content, 0.01));
        final lowest = wheel.bottom > positions.bottom
            ? wheel.bottom
            : positions.bottom;
        expect(crossings.top, closeTo(lowest + 20, 0.01));

        // The legend sits beside the readout.
        final readout = _rect(tester, find.byType(UnderPointerReadout));
        final legend = _rect(tester, find.byType(AspectLegend));
        expect(legend.left, greaterThanOrEqualTo(readout.right));

        expect(horizontalScrollables(), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    for (final width in [1440.0, 1920.0]) {
      testWidgets('caps the drawing at 680, centred, at $width', (
        tester,
      ) async {
        await pumpWheelScreen(tester, size: Size(width, 1000));
        final canvas = _rect(tester, find.byType(WheelCanvas));
        final wheel = _rect(tester, _wheelPanel());
        expect(canvas.width, 680);
        expect(canvas.center.dx, closeTo(wheel.center.dx, 0.5));
      });
    }

    testWidgets('the drawing is compact at 1100 and desktop above', (
      tester,
    ) async {
      await pumpWheelScreen(tester, size: const Size(1100, 1000));
      expect(
        tester.widget<WheelCanvas>(find.byType(WheelCanvas)).proportions,
        WheelProportions.compact,
      );
      final wheel = _rect(tester, _wheelPanel());
      expect(
        _rect(tester, find.byType(WheelCanvas)).width,
        lessThan(wheel.width),
      );
      tester.view.physicalSize = const Size(1101, 1000);
      await tester.pump();
      expect(
        tester.widget<WheelCanvas>(find.byType(WheelCanvas)).proportions,
        WheelProportions.desktop,
      );
    });

    testWidgets('a resize across the desktop layout keeps a typed date', (
      tester,
    ) async {
      await pumpWheelScreen(tester, size: const Size(834, 900));
      final field = find.descendant(
        of: find.byType(WheelTimeField),
        matching: find.byType(EditableText),
      );
      await tester.enterText(field, '09/11/2026 1');
      await tester.pump();
      tester.view.physicalSize = const Size(1440, 900);
      await tester.pump();
      expect(
        tester.widget<EditableText>(field).controller.text,
        '09/11/2026 1',
      );
      tester.view.physicalSize = const Size(834, 900);
      await tester.pump();
      expect(
        tester.widget<EditableText>(field).controller.text,
        '09/11/2026 1',
      );
    });
  });
  group('system insets', () {
    testWidgets('the last panel clears a bottom inset', (tester) async {
      await pumpWheelScreen(
        tester,
        size: const Size(390, 844),
        insets: const EdgeInsets.only(bottom: 48),
      );
      final page = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      page.jumpTo(page.maxScrollExtent);
      await tester.pump();
      expect(
        _rect(tester, _crossingsPanel()).bottom,
        lessThanOrEqualTo(844 - 48),
      );
    });

    testWidgets('the panels clear a side cut-out', (tester) async {
      await pumpWheelScreen(
        tester,
        size: const Size(844, 390),
        insets: const EdgeInsets.only(left: 40, right: 30),
      );
      final wheel = _rect(tester, _wheelPanel());
      final crossings = _rect(tester, _crossingsPanel());
      expect(wheel.left, 24 + 40);
      expect(crossings.right, 844 - 24 - 30);
    });
  });
  // Found on the phone turned sideways: about 840 dp of page width (the cut-out
  // takes the rest) leaves the Positions panel about 380 dp wide, and the
  // four-column table cut its positions to "12°…". A number is never cut.
  group('the Positions table at tablet panel widths', () {
    setUpAll(() async {
      await loadWheelTextFonts();
      await loadWheelMediumFonts();
    });

    for (final (width, inset, scale) in [
      (700.0, 0.0, 1.0),
      (834.0, 0.0, 1.0),
      (914.0, 33.0, 1.0),
      (914.0, 33.0, 1.1),
    ]) {
      testWidgets('shows every position whole at $width with a $inset inset', (
        tester,
      ) async {
        await pumpWheelScreen(
          tester,
          size: Size(width, 900),
          textScale: scale,
          insets: EdgeInsets.symmetric(horizontal: inset),
        );
        final positions = find.descendant(
          of: find.byType(WheelPositionsTable),
          matching: find.byWidgetPredicate(
            (w) => w is Text && RegExp(r'^\d+°\d{2}′').hasMatch(w.data ?? ''),
          ),
          skipOffstage: false,
        );
        expect(positions, findsAtLeastNWidgets(10));
        for (final element in positions.evaluate()) {
          final paragraph = element.findRenderObject()! as RenderParagraph;
          final text = (element.widget as Text).data;
          expect(
            paragraph.didExceedMaxLines,
            isFalse,
            reason: '$text is cut at $width',
          );
          // It may scale down to fit, not to a speck.
          final box = tester.getSize(
            find
                .ancestor(
                  of: find.byWidget(element.widget),
                  matching: find.byType(FittedBox),
                )
                .first,
          );
          expect(
            box.width / paragraph.size.width,
            greaterThanOrEqualTo(0.75),
            reason: '$text shrinks too far at $width',
          );
        }
      });
    }
  });
}
