import 'package:feature_square/src/canvas/square_grid_geometry.dart';
import 'package:feature_square/src/canvas/square_grid_layer.dart';
import 'package:feature_square/src/canvas/square_highlight_layer.dart';
import 'package:feature_square/src/canvas/square_highlight_style.dart';
import 'package:feature_square/src/canvas/square_label_cache.dart';
import 'package:feature_square/src/canvas/square_labels_layer.dart';
import 'package:feature_square/src/canvas/square_layer.dart';
import 'package:feature_square/src/canvas/square_painter.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show
        FixedOffsetTimeZone,
        HighlightCategory,
        OffsetDateTime,
        SquareMode,
        classifyHighlight,
        spiralCell;
import 'package:material_ui/material_ui.dart' show ThemeData;
import 'package:shared_ui/shared_ui.dart';

import '../support/load_cell_fonts.dart';

final ThemeData _theme = ZodiannTheme.graphite;
final SquareColors _colors = _theme.extension<SquareColors>()!;
final ZodiannSurfaces _surfaces = _theme.extension<ZodiannSurfaces>()!;

final class _Recording extends TestRecordingCanvas {
  Iterable<RecordedInvocation> named(Symbol name) =>
      invocations.where((r) => r.invocation.memberName == name);
}

SquareLabelCache _cache(int side) => SquareLabelCache(
  geometry: SquareGridGeometry(side: side, cellSize: 52),
  mode: SquareMode.numbers,
  anchor: OffsetDateTime(DateTime.utc(2022, 1, 4), 0),
  stepHours: 4,
  zone: FixedOffsetTimeZone(0),
  style: _theme.extension<ZodiannTextStyles>()!.cell.copyWith(
    color: _colors.cellInk,
  ),
  colors: _colors,
  centerInk: _surfaces.text,
);

SquareDrawing _drawing(Canvas canvas, SquareLabelCache cache) => SquareDrawing(
  canvas: canvas,
  geometry: cache.geometry,
  colors: _colors,
  surfaces: _surfaces,
  labels: cache,
);

void main() {
  setUpAll(loadCellFonts);

  group('highlight layer', () {
    test('fills each highlighted cell once, in its category colour', () {
      final cache = _cache(9);
      addTearDown(cache.dispose);
      final canvas = _Recording();
      const SquareHighlightLayer().paint(_drawing(canvas, cache));
      final rects = canvas.named(#drawRect).toList();
      expect(rects, hasLength(48));
      var at = 0;
      for (var n = 1; n <= 81; n++) {
        final category = classifyHighlight(spiralCell(n));
        if (category == null) continue;
        final call = rects[at++].invocation.positionalArguments;
        expect(call[0], cache.geometry.cellRectFor(n), reason: 'cell $n');
        expect(
          (call[1] as Paint).color.toARGB32(),
          squareHighlightFill(category, _colors).toARGB32(),
          reason: 'cell $n',
        );
      }
    });

    test('9 x 9: 16 axis, 16 diagonal, 16 eighth fills', () {
      final cache = _cache(9);
      addTearDown(cache.dispose);
      final canvas = _Recording();
      const SquareHighlightLayer().paint(_drawing(canvas, cache));
      int of(Color c) => canvas
          .named(#drawRect)
          .where(
            (r) =>
                (r.invocation.positionalArguments[1] as Paint).color
                    .toARGB32() ==
                c.toARGB32(),
          )
          .length;
      expect(of(_colors.axisFill), 16);
      expect(of(_colors.diagFill), 16);
      expect(of(_colors.eighthFill), 16);
    });

    test('the centre and plain cells are not drawn', () {
      final cache = _cache(9);
      addTearDown(cache.dispose);
      final canvas = _Recording();
      const SquareHighlightLayer().paint(_drawing(canvas, cache));
      final rects = [
        for (final r in canvas.named(#drawRect))
          r.invocation.positionalArguments[0] as Rect,
      ];
      expect(rects, isNot(contains(cache.geometry.cellRectFor(1))));
      for (var n = 1; n <= 81; n++) {
        if (classifyHighlight(spiralCell(n)) == null) {
          expect(rects, isNot(contains(cache.geometry.cellRectFor(n))));
        }
      }
    });

    test('painted between the grid and the text', () {
      final cache = _cache(9);
      addTearDown(cache.dispose);
      final canvas = _Recording();
      SquarePainter(
        colors: _colors,
        surfaces: _surfaces,
        labels: cache,
        layers: const [
          SquareGridLayer(),
          SquareHighlightLayer(),
          SquareLabelsLayer(),
        ],
      ).paint(canvas, Size.square(cache.geometry.gridSize));
      final calls = canvas.invocations.map((r) => r.invocation).toList();
      int firstWhere(bool Function(Invocation) t) => calls.indexWhere(t);
      bool isFill(Invocation i, Color c) =>
          i.memberName == #drawRect &&
          (i.positionalArguments[1] as Paint).color.toARGB32() == c.toARGB32();
      final lastPlain = calls.lastIndexWhere(
        (i) => isFill(i, _colors.cellFill),
      );
      final firstAxis = firstWhere((i) => isFill(i, _colors.axisFill));
      final firstText = firstWhere((i) => i.memberName == #drawParagraph);
      expect(lastPlain, lessThan(firstAxis));
      expect(firstAxis, lessThan(firstText));
    });
  });

  test('every category has a fill and an ink', () {
    for (final c in HighlightCategory.values) {
      expect(squareHighlightFill(c, _colors), isNot(_colors.cellFill));
      expect(squareHighlightInk(c, _colors), isNot(_colors.cellInk));
    }
  });
}
