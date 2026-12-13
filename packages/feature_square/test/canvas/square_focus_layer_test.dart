import 'package:feature_square/feature_square.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, OffsetDateTime, SquareMode;
import 'package:material_ui/material_ui.dart' show ThemeData;
import 'package:shared_ui/shared_ui.dart';

SquareLabelCache _cache(ThemeData theme, {int side = 9, double cellSize = 40}) {
  final colors = theme.extension<SquareColors>()!;
  final cache = SquareLabelCache(
    geometry: SquareGridGeometry(side: side, cellSize: cellSize),
    mode: SquareMode.numbers,
    anchor: OffsetDateTime(DateTime.utc(2022, 1, 4), 0),
    stepHours: 4,
    zone: FixedOffsetTimeZone(0),
    style: theme.extension<ZodiannTextStyles>()!.cell.copyWith(
      color: colors.cellInk,
    ),
    colors: colors,
    centerInk: theme.extension<ZodiannSurfaces>()!.text,
  );
  addTearDown(cache.dispose);
  return cache;
}

/// The bands the layer drew for [focusedCell]: outer rect, inner rect, paint.
List<({Rect outer, Rect inner, Paint paint})> _bands(
  int? focusedCell, {
  ThemeData? theme,
  double cellSize = 40,
}) {
  final t = theme ?? ZodiannTheme.graphite;
  final cache = _cache(t, cellSize: cellSize);
  final canvas = TestRecordingCanvas();
  const SquareFocusLayer().paint(
    SquareDrawing(
      canvas: canvas,
      geometry: cache.geometry,
      colors: t.extension<SquareColors>()!,
      surfaces: t.extension<ZodiannSurfaces>()!,
      labels: cache,
      focusedCell: focusedCell,
    ),
  );
  return [
    for (final r in canvas.invocations)
      if (r.invocation.memberName == #drawDRRect)
        (
          outer: (r.invocation.positionalArguments[0] as RRect).outerRect,
          inner: (r.invocation.positionalArguments[1] as RRect).outerRect,
          paint: r.invocation.positionalArguments[2] as Paint,
        ),
  ];
}

void main() {
  final themes = {
    'graphite': ZodiannTheme.graphite,
    'porcelain': ZodiannTheme.porcelain,
  };

  for (final MapEntry(key: name, value: theme) in themes.entries) {
    test('$name: draws the ring around the focused cell', () {
      final rect = SquareGridGeometry(side: 9, cellSize: 40).cellRectFor(5);
      final band = _bands(5, theme: theme).single;
      expect(band.inner, rect);
      expect(band.outer, rect.inflate(2));
      expect(
        band.paint.color.toARGB32(),
        theme.extension<ZodiannSurfaces>()!.focus.toARGB32(),
      );
      expect(band.paint.isAntiAlias, isFalse);
    });

    test('$name: the focus colour is the selected border colour', () {
      expect(
        theme.extension<ZodiannSurfaces>()!.focus,
        theme.extension<SquareColors>()!.selOuter,
      );
    });
  }

  test('the ring stays outside the focused cell and at most 1 px inside a '
      'neighbour', () {
    for (final cellSize in [30.0, 40.0, 46.0, 58.0]) {
      final g = SquareGridGeometry(side: 9, cellSize: cellSize);
      // The centre, an inner cell, an edge cell and a corner of a 9 × 9.
      for (final n in [1, 5, 74, 73]) {
        final rect = g.cellRectFor(n);
        final band = _bands(n, cellSize: cellSize).single;
        expect(band.inner, rect, reason: 'the cell itself is untouched');
        for (var other = 1; other <= 81; other++) {
          if (other == n) continue;
          expect(
            band.outer.overlaps(g.cellRectFor(other).deflate(1)),
            isFalse,
            reason: 'cell $other beside $n at $cellSize',
          );
        }
        expect(band.outer.left, greaterThanOrEqualTo(-1));
        expect(band.outer.right, lessThanOrEqualTo(g.gridSize + 1));
      }
    }
  });

  test('draws nothing for no focused cell or one outside the square', () {
    expect(_bands(null), isEmpty);
    expect(_bands(0), isEmpty);
    expect(_bands(82), isEmpty);
  });

  test('a change of focused cell repaints', () {
    final cache = _cache(ZodiannTheme.graphite);
    SquarePainter painter(int? focused) => SquarePainter(
      colors: ZodiannTheme.graphite.extension<SquareColors>()!,
      surfaces: ZodiannTheme.graphite.extension<ZodiannSurfaces>()!,
      labels: cache,
      layers: const [SquareFocusLayer()],
      focusedCell: focused,
    );
    expect(painter(5).shouldRepaint(painter(null)), isTrue);
    expect(painter(5).shouldRepaint(painter(6)), isTrue);
    expect(painter(5).shouldRepaint(painter(5)), isFalse);
  });
}
