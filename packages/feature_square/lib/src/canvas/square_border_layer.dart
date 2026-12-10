import 'dart:ui' show Color, Paint, RRect, Radius;

import 'package:shared_ui/shared_ui.dart' show SquareColors;

import 'square_layer.dart';

/// The width of one band of a cell's border (MASTER §8.2).
const double squareBorderWidth = 2;

/// The bands of a cell's inset border, outermost first, each
/// [squareBorderWidth] wide; null is a gap, where the cell's own fill shows.
/// Empty for a plain cell.
///
/// The order from the outside in is selected, today, center (D12). A center
/// cell that is also today is a double today border (SQ-7), and selection
/// keeps that double border inside its own line.
List<Color?> squareCellBorder({
  required bool selected,
  required bool today,
  required bool center,
  required SquareColors colors,
}) {
  final inner = <Color?>[
    if (today && center) ...[
      colors.today,
      null,
      colors.today,
    ] else if (today)
      colors.today
    else if (center)
      colors.center,
  ];
  if (!selected) return inner;
  return [colors.selOuter, if (inner.isEmpty) colors.selInner else ...inner];
}

/// The cells' inset borders: the selected cell, today and the center
/// (SQ-7, SQ-16). It paints above the fills and below the text and the marks.
///
/// A cell number outside the square draws nothing: today is often beyond it.
final class SquareBorderLayer implements SquareLayer {
  /// The border layer.
  const SquareBorderLayer();

  @override
  void paint(SquareDrawing drawing) {
    final side = drawing.geometry.side;
    final selected = drawing.selectedCell;
    final today = drawing.todayCell;
    for (final n in {1, ?selected, ?today}) {
      if (n < 1 || n > side * side) continue;
      final rect = drawing.geometry.cellRectFor(n);
      final bands = squareCellBorder(
        selected: n == selected,
        today: n == today,
        center: n == 1,
        colors: drawing.colors,
      );
      for (var i = 0; i < bands.length; i++) {
        final color = bands[i];
        if (color == null) continue;
        // A filled ring, not a stroke, so each pixel is exactly its colour.
        // Not anti-aliased: at a fractional pixel ratio two smoothed edges
        // would let the cell's fill show between the bands.
        drawing.canvas.drawDRRect(
          RRect.fromRectAndRadius(
            rect.deflate(i * squareBorderWidth),
            Radius.zero,
          ),
          RRect.fromRectAndRadius(
            rect.deflate((i + 1) * squareBorderWidth),
            Radius.zero,
          ),
          Paint()
            ..color = color
            ..isAntiAlias = false,
        );
      }
    }
  }
}
