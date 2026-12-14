// ZOD-SQR-011: the square on screen with a screen reader (NFR-X2).
import 'package:feature_square/feature_square.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show
        FixedOffsetTimeZone,
        LocalTimeZone,
        SquareMode,
        formatCellNumber,
        spiralNumberAt;
import 'package:material_ui/material_ui.dart';

import '../support/load_cell_fonts.dart';
import '../support/square_harness.dart';

const _en = Locale('en');
const _he = Locale('he');
const _phone = Size(390, 844);
const double _topInset = 64;
const double _cellSize = 40;

final _zone = FixedOffsetTimeZone(120);

/// One zone instance whose offset the test moves, as the device's does when
/// the user changes its time zone.
final class _MovingZone implements LocalTimeZone {
  int minutes = 120;

  @override
  int offsetMinutesAt(DateTime utc) => minutes;
}

SquareController _controller(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(SquareBoard)))
        .read(squareStateProvider.notifier);

SquareState _state(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(SquareBoard)))
        .read(squareStateProvider);

/// The board beside the details panel, a [side] × [side] square of numbers.
Future<void> _pumpBoard(
  WidgetTester tester, {
  int side = 3,
  Locale locale = _en,
  SquareMode mode = SquareMode.numbers,
  bool fresh = true,
}) async {
  // Without [fresh] the board keeps its State.
  if (fresh) await tester.pumpWidget(const SizedBox());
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
    overrides: squareOverrides(
      FakeClock(DateTime.utc(2026, 11, 9, 12)),
      zone: _zone,
    ),
  );
  _controller(tester)
    ..setMode(mode)
    ..setSize(side);
  await tester.pumpAndSettle();
}

/// The whole screen on a phone with a [side] × [side] square.
Future<void> _pumpScreen(
  WidgetTester tester, {
  int side = 61,
  SquareMode mode = SquareMode.numbers,
  LocalTimeZone? zone,
  Locale locale = _en,
}) async {
  await tester.pumpWidget(const SizedBox());
  tester.view.padding = const FakeViewPadding(top: _topInset);
  await pumpSquare(
    tester,
    const SquareScreen(),
    size: _phone,
    locale: locale,
    overrides: squareOverrides(
      FakeClock(DateTime.utc(2026, 11, 9, 12)),
      zone: zone ?? _zone,
    ),
  );
  _controller(tester)
    ..setMode(mode)
    ..setSize(side);
  await tester.pumpAndSettle();
}

Finder _paint() => find.descendant(
  of: find.byType(SquareCanvas),
  matching: find.byType(CustomPaint),
);

List<SemanticsNode> _nodes(WidgetTester tester) => tester
    .getSemantics(_paint())
    .debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder);

SemanticsNode _node(WidgetTester tester, int cell) => _nodes(tester)
    .singleWhere(
      (n) => n.label.split(', ').first.endsWith(' ${formatCellNumber(cell)}'),
    );

void _act(WidgetTester tester, int cell, SemanticsAction action) => tester
    .renderObject(_paint())
    .owner!
    .semanticsOwner!
    .performAction(_node(tester, cell).id, action);

Rect _cell(WidgetTester tester, int n) {
  final board = find.byType(SquareBoard);
  return SquareGridGeometry(
    side: _state(tester).size,
    cellSize: tester.widget<SquareBoard>(board).cellSize,
  ).cellRectFor(n).shift(tester.getTopLeft(board));
}

