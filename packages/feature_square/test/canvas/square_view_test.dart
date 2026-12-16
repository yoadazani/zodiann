// ZOD-NFR-005: painting only the cells in view, and what that must not change.
import 'dart:ui' as ui;

import 'package:feature_square/src/canvas/square_border_layer.dart';
import 'package:feature_square/src/canvas/square_focus_layer.dart';
import 'package:feature_square/src/canvas/square_grid_geometry.dart';
import 'package:feature_square/src/canvas/square_grid_layer.dart';
import 'package:feature_square/src/canvas/square_highlight_layer.dart';
import 'package:feature_square/src/canvas/square_label_cache.dart';
import 'package:feature_square/src/canvas/square_labels_layer.dart';
import 'package:feature_square/src/canvas/square_layer.dart';
import 'package:feature_square/src/canvas/square_marks_layer.dart';
import 'package:feature_square/src/canvas/square_painter.dart';
import 'package:feature_square/src/canvas/square_view.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, OffsetDateTime, SquareMode;
import 'package:material_ui/material_ui.dart' show ThemeData;
import 'package:shared_ui/shared_ui.dart';

import '../support/load_cell_fonts.dart';

final _anchor = OffsetDateTime(DateTime.utc(2022, 1, 4), 0);
final ThemeData _theme = ZodiannTheme.graphite;
final SquareColors _colors = _theme.extension<SquareColors>()!;
final ZodiannSurfaces _surfaces = _theme.extension<ZodiannSurfaces>()!;
final TextStyle _cellStyle = _theme
    .extension<ZodiannTextStyles>()!
    .cell
    .copyWith(color: _colors.cellInk);

const _layers = <SquareLayer>[
  SquareGridLayer(),
  SquareHighlightLayer(),
  SquareFocusLayer(),
  SquareBorderLayer(),
  SquareLabelsLayer(),
  SquareMarksLayer(),
];

SquareLabelCache _cache(SquareMode mode, int side, double cellSize) =>
    SquareLabelCache(
      geometry: SquareGridGeometry(side: side, cellSize: cellSize),
      mode: mode,
      anchor: _anchor,
      stepHours: 4,
      zone: FixedOffsetTimeZone(0),
      style: _cellStyle,
      colors: _colors,
      centerInk: _surfaces.text,
    );

SquarePainter _painter(
  SquareLabelCache cache, {
  SquareViewState? view,
  int? selected,
  int? today,
  int? focused,
}) => SquarePainter(
  colors: _colors,
  surfaces: _surfaces,
  labels: cache,
  layers: _layers,
  selectedCell: selected,
  todayCell: today,
  focusedCell: focused,
  view: view,
);

String _paintKey(Object? o) {
  if (o is ui.Paint) {
    return 'paint(${o.color},${o.style},${o.strokeWidth},${o.isAntiAlias})';
  }
  if (o is ui.Paragraph) return 'paragraph#${identityHashCode(o)}';
  return '$o';
}

