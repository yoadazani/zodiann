import 'dart:ui' show Paint;

import 'square_highlight_style.dart';
import 'square_layer.dart';

/// The highlight fills: each highlighted cell in its category's `-fill`
/// colour (SQ-12 to SQ-15). Plain cells and the centre keep the `cell-fill`
/// the grid layer gave them. It paints above the grid and below the text.
final class SquareHighlightLayer implements SquareLayer {
  /// The highlight layer.
  const SquareHighlightLayer();

  @override
  void paint(SquareDrawing drawing) {
    final entries = drawing.labels.entries;
    for (var i = 0; i < entries.length; i++) {
      final category = entries[i].highlight;
      if (category == null) continue;
      drawing.canvas.drawRect(
        drawing.geometry.cellRectFor(i + 1),
        Paint()..color = squareHighlightFill(category, drawing.colors),
      );
    }
  }
}
