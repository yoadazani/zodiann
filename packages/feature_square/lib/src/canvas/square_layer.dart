import 'dart:ui' show Canvas, Rect;

import 'package:shared_ui/shared_ui.dart' show SquareColors, ZodiannSurfaces;

import 'square_grid_geometry.dart';
import 'square_label_cache.dart';
import 'square_view.dart';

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
    this.selectedCell,
    this.todayCell,
    this.focusedCell,
    this.range,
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

  /// The selected cell's number, if any.
  final int? selectedCell;

  /// Today's cell number, if any; it may lie outside the square.
  final int? todayCell;

  /// The cell with the keyboard focus, if any.
  final int? focusedCell;

  /// The cells to paint (the ones in view and a margin), or null for every
  /// cell.
  final SquareCellRange? range;

  /// The numbers of the cells to paint, in ascending order.
  Iterable<int> get cellNumbers {
    final cells = range;
    final side = geometry.side;
    if (cells == null) return Iterable<int>.generate(side * side, (i) => i + 1);
    return [
      for (var row = cells.rowMin; row <= cells.rowMax; row++)
        for (var col = cells.colMin; col <= cells.colMax; col++)
          geometry.numberAt(col, row),
    ]..sort();
  }

  /// Whether [area] meets what is painted: a single cell's border or ring is
  /// drawn only if it does.
  bool shows(Rect area) {
    final cells = range;
    return cells == null || area.overlaps(cells.pixels(geometry));
  }
}

/// One paint step of the square's single canvas (ARCH-5). The painter runs
/// its layers in order, bottom first; later tasks add fills, borders and
/// marks as further layers.
abstract interface class SquareLayer {
  /// Paints this layer into [drawing]'s canvas.
  void paint(SquareDrawing drawing);
}