/// The calls that draw something, as text, in order.
List<String> _calls(SquarePainter painter) {
  final canvas = TestRecordingCanvas();
  painter.paint(canvas, Size.square(painter.geometry.gridSize));
  return [
    for (final r in canvas.invocations)
      if (r.invocation.memberName != #save &&
          r.invocation.memberName != #restore &&
          r.invocation.memberName != #translate &&
          r.invocation.memberName != #scale)
        '${r.invocation.memberName}(${r.invocation.positionalArguments.map(_paintKey).join(';')})',
  ];
}

int _count(List<String> calls, String name) =>
    calls.where((c) => c.startsWith('Symbol("$name")')).length;

void main() {
  setUpAll(loadCellFonts);

  group('the geometry', () {
    test('numberAt is a bijection onto 1 to side²', () {
      for (final side in [3, 9, 21, 61]) {
        final g = SquareGridGeometry(side: side, cellSize: 30);
        final seen = <int>{};
        for (var row = 0; row < side; row++) {
          for (var col = 0; col < side; col++) {
            final n = g.numberAt(col, row);
            expect(n, inInclusiveRange(1, side * side));
            expect(seen.add(n), isTrue, reason: 'cell $n twice');
            // The same cell the pixel lookup finds.
            expect(g.cellAt(g.cellRect(col, row).center), n);
          }
        }
        expect(seen, hasLength(side * side));
      }
    });

    test('rangeOf covers the view and the margin, and stays in the square', () {
      final g = SquareGridGeometry(side: 61, cellSize: 40);
      final r = g.rangeOf(const Rect.fromLTWH(820, 1230, 300, 400), 3);
      // Step 41: the view's columns are 19 to 27, its rows 29 to 39.
      expect(r.colMin, 16);
      expect(r.colMax, 30);
      expect(r.rowMin, 26);
      expect(r.rowMax, 42);
      final all = g.rangeOf(const Rect.fromLTWH(-500, -500, 9000, 9000), 3);
      expect(
        all,
        const SquareCellRange(colMin: 0, colMax: 60, rowMin: 0, rowMax: 60),
      );
      final off = g.rangeOf(const Rect.fromLTWH(-900, -900, 10, 10), 3);
      expect(off.colMin, 0);
      expect(off.colMax, 0);
    });
  });

  group('the view state', () {
    test('asks for a repaint only when the view leaves what was painted', () {
      final state = SquareViewState();
      var asked = 0;
      state.addListener(() => asked++);
      const bounds = Rect.fromLTWH(0, 0, 2000, 2000);
      state.update(const Rect.fromLTWH(100, 100, 300, 300), bounds);
      expect(asked, 1, reason: 'nothing was painted yet');
      state.painted = const Rect.fromLTWH(0, 0, 600, 600);
      state.update(const Rect.fromLTWH(150, 120, 300, 300), bounds);
      state.update(const Rect.fromLTWH(300, 300, 300, 300), bounds);
      expect(asked, 1);
      state.update(const Rect.fromLTWH(301, 300, 300, 300), bounds);
      expect(asked, 2);
      // A view that sticks out of the canvas is judged by its part inside.
      state.painted = const Rect.fromLTWH(1400, 0, 600, 600);
      state.update(const Rect.fromLTWH(1500, -200, 900, 500), bounds);
      expect(asked, 2);
      // A view wholly outside asks for nothing.
      state.update(const Rect.fromLTWH(0, 3000, 300, 300), bounds);
      expect(asked, 2);
    });
  });

  group('painting only the cells in view', () {
    const view = Rect.fromLTWH(380, 420, 330, 480);
    for (final mode in SquareMode.values) {
      for (final cells in <(int, int?, int?, int?)>[
        // (side, selected, today, focused): inside, outside and the centre.
        (21, 5, 100, 5),
        (21, 441, 2, 441),
        (21, 1, 1, 1),
        (61, 2000, 3, 3000),
      ]) {
        final (side, selected, today, focused) = cells;
        test('${mode.name} $side: the ranged paint is a part of the full '
            'one, and is all of it for the cells in range', () {
          final cache = _cache(mode, side, 40);
          addTearDown(cache.dispose);
          final full = _calls(
            _painter(cache, selected: selected, today: today, focused: focused),
          );
          final state = SquareViewState()..setSilently(view);
          final ranged = _calls(
            _painter(
              cache,
              view: state,
              selected: selected,
              today: today,
              focused: focused,
            ),
          );
          final range = cache.geometry.rangeOf(view, squareViewMargin);
          // Every ranged call is one of the full paint's calls.
          final remaining = [...full];
          for (final call in ranged) {
            expect(
              remaining.remove(call),
              isTrue,
              reason: 'not in the full paint: $call',
            );
          }
          // The cells in range are all there: each has its fill, and each
          // label is a paragraph the full paint also drew.
          final fills = 'paint(${_colors.cellFill},';
          expect(ranged.where((c) => c.contains(fills)).length, range.count);
          expect(full.where((c) => c.contains(fills)).length, side * side);
          final lines = mode == SquareMode.datetime ? 2 : 1;
          expect(
            _count(ranged, 'drawParagraph'),
            greaterThanOrEqualTo(range.count * lines),
          );
          expect(
            _count(ranged, 'drawParagraph'),
            lessThan(_count(full, 'drawParagraph')),
          );
        });
      }
    }

    test('what is selected or focused outside the range is not drawn, and '
        'is drawn when the range reaches it', () {
      final cache = _cache(SquareMode.dates, 61, 40);
      addTearDown(cache.dispose);
      final state = SquareViewState()..setSilently(view);
      // A cell far from the view, selected and focused.
      final far = cache.geometry.numberAt(55, 55);
      final before = _calls(
        _painter(cache, view: state, selected: far, focused: far),
      );
      final plain = _calls(_painter(cache, view: state));
      expect(before.length, plain.length, reason: 'nothing drawn for it');
      state.setSilently(cache.geometry.cellRect(55, 55).inflate(20));
      final after = _calls(
        _painter(cache, view: state, selected: far, focused: far),
      );
      final without = _calls(_painter(cache, view: state));
      expect(after.length, greaterThan(without.length));
    });

    test('a first paint lays out only the cells in range', () {
      var made = 0;
      final cache = SquareLabelCache(
        geometry: SquareGridGeometry(side: 61, cellSize: 40),
        mode: SquareMode.dates,
        anchor: _anchor,
        stepHours: 4,
        zone: FixedOffsetTimeZone(0),
        style: _cellStyle,
        colors: _colors,
        centerInk: _surfaces.text,
        painterFactory: (text, style) {
          made++;
          return TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: TextDirection.ltr,
          )..layout();
        },
      );
      addTearDown(cache.dispose);
      final state = SquareViewState()..setSilently(view);
      _calls(_painter(cache, view: state));
      final range = cache.geometry.rangeOf(view, squareViewMargin);
      // The cells in range, and the few marks.
      expect(made, inInclusiveRange(range.count, range.count + 8));
      // A repaint with a selection lays out nothing more.
      final before = made;
      _calls(_painter(cache, view: state, selected: 100));
      expect(made, before);
    });

    test('with no view the whole grid is painted', () {
      final cache = _cache(SquareMode.numbers, 21, 40);
      addTearDown(cache.dispose);
      final calls = _calls(_painter(cache));
      expect(_count(calls, 'drawParagraph'), greaterThanOrEqualTo(441));
      expect(_count(calls, 'drawRect'), greaterThanOrEqualTo(441 + 2));
    });
  });
}
