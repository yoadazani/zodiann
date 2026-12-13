import 'package:feature_square/src/layout/square_sticky_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _main = ValueKey('main');
const _side = ValueKey('side');
const _sideColor = ValueKey('side-color');
const _color = Color(0xFF123456);

/// A page of [spacer], the row and [trailing] in a view [view] high and 1200
/// wide, with the side 360 wide, a 20 gap and an inset of 84.
Future<ScrollController> _pump(
  WidgetTester tester, {
  double view = 800,
  double spacer = 200,
  double main = 2000,
  double side = 500,
  double trailing = 0,
  double bottomInset = 0,
  TextDirection direction = TextDirection.ltr,
  Widget? sideChild,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(1200, view);
  addTearDown(tester.view.reset);
  final controller = ScrollController();
  addTearDown(controller.dispose);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    Directionality(
      textDirection: direction,
      child: SingleChildScrollView(
        controller: controller,
        child: Column(
          children: [
            SizedBox(height: spacer),
            SquareStickyRow(
              main: SizedBox(key: _main, height: main),
              side: SizedBox(
                key: _side,
                height: side,
                child:
                    sideChild ??
                    const ColoredBox(key: _sideColor, color: _color),
              ),
              sideWidth: 360,
              gap: 20,
              topInset: 84,
              bottomInset: bottomInset,
            ),
            SizedBox(height: trailing),
          ],
        ),
      ),
    ),
  );
  return controller;
}

Rect _rect(WidgetTester tester, Key key) => tester.getRect(find.byKey(key));

Future<void> _jump(
  WidgetTester tester,
  ScrollController controller,
  double offset,
) async {
  controller.jumpTo(offset);
  await tester.pump();
}

void main() {
  testWidgets('places main at the start and side at the end', (tester) async {
    await _pump(tester);
    expect(_rect(tester, _main).left, 0);
    expect(_rect(tester, _main).width, 820);
    expect(_rect(tester, _side).width, 360);
    expect(_rect(tester, _side).right, 1200);

    await _pump(tester, direction: TextDirection.rtl);
    expect(_rect(tester, _main).right, 1200);
    expect(_rect(tester, _side).left, 0);
  });

  testWidgets('holds the side at the inset while the page scrolls', (
    tester,
  ) async {
    for (final direction in TextDirection.values) {
      final c = await _pump(tester, direction: direction);
      await _jump(tester, c, 600);
      expect(_rect(tester, _side).top, 84, reason: '$direction');
    }
  });

  testWidgets('releases the side at the row end', (tester) async {
    final c = await _pump(tester, trailing: 400);
    expect(c.position.maxScrollExtent, 1800);
    await _jump(tester, c, 1800);
    expect(_rect(tester, _main).bottom, 400);
    expect(_rect(tester, _side).bottom, 400);
    expect(_rect(tester, _side).top, -100);
  });

  testWidgets('paints the side where it reports it', (tester) async {
    final c = await _pump(tester);
    await _jump(tester, c, 600);
    // In the row's own coordinates: 600 + 84 - 200.
    expect(
      find.byType(SquareStickyRow),
      paints
        ..rect(rect: const Rect.fromLTWH(840, 484, 360, 500), color: _color),
    );
  });

  testWidgets('does not move before the row reaches the inset', (tester) async {
    final c = await _pump(tester);
    await _jump(tester, c, 50);
    expect(_rect(tester, _side).top, 150);
  });

  testWidgets('a side taller than the main sets the height and stays', (
    tester,
  ) async {
    final c = await _pump(tester, main: 200, side: 700);
    expect(tester.getSize(find.byType(SquareStickyRow)).height, 700);
    await _jump(tester, c, c.position.maxScrollExtent);
    expect(
      _rect(tester, _side).bottom,
      tester.getRect(find.byType(SquareStickyRow)).bottom,
    );
  });

  testWidgets('a side taller than the view does not stick', (tester) async {
    final c = await _pump(tester, view: 400);
    await _jump(tester, c, 600);
    expect(_rect(tester, _side).top, 200 - 600);
  });

  testWidgets('a side exactly the free height still sticks', (tester) async {
    var c = await _pump(tester, side: 716);
    await _jump(tester, c, 600);
    expect(_rect(tester, _side).top, 84);

    c = await _pump(tester, side: 716, bottomInset: 1);
    await _jump(tester, c, 600);
    expect(_rect(tester, _side).top, -400);
  });

  testWidgets('a tap lands on the side where it is drawn', (tester) async {
    var taps = 0;
    final c = await _pump(
      tester,
      sideChild: Align(
        alignment: Alignment.topCenter,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => taps++,
          child: const SizedBox(width: 100, height: 40),
        ),
      ),
    );
    await _jump(tester, c, 600);
    await tester.tapAt(const Offset(1020, 104));
    expect(taps, 1);
  });
}
