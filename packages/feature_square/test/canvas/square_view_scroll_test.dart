// ZOD-NFR-005: the canvas inside the two scrollables paints the cells in view,
// and repaints only when the view leaves what it painted.
import 'package:feature_square/src/canvas/square_canvas.dart';
import 'package:feature_square/src/canvas/square_layer.dart';
import 'package:feature_square/src/canvas/square_view.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp, Scaffold;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, OffsetDateTime, SquareMode;
import 'package:shared_ui/shared_ui.dart';

import '../support/load_cell_fonts.dart';

final class _Probe implements SquareLayer {
  final List<SquareCellRange?> ranges = [];
  @override
  void paint(SquareDrawing drawing) => ranges.add(drawing.range);
}

final _anchor = OffsetDateTime(DateTime.utc(2022, 1, 4), 0);

Widget _app(
  _Probe probe, {
  required ScrollController across,
  required ScrollController down,
  double cellSize = 40,
  int side = 61,
}) => MaterialApp(
  theme: ZodiannTheme.graphite,
  home: Scaffold(
    body: SingleChildScrollView(
      controller: down,
      child: Column(
        children: [
          const SizedBox(height: 100),
          SingleChildScrollView(
            controller: across,
            scrollDirection: Axis.horizontal,
            child: SquareCanvas(
              mode: SquareMode.dates,
              side: side,
              anchor: _anchor,
              stepHours: 4,
              zone: FixedOffsetTimeZone(0),
              cellSize: cellSize,
              layers: [probe],
            ),
          ),
        ],
      ),
    ),
  ),
);

void main() {
  setUpAll(loadCellFonts);

  Future<(_Probe, ScrollController, ScrollController)> open(
    WidgetTester tester, {
    double cellSize = 40,
    int side = 61,
  }) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final probe = _Probe();
    final across = ScrollController();
    final down = ScrollController();
    addTearDown(across.dispose);
    addTearDown(down.dispose);
    await tester.pumpWidget(
      _app(probe, across: across, down: down, cellSize: cellSize, side: side),
    );
    return (probe, across, down);
  }

  testWidgets('the first paint is one paint of the cells in view', (
    tester,
  ) async {
    final (probe, _, _) = await open(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect(probe.ranges, hasLength(1), reason: 'no second paint');
    final range = probe.ranges.single!;
    // 400 x 700 dp of view at 41 dp, 3 cells around: far below 3,721.
    expect(range.count, lessThan(500));
    expect(range.colMin, 0);
    expect(range.rowMin, 0);
  });

  testWidgets('a scroll inside the painted cells does not repaint, one that '
      'leaves them does', (tester) async {
    final (probe, across, down) = await open(tester);
    expect(probe.ranges, hasLength(1));
    across.jumpTo(60);
    await tester.pump();
    down.jumpTo(60);
    await tester.pump();
    expect(probe.ranges, hasLength(1), reason: '60 dp is inside 3 cells');
    across.jumpTo(300);
    await tester.pump();
    expect(probe.ranges, hasLength(2));
    expect(probe.ranges.last!.colMin, greaterThan(0));
    down.jumpTo(900);
    await tester.pump();
    expect(probe.ranges, hasLength(3));
    expect(probe.ranges.last!.rowMin, greaterThan(10));
  });

  testWidgets('a canvas that starts below the fold paints near its top, and '
      'paints more when it comes into view', (tester) async {
    final (probe, _, down) = await open(tester);
    // The canvas starts 100 dp down; a 61 x 61 square is far taller than the
    // view, and the view is at its top.
    expect(probe.ranges.single!.rowMin, 0);
    down.jumpTo(2000);
    await tester.pump();
    expect(probe.ranges, hasLength(2));
    expect(probe.ranges.last!.rowMin, greaterThan(40));
  });

  testWidgets('a new cell size paints the right cells in the same frame', (
    tester,
  ) async {
    final (probe, across, down) = await open(tester);
    probe.ranges.clear();
    await tester.pumpWidget(
      _app(probe, across: across, down: down, cellSize: 30),
    );
    expect(probe.ranges, hasLength(1));
    expect(probe.ranges.single!.count, lessThan(700));
    expect(probe.ranges.single!.colMin, 0);
  });

  testWidgets('a smaller square paints all of it when it is in view', (
    tester,
  ) async {
    final (probe, _, _) = await open(tester, side: 5, cellSize: 40);
    expect(probe.ranges.single!.count, 25);
  });

  testWidgets('a 10 s sweep of 300 dp at 300 dp/s repaints at most 30 times', (
    tester,
  ) async {
    final (probe, across, _) = await open(tester);
    probe.ranges.clear();
    var t = 0.0;
    while (t < 10) {
      final phase = (t % 2) / 2;
      final up = phase < 0.5 ? phase * 2 : 2 - phase * 2;
      across.jumpTo(up * 300);
      await tester.pump(const Duration(milliseconds: 16));
      t += 0.016;
    }
    expect(probe.ranges.length, lessThanOrEqualTo(30));
    expect(probe.ranges, isNotEmpty);
  });
}
