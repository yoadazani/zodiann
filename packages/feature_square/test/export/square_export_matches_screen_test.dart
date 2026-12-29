// ZOD-XLS-015, criterion 1: the exported square is the screen's square. At a
// tablet width the live cells are 52 px, the export's size, so the canvas
// pixels are the same.
import 'dart:typed_data';

import 'package:feature_square/feature_square.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;

import '../support/load_cell_fonts.dart';
import '../support/square_harness.dart';

Future<Uint8List> _canvasPixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find
        .descendant(
          of: find.byType(SquareCanvas),
          matching: find.byType(RepaintBoundary),
        )
        .first,
  );
  final image = (await tester.runAsync(boundary.toImage))!;
  final data = (await tester.runAsync(image.toByteData))!;
  image.dispose();
  return data.buffer.asUint8List();
}

void main() {
  setUpAll(loadCellFonts);

  for (final mode in SquareMode.values) {
    testWidgets('the exported canvas has the live screen\'s pixels, $mode', (
      tester,
    ) async {
      final clock = FakeClock(DateTime.utc(2026, 11, 9, 12));
      final overrides = [
        ...squareOverrides(clock),
        squareDefaultsProvider.overrideWithValue(
          SquareDefaults(mode: mode, size: 9, stepHours: 4),
        ),
      ];
      await pumpSquare(
        tester,
        const SquareScreen(),
        size: const Size(1000, 1600),
        overrides: overrides,
      );
      await tester.pumpAndSettle();
      final liveSize = tester.getSize(find.byType(SquareCanvas));
      final live = await _canvasPixels(tester);
      await tester.pumpWidget(const SizedBox());

      await pumpSquare(
        tester,
        const SquareExportView(),
        size: const Size(1000, 1600),
        overrides: overrides,
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(SquareCanvas)), liveSize);
      expect(await _canvasPixels(tester), live);
    });
  }
}
