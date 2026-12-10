import 'dart:typed_data' show ByteData;
import 'dart:ui' as ui;

import 'package:feature_square/src/canvas/square_border_layer.dart';
import 'package:feature_square/src/canvas/square_grid_geometry.dart';
import 'package:feature_square/src/canvas/square_grid_layer.dart';
import 'package:feature_square/src/canvas/square_highlight_layer.dart';
import 'package:feature_square/src/canvas/square_label_cache.dart';
import 'package:feature_square/src/canvas/square_layer.dart';
import 'package:feature_square/src/canvas/square_painter.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show
        FixedOffsetTimeZone,
        OffsetDateTime,
        SquareMode,
        classifyHighlight,
        spiralCell;
import 'package:material_ui/material_ui.dart' show ThemeData;
import 'package:shared_ui/shared_ui.dart';

import '../support/load_cell_fonts.dart';

const double _cellSize = 52;

/// An axis cell, and the first cell with no highlight.
const int _axisCell = 2;
const int _plainCell = 26;

/// MASTER §2.2, written out so the tests do not read the tokens they check.
typedef _Literals = ({
  int center,
  int today,
  int selOuter,
  int selInner,
  int cellFill,
  int axisFill,
});

const _Literals _dark = (
  center: 0xF5A524,
  today: 0x2DD4BF,
  selOuter: 0xFFFFFF,
  selInner: 0x08080A,
  cellFill: 0x0E0E11,
  axisFill: 0x16305A,
);

const _Literals _light = (
  center: 0xD97706,
  today: 0x0E9F8E,
  selOuter: 0x0B0C0E,
  selInner: 0xFFFFFF,
  cellFill: 0xFFFFFF,
  axisFill: 0xDCE8FF,
);

