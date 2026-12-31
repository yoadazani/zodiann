// ZOD-L10-005 (L-6, L-14, MASTER §13): numbers never reverse their digit order
// in Hebrew. `scanDigitOrder` reads what the user sees (the laid-out
// paragraphs), so a range such as `3:45–4:10` that a right-to-left paragraph
// would show as `4:10–3:45` is caught.
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'package:astro_core/astro_core.dart';
import 'package:feature_wheel/feature_wheel.dart';

import '../support/crossing_run_fakes.dart';
import '../support/digit_order_probe.dart';
import '../support/load_wheel_fonts.dart';
import '../support/screen_harness.dart';

Future<void> _pumpText(
  WidgetTester tester,
  String text, {
  required TextDirection direction,
  double? width,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 600);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ZodiannTheme.graphite,
      home: Directionality(
        textDirection: direction,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: width, child: Text(text)),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    await loadWheelTextFonts();
    await loadWheelMediumFonts();
  });

  // Neutral characters between two numbers take the direction of the text
  // around them, so a Hebrew word next to a range reverses it even in a
  // left-to-right paragraph; the Latin text below is the clean control.
  wheelSweep();

  const mixed =
      'שמש 3:45–4:10 ו-12:30-13:45 ו 17°03′ ו 9.11.2026 12:00 ו 139² = 19321';

  group('the probe itself', () {
    testWidgets(
      'flags a reversed range and date-time in a right-to-left text',
      (tester) async {
        await _pumpText(tester, mixed, direction: TextDirection.rtl);
        final report = scanDigitOrder(tester);
        expect(report.reversed, hasLength(4), reason: '${report.reversed}');
        expect(
          report.reversed.any((r) => r.startsWith('"17°03′"')),
          isFalse,
          reason: 'a degree value keeps its order',
        );
        expect(
          report.shapes,
          containsAll(['degree', 'date', 'time', 'range', 'formula']),
        );
      },
    );

    testWidgets('passes the same numbers in a Latin left-to-right text', (
      tester,
    ) async {
      await _pumpText(
        tester,
        'at 3:45–4:10 and 12:30-13:45 and 17°03′ and 9.11.2026 12:00 and 139² = 19321',
        direction: TextDirection.ltr,
      );
      expect(scanDigitOrder(tester).reversed, isEmpty);
    });

    testWidgets('a date that wraps onto a second line is not reported', (
      tester,
    ) async {
      await _pumpText(
        tester,
        '9.11.2026 12:00',
        direction: TextDirection.ltr,
        width: 60,
      );
      final paragraph = tester.renderObject<RenderParagraph>(
        find.byType(RichText).first,
      );
      expect(
        paragraph.size.height,
        greaterThan(30),
        reason: 'the text must wrap for this test to mean anything',
      );
      expect(scanDigitOrder(tester).reversed, isEmpty);
    });

    testWidgets(
      'reads the drawn text, not a semantics label or a widget span',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(800, 600);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: ZodiannTheme.graphite,
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: Align(
                alignment: Alignment.topLeft,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: 'שמש '),
                      WidgetSpan(child: SizedBox(width: 10, height: 10)),
                      TextSpan(text: ' 3:45–4:10', semanticsLabel: 'spoken'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        expect(scanDigitOrder(tester).reversed, hasLength(1));
      },
    );
  });
}

// The wheel screen, in Hebrew: the readout, the positions and crossings tables,
// the time field and the pointer chip. The drawing itself is compared by pixels
// in wheel_ltr_test.dart.
void wheelSweep() {
  void sweep(
    String name, {
    required double width,
    bool light = false,
    WheelCrossingSearch? search,
    int floor = 40,
  }) {
    testWidgets('L-6: no number reverses on the Hebrew wheel screen ($name)', (
      tester,
    ) async {
      await pumpWheelScreen(
        tester,
        size: Size(width, 2400),
        locale: const Locale('he'),
        light: light,
        search: search,
      );
      await tester.pumpAndSettle();
      final report = scanDigitOrder(tester);
      expect(report.reversed, isEmpty);
      // A floor, not an exact count: it stops a sweep that read nothing.
      expect(report.tokens, greaterThanOrEqualTo(floor));
      expect(report.shapes, containsAll(['degree', 'date', 'time']));
    });
  }

  for (final width in [390.0, 834.0, 1440.0]) {
    sweep('$width wide', width: width);
  }
  sweep('light, 390 wide', width: 390, light: true);
  sweep(
    'a crossings table with retrograde rows, 1440 wide',
    width: 1440,
    search: searchOf(
      (_) async => CrossingQuerySuccess(
        rows: [
          for (var i = 0; i < 12; i++)
            Crossing(
              timeUtc: DateTime.utc(
                2026,
                11,
                10,
                7,
                36,
              ).add(Duration(hours: 31 * i)),
              body: Body.values[i % Body.values.length],
              degree: (i * 29) % 360,
              retrograde: i.isOdd,
            ),
        ],
        total: 12,
      ),
    ),
  );
}
