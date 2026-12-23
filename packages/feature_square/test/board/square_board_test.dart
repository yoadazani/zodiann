import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone, SquareMode;
import 'package:material_ui/material_ui.dart';

import '../support/load_cell_fonts.dart';
import '../support/square_harness.dart';

const double _cellSize = 40;

final _zone = FixedOffsetTimeZone(120);

/// The board beside the details panel, on 9 Nov 2026.
Future<(SquareController, FakeClock)> _pump(
  WidgetTester tester, {
  Locale locale = const Locale('en'),
  List<ProviderObserver> observers = const [],
  int stepHours = 4,
}) async {
  final clock = FakeClock(DateTime.utc(2026, 11, 9, 12));
  await pumpSquare(
    tester,
    const SquareTodayHost(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SquareBoard(cellSize: _cellSize),
          SizedBox(width: 360, child: SquareCellDetails()),
        ],
      ),
    ),
    locale: locale,
    observers: observers,
    overrides: [
      ...squareOverrides(clock, zone: _zone),
      squareDefaultsProvider.overrideWithValue(
        SquareDefaults(mode: SquareMode.dates, size: 17, stepHours: stepHours),
      ),
    ],
  );
  final controller = ProviderScope.containerOf(
    tester.element(find.byType(SquareBoard)),
  ).read(squareStateProvider.notifier);
  return (controller, clock);
}

/// A 13 × 13 square of numbers.
Future<SquareController> _pumpNumbers(
  WidgetTester tester, {
  Locale locale = const Locale('en'),
}) async {
  final (controller, _) = await _pump(tester, locale: locale);
  controller.setMode(SquareMode.numbers);
  controller.setSize(13);
  await tester.pumpAndSettle();
  return controller;
}

Offset _cellCenter(WidgetTester tester, int n, {int side = 13}) =>
    tester.getTopLeft(find.byType(SquareCanvas)) +
    SquareGridGeometry(side: side, cellSize: _cellSize).cellRectFor(n).center;

Future<void> _tapCell(WidgetTester tester, int n) async {
  await tester.tapAt(_cellCenter(tester, n));
  await tester.pump();
}

SquareCanvas _canvas(WidgetTester tester) =>
    tester.widget<SquareCanvas>(find.byType(SquareCanvas));

SquarePainter _painter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find.descendant(
                of: find.byType(SquareCanvas),
                matching: find.byType(CustomPaint),
              ),
            )
            .painter!
        as SquarePainter;

int? _selected(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(SquareBoard)))
        .read(squareStateProvider)
        .pickedCell;

final class _Counting extends ProviderObserver {
  final added = <Object>[];

  @override
  void didAddProvider(ProviderObserverContext context, Object? value) {
    added.add(context.provider);
  }
}

void main() {
  setUpAll(loadCellFonts);

  testWidgets('a second tap moves the selection', (tester) async {
    await _pumpNumbers(tester);

    await _tapCell(tester, 49);
    expect(_selected(tester), 49);

    await _tapCell(tester, 10);
    expect(_selected(tester), 10);
    expect(_canvas(tester).selectedCell, 10);
    expect(find.text('49² = 2,401'), findsNothing);
    expect(find.text('10² = 100'), findsOneWidget);
  });

  testWidgets('tapping the selected cell keeps it', (tester) async {
    await _pumpNumbers(tester);
    await _tapCell(tester, 49);
    await _tapCell(tester, 49);
    expect(_selected(tester), 49);
  });

  testWidgets('a tap repaints without laying the labels out again', (
    tester,
  ) async {
    await _pumpNumbers(tester);
    final before = _painter(tester).labels;
    await _tapCell(tester, 49);
    expect(_painter(tester).selectedCell, 49);
    expect(_painter(tester).labels, same(before));
  });

  testWidgets('the canvas and the details take the state\'s step', (
    tester,
  ) async {
    final (controller, _) = await _pump(tester, stepHours: 6);
    expect(_canvas(tester).stepHours, 6);
    controller.setMode(SquareMode.datetime);
    controller.setAnchor(anchorAtLocalMidnight(2026, 11, 1, _zone));
    controller.select(52);
    await tester.pump();
    expect(_canvas(tester).stepHours, 6);
    // 6 hours x 51 steps.
    expect(find.text('306 hours after the anchor'), findsOneWidget);
  });

  testWidgets('the canvas follows the state and today', (tester) async {
    final (controller, clock) = await _pump(tester);
    final anchor = anchorAtLocalMidnight(2026, 4, 15, _zone);
    controller.setAnchor(anchor);
    await tester.pump();
    expect(_canvas(tester).mode, SquareMode.dates);
    expect(_canvas(tester).side, 17);
    expect(_canvas(tester).anchor, anchor);
    expect(_canvas(tester).stepHours, 4);
    expect(_canvas(tester).todayCell, 209);

    // A new day with no state change: only the host's timer tells the board.
    clock.now = DateTime.utc(2026, 11, 10, 12);
    await tester.pump(const Duration(minutes: 1));
    expect(_canvas(tester).todayCell, 210);

    controller.setMode(SquareMode.numbers);
    await tester.pump();
    expect(_canvas(tester).mode, SquareMode.numbers);
    expect(_canvas(tester).todayCell, isNull);
  });

  testWidgets('in Hebrew the cell left of the centre is still 2', (
    tester,
  ) async {
    await _pumpNumbers(tester, locale: const Locale('he'));
    // One cell and its gap to the physical left of the centre.
    await tester.tapAt(
      tester.getCenter(find.byType(SquareCanvas)) -
          const Offset(_cellSize + 1, 0),
    );
    await tester.pump();
    expect(_selected(tester), 2);
  });

  testWidgets('a tap right after the square shrinks is ignored', (
    tester,
  ) async {
    final controller = await _pumpNumbers(tester);
    final corner = _cellCenter(tester, 169);
    // No pump: the canvas on screen is still 13 × 13.
    controller.setSize(9);
    await tester.tapAt(corner);
    expect(tester.takeException(), isNull);
    expect(_selected(tester), isNull);
  });

  testWidgets('a label font size reaches the labels and lays them out again', (
    tester,
  ) async {
    Future<void> pumpWith(double? labelFontSize) => pumpSquare(
      tester,
      SquareTodayHost(
        child: SquareBoard(cellSize: 40, labelFontSize: labelFontSize),
      ),
      size: const Size(1200, 1000),
      overrides: squareOverrides(FakeClock(DateTime.utc(2026, 11, 9, 12))),
    );

    await pumpWith(null);
    final themed = _painter(tester).labels;
    expect(themed.style.fontSize, 11.5);

    await pumpWith(11);
    expect(_painter(tester).labels.style.fontSize, 11);
    expect(_painter(tester).labels, isNot(same(themed)));
  });

  testWidgets('reads one state provider and adds no scope', (tester) async {
    final observer = _Counting();
    await _pump(tester, observers: [observer]);
    expect(observer.added.toSet(), {
      squareStateProvider,
      squareDefaultsProvider,
      squareRestoreProvider,
      squareClockProvider,
      squareTimeZoneProvider,
    });
    expect(find.byType(ProviderScope), findsOneWidget);
  });
}