SquareLabelCache _cache(ThemeData theme, {int side = 9}) {
  final colors = theme.extension<SquareColors>()!;
  final cache = SquareLabelCache(
    geometry: SquareGridGeometry(side: side, cellSize: _cellSize),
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

/// The grid, the fills and the borders (no text) of a 9 x 9 square, as pixels.
Future<({ByteData data, int width, SquareGridGeometry geometry})> _render(
  WidgetTester tester,
  ThemeData theme, {
  int? selectedCell,
  int? todayCell,
}) async {
  final cache = _cache(theme);
  final recorder = ui.PictureRecorder();
  final size = cache.geometry.gridSize;
  SquarePainter(
    colors: theme.extension<SquareColors>()!,
    surfaces: theme.extension<ZodiannSurfaces>()!,
    labels: cache,
    layers: const [
      SquareGridLayer(),
      SquareHighlightLayer(),
      SquareBorderLayer(),
    ],
    selectedCell: selectedCell,
    todayCell: todayCell,
  ).paint(ui.Canvas(recorder), ui.Size.square(size));
  final picture = recorder.endRecording();
  addTearDown(picture.dispose);
  final data = (await tester.runAsync(() async {
    final image = await picture.toImage(size.ceil(), size.ceil());
    final bytes = await image.toByteData();
    image.dispose();
    return bytes;
  }))!;
  return (data: data, width: size.ceil(), geometry: cache.geometry);
}

int _pixel(ByteData data, int width, int x, int y) {
  final i = (y * width + x) * 4;
  return (data.getUint8(i) << 16) |
      (data.getUint8(i + 1) << 8) |
      data.getUint8(i + 2);
}

String _hex(int rgb) => rgb.toRadixString(16).padLeft(6, '0');

/// The cells the layer painted on, one entry per band drawn.
List<int> _bandCells({int side = 9, int? selectedCell, int? todayCell}) {
  final cache = _cache(ZodiannTheme.graphite, side: side);
  final canvas = TestRecordingCanvas();
  const SquareBorderLayer().paint(
    SquareDrawing(
      canvas: canvas,
      geometry: cache.geometry,
      colors: ZodiannTheme.graphite.extension<SquareColors>()!,
      surfaces: ZodiannTheme.graphite.extension<ZodiannSurfaces>()!,
      labels: cache,
      selectedCell: selectedCell,
      todayCell: todayCell,
    ),
  );
  return [
    for (final r in canvas.invocations)
      if (r.invocation.memberName == #drawDRRect)
        [for (var n = 1; n <= side * side; n++) n].singleWhere(
          (n) => cache.geometry
              .cellRectFor(n)
              .contains((r.invocation.positionalArguments[0] as RRect).center),
        ),
  ];
}

void main() {
  setUpAll(loadCellFonts);

  group('rendered borders', () {
    for (final (name, theme, c) in [
      ('graphite', ZodiannTheme.graphite, _dark),
      ('porcelain', ZodiannTheme.porcelain, _light),
    ]) {
      final rows = <(String, int, bool, bool, List<int?>)>[
        ('center', 1, false, false, [c.center]),
        ('today', _axisCell, false, true, [c.today]),
        ('today on a plain cell', _plainCell, false, true, [c.today]),
        ('today center', 1, false, true, [c.today, null, c.today]),
        ('selected', _axisCell, true, false, [c.selOuter, c.selInner]),
        ('selected today', _axisCell, true, true, [c.selOuter, c.today]),
        ('selected center', 1, true, false, [c.selOuter, c.center]),
        (
          'selected today center',
          1,
          true,
          true,
          [c.selOuter, c.today, null, c.today],
        ),
      ];
      for (final (state, n, selected, today, bands) in rows) {
        testWidgets('$name: $state, every band on all four sides', (
          tester,
        ) async {
          final image = await _render(
            tester,
            theme,
            selectedCell: selected ? n : null,
            todayCell: today ? n : null,
          );
          final rect = image.geometry.cellRectFor(n);
          final fill = n == _axisCell ? c.axisFill : c.cellFill;
          final left = rect.left.toInt();
          final top = rect.top.toInt();
          final right = rect.right.toInt();
          final bottom = rect.bottom.toInt();
          final midX = rect.center.dx.toInt();
          final midY = rect.center.dy.toInt();
          void at(int d, int expected) {
            for (final (side, x, y) in [
              ('left', left + d, midY),
              ('right', right - 1 - d, midY),
              ('top', midX, top + d),
              ('bottom', midX, bottom - 1 - d),
            ]) {
              expect(
                _hex(_pixel(image.data, image.width, x, y)),
                _hex(expected),
                reason: '$side, $d px in',
              );
            }
          }

          for (var i = 0; i <= bands.length; i++) {
            // One step past the last band is the cell's own fill.
            final expected = i < bands.length ? bands[i] ?? fill : fill;
            at(2 * i, expected);
            at(2 * i + 1, expected);
          }
        });
      }

      testWidgets('$name: the three-state border has square corners', (
        tester,
      ) async {
        final image = await _render(
          tester,
          theme,
          selectedCell: 1,
          todayCell: 1,
        );
        final rect = image.geometry.cellRectFor(1);
        final bands = [c.selOuter, c.today, c.cellFill, c.today];
        for (var i = 0; i < bands.length; i++) {
          expect(
            _hex(
              _pixel(
                image.data,
                image.width,
                rect.left.toInt() + 2 * i,
                rect.top.toInt() + 2 * i,
              ),
            ),
            _hex(bands[i]),
            reason: 'corner of band $i',
          );
        }
      });
    }

    // At a phone's fractional pixel ratio a band edge falls inside a device
    // pixel. Two anti-aliased rings there would let the cell's fill through.
    testWidgets('no fill shows between two bands at a fractional scale', (
      tester,
    ) async {
      const scale = 2.625;
      final theme = ZodiannTheme.graphite;
      final cache = _cache(theme);
      final recorder = ui.PictureRecorder();
      SquarePainter(
        colors: theme.extension<SquareColors>()!,
        surfaces: theme.extension<ZodiannSurfaces>()!,
        labels: cache,
        layers: const [
          SquareGridLayer(),
          SquareHighlightLayer(),
          SquareBorderLayer(),
        ],
        selectedCell: _axisCell,
        todayCell: _axisCell,
      ).paint(
        ui.Canvas(recorder)..scale(scale),
        ui.Size.square(cache.geometry.gridSize),
      );
      final picture = recorder.endRecording();
      addTearDown(picture.dispose);
      final width = (cache.geometry.gridSize * scale).ceil();
      final data = (await tester.runAsync(() async {
        final image = await picture.toImage(width, width);
        final bytes = await image.toByteData();
        image.dispose();
        return bytes;
      }))!;
      final rect = cache.geometry.cellRectFor(_axisCell);
      final y = (rect.center.dy * scale).floor();
      // The device pixels wholly inside the two bands, left and right.
      for (final (from, to) in [
        (rect.left, rect.left + 4),
        (rect.right - 4, rect.right),
      ]) {
        for (var x = (from * scale).ceil(); x < (to * scale).floor(); x++) {
          expect(
            _hex(_pixel(data, width, x, y)),
            anyOf(_hex(_dark.selOuter), _hex(_dark.today)),
            reason: 'device pixel $x',
          );
        }
      }
    });

    test('the cells the rows use are what the rows say', () {
      expect(classifyHighlight(spiralCell(_axisCell)), isNotNull);
      expect(classifyHighlight(spiralCell(_plainCell)), isNull);
    });
  });

  group('which cells get a border', () {
    test('with nothing selected and no today, only the center', () {
      expect(_bandCells(side: 61), [1]);
    });

    test('the selected cell, today and the center', () {
      expect(
        _bandCells(selectedCell: 5, todayCell: 7),
        unorderedEquals([1, 5, 5, 7]),
      );
    });

    test('a selected cell that is today is drawn once, with two bands', () {
      expect(
        _bandCells(selectedCell: 5, todayCell: 5),
        unorderedEquals([1, 5, 5]),
      );
    });

    test('a today outside the square draws nothing and does not throw', () {
      expect(_bandCells(todayCell: 500), [1]);
      expect(_bandCells(todayCell: 0), [1]);
    });

    test('a selection outside the square draws nothing', () {
      expect(_bandCells(selectedCell: 82), [1]);
    });
  });

  group('squareCellBorder', () {
    for (final (name, theme) in [
      ('graphite', ZodiannTheme.graphite),
      ('porcelain', ZodiannTheme.porcelain),
    ]) {
      final c = theme.extension<SquareColors>()!;
      for (final (state, selected, today, center, bands) in [
        ('plain', false, false, false, <Object?>[]),
        ('center', false, false, true, [c.center]),
        ('today', false, true, false, [c.today]),
        ('today center', false, true, true, [c.today, null, c.today]),
        ('selected', true, false, false, [c.selOuter, c.selInner]),
        ('selected today', true, true, false, [c.selOuter, c.today]),
        ('selected center', true, false, true, [c.selOuter, c.center]),
        (
          'selected today center',
          true,
          true,
          true,
          [c.selOuter, c.today, null, c.today],
        ),
      ]) {
        test('$name: $state', () {
          expect(
            squareCellBorder(
              selected: selected,
              today: today,
              center: center,
              colors: c,
            ),
            bands,
          );
        });
      }
    }
  });
}
