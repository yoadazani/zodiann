// ZOD-L10-006 (L-7, MASTER §13): every Latin run, date and time inside Hebrew
// text on the square screen (the legend, the details, the anchor fields) is
// isolated and drawn in order. The other screens are swept in
// `apps/astro_mobile/test/localization/`.
import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:material_ui/material_ui.dart';

import '../support/latin_isolation_probe.dart';
import '../support/load_cell_fonts.dart';
import '../support/square_harness.dart';

Future<LatinIsolationReport> _hebrew(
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
  return scanLatinIsolation(tester);
}

void main() {
  setUpAll(loadCellFonts);

  testWidgets('the probe flags an unisolated date-time (control)', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Align(
            alignment: Alignment.topLeft,
            child: Text('עוגן 12.8.2026 00:00'),
          ),
        ),
      ),
    );
    expect(scanLatinIsolation(tester).unisolated, hasLength(1));
  });

  for (final width in [390.0, 1440.0]) {
    for (final mode in SquareMode.values) {
      testWidgets('L-7: the Hebrew square isolates every run '
          '(${mode.name}, $width wide)', (tester) async {
        final report = await _hebrew(
          tester,
          width: width,
          mode: mode,
          side: 17,
        );
        expect(report.unisolated, isEmpty);
        expect(report.scrambled, isEmpty);
        expect(report.runs, greaterThanOrEqualTo(1));
      });
    }
  }
}
