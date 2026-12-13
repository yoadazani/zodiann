import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show CompassDirection, SquareMode;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/load_cell_fonts.dart';
import '../support/square_harness.dart';

const _hintEn = 'Swipe the square sideways';
const _hintHe = 'מחליקים את הריבוע הצידה';

/// The scroller on a vertically scrolling page as wide as the view.
Future<void> _pump(
  WidgetTester tester,
  double width, {
  Locale locale = const Locale('en'),
}) => pumpSquare(
  tester,
  SquareTodayHost(
    child: SingleChildScrollView(
      child: SizedBox(width: width, child: const SquareScroller()),
    ),
  ),
  size: Size(width, 900),
  locale: locale,
  overrides: squareOverrides(FakeClock(DateTime.utc(2026, 11, 9, 12))),
);

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(SquareScroller)));

Future<void> _show(WidgetTester tester, SquareMode mode, int side) async {
  _container(tester).read(squareStateProvider.notifier)
    ..setMode(mode)
    ..setSize(side);
  await tester.pumpAndSettle();
}

Finder get _horizontal => find.byWidgetPredicate(
  (w) => w is SingleChildScrollView && w.scrollDirection == Axis.horizontal,
);

ScrollController _controller(WidgetTester tester) =>
    tester.widget<SingleChildScrollView>(_horizontal).controller!;

/// The canvas's left edge measured from the scroll view's left edge.
double _inset(WidgetTester tester) =>
    tester.getTopLeft(find.byType(SquareCanvas)).dx -
    tester.getTopLeft(_horizontal).dx;

int? _selected(WidgetTester tester) =>
    _container(tester).read(squareStateProvider).selectedCell;

void main() {
  setUpAll(loadCellFonts);

  for (final width in [390.0, 834.0, 1440.0]) {
    testWidgets('NFR-C2 at $width: the page never scrolls sideways', (
      tester,
    ) async {
      await _pump(tester, width);
      for (final mode in SquareMode.values) {
        await _show(tester, mode, 61);
        expect(tester.takeException(), isNull);
        expect(find.text(_hintEn), width < 700 ? findsOneWidget : findsNothing);
        expect(tester.getSize(find.byType(SquareScroller)).width, width);
        expect(_horizontal, findsOneWidget);
        expect(_controller(tester).position.maxScrollExtent, greaterThan(0));
      }
    });
  }

  testWidgets('sizing.scrolls agrees with the scroll view', (tester) async {
    for (final width in [320.0, 360.0, 390.0, 699.0, 700.0, 834.0]) {
      await _pump(tester, width);
      for (var side = 3; side <= 21; side += 2) {
        await _show(tester, SquareMode.numbers, side);
        final scrolls = _controller(tester).position.maxScrollExtent > 0;
        final grid = tester.getSize(find.byType(SquareCanvas)).width;
        final padding = width < 700 ? 24 : 0;
        // The two 24 px side bands of the compass labels (ZOD-SQR-017).
        expect(scrolls, grid + padding + 48 > width, reason: '$width $side');
        expect(
          find.text(_hintEn).evaluate().isNotEmpty,
          width < 700 && scrolls,
          reason: '$width $side',
        );
      }
    }
  });

  for (final (locale, hint) in [
    (const Locale('en'), _hintEn),
    (const Locale('he'), _hintHe),
  ]) {
    testWidgets('$locale phone: hint, and the scroll starts at the left', (
      tester,
    ) async {
      await _pump(tester, 390, locale: locale);
      await _show(tester, SquareMode.datetime, 9);
      expect(find.text(hint), findsOneWidget);
      expect(_controller(tester).position.axisDirection, AxisDirection.right);
      expect(_controller(tester).offset, 0);
      expect(_inset(tester), 36);
    });

    testWidgets('$locale phone: a square that fits sits at the left', (
      tester,
    ) async {
      await _pump(tester, 390, locale: locale);
      await _show(tester, SquareMode.numbers, 3);
      expect(find.text(hint), findsNothing);
      expect(_inset(tester), 36);
    });
  }

  testWidgets('above phone width a fitting square is centred', (tester) async {
    await _pump(tester, 834);
    await _show(tester, SquareMode.numbers, 9);
    final grid = tester.getSize(find.byType(SquareCanvas)).width;
    expect(_inset(tester), moreOrLessEquals((834 - grid) / 2));
  });

  testWidgets('the side bands come out of the cell size', (tester) async {
    await _pump(tester, 390);
    await _show(tester, SquareMode.numbers, 9);
    expect(tester.getSize(find.byType(SquareCanvas)).width, 9 * 34 + 10);
    expect(_controller(tester).position.maxScrollExtent, 0);
  });

  testWidgets('the labels scroll with the square', (tester) async {
    await _pump(tester, 390, locale: const Locale('he'));
    await _show(tester, SquareMode.numbers, 61);
    Rect band(CompassDirection edge) =>
        tester.getRect(find.byKey(ValueKey(edge)));
    final view = tester.getRect(_horizontal);
    expect(band(CompassDirection.west).left, view.left + 12);
    _controller(tester).jumpTo(_controller(tester).position.maxScrollExtent);
    await tester.pump();
    expect(band(CompassDirection.east).right, view.right - 12);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the hint mirrors: the icons are at the start', (tester) async {
    Future<void> check(Locale locale, String hint) async {
      await _pump(tester, 390, locale: locale);
      await _show(tester, SquareMode.datetime, 9);
      final text = tester.getCenter(find.text(hint)).dx;
      final icon = tester.getCenter(find.byType(ZodiannIcon).first).dx;
      expect(icon < text, locale.languageCode == 'en');
    }

    await check(const Locale('en'), _hintEn);
    await check(const Locale('he'), _hintHe);
  });

  testWidgets('a drag scrolls and selects nothing; a tap then selects', (
    tester,
  ) async {
    await _pump(tester, 390, locale: const Locale('he'));
    await _show(tester, SquareMode.numbers, 13);
    final before = _selected(tester);
    await tester.drag(find.byType(SquareCanvas), const Offset(-150, 0));
    await tester.pumpAndSettle();
    expect(_controller(tester).offset, greaterThan(0));
    expect(_selected(tester), before);

    final canvas = tester.getTopLeft(find.byType(SquareCanvas));
    final geometry = SquareGridGeometry(side: 13, cellSize: 38);
    const n = 7;
    await tester.tapAt(canvas + geometry.cellRectFor(n).center);
    await tester.pump();
    expect(_selected(tester), n);
  });

  testWidgets('changes of size, mode and breakpoint keep the controller', (
    tester,
  ) async {
    await _pump(tester, 390);
    await _show(tester, SquareMode.numbers, 13);
    final controller = _controller(tester);
    await tester.drag(find.byType(SquareCanvas), const Offset(-100, 0));
    await tester.pumpAndSettle();

    await _show(tester, SquareMode.dates, 17);
    expect(_controller(tester), same(controller));
    expect(controller.offset, greaterThan(0));

    tester.view.physicalSize = const Size(834, 900);
    await _show(tester, SquareMode.numbers, 3);
    expect(_controller(tester), same(controller));
    expect(controller.offset, 0);
    expect(tester.takeException(), isNull);
  });
}
