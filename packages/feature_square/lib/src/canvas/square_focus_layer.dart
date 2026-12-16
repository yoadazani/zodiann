import 'dart:ui' show Paint, RRect, Radius;

import 'package:shared_ui/shared_ui.dart' show ZodiannStates;

import 'square_layer.dart';

/// The keyboard focus indicator (ZOD-SQR-011): a band in the `focus` colour
/// around the focused cell's outer edge, over the grid line and 1 px of each
/// neighbour's fill. It paints under every cell's borders, text and marks, so
/// it covers none of them.
///
/// `focus` is the selected border's colour, so on the selected cell it reads as
/// that border growing outward.
final class SquareFocusLayer implements SquareLayer {
  /// The focus layer.
  const SquareFocusLayer();

  @override
  void paint(SquareDrawing drawing) {
    final n = drawing.focusedCell;
    final side = drawing.geometry.side;
    if (n == null || n < 1 || n > side * side) return;
    final rect = drawing.geometry.cellRectFor(n);
    if (!drawing.shows(rect.inflate(ZodiannStates.focusRingWidth))) return;
    drawing.canvas.drawDRRect(
      RRect.fromRectAndRadius(
        rect.inflate(ZodiannStates.focusRingWidth),
        Radius.zero,
      ),
      RRect.fromRectAndRadius(rect, Radius.zero),
      // Not anti-aliased, so each pixel is exactly the colour.
      Paint()
        ..color = drawing.surfaces.focus
        ..isAntiAlias = false,
    );
  }
}
