import 'dart:ui' show Paint, PaintingStyle, Rect;

import 'square_grid_geometry.dart';
import 'square_layer.dart';

/// The grid itself: the 1 px `cell-line` gaps, every cell in `cell-fill`, and
/// the 1 px `line` outer border (MASTER §8.2).
final class SquareGridLayer implements SquareLayer {
  /// The grid layer.
  const SquareGridLayer();

  @override
  void paint(SquareDrawing drawing) {
    final g = drawing.geometry;
    final canvas = drawing.canvas;
    final whole = Rect.fromLTWH(0, 0, g.gridSize, g.gridSize);
    // The gaps show the background, so it is drawn first, in the gap colour.
    canvas.drawRect(whole, Paint()..color = drawing.colors.cellLine);
    final fill = Paint()..color = drawing.colors.cellFill;
    final cells = drawing.range;
    for (
      var row = cells?.rowMin ?? 0;
      row <= (cells?.rowMax ?? g.side - 1);
      row++
    ) {
      for (
        var col = cells?.colMin ?? 0;
        col <= (cells?.colMax ?? g.side - 1);
        col++
      ) {
        canvas.drawRect(g.cellRect(col, row), fill);
      }
    }
    canvas.drawRect(
      whole.deflate(squareLineWidth / 2),
      Paint()
        ..color = drawing.surfaces.line
        ..style = PaintingStyle.stroke
        ..strokeWidth = squareLineWidth,
    );
  }
}
