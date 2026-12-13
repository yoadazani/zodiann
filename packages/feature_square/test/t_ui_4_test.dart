import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:material_ui/material_ui.dart';

import 'support/load_cell_fonts.dart';
import 'support/square_harness.dart';

void main() {
  setUpAll(loadCellFonts);

  group('T-UI-4', () {
    testWidgets('tapping a cell in numbers mode opens its details', (
      tester,
    ) async {
      await pumpSquare(
        tester,
        const SquareTodayHost(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SquareBoard(cellSize: 40),
              SizedBox(width: 360, child: SquareCellDetails()),
            ],
          ),
        ),
        overrides: squareOverrides(FakeClock(DateTime.utc(2026, 11, 9, 12))),
      );
      final controller = ProviderScope.containerOf(
        tester.element(find.byType(SquareBoard)),
      ).read(squareStateProvider.notifier);
      controller.setMode(SquareMode.numbers);
      controller.setSize(13);
      await tester.pumpAndSettle();
      // Cell 1's details show before any tap (numbers mode has no today).
      expect(find.text('1² = 1'), findsOneWidget);
      expect(find.text('49² = 2,401'), findsNothing);

      await tester.tapAt(
        tester.getTopLeft(find.byType(SquareCanvas)) +
            SquareGridGeometry(side: 13, cellSize: 40).cellRectFor(49).center,
      );
      await tester.pumpAndSettle();

      for (final text in [
        '49',
        '315°',
        'Diagonal, south-west',
        '49² = 2,401',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });
  });
}
