// ZOD-L10-005 (L-6, L-14, MASTER §13): no number on the Hebrew Square screen
// reverses its digit order: the controls, the legend and the selected cell's
// details (dates, the formula block, compass text). The grid itself is drawn on
// a canvas and is compared by pixels in square_ltr_test.dart.
import 'package:feature_square/feature_square.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/digit_order_probe.dart';
import '../support/load_cell_fonts.dart';
import '../support/square_harness.dart';

Future<DigitOrderReport> _hebrew(
  WidgetTester tester, {
  required double width,
  required SquareMode mode,
  required int side,
}) async {
  await pumpSquare(
    tester,
    const SquareScreen(),
    size: Size(width, 2600),
    locale: const Locale('he'),
    overrides: squareOverrides(FakeClock(DateTime.utc(2026, 11, 9, 12))),
  );
  ProviderScope.containerOf(tester.element(find.byType(SquareScreen)))
      .read(squareStateProvider.notifier)
    ..setMode(mode)
    ..setSize(side)
    ..select(side * side ~/ 2);
  await tester.pumpAndSettle();
  return scanDigitOrder(tester);
}

void main() {
  setUpAll(loadCellFonts);

  testWidgets('the probe flags a reversed range (control)', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Align(
            alignment: Alignment.topLeft,
            child: Text('שמש 3:45–4:10'),
          ),
        ),
      ),
    );
    expect(scanDigitOrder(tester).reversed, hasLength(1));
  });

  for (final width in [390.0, 834.0, 1440.0]) {
    for (final mode in SquareMode.values) {
      for (final side in [9, 17]) {
        testWidgets('L-6: no number reverses on the Hebrew square '
            '(${mode.name}, $side × $side, $width wide)', (tester) async {
          final report = await _hebrew(
            tester,
            width: width,
            mode: mode,
            side: side,
          );
          expect(report.reversed, isEmpty);
          // A floor, not an exact count: it stops a sweep that read nothing.
          expect(report.tokens, greaterThanOrEqualTo(8));
          expect(report.shapes, contains('degree'));
          if (mode == SquareMode.datetime) {
            expect(report.shapes, contains('time'));
          }
        });
      }
    }
  }
}
