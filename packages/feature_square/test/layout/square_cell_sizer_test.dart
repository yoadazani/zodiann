import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:material_ui/material_ui.dart';

import '../support/load_cell_fonts.dart';
import '../support/square_harness.dart';

SquareCellSizing? _last;

/// The sizer and the board in a view [view] wide, with [width] for the grid.
/// The view is tall so a large grid is not cut off.
Future<void> _pump(
  WidgetTester tester,
  double view,
  double width, {
  double reservedWidth = 0,
}) => pumpSquare(
  tester,
  SquareTodayHost(
    child: SizedBox(
      width: width,
      child: SquareCellSizer(
        reservedWidth: reservedWidth,
        builder: (context, sizing) {
          _last = sizing;
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SquareBoard(
              cellSize: sizing.cellSize,
              labelFontSize: sizing.labelFontSize,
            ),
          );
        },
      ),
    ),
  ),
  size: Size(view, 4000),
  overrides: squareOverrides(FakeClock(DateTime.utc(2026, 11, 9, 12))),
);

SquareController _controller(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(SquareCellSizer)))
        .read(squareStateProvider.notifier);

Future<void> _show(WidgetTester tester, SquareMode mode, int side) async {
  _controller(tester)
    ..setMode(mode)
    ..setSize(side);
  await tester.pumpAndSettle();
}

/// The drawn grid is [side] cells of [cell] pixels.
void _expectDrawn(WidgetTester tester, int side, double cell) {
  final grid = SquareGridGeometry(side: side, cellSize: cell).gridSize;
  expect(tester.getSize(find.byType(SquareCanvas)), Size.square(grid));
}

void main() {
  setUpAll(loadCellFonts);

  for (final (view, width, side, mode, cell, scrolls) in [
    (1440.0, 922.0, 13, SquareMode.numbers, 50.0, false),
    (1440.0, 922.0, 17, SquareMode.dates, 52.0, false),
    (1440.0, 922.0, 9, SquareMode.datetime, 58.0, false),
    (834.0, 696.0, 13, SquareMode.numbers, 52.0, false),
    (834.0, 696.0, 17, SquareMode.dates, 52.0, true),
    (834.0, 696.0, 9, SquareMode.datetime, 58.0, false),
    (390.0, 284.0, 13, SquareMode.numbers, 38.0, true),
    (390.0, 284.0, 17, SquareMode.dates, 44.0, true),
    (390.0, 284.0, 9, SquareMode.datetime, 50.0, true),
  ]) {
    testWidgets('view $view, $mode $side: cells are $cell', (tester) async {
      await _pump(tester, view, width);
      await _show(tester, mode, side);
      _expectDrawn(tester, side, cell);
      expect(_last!.scrolls, scrolls);
    });
  }

  for (final (mode, width, cell) in [
    (SquareMode.numbers, 1892.0, 30.0),
    (SquareMode.dates, 2502.0, 40.0),
    (SquareMode.datetime, 2868.0, 46.0),
  ]) {
    testWidgets('NFR-P4: 61 x 61 $mode fits without scrolling', (tester) async {
      await _pump(tester, width, width);
      await _show(tester, mode, 61);
      _expectDrawn(tester, 61, cell);
      expect(_last!.scrolls, isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the breakpoint is the view width, not the space given', (
    tester,
  ) async {
    await _pump(tester, 1440, 300);
    await _show(tester, SquareMode.numbers, 13);
    expect(_last, const SquareCellSizing(cellSize: 50, scrolls: true));
  });

  testWidgets('crossing 700 changes size and type and keeps the selection', (
    tester,
  ) async {
    await _pump(tester, 700, 696);
    await _show(tester, SquareMode.numbers, 13);
    _controller(tester).select(49);
    await tester.pump();
    _expectDrawn(tester, 13, 52);
    expect(_last!.labelFontSize, isNull);

    tester.view.physicalSize = const Size(699, 4000);
    await tester.pumpAndSettle();
    _expectDrawn(tester, 13, 38);
    expect(_last!.labelFontSize, 12);
    expect(
      tester.widget<SquareCanvas>(find.byType(SquareCanvas)).selectedCell,
      49,
    );
  });

  testWidgets('a bigger square shrinks the cells to fit', (tester) async {
    await _pump(tester, 1440, 922);
    await _show(tester, SquareMode.numbers, 13);
    _expectDrawn(tester, 13, 50);
    // (922 - 22) / 21 = 42.8
    await _show(tester, SquareMode.numbers, 21);
    _expectDrawn(tester, 21, 42);
  });

  testWidgets('a mode change alone changes the cells', (tester) async {
    await _pump(tester, 1440, 922);
    await _show(tester, SquareMode.numbers, 13);
    _expectDrawn(tester, 13, 50);
    _controller(tester).setMode(SquareMode.dates);
    await tester.pumpAndSettle();
    _expectDrawn(tester, 13, 52);
  });

  testWidgets('reserved width is taken off the grid space', (tester) async {
    await _pump(tester, 1440, 970, reservedWidth: 48);
    await _show(tester, SquareMode.dates, 17);
    _expectDrawn(tester, 17, 52);
    expect(_last!.scrolls, isFalse);

    // 949 - 48 = 901, one short of 902: (901 - 18) / 17 = 51.9.
    await _pump(tester, 1440, 949, reservedWidth: 48);
    await tester.pumpAndSettle();
    _expectDrawn(tester, 17, 51);
    expect(_last!.scrolls, isFalse);
  });

  testWidgets('a tap at a shrunk size selects the cell under it', (
    tester,
  ) async {
    await _pump(tester, 1440, 922);
    await _show(tester, SquareMode.numbers, 21);
    await tester.tapAt(
      tester.getTopLeft(find.byType(SquareCanvas)) +
          SquareGridGeometry(side: 21, cellSize: 42).cellRectFor(300).center,
    );
    await tester.pump();
    expect(
      tester.widget<SquareCanvas>(find.byType(SquareCanvas)).selectedCell,
      300,
    );
  });

  testWidgets('inside a horizontal scroll view it asserts', (tester) async {
    await pumpSquare(
      tester,
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SquareCellSizer(builder: (_, _) => const SizedBox.shrink()),
      ),
      overrides: squareOverrides(FakeClock(DateTime.utc(2026, 11, 9, 12))),
    );
    expect(tester.takeException(), isAssertionError);
  });
}
