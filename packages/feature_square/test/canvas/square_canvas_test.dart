import 'package:feature_square/src/canvas/square_border_layer.dart';
import 'package:feature_square/src/canvas/square_canvas.dart';
import 'package:feature_square/src/canvas/square_focus_layer.dart';
import 'package:feature_square/src/canvas/square_grid_geometry.dart';
import 'package:feature_square/src/canvas/square_grid_layer.dart';
import 'package:feature_square/src/canvas/square_highlight_layer.dart';
import 'package:feature_square/src/canvas/square_labels_layer.dart';
import 'package:feature_square/src/canvas/square_layer.dart';
import 'package:feature_square/src/canvas/square_marks_layer.dart';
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
  int? selectedCell,
  int? todayCell,
  ValueChanged<int>? onCellTap,
}) => SquareCanvas(
  mode: mode,
  side: side,
  anchor: _anchor,
  stepHours: 4,
  zone: _zone,
  cellSize: cellSize,
  selectedCell: selectedCell,
  todayCell: todayCell,
  onCellTap: onCellTap,
);

Offset _cellCenter(
  WidgetTester tester,
  int n, {
  int side = 17,
  double cellSize = 52,
}) =>
    tester.getTopLeft(find.byType(SquareCanvas)) +
    SquareGridGeometry(side: side, cellSize: cellSize).cellRectFor(n).center;

Finder get _tapDetector => find.descendant(
  of: find.byType(SquareCanvas),
  matching: find.byType(GestureDetector),
);

Finder get _paint => find.descendant(
  of: find.byType(SquareCanvas),
  matching: find.byType(CustomPaint),
);

SquarePainter _painter(WidgetTester tester) =>
    tester.widget<CustomPaint>(_paint).painter! as SquarePainter;

