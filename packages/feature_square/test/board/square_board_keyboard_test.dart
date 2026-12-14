import 'package:feature_square/feature_square.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone, SquareMode;
import 'package:material_ui/material_ui.dart';

import '../support/load_cell_fonts.dart';
import '../support/square_harness.dart';

const double _cellSize = 40;
const _en = Locale('en');
const _he = Locale('he');

final _zone = FixedOffsetTimeZone(120);

const _arrows = [
  LogicalKeyboardKey.arrowLeft,
  LogicalKeyboardKey.arrowRight,
  LogicalKeyboardKey.arrowUp,
  LogicalKeyboardKey.arrowDown,
];

/// The board under a 9 Nov 2026 clock, with [above] over it.
Future<SquareController> _pump(
  WidgetTester tester, {
  Locale locale = _en,
  Widget? above,
  Size size = const Size(1200, 800),
}) async {
  await tester.pumpWidget(const SizedBox());
  await pumpSquare(
    tester,
    SquareTodayHost(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ?above,
          const SquareBoard(cellSize: _cellSize),
        ],
      ),
    ),
    locale: locale,
    size: size,
    overrides: squareOverrides(
      FakeClock(DateTime.utc(2026, 11, 9, 12)),
      zone: _zone,
    ),
  );
  return ProviderScope.containerOf(
    tester.element(find.byType(SquareBoard)),
  ).read(squareStateProvider.notifier);
}

/// A [side] × [side] square of numbers with the focus on it.
Future<SquareController> _pumpNumbers(
  WidgetTester tester, {
  int side = 13,
  Locale locale = _en,
}) async {
  final controller = await _pump(tester, locale: locale);
  controller.setMode(SquareMode.numbers);
  controller.setSize(side);
  await tester.pumpAndSettle();
  await _focus(tester);
  return controller;
}

FocusNode _node(WidgetTester tester) =>
    tester.widget<Focus>(find.byKey(const Key('square-focus'))).focusNode!;

Future<void> _focus(WidgetTester tester) async {
  _node(tester).requestFocus();
  await tester.pumpAndSettle();
}

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

SquareState _state(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(SquareBoard)))
        .read(squareStateProvider);

SquareCanvas _canvas(WidgetTester tester) =>
    tester.widget<SquareCanvas>(find.byType(SquareCanvas));

/// Where cell [n] is on the screen.
Rect _cell(WidgetTester tester, int n) {
  final board = find.byType(SquareBoard);
  return SquareGridGeometry(
    side: _state(tester).size,
    cellSize: tester.widget<SquareBoard>(board).cellSize,
  ).cellRectFor(n).shift(tester.getTopLeft(board));
}

Future<void> _mouseTap(WidgetTester tester, int cell) async {
  await tester.tapAt(
    _cell(tester, cell).center,
    kind: PointerDeviceKind.mouse,
  );
  await tester.pumpAndSettle();
}

const _phone = Size(390, 844);
const double _topInset = 64;

/// The whole screen on a phone with a 61 × 61 square of numbers.
Future<void> _pumpScreen(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  tester.view.padding = const FakeViewPadding(top: _topInset);
  await pumpSquare(
    tester,
    const SquareScreen(),
    size: _phone,
    overrides: squareOverrides(
      FakeClock(DateTime.utc(2026, 11, 9, 12)),
      zone: _zone,
    ),
  );
  ProviderScope.containerOf(tester.element(find.byType(SquareScreen)))
      .read(squareStateProvider.notifier)
    ..setMode(SquareMode.numbers)
    ..setSize(61);
  await tester.pumpAndSettle();
}

/// The cell the screen marks as selected.
int _shown(WidgetTester tester) => _canvas(tester).selectedCell!;

void _expectInView(WidgetTester tester, int cell, {String? reason}) {
  final rect = _cell(tester, cell);
  expect(rect.left, greaterThanOrEqualTo(0), reason: reason);
  expect(rect.right, lessThanOrEqualTo(_phone.width), reason: reason);
  expect(rect.top, greaterThanOrEqualTo(_topInset), reason: reason);
  expect(rect.bottom, lessThanOrEqualTo(_phone.height), reason: reason);
}

