import 'dart:typed_data' show ByteData;
import 'dart:ui' as ui;

import 'package:feature_square/src/canvas/square_grid_geometry.dart';
import 'package:feature_square/src/canvas/square_grid_layer.dart';
import 'package:feature_square/src/canvas/square_highlight_layer.dart';
import 'package:feature_square/src/canvas/square_label_cache.dart';
import 'package:feature_square/src/canvas/square_labels_layer.dart';
import 'package:feature_square/src/canvas/square_painter.dart';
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

/// The component sheet's 9 x 9 grid (`components_dark.png`, "Square of Nine
/// cells"), read by row and column from each cell's fill colour: `A` blue,
/// `D` yellow, `E` gray, `.` plain, `C` the centre. The numbers in the sheet
/// were used as a cross-check only. The sheet captions it "16 blue, 16
/// yellow, 16 gray (T-GAN-2)".
const List<String> _sheet = [
  'D.E.A.E.D',
  '.D..A..D.',
  'E.DEAED.E',
  '..EDADE..',
  'AAAACAAAA',
  '..EDADE..',
  'E.DEAED.E',
  '.D..A..D.',
  'D.E.A.E.D',
];

const int _side = 9;
const double _cellSize = 52;

Future<ui.Image> _render(ThemeData theme) async {
  final colors = theme.extension<SquareColors>()!;
  final cache = SquareLabelCache(
    geometry: SquareGridGeometry(side: _side, cellSize: _cellSize),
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
  final recorder = ui.PictureRecorder();
  final size = cache.geometry.gridSize;
  SquarePainter(
    colors: colors,
    surfaces: theme.extension<ZodiannSurfaces>()!,
    labels: cache,
    layers: const [
      SquareGridLayer(),
      SquareHighlightLayer(),
      SquareLabelsLayer(),
    ],
  ).paint(ui.Canvas(recorder), ui.Size.square(size));
  final picture = recorder.endRecording();
  addTearDown(picture.dispose);
  return picture.toImage(size.ceil(), size.ceil());
}

int _pixel(ByteData data, int width, int x, int y) {
  final i = (y * width + x) * 4;
  return (data.getUint8(i) << 16) |
      (data.getUint8(i + 1) << 8) |
      data.getUint8(i + 2);
}

void main() {
  setUpAll(loadCellFonts);

  test('the sheet transcription has 16 blue, 16 yellow and 16 gray', () {
    int count(String c) => _sheet.join().split('').where((x) => x == c).length;
    expect(count('A'), 16);
    expect(count('D'), 16);
    expect(count('E'), 16);
    expect(count('C'), 1);
  });

  test('the sheet agrees with the classifier, cell by cell', () {
    final geometry = SquareGridGeometry(side: _side, cellSize: _cellSize);
    for (var n = 1; n <= _side * _side; n++) {
      final rect = geometry.cellRectFor(n);
      final col = ((rect.left - 1) / (_cellSize + 1)).round();
      final row = ((rect.top - 1) / (_cellSize + 1)).round();
      final expected = switch (classifyHighlight(spiralCell(n))) {
        HighlightCategory.axis => 'A',
        HighlightCategory.diagonal => 'D',
        HighlightCategory.eighth => 'E',
        null => n == 1 ? 'C' : '.',
      };
      expect(_sheet[row][col], expected, reason: 'cell $n (row $row col $col)');
    }
  });

  for (final (name, theme) in [
    ('graphite', ZodiannTheme.graphite),
    ('porcelain', ZodiannTheme.porcelain),
  ]) {
    testWidgets('a rendered 9 x 9 square in $name fills like the sheet', (
      tester,
    ) async {
      final colors = theme.extension<SquareColors>()!;
      final fills = {
        'A': colors.axisFill,
        'D': colors.diagFill,
        'E': colors.eighthFill,
        '.': colors.cellFill,
        // This render leaves out the border layer, so the centre is plain.
        'C': colors.cellFill,
      };
      await tester.runAsync(() async {
        final image = await _render(theme);
        final data = (await image.toByteData())!;
        final geometry = SquareGridGeometry(side: _side, cellSize: _cellSize);
        for (var row = 0; row < _side; row++) {
          for (var col = 0; col < _side; col++) {
            final rect = geometry.cellRect(col, row);
            // A corner of the cell: its text is centred, so it is bare fill.
            final got = _pixel(
              data,
              image.width,
              rect.left.floor() + 3,
              rect.top.floor() + 3,
            );
            expect(
              got,
              fills[_sheet[row][col]]!.toARGB32() & 0xFFFFFF,
              reason: 'row $row col $col (${_sheet[row][col]})',
            );
          }
        }
        image.dispose();
      });
    });
  }
}
