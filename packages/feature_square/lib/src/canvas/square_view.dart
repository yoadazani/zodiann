import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart' show ChangeNotifier, immutable;

import 'square_grid_geometry.dart';

/// How many cells beyond the view the painter lays out and paints on each
/// side, so a scroll of up to that many cells replays the picture it has
/// (ZOD-NFR-005).
const int squareViewMargin = 1;

/// A rectangle of cells, by column and row, both ends included.
@immutable
final class SquareCellRange {
  /// A range; every end is a valid column or row of the square.
  const SquareCellRange({
    required this.colMin,
    required this.colMax,
    required this.rowMin,
    required this.rowMax,
  });

  /// The first column.
  final int colMin;

  /// The last column.
  final int colMax;

  /// The first row.
  final int rowMin;

  /// The last row.
  final int rowMax;

  /// The number of cells.
  int get count => (colMax - colMin + 1) * (rowMax - rowMin + 1);

  @override
  bool operator ==(Object other) =>
      other is SquareCellRange &&
      other.colMin == colMin &&
      other.colMax == colMax &&
      other.rowMin == rowMin &&
      other.rowMax == rowMax;

  @override
  int get hashCode => Object.hash(colMin, colMax, rowMin, rowMax);

  /// The pixels the range's cells cover in [geometry]; at an edge of the
  /// square that includes the border.
  Rect pixels(SquareGridGeometry geometry) {
    final first = geometry.cellRect(colMin, rowMin);
    final last = geometry.cellRect(colMax, rowMax);
    final end = geometry.side - 1;
    return Rect.fromLTRB(
      colMin == 0 ? 0 : first.left,
      rowMin == 0 ? 0 : first.top,
      colMax == end ? geometry.gridSize : last.right,
      rowMax == end ? geometry.gridSize : last.bottom,
    );
  }

  @override
  String toString() => 'SquareCellRange($colMin..$colMax, $rowMin..$rowMax)';
}

/// The part of the canvas that is in view, and the part the picture was last
/// drawn for. The canvas's painter reads [view] when it paints and records
/// what it painted in [painted]; the scroll listeners call [update], which
/// asks the painter to repaint only when the view has left [painted].
final class SquareViewState extends ChangeNotifier {
  Rect? _view;

  /// The view, in the canvas's pixels, or null when it is not known (the
  /// whole grid is then painted).
  Rect? get view => _view;

  /// The pixels the last paint covered, or null before the first paint.
  Rect? painted;

  /// Sets the view without asking for a repaint; the painter that is about
  /// to paint reads it.
  void setSilently(Rect? view) => _view = view;

  /// Sets the view, limited to [bounds] (the canvas), and asks the painter to
  /// repaint if it is not inside what was last painted.
  void update(Rect? view, Rect bounds) {
    if (view == null) {
      _view = null;
      return;
    }
    final inside = view.intersect(bounds);
    _view = view;
    if (inside.width < 0 || inside.height < 0) return;
    final done = painted;
    if (done == null ||
        inside.left < done.left ||
        inside.top < done.top ||
        inside.right > done.right ||
        inside.bottom > done.bottom) {
      notifyListeners();
    }
  }
}
