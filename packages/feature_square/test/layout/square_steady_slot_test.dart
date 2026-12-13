import 'package:feature_square/src/layout/square_steady_slot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _view = Size(400, 600);
const _target = ValueKey('target');

/// A page of a 100 high head, a slot around a box of [height] and a box of
/// [rest] under it.
Future<({ValueNotifier<double> height, ValueNotifier<Object> reset})> _pump(
  WidgetTester tester, {
  double height = 200,
  double rest = 1000,
  double head = 100,
  bool above = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = _view;
  addTearDown(tester.view.reset);
  final h = ValueNotifier(height);
  final reset = ValueNotifier<Object>(0);
  addTearDown(h.dispose);
  addTearDown(reset.dispose);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox.expand(
        child: SingleChildScrollView(
          child: SquareSteadyPage(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: head),
                ListenableBuilder(
                  listenable: Listenable.merge([h, reset]),
                  builder: (context, _) => SquareSteadySlot(
                    resetKey: reset.value,
                    above: above,
                    child: SizedBox(height: h.value),
                  ),
                ),
                SizedBox(key: _target, height: rest),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  return (height: h, reset: reset);
}

ScrollPosition _page(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable)).position;

double _top(WidgetTester tester) => tester.getTopLeft(find.byKey(_target)).dy;

double _slot(WidgetTester tester) =>
    tester.getSize(find.byType(SquareSteadySlot)).height;

Future<void> _scrollTo(WidgetTester tester, double offset) async {
  _page(tester).jumpTo(offset);
  await tester.pump();
}

void main() {
  testWidgets('growing and shrinking keep what is below still', (tester) async {
    final page = await _pump(tester);
    await _scrollTo(tester, 150);
    for (final h in [260.0, 180.0, 200.0]) {
      final top = _top(tester);
      page.height.value = h;
      await tester.pump();
      expect(_top(tester), top, reason: '$h');
      expect(_slot(tester), h, reason: '$h');
    }
  });

  testWidgets('a shrink past the offset leaves blank space', (tester) async {
    final page = await _pump(tester);
    await _scrollTo(tester, 30);
    final top = _top(tester);
    page.height.value = 100;
    await tester.pump();
    expect(_top(tester), top);
    expect(_page(tester).pixels, 0);
    expect(_slot(tester), 170);
    // Growing into the blank space moves nothing either.
    page.height.value = 140;
    await tester.pump();
    expect(_top(tester), top);
  });

  testWidgets('a short page is held, and released by scrolling up', (
    tester,
  ) async {
    final page = await _pump(tester, rest: 100);
    expect(_page(tester).maxScrollExtent, 0);
    expect(_page(tester).viewportDimension, _view.height);
    final top = _top(tester);
    page.height.value = 260;
    await tester.pump();
    expect(_top(tester), top);
    expect(_page(tester).maxScrollExtent, 60);
    await _scrollTo(tester, 0);
    await tester.pump();
    expect(_page(tester).maxScrollExtent, 0);
  });

  testWidgets('a new reset key takes the child\'s own height, and the page '
      'does not jump', (tester) async {
    final page = await _pump(tester, rest: 100);
    page.height.value = 300;
    await tester.pump();
    expect(_page(tester).pixels, 100);
    page.reset.value = 1;
    page.height.value = 200;
    await tester.pump();
    expect(_slot(tester), 200);
    expect(_page(tester).pixels, 100);
  });

  testWidgets('a slot below the view does not move the page', (tester) async {
    final page = await _pump(tester, head: 700);
    page.height.value = 300;
    await tester.pump();
    expect(_page(tester).pixels, 0);
    expect(_slot(tester), 300);
  });

  testWidgets('beside the square: the offset stays, the shrink is limited', (
    tester,
  ) async {
    final page = await _pump(tester, above: false, rest: 400);
    // 700 high in a 600 view.
    await _scrollTo(tester, 70);
    page.height.value = 100;
    await tester.pump();
    expect(_page(tester).pixels, 70);
    expect(_slot(tester), 170);
    page.height.value = 260;
    await tester.pump();
    expect(_page(tester).pixels, 70);
    expect(_slot(tester), 260);
  });
}
