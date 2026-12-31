// ZOD-SQR-011: one semantics node per cell of the single canvas (NFR-X2).
import 'dart:ui' show SemanticsAction, Tristate;

import 'package:feature_square/feature_square.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, OffsetDateTime, SquareMode, spiralNumberAt;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/square_harness.dart';

final _zone = FixedOffsetTimeZone(120);
final OffsetDateTime _anchor = anchorAtLocalMidnight(2026, 4, 15, _zone);

final _taps = <int>[];
final _focused = <int>[];

Future<ZodiannLocalizations> _l10n(WidgetTester tester, Locale locale) async {
  await pumpSquare(
    tester,
    const SizedBox.shrink(key: Key('probe')),
    locale: locale,
  );
  await tester.pumpAndSettle();
  return ZodiannLocalizations.of(
    tester.element(find.byKey(const Key('probe'))),
  );
}

SquareCellSemantics _semantics(ZodiannLocalizations l, int side) =>
    SquareCellSemantics(
      labels: SquareCellLabels(
        l,
        mode: SquareMode.numbers,
        side: side,
        anchor: _anchor,
        stepHours: 4,
        zone: _zone,
        zoneRevision: 0,
        rule: const DateFormatRule(hebrew: false),
      ),
      todayLabel: l.tagToday,
      notSelectedLabel: l.squareCellNotSelected,
      textDirection: TextDirection.ltr,
      onSelect: _taps.add,
      onFocused: _focused.add,
    );

SquareCanvas _canvas({
  required int side,
  SquareCellSemantics? semantics,
  int? selected,
  int? today,
}) => SquareCanvas(
  mode: SquareMode.numbers,
  side: side,
  anchor: _anchor,
  stepHours: 4,
  zone: _zone,
  cellSize: 30,
  selectedCell: selected,
  todayCell: today,
  semantics: semantics,
);

Future<ZodiannLocalizations> _pump(
  WidgetTester tester, {
  int side = 3,
  int? selected,
  int? today,
  Locale locale = const Locale('en'),
}) async {
  final l = await _l10n(tester, locale);
  await pumpSquare(
    tester,
    _canvas(
      side: side,
      semantics: _semantics(l, side),
      selected: selected,
      today: today,
    ),
    locale: locale,
  );
  return l;
}

Finder _paint() => find.descendant(
  of: find.byType(SquareCanvas),
  matching: find.byType(CustomPaint),
);

/// The canvas's cell nodes, in traversal order.
List<SemanticsNode> _nodes(WidgetTester tester) => tester
    .getSemantics(_paint())
    .debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder);

SquarePainter _painter(WidgetTester tester) =>
    tester.widget<CustomPaint>(_paint()).painter! as SquarePainter;

void main() {
  setUp(() {
    _taps.clear();
    _focused.clear();
  });

  testWidgets('no semantics, no nodes', (tester) async {
    await pumpSquare(tester, _canvas(side: 3));
    expect(_painter(tester).semanticsBuilder, isNull);
  });

  testWidgets('one node per cell, row by row and left to right', (
    tester,
  ) async {
    for (final side in [3, 13]) {
      await _pump(tester, side: side);
      final half = (side - 1) ~/ 2;
      expect(_nodes(tester).map((n) => n.label.split(',').first), [
        for (var row = 0; row < side; row++)
          for (var col = 0; col < side; col++)
            'Cell ${spiralNumberAt(col - half, row - half)}',
      ]);
    }
  });

  testWidgets('one cell is selected, every other not selected', (tester) async {
    await _pump(tester, selected: 5);
    for (final node in _nodes(tester)) {
      final data = node.getSemanticsData();
      final picked = data.label.startsWith('Cell 5');
      expect(
        data.flagsCollection.isSelected,
        picked ? Tristate.isTrue : Tristate.isFalse,
        reason: data.label,
      );
      expect(
        data.label.endsWith(', not selected'),
        !picked,
        reason: data.label,
      );
      expect(data.flagsCollection.isButton, isTrue);
    }
  });

  testWidgets('not selected follows the selection, in English and Hebrew', (
    tester,
  ) async {
    for (final (locale, words) in [
      (const Locale('en'), 'not selected'),
      (const Locale('he'), 'לא נבחר'),
    ]) {
      final l = await _pump(tester, selected: 2, locale: locale);
      String label(int n) => _nodes(tester)
          .map((node) => node.label)
          .singleWhere((s) => s.startsWith('${l.squareTodayCellNumber(n)},'));
      expect(label(2), isNot(contains(words)));
      expect(label(3), endsWith(words));
      final semantics = _painter(tester).semantics!;
      await pumpSquare(
        tester,
        _canvas(side: 3, semantics: semantics, selected: 3),
        locale: locale,
      );
      expect(label(2), endsWith(words));
      expect(label(3), isNot(contains(words)));
    }
  });

  testWidgets('today\'s cell says Today', (tester) async {
    await _pump(tester, selected: 1, today: 2);
    expect(
      _nodes(tester).map((n) => n.label).where((s) => s.contains('Today')),
      ['Cell 2, Axis, Today, not selected'],
    );
    await _pump(tester, selected: 1, today: 50);
    expect(_nodes(tester).where((n) => n.label.contains('Today')), isEmpty);
  });

  testWidgets('tap and accessibility focus report the cell', (tester) async {
    await _pump(tester);
    final owner = tester.renderObject(_paint()).owner!.semanticsOwner!;
    final node = _nodes(tester)
        .firstWhere((n) => n.label.startsWith('Cell 6,'));
    owner.performAction(node.id, SemanticsAction.tap);
    owner.performAction(node.id, SemanticsAction.didGainAccessibilityFocus);
    expect(_taps, [6]);
    expect(_focused, [6]);
  });

  testWidgets('rebuild only when what is said changes', (tester) async {
    await _pump(tester, selected: 1);
    final before = _painter(tester);
    final semantics = before.semantics!;

    Future<bool> rebuilds(SquareCanvas canvas) async {
      await pumpSquare(tester, canvas);
      return _painter(tester).shouldRebuildSemantics(before);
    }

    expect(
      await rebuilds(_canvas(side: 3, semantics: semantics, selected: 1)),
      isFalse,
    );
    expect(
      await rebuilds(_canvas(side: 3, semantics: semantics, selected: 2)),
      isTrue,
    );
    expect(
      await rebuilds(
        _canvas(side: 3, semantics: semantics, selected: 1, today: 2),
      ),
      isTrue,
    );
    final l = await _l10n(tester, const Locale('en'));
    expect(
      await rebuilds(
        _canvas(side: 3, semantics: _semantics(l, 3), selected: 1),
      ),
      isTrue,
    );
  });

  testWidgets('the same inputs return the same list', (tester) async {
    await _pump(tester, selected: 1);
    final painter = _painter(tester);
    const size = Size(100, 100);
    final first = painter.semanticsBuilder!(size);
    expect(painter.semanticsBuilder!(size), same(first));
  });
}
