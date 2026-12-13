import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone, SquareMode;
import 'package:material_ui/material_ui.dart';

import '../support/load_cell_fonts.dart';
import '../support/square_harness.dart';

final _controller = SquareScrollerController();

/// The button, a tall gap (the phone's details panel) and the scroller.
Future<void> _pump(
  WidgetTester tester, {
  bool noAnimation = false,
  bool reduceMotion = false,
}) async {
  await pumpSquare(
    tester,
    SquareTodayHost(
      child: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: noAnimation,
            reduceMotion: reduceMotion,
          ),
          child: SingleChildScrollView(
            child: Column(
              children: [
                SquareShowTodayButton(onReveal: _controller.reveal),
                const SizedBox(height: 1500),
                SquareScroller(controller: _controller),
                const SizedBox(height: 1500),
              ],
            ),
          ),
        ),
      ),
    ),
    size: const Size(390, 700),
    overrides: squareOverrides(
      FakeClock(DateTime.utc(2026, 11, 1, 10)),
      zone: FixedOffsetTimeZone(120),
    ),
  );
  final n = ProviderScope.containerOf(
    tester.element(find.byType(SquareScroller)),
  ).read(squareStateProvider.notifier);
  n.setMode(SquareMode.dates);
  n.setSize(5);
  // 200 days before today: today is cell 201, which needs side 15. The square
  // starts at 5, so the press grows it.
  n.setAnchor(anchorAtLocalMidnight(2026, 4, 15, FixedOffsetTimeZone(120)));
  await tester.pumpAndSettle();
}

ScrollPosition _position(WidgetTester tester, Axis axis) => tester
    .stateList<ScrollableState>(find.byType(Scrollable))
    .map((s) => s.position)
    .firstWhere((p) => p.axis == axis);

Rect _cell(WidgetTester tester, int side, int n) => SquareGridGeometry(
  side: side,
  cellSize: 44,
).cellRectFor(n).shift(tester.getTopLeft(find.byType(SquareCanvas)));

/// The cell is at the middle of the view on each axis, or that scroll is at an
/// end.
void _expectRevealed(WidgetTester tester, int side, int n) {
  final center = _cell(tester, side, n).center;
  for (final (axis, at, middle) in [
    (Axis.horizontal, center.dx, 195.0),
    (Axis.vertical, center.dy, 350.0),
  ]) {
    final p = _position(tester, axis);
    final atEnd =
        (p.pixels == p.minScrollExtent && at < middle) ||
        (p.pixels == p.maxScrollExtent && at > middle);
    expect(
      atEnd || (at - middle).abs() < 1,
      isTrue,
      reason: '$axis: cell at $at, offset ${p.pixels}',
    );
  }
}

void main() {
  setUpAll(loadCellFonts);

  testWidgets('"Show up to today" grows the square and centres the cell', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text('Show up to today'));
    await tester.pumpAndSettle();
    expect(tester.widget<SquareCanvas>(find.byType(SquareCanvas)).side, 15);
    expect(_position(tester, Axis.vertical).pixels, greaterThan(0));
    _expectRevealed(tester, 15, 201);
  });

  testWidgets('reveal schedules its own frame and moves again', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Show up to today'));
    await tester.pumpAndSettle();
    _position(tester, Axis.horizontal).jumpTo(0);
    _position(tester, Axis.vertical).jumpTo(0);
    await tester.pumpAndSettle();

    _controller.reveal(201);
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpAndSettle();
    _expectRevealed(tester, 15, 201);

    _controller.reveal(1); // the middle column: not clamped
    await tester.pumpAndSettle();
    // 12 + 24 + 1 + 7 * 45 + 22 - 195.
    expect(
      _position(tester, Axis.horizontal).pixels,
      moreOrLessEquals(179, epsilon: 1),
    );
    _expectRevealed(tester, 15, 1);
  });

  testWidgets('it animates, and jumps when motion is off or reduced', (
    tester,
  ) async {
    for (final (noAnimation, reduceMotion) in [
      (false, false),
      (true, false),
      (false, true),
    ]) {
      await _pump(tester, noAnimation: noAnimation, reduceMotion: reduceMotion);
      await tester.tap(find.text('Show up to today'));
      await tester.pumpAndSettle();
      _position(tester, Axis.vertical).jumpTo(0);
      await tester.pumpAndSettle();
      _controller.reveal(201);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final early = _position(tester, Axis.vertical).pixels;
      await tester.pumpAndSettle();
      final end = _position(tester, Axis.vertical).pixels;
      expect(early == end, noAnimation || reduceMotion);
      expect(end, greaterThan(0));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a new controller takes over from the old one', (tester) async {
    final first = SquareScrollerController();
    final second = SquareScrollerController();
    Future<void> pumpWith(SquareScrollerController controller) => pumpSquare(
      tester,
      SquareTodayHost(child: SquareScroller(controller: controller)),
      size: const Size(390, 1000), // no page scroll: keep it tall
      overrides: squareOverrides(FakeClock(DateTime.utc(2026, 11, 1, 10))),
    );

    await pumpWith(first);
    final state = tester.state(find.byType(SquareScroller));
    await pumpWith(second);
    expect(tester.state(find.byType(SquareScroller)), same(state));
    final position = _position(tester, Axis.horizontal);

    // The default square, 17 across, is wider than the phone.
    first.reveal(1);
    await tester.pumpAndSettle();
    expect(position.pixels, 0);
    second.reveal(1);
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(0));
  });

  testWidgets('a cell outside the square, or no scroller, does nothing', (
    tester,
  ) async {
    await _pump(tester);
    _controller.reveal(3721);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_position(tester, Axis.vertical).pixels, 0);

    await tester.pumpWidget(const SizedBox());
    _controller.reveal(1);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
