import 'dart:ui' show Offset;

import 'square_highlight_style.dart';
import 'square_layer.dart';

/// The non-colour marks (NFR-X4): `+` on axis cells and `×` on diagonal cells,
/// in each cell's top-right corner, in both languages (SQ-21). It paints above
/// the text.
final class SquareMarksLayer implements SquareLayer {
  /// The marks layer.
  const SquareMarksLayer();

  @override
  void paint(SquareDrawing drawing) {
    for (final n in drawing.cellNumbers) {
      final category = drawing.labels.highlightOf(n);
      if (category == null) continue;
      final mark = drawing.labels.markFor(category);
      if (mark == null) continue;
      final rect = drawing.geometry.cellRectFor(n);
      mark.paint(
        drawing.canvas,
        Offset(
          rect.right - squareMarkRight - mark.width,
          rect.top + squareMarkTop,
        ),
      );
    }
  }
}
