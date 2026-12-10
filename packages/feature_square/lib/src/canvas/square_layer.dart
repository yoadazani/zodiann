import 'dart:ui' show Canvas;

import 'package:shared_ui/shared_ui.dart' show SquareColors, ZodiannSurfaces;

import 'square_grid_geometry.dart';
import 'square_label_cache.dart';

/// Everything a layer needs for one paint pass. Layers read no provider and
/// hold no colour literal (ARCH-7).
final class SquareDrawing {
  /// A drawing context for one paint pass.
  const SquareDrawing({
    required this.canvas,
    required this.geometry,
    required this.colors,
    required this.surfaces,
    required this.labels,
  });

  /// The canvas to draw on, in the grid's own coordinates (origin at the
  /// top-left corner of the border).
  final Canvas canvas;

  /// Where each cell is.
  final SquareGridGeometry geometry;

  /// The cell colours (MASTER §2.2).
  final SquareColors colors;

  /// The theme's surface colours (`line` is the outer border).
  final ZodiannSurfaces surfaces;

  /// The cells' text, laid out.
  final SquareLabelCache labels;
}

/// One paint step of the square's single canvas (ARCH-5). The painter runs
/// its layers in order, bottom first; later tasks add fills, borders and
/// marks as further layers.
abstract interface class SquareLayer {
  /// Paints this layer into [drawing]'s canvas.
  void paint(SquareDrawing drawing);
}