void main() {
  setUpAll(loadCellFonts);

  testWidgets('the semantic tap selects the cell and the details follow', (
    tester,
  ) async {
    await _pumpBoard(tester, side: 13);
    _act(tester, 10, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(_state(tester).pickedCell, 10);
    expect(find.text('10² = 100'), findsOneWidget);
  });

  testWidgets('the node count follows the size', (tester) async {
    await _pumpBoard(tester);
    for (final side in [3, 13, 17]) {
      _controller(tester).setSize(side);
      await tester.pumpAndSettle();
      expect(_nodes(tester), hasLength(side * side));
    }
  });

  testWidgets('a mode, anchor or locale change updates the labels', (
    tester,
  ) async {
    await _pumpBoard(tester);
    expect(_node(tester, 2).label, startsWith('Cell 2, Axis'));

    _controller(tester).setMode(SquareMode.dates);
    await tester.pumpAndSettle();
    final dated = _node(tester, 2).label;
    expect(dated, contains('2026'));

    _controller(tester).setAnchor(anchorAtLocalMidnight(2027, 1, 1, _zone));
    await tester.pumpAndSettle();
    expect(_node(tester, 2).label, contains('2027'));

    await _pumpBoard(tester, locale: _he, mode: SquareMode.dates, fresh: false);
    expect(_node(tester, 2).label, allOf(startsWith('תא 2, '), contains('ציר')));
  });

  testWidgets('traversal is left to right in Hebrew and English', (
    tester,
  ) async {
    for (final locale in [_en, _he]) {
      await _pumpBoard(tester, locale: locale);
      expect(
        _nodes(tester)
            .map((n) => n.label.split(', ').first.split(' ').last)
            .map(int.parse),
        [
          for (var row = -1; row <= 1; row++)
            for (var col = -1; col <= 1; col++) spiralNumberAt(col, row),
        ],
        reason: locale.languageCode,
      );
    }
  });

  // The scroller wraps the board in a left-to-right island (SQ-21).
  testWidgets('on the screen, the labels keep the language\'s direction', (
    tester,
  ) async {
    for (final (locale, direction) in [
      (_en, TextDirection.ltr),
      (_he, TextDirection.rtl),
    ]) {
      await _pumpScreen(tester, side: 3, locale: locale);
      expect(
        _node(tester, 2).getSemanticsData().textDirection,
        direction,
        reason: locale.languageCode,
      );
    }
  });

  testWidgets('accessibility focus jumps to an off-screen cell', (
    tester,
  ) async {
    await _pumpScreen(tester);
    // The top-left and bottom-right corners: up and left, then down and right.
    for (final (col, row) in [(30, 30), (-30, -30)]) {
      final cell = spiralNumberAt(col, row);
      expect((Offset.zero & _phone).overlaps(_cell(tester, cell)), isFalse);
      _act(tester, cell, SemanticsAction.didGainAccessibilityFocus);
      await tester.pump();
      final rect = _cell(tester, cell);
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(_phone.width));
      expect(rect.top, greaterThanOrEqualTo(_topInset));
      expect(rect.bottom, lessThanOrEqualTo(_phone.height));
      await tester.pump(const Duration(milliseconds: 120));
      expect(_cell(tester, cell), rect);
    }
    expect(_state(tester).pickedCell, isNull);
  });

  testWidgets('a zone change on resume updates the date-and-time labels', (
    tester,
  ) async {
    final zone = _MovingZone();
    await _pumpScreen(
      tester,
      side: 3,
      mode: SquareMode.datetime,
      zone: zone,
    );
    final before = _node(tester, 2).label;
    Future<void> lifecycle(List<AppLifecycleState> states) async {
      for (final state in states) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
    }

    await lifecycle([AppLifecycleState.inactive, AppLifecycleState.hidden]);
    zone.minutes = 180;
    await lifecycle([AppLifecycleState.inactive, AppLifecycleState.resumed]);
    expect(_node(tester, 2).label, isNot(before));
  });

  // Host figures in a debug build: useful beside each other, not as limits.
  testWidgets('cost at 61 × 61, date and time', semanticsEnabled: false, (
    tester,
  ) async {
    await _pumpScreen(tester, mode: SquareMode.datetime);
    final sideways = tester
        .stateList<ScrollableState>(
          find.descendant(
            of: find.byType(SquareScroller),
            matching: find.byType(Scrollable),
          ),
        )
        .first
        .position;

    Future<int> timed(Future<void> Function() action) async {
      final watch = Stopwatch()..start();
      await action();
      return watch.elapsedMilliseconds;
    }

    Future<int> twentyFrames() => timed(() async {
      for (var i = 1; i <= 20; i++) {
        sideways.jumpTo(i * 20.0);
        await tester.pump();
      }
    });

    expect(tester.binding.semanticsEnabled, isFalse);
    final framesOff = await twentyFrames();
    sideways.jumpTo(0);
    await tester.pump();

    late final SemanticsHandle handle;
    final first = await timed(() async {
      handle = tester.ensureSemantics();
      await tester.pump();
    });
    expect(_nodes(tester), hasLength(3721));
    final selects = <int>[
      for (var cell = 5; cell < 14; cell++)
        await timed(() async {
          _controller(tester).select(cell);
          await tester.pump();
        }),
    ];
    final framesOn = await twentyFrames();
    debugPrint(
      'SEMANTICS COST 61x61: first build $first ms; selection change '
      '${selects.join(', ')} ms; 20 sideways frames $framesOn ms on, $framesOff ms off',
    );
    handle.dispose();
  });
}