/// Where the canvas's marks end up: each mark's top-right corner, in cell
/// order.
List<Offset> _markCorners(SquarePainter painter) {
  final canvas = TestRecordingCanvas();
  const SquareMarksLayer().paint(
    SquareDrawing(
      canvas: canvas,
      geometry: painter.geometry,
      colors: painter.colors,
      surfaces: painter.surfaces,
      labels: painter.labels,
    ),
  );
  final offsets = [
    for (final r in canvas.invocations)
      if (r.invocation.memberName == #drawParagraph)
        r.invocation.positionalArguments[1] as Offset,
  ];
  var at = 0;
  return [
    for (final e in painter.labels.entries)
      if (e.highlight case final category?)
        if (painter.labels.markFor(category) case final mark?)
          offsets[at++] + Offset(mark.width, 0),
  ];
}

void main() {
  setUpAll(loadCellFonts);

  testWidgets('the marks are in the same corner in English and Hebrew', (
    tester,
  ) async {
    Future<(List<Offset>, String?)> corners(
      ZodiannScript script,
      TextDirection direction,
    ) async {
      await tester.pumpWidget(
        _app(
          _canvas(side: 9),
          theme: withZodiannScript(ZodiannTheme.graphite, script),
          direction: direction,
        ),
      );
      await tester.pumpAndSettle();
      final painter = _painter(tester);
      final mark = painter.labels.markFor(HighlightCategory.axis)!;
      return (_markCorners(painter), mark.text!.style!.fontFamily);
    }

    final (english, latinFont) = await corners(
      ZodiannScript.latin,
      TextDirection.ltr,
    );
    final (hebrew, hebrewFont) = await corners(
      ZodiannScript.hebrew,
      TextDirection.rtl,
    );
    expect(hebrewFont, isNot(latinFont), reason: 'Hebrew was applied');
    final geometry = _painter(tester).geometry;
    final expected = <Offset>[];
    final entries = _painter(tester).labels.entries;
    for (var n = 1; n <= 81; n++) {
      final category = entries[n - 1].highlight;
      if (category == null || category == HighlightCategory.eighth) continue;
      final rect = geometry.cellRectFor(n);
      expected.add(Offset(rect.right - 3, rect.top + 1));
    }
    expect(english, hasLength(32));
    for (final (name, got) in [('English', english), ('Hebrew', hebrew)]) {
      expect(got, hasLength(expected.length), reason: name);
      for (var i = 0; i < expected.length; i++) {
        expect(got[i].dx, closeTo(expected[i].dx, 0.01), reason: '$name $i');
        expect(got[i].dy, closeTo(expected[i].dy, 0.01), reason: '$name $i');
      }
    }
  });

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
    // Cell 26 is the first plain cell; cell 1 has the centre's own ink.
    final first = before.entries[25];
    final centre = before.entries.first;
    final graphiteInk = first.primary.text!.style!.color;
    expect(centre.primary.text!.style!.color!.toARGB32(), 0xFFF4F5F7);
    await tester.pumpWidget(
      _app(_canvas(side: 9), theme: ZodiannTheme.porcelain),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final after = _painter(tester).labels;
    expect(after, same(before), reason: 'no relayout of the labels');
    expect(identical(after.entries[25], first), isTrue);
    expect(centre.primary.text!.style!.color!.toARGB32(), 0xFF0B0C0E);
    expect(first.primary.text!.style!.color, isNot(graphiteInk));
    expect(
      first.primary.text!.style!.color!.toARGB32(),
      ZodiannTheme.porcelain.extension<SquareColors>()!.cellInk.toARGB32(),
    );
  });

  testWidgets('a theme that moves only the text colour re-inks the centre', (
    tester,
  ) async {
    final base = ZodiannTheme.graphite;
    const changed = Color(0xFF123456);
    final other = base.copyWith(
      extensions: [
        ...base.extensions.values.where((e) => e is! ZodiannSurfaces),
        base.extension<ZodiannSurfaces>()!.copyWith(text: changed),
      ],
    );
    // No theme animation: its in-between SquareColors would re-ink anyway and
    // hide a canvas that never compares the centre's ink.
    Widget app(ThemeData theme) => MaterialApp(
      theme: theme,
      themeAnimationDuration: Duration.zero,
      home: _canvas(side: 9),
    );

    await tester.pumpWidget(app(base));
    final before = _painter(tester);
    expect(before.labels.entries, isNotEmpty);
    await tester.pumpWidget(app(other));
    await tester.pump();
    final after = _painter(tester);
    expect(after.colors, same(before.colors));
    expect(after.labels, same(before.labels));
    expect(after.labels.entries.first.primary.text!.style!.color, changed);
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
    final mark = before.markFor(HighlightCategory.axis)!;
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
    expect(after.markFor(HighlightCategory.axis), same(mark));
    final porcelainInk = ZodiannTheme.porcelain
        .extension<SquareColors>()!
        .axisInk;
    expect(
      mark.text!.style!.color!.toARGB32() & 0xFFFFFF,
      porcelainInk.toARGB32() & 0xFFFFFF,
    );
    expect(mark.text!.style!.color!.a, closeTo(0.7, 1e-3));
    expect(before.entries, isNotEmpty, reason: 'the cache was not disposed');
  });

  testWidgets('the selected cell and today reach the painter', (tester) async {
    await tester.pumpWidget(
      _app(_canvas(side: 9, selectedCell: 5, todayCell: 7)),
    );
    expect(_painter(tester).selectedCell, 5);
    expect(_painter(tester).todayCell, 7);
  });

  testWidgets('a moved selection repaints without new labels', (tester) async {
    await tester.pumpWidget(_app(_canvas(side: 9, selectedCell: 5)));
    final before = _painter(tester);
    await tester.pumpWidget(_app(_canvas(side: 9, selectedCell: 6)));
    final after = _painter(tester);
    expect(after.labels, same(before.labels));
    expect(after.shouldRepaint(before), isTrue);
  });

  testWidgets('by default it paints grid, fills, focus, borders, text, marks', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_canvas(side: 9)));
    expect(_painter(tester).layers.map((l) => l.runtimeType), [
      SquareGridLayer,
      SquareHighlightLayer,
      SquareFocusLayer,
      SquareBorderLayer,
      SquareLabelsLayer,
      SquareMarksLayer,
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

  testWidgets('a tap reports the cell under it', (tester) async {
    final taps = <int>[];
    await tester.pumpWidget(
      _app(
        Align(
          alignment: Alignment.topLeft,
          child: _canvas(side: 5, onCellTap: taps.add),
        ),
      ),
    );
    for (final n in [1, 2, 25]) {
      await tester.tapAt(_cellCenter(tester, n, side: 5));
    }
    expect(taps, [1, 2, 25]);
  });

  testWidgets('a tap on a gap reports nothing', (tester) async {
    final taps = <int>[];
    await tester.pumpWidget(
      _app(
        Align(
          alignment: Alignment.topLeft,
          child: _canvas(side: 5, onCellTap: taps.add),
        ),
      ),
    );
    await tester.tapAt(
      tester.getTopLeft(find.byType(SquareCanvas)) + const Offset(53.5, 20),
    );
    expect(taps, isEmpty);
  });

  testWidgets('a drag that scrolls the square reports nothing, and a later '
      'tap reports the cell under it', (tester) async {
    final taps = <int>[];
    await tester.pumpWidget(
      _app(
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: _canvas(onCellTap: taps.add),
        ),
      ),
    );
    // Held long enough for a tap-down to fire before the finger moves.
    final gesture = await tester.startGesture(_cellCenter(tester, 1));
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.moveBy(const Offset(-40, 0));
    await gesture.moveBy(const Offset(-40, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(taps, isEmpty);

    await tester.drag(find.byType(SquareCanvas), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(taps, isEmpty);
    expect(tester.getTopLeft(find.byType(SquareCanvas)).dx, lessThan(0));

    await tester.tapAt(_cellCenter(tester, 1));
    expect(taps, [1]);
  });

  testWidgets('without onCellTap the canvas has no tap detector', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_canvas(side: 5)));
    expect(_tapDetector, findsNothing);
  });

  testWidgets('the tap detector adds no semantics action', (tester) async {
    await tester.pumpWidget(_app(_canvas(side: 5, onCellTap: (_) {})));
    expect(
      tester.widget<GestureDetector>(_tapDetector).excludeFromSemantics,
      isTrue,
    );
  });

  testWidgets('removing the canvas disposes the cache', (tester) async {
    await tester.pumpWidget(_app(_canvas(side: 9)));
    final cache = _painter(tester).labels;
    await tester.pumpWidget(_app(const SizedBox()));
    expect(() => cache.entries, throwsStateError);
  });
}
