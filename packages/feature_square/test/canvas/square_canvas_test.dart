import 'package:feature_square/src/canvas/square_canvas.dart';
import 'package:feature_square/src/canvas/square_grid_layer.dart';
import 'package:feature_square/src/canvas/square_highlight_layer.dart';
import 'package:feature_square/src/canvas/square_labels_layer.dart';
import 'package:feature_square/src/canvas/square_painter.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show
        FixedOffsetTimeZone,
        HighlightCategory,
        LocalTimeZone,
        OffsetDateTime,
        SquareMode,
        formatCellNumber;
import 'package:material_ui/material_ui.dart' show MaterialApp, ThemeData;
import 'package:shared_ui/shared_ui.dart';

import '../support/load_cell_fonts.dart';

final OffsetDateTime _anchor = OffsetDateTime(DateTime.utc(2022, 1, 4), 0);
final LocalTimeZone _zone = FixedOffsetTimeZone(0);

Widget _app(
  Widget child, {
  ThemeData? theme,
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  theme: theme ?? ZodiannTheme.graphite,
  home: Directionality(textDirection: direction, child: child),
);

SquareCanvas _canvas({
  SquareMode mode = SquareMode.dates,
  int side = 17,
  double cellSize = 52,
}) => SquareCanvas(
  mode: mode,
  side: side,
  anchor: _anchor,
  stepHours: 4,
  zone: _zone,
  cellSize: cellSize,
);

Finder get _paint => find.descendant(
  of: find.byType(SquareCanvas),
  matching: find.byType(CustomPaint),
);

SquarePainter _painter(WidgetTester tester) =>
    tester.widget<CustomPaint>(_paint).painter! as SquarePainter;

void main() {
  setUpAll(loadCellFonts);

  testWidgets('a 61 x 61 square is one painter, not 3,721 widgets', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_canvas(side: 61, cellSize: 30)));
    expect(_paint, findsOneWidget);
    expect(_painter(tester).labels.entries, hasLength(3721));
    expect(
      find.descendant(
        of: find.byType(SquareCanvas),
        matching: find.byType(RepaintBoundary),
      ),
      findsOneWidget,
    );
    final everything = find.descendant(
      of: find.byType(SquareCanvas),
      matching: find.byWidgetPredicate((_) => true),
    );
    expect(
      everything.evaluate().length,
      lessThan(10),
      reason: 'a handful of wrappers, nothing per cell',
    );
  });

  for (final mode in SquareMode.values) {
    testWidgets('a 61 x 61 square paints in $mode mode', (tester) async {
      await tester.pumpWidget(
        _app(_canvas(mode: mode, side: 61, cellSize: 46)),
      );
      expect(tester.takeException(), isNull);
      expect(_painter(tester).labels.entries, hasLength(3721));
    });
  }

  testWidgets('the canvas is exactly the grid size', (tester) async {
    await tester.pumpWidget(
      _app(Align(alignment: Alignment.topLeft, child: _canvas(side: 9))),
    );
    expect(tester.getSize(_paint), const Size.square(478));
  });

  testWidgets('it is drawn left to right under a right-to-left ancestor', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_canvas(side: 9), direction: TextDirection.rtl),
    );
    final directionality = tester.widget<Directionality>(
      find.ancestor(of: _paint, matching: find.byType(Directionality)).first,
    );
    expect(directionality.textDirection, TextDirection.ltr);
    final entry = _painter(tester).labels.entries.first;
    expect(entry.primary.textDirection, TextDirection.ltr);
  });

  testWidgets('numbers mode: every cell of a 9 x 9 shows its number', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_canvas(mode: SquareMode.numbers, side: 9)));
    final entries = _painter(tester).labels.entries;
    for (var n = 1; n <= 81; n++) {
      expect(entries[n - 1].label.primary, formatCellNumber(n), reason: '$n');
    }
  });

  testWidgets('numbers mode: the largest square reads 3,721 in its corner', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_canvas(mode: SquareMode.numbers, side: 61, cellSize: 30)),
    );
    final entries = _painter(tester).labels.entries;
    expect(entries.last.label.primary, '3,721');
    expect(entries.first.label.primary, '1');
  });

  testWidgets('a changed mode rebuilds the labels', (tester) async {
    await tester.pumpWidget(_app(_canvas(side: 9)));
    final before = _painter(tester).labels;
    expect(before.entries.first.label.primary, '4.1.22');
    await tester.pumpWidget(_app(_canvas(mode: SquareMode.numbers, side: 9)));
    final after = _painter(tester).labels;
    expect(after, isNot(same(before)));
    expect(after.entries.first.label.primary, '1');
    expect(
      () => before.entries,
      throwsStateError,
      reason: 'replaced: disposed',
    );
  });

  testWidgets('a rebuild with equal inputs reuses the cache', (tester) async {
    await tester.pumpWidget(_app(_canvas(side: 9)));
    final before = _painter(tester).labels;
    await tester.pumpWidget(_app(_canvas(side: 9)));
    expect(_painter(tester).labels, same(before));
    expect(before.entries, isNotEmpty, reason: 'still alive');
  });

  testWidgets('a theme change recolours the same laid-out labels', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_canvas(side: 9), theme: ZodiannTheme.graphite),
    );
    final before = _painter(tester).labels;
    final first = before.entries.first;
    final graphiteInk = first.primary.text!.style!.color;
    await tester.pumpWidget(
      _app(_canvas(side: 9), theme: ZodiannTheme.porcelain),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final after = _painter(tester).labels;
    expect(after, same(before), reason: 'no relayout of the labels');
    expect(identical(after.entries.first, first), isTrue);
    expect(first.primary.text!.style!.color, isNot(graphiteInk));
    expect(
      first.primary.text!.style!.color!.toARGB32(),
      ZodiannTheme.porcelain.extension<SquareColors>()!.cellInk.toARGB32(),
    );
  });

  testWidgets('a theme change re-inks the highlighted cells too', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_canvas(side: 9), theme: ZodiannTheme.graphite),
    );
    final before = _painter(tester).labels;
    final axis = before.entries.firstWhere(
      (e) => e.highlight == HighlightCategory.axis,
    );
    final primary = axis.primary;
    expect(
      primary.text!.style!.color,
      ZodiannTheme.graphite.extension<SquareColors>()!.axisInk,
    );
    expect(primary.text!.style!.fontWeight, FontWeight.w500);
    await tester.pumpWidget(
      _app(_canvas(side: 9), theme: ZodiannTheme.porcelain),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final after = _painter(tester).labels;
    expect(after, same(before), reason: 'no relayout');
    expect(identical(axis.primary, primary), isTrue);
    expect(
      axis.primary.text!.style!.color,
      ZodiannTheme.porcelain.extension<SquareColors>()!.axisInk,
    );
    expect(axis.primary.text!.style!.fontWeight, FontWeight.w500);
    expect(before.entries, isNotEmpty, reason: 'the cache was not disposed');
  });
  testWidgets('by default it paints the grid, the fills, then the text', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_canvas(side: 9)));
    expect(_painter(tester).layers.map((l) => l.runtimeType), [
      SquareGridLayer,
      SquareHighlightLayer,
      SquareLabelsLayer,
    ]);
  });

  testWidgets('a theme that moves only a highlight ink re-inks the cells', (
    tester,
  ) async {
    final base = ZodiannTheme.graphite;
    final colors = base.extension<SquareColors>()!;
    const changed = Color(0xFF123456);
    final other = base.copyWith(
      extensions: [
        ...base.extensions.values.where((e) => e is! SquareColors),
        colors.copyWith(axisInk: changed),
      ],
    );
    await tester.pumpWidget(_app(_canvas(side: 9), theme: base));
    final labels = _painter(tester).labels;
    final axis = labels.entries.firstWhere(
      (e) => e.highlight == HighlightCategory.axis,
    );
    await tester.pumpWidget(_app(_canvas(side: 9), theme: other));
    await tester.pumpAndSettle();
    expect(_painter(tester).labels, same(labels));
    expect(axis.primary.text!.style!.color!.toARGB32(), changed.toARGB32());
  });

  testWidgets('a rebuild with an equal but new zone keeps the cache', (
    tester,
  ) async {
    Widget build(LocalTimeZone zone) => _app(
      SquareCanvas(
        mode: SquareMode.datetime,
        side: 9,
        anchor: _anchor,
        stepHours: 4,
        zone: zone,
        cellSize: 52,
      ),
    );
    await tester.pumpWidget(build(FixedOffsetTimeZone(60)));
    final before = _painter(tester).labels;
    await tester.pumpWidget(build(FixedOffsetTimeZone(60)));
    expect(_painter(tester).labels, same(before));
  });

  testWidgets('a rebuild with equal inputs does not ask for a repaint', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_canvas(side: 9)));
    final before = _painter(tester);
    await tester.pumpWidget(_app(_canvas(side: 9)));
    final after = _painter(tester);
    expect(identical(before, after), isFalse, reason: 'a new painter object');
    expect(after.shouldRepaint(before), isFalse);
  });

  testWidgets('removing the canvas disposes the cache', (tester) async {
    await tester.pumpWidget(_app(_canvas(side: 9)));
    final cache = _painter(tester).labels;
    await tester.pumpWidget(_app(const SizedBox()));
    expect(() => cache.entries, throwsStateError);
  });
}