void main() {
  setUpAll(loadCellFonts);

  testWidgets('each arrow selects the neighbouring cell', (tester) async {
    final controller = await _pumpNumbers(tester);
    for (final (key, expected) in [
      (LogicalKeyboardKey.arrowLeft, 2),
      (LogicalKeyboardKey.arrowRight, 6),
      (LogicalKeyboardKey.arrowUp, 4),
      (LogicalKeyboardKey.arrowDown, 8),
    ]) {
      controller.select(1);
      await tester.pumpAndSettle();
      await _press(tester, key);
      expect(_state(tester).pickedCell, expected, reason: key.keyLabel);
      expect(_canvas(tester).selectedCell, expected);
    }
  });

  testWidgets('arrows map the same in Hebrew and English', (tester) async {
    Future<List<int?>> results(Locale locale) async {
      final controller = await _pumpNumbers(tester, locale: locale);
      final picked = <int?>[];
      for (final key in _arrows) {
        controller.select(10);
        await tester.pumpAndSettle();
        await _press(tester, key);
        picked.add(_state(tester).pickedCell);
      }
      return picked;
    }

    final english = await results(_en);
    expect(english.toSet(), hasLength(4));
    expect(await results(_he), english);
  });

  testWidgets('an arrow at the edge keeps the cell and focus', (tester) async {
    final controller = await _pumpNumbers(tester, side: 3);
    controller.select(2);
    await tester.pumpAndSettle();
    await _press(tester, LogicalKeyboardKey.arrowLeft);
    expect(_state(tester).pickedCell, 2);
    expect(_node(tester).hasPrimaryFocus, isTrue);
  });

  testWidgets('an arrow at the edge leaves an unpicked selection following '
      'today', (tester) async {
    final controller = await _pump(tester);
    // Today, 9 Nov, is cell 2, on the west edge.
    controller.setAnchor(anchorAtLocalMidnight(2026, 11, 8, _zone));
    controller.setSize(3);
    await tester.pumpAndSettle();
    await _focus(tester);
    expect(_canvas(tester).selectedCell, 2);
    await _press(tester, LogicalKeyboardKey.arrowLeft);
    expect(_state(tester).pickedCell, isNull);
  });

  testWidgets('a held arrow repeats', (tester) async {
    await _pumpNumbers(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(
      _state(tester).pickedCell,
      squareCellStep(6, side: 13, dx: 1, dy: 0),
    );
  });

  testWidgets('ctrl, alt and meta arrows are ignored', (tester) async {
    await _pumpNumbers(tester);
    for (final modifier in [
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.altLeft,
      LogicalKeyboardKey.metaLeft,
    ]) {
      await tester.sendKeyDownEvent(modifier);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyUpEvent(modifier);
      await tester.pumpAndSettle();
      expect(_state(tester).pickedCell, isNull, reason: modifier.keyLabel);
    }
  });

  testWidgets('shift with an arrow moves one cell', (tester) async {
    await _pumpNumbers(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(_state(tester).pickedCell, 6);
  });

  testWidgets('the first arrow starts from today\'s cell', (tester) async {
    final controller = await _pump(tester);
    // Today is cell 6.
    controller.setAnchor(anchorAtLocalMidnight(2026, 11, 4, _zone));
    controller.setSize(13);
    await tester.pumpAndSettle();
    await _focus(tester);
    expect(_canvas(tester).todayCell, 6);
    await _press(tester, LogicalKeyboardKey.arrowRight);
    expect(
      _state(tester).pickedCell,
      squareCellStep(6, side: 13, dx: 1, dy: 0),
    );
  });

  testWidgets('today outside the square starts at the centre', (tester) async {
    final controller = await _pump(tester);
    controller.setAnchor(anchorAtLocalMidnight(2026, 4, 15, _zone));
    controller.setSize(3);
    await tester.pumpAndSettle();
    await _focus(tester);
    await _press(tester, LogicalKeyboardKey.arrowRight);
    expect(_state(tester).pickedCell, 6);
  });

  testWidgets('an arrow after the square shrinks starts from the shown cell', (
    tester,
  ) async {
    final controller = await _pumpNumbers(tester);
    controller.select(100);
    await tester.pumpAndSettle();
    controller.setSize(3);
    await tester.pumpAndSettle();
    await _press(tester, LogicalKeyboardKey.arrowRight);
    expect(tester.takeException(), isNull);
    expect(_state(tester).pickedCell, 6);
  });

  testWidgets('the ring follows keyboard focus only', (tester) async {
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await _pumpNumbers(tester);
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    await tester.pump();
    expect(_canvas(tester).focusedCell, 1);
    await _press(tester, LogicalKeyboardKey.arrowRight);
    expect(_canvas(tester).focusedCell, 6);

    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTouch;
    await tester.pump();
    expect(_canvas(tester).focusedCell, isNull);

    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    _node(tester).unfocus();
    await tester.pumpAndSettle();
    expect(_canvas(tester).focusedCell, isNull);
  });

  testWidgets('a mouse press focuses, a touch does not', (tester) async {
    final controller = await _pump(tester);
    controller.setMode(SquareMode.numbers);
    controller.setSize(13);
    await tester.pumpAndSettle();

    await tester.tapAt(_cell(tester, 10).center);
    await tester.pumpAndSettle();
    expect(_node(tester).hasFocus, isFalse);

    await _mouseTap(tester, 11);
    expect(_node(tester).hasPrimaryFocus, isTrue);
    expect(_state(tester).pickedCell, 11);
  });

  testWidgets('a mouse press while the anchor field has focus focuses the '
      'board', (tester) async {
    await _pump(
      tester,
      size: const Size(1200, 1000),
      above: const SizedBox(width: 360, child: SquareAnchorField()),
    );
    await tester.tap(find.byType(EditableText));
    await tester.pumpAndSettle();

    await _mouseTap(tester, 1);
    expect(_node(tester).hasPrimaryFocus, isTrue);
    await _press(tester, LogicalKeyboardKey.arrowRight);
    expect(_state(tester).pickedCell, 6);
  });

  testWidgets('Tab reaches the square', (tester) async {
    final controller = await _pump(tester);
    controller.setMode(SquareMode.numbers);
    await tester.pumpAndSettle();
    await _press(tester, LogicalKeyboardKey.tab);
    expect(_node(tester).hasPrimaryFocus, isTrue);
  });

  testWidgets('arrows in a focused text field leave the selection alone', (
    tester,
  ) async {
    await _pump(
      tester,
      size: const Size(1200, 1000),
      above: const SizedBox(width: 360, child: SquareAnchorField()),
    );
    await tester.tap(find.byType(EditableText));
    await tester.pumpAndSettle();
    for (final key in _arrows) {
      await _press(tester, key);
    }
    expect(_state(tester).pickedCell, isNull);
  });

  testWidgets('arrows in the focused size field leave the selection alone', (
    tester,
  ) async {
    await _pump(
      tester,
      size: const Size(1200, 1000),
      above: const SizedBox(width: 600, child: SquareSizeField()),
    );
    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(EditableText));
    await tester.pumpAndSettle();
    final field = FocusManager.instance.primaryFocus;
    for (final key in _arrows) {
      await _press(tester, key);
      expect(FocusManager.instance.primaryFocus, field, reason: key.keyLabel);
    }
    expect(_state(tester).pickedCell, isNull);
  });

  group('on a phone screen', () {
    testWidgets('walking to an off-screen cell scrolls it into view, below '
        'the top padding', (tester) async {
      await _pumpScreen(tester);
      _node(tester).requestFocus();
      await tester.pumpAndSettle();
      for (final (key, times) in [
        (LogicalKeyboardKey.arrowRight, 12),
        (LogicalKeyboardKey.arrowDown, 20),
        (LogicalKeyboardKey.arrowUp, 30),
        (LogicalKeyboardKey.arrowLeft, 30),
      ]) {
        for (var i = 0; i < times; i++) {
          await _press(tester, key);
          _expectInView(tester, _shown(tester), reason: '${key.keyLabel} $i');
        }
      }
    });

    testWidgets('a cell already in view does not scroll', (tester) async {
      await _pumpScreen(tester);
      _node(tester).requestFocus();
      await tester.pumpAndSettle();
      await _press(tester, LogicalKeyboardKey.arrowRight);
      final before = tester.getTopLeft(find.byType(SquareBoard));
      await _press(tester, LogicalKeyboardKey.arrowLeft);
      expect(tester.getTopLeft(find.byType(SquareBoard)), before);
    });

    testWidgets('Tab to a large square leaves the shown cell in view', (
      tester,
    ) async {
      await _pumpScreen(tester);
      for (var i = 0; i < 60 && !_node(tester).hasPrimaryFocus; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        if (!_node(tester).hasPrimaryFocus) await tester.pumpAndSettle();
      }
      expect(_node(tester).hasPrimaryFocus, isTrue);
      // Already there before any frame is drawn, so the square's far end
      // never shows.
      _expectInView(tester, _shown(tester));
      await tester.pump();
      expect(_canvas(tester).focusedCell, _shown(tester));
      final at = tester.getTopLeft(find.byType(SquareBoard));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(SquareBoard)), at);
    });

    testWidgets('a mouse press on a gap does not scroll to the shown cell', (
      tester,
    ) async {
      await _pumpScreen(tester);
      final board = find.byType(SquareBoard);
      final page = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      ).position;
      // The top of the square near the top of the view: cell 1, in its
      // middle, is far off screen.
      page.jumpTo(page.pixels + tester.getTopLeft(board).dy - 200);
      await tester.pumpAndSettle();
      final before = tester.getTopLeft(board);
      expect((Offset.zero & _phone).overlaps(_cell(tester, 1)), isFalse);

      final step = tester.widget<SquareBoard>(board).cellSize + squareLineWidth;
      await tester.tapAt(
        before + Offset(step * 3 + 0.5, step * 3 + 0.5),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(_node(tester).hasPrimaryFocus, isTrue);
      expect(_state(tester).pickedCell, isNull);
      expect(tester.getTopLeft(board), before);
    });

    testWidgets('a mouse press selects the pressed cell in a scrolled square', (
      tester,
    ) async {
      await _pumpScreen(tester);
      _node(tester).requestFocus();
      await tester.pumpAndSettle();
      await _press(tester, LogicalKeyboardKey.arrowRight);
      _node(tester).unfocus();
      await tester.pumpAndSettle();

      final target = squareCellStep(_shown(tester), side: 61, dx: -2, dy: -1);
      _expectInView(tester, target);
      final before = tester.getTopLeft(find.byType(SquareBoard));
      await _mouseTap(tester, target);
      expect(_state(tester).pickedCell, target);
      expect(tester.getTopLeft(find.byType(SquareBoard)), before);
    });
  });
}
