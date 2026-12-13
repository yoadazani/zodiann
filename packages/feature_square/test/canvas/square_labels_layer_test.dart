import 'dart:typed_data' show ByteData;
import 'dart:ui' as ui;

import 'package:feature_square/src/canvas/square_border_layer.dart';
import 'package:feature_square/src/canvas/square_grid_geometry.dart';
import 'package:feature_square/src/canvas/square_grid_layer.dart';
import 'package:feature_square/src/canvas/square_label_cache.dart';
import 'package:feature_square/src/canvas/square_labels_layer.dart';
import 'package:feature_square/src/canvas/square_painter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, OffsetDateTime, SquareMode;
import 'package:material_ui/material_ui.dart' show ThemeData;
import 'package:shared_ui/shared_ui.dart';

import '../support/load_cell_fonts.dart';

/// A phone's date cell, and the cell that reads `13.12.26` from this anchor:
/// 31.10.2026 plus 43 days.
const double _cellSize = 44;
const int _cell = 44;

final ThemeData _theme = ZodiannTheme.graphite;
final SquareColors _colors = _theme.extension<SquareColors>()!;

SquareLabelCache _cache() {
  final cache = SquareLabelCache(
    geometry: SquareGridGeometry(side: 9, cellSize: _cellSize),
    mode: SquareMode.dates,
    anchor: OffsetDateTime(DateTime.utc(2026, 10, 31), 0),
    stepHours: 4,
    zone: FixedOffsetTimeZone(0),
    style: _theme.extension<ZodiannTextStyles>()!.cell.copyWith(
      color: _colors.cellInk,
      fontSize: 11,
    ),
    colors: _colors,
    centerInk: _theme.extension<ZodiannSurfaces>()!.text,
  );
  addTearDown(cache.dispose);
  return cache;
}

Future<({ByteData data, int width})> _render(
  WidgetTester tester,
  SquareLabelCache cache, {
  int? selectedCell,
  int? todayCell,
}) async {
  final recorder = ui.PictureRecorder();
  final size = cache.geometry.gridSize;
  SquarePainter(
    colors: _colors,
    surfaces: _theme.extension<ZodiannSurfaces>()!,
    labels: cache,
    layers: const [SquareGridLayer(), SquareBorderLayer(), SquareLabelsLayer()],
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
  return (data: data, width: size.ceil());
}

int _pixel(({ByteData data, int width}) image, int x, int y) {
  final i = (y * image.width + x) * 4;
  return (image.data.getUint8(i) << 16) |
      (image.data.getUint8(i + 1) << 8) |
      image.data.getUint8(i + 2);
}

void main() {
  setUpAll(loadCellFonts);

  testWidgets('a date stays inside the rings of a selected today cell', (
    tester,
  ) async {
    final cache = _cache();
    expect(cache.entries[_cell - 1].primary.plainText, '13.12.26');
    // Two rings of 2 px on each side; unfitted, the date would run over them.
    expect(cache.entries[_cell - 1].primary.width, greaterThan(_cellSize - 8));
    final image = await _render(
      tester,
      cache,
      selectedCell: _cell,
      todayCell: _cell,
    );
    final rect = cache.geometry.cellRectFor(_cell);
    final rings = {
      _colors.selOuter.toARGB32() & 0xFFFFFF,
      _colors.today.toARGB32() & 0xFFFFFF,
    };
    for (var y = rect.top.toInt(); y < rect.bottom.toInt(); y++) {
      for (var x = rect.left.toInt(); x < rect.right.toInt(); x++) {
        final inside =
            x >= rect.left + 4 &&
            x < rect.right - 4 &&
            y >= rect.top + 4 &&
            y < rect.bottom - 4;
        if (inside) continue;
        expect(rings, contains(_pixel(image, x, y)), reason: '$x,$y');
      }
    }
  });

  testWidgets('a date in a plain cell still uses the whole cell', (
    tester,
  ) async {
    final cache = _cache();
    final image = await _render(tester, cache);
    final rect = cache.geometry.cellRectFor(_cell);
    final fill = _pixel(image, rect.left.toInt(), rect.top.toInt());
    final inked = [
      for (var y = rect.top.toInt(); y < rect.bottom.toInt(); y++)
        for (var x = rect.left.toInt(); x < rect.left.toInt() + 4; x++)
          if (_pixel(image, x, y) != fill) x,
    ];
    expect(inked, isNotEmpty);
  });
}
