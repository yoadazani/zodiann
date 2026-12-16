import 'dart:ui' show Offset, Rect;
import 'dart:math' as math;

import 'square_view.dart' show SquareCellRange;

import 'package:gann_core/gann_core.dart'
    show SquareConfig, spiralCell, spiralNumberAt;

/// The width of the gap between cells and of the outer border: 1 px each
/// (MASTER §8.2; `kit.css` `.sq`).
const double squareLineWidth = 1;

/// Where each cell of the square sits on the canvas (pure geometry).
///
/// [cellSize] is the side of a cell's own area, as the kit's
/// `grid-template-columns: repeat(side, cell px)`; the 1 px gaps and the 1 px
/// border lie outside it, so the grid is a little larger than
/// `side * cellSize` ([gridSize]).
final class SquareGridGeometry {
  /// A grid of [side] cells across, each [cellSize] logical pixels square.
  /// [side] must be odd, from [SquareConfig.minSize] to
  /// [SquareConfig.maxSize].
  SquareGridGeometry({required this.side, required this.cellSize}) {
    if (side.isEven ||
        side < SquareConfig.minSize ||
        side > SquareConfig.maxSize) {
      throw ArgumentError.value(side, 'side', 'must be odd, from 3 to 61');
    }
    if (cellSize <= 0) {
      throw ArgumentError.value(cellSize, 'cellSize', 'must be positive');
    }
  }

  /// The cells across (and down).
  final int side;

  /// The side of one cell's own area.
  final double cellSize;

  @override
  bool operator ==(Object other) =>
      other is SquareGridGeometry &&
      other.side == side &&
      other.cellSize == cellSize;

  @override
  int get hashCode => Object.hash(side, cellSize);

  /// The width and the height of the whole grid, border included.
  double get gridSize =>
      side * cellSize + (side - 1) * squareLineWidth + 2 * squareLineWidth;

  /// The area of the cell in column [col], row [row] (both from 0, the top
  /// left).
  Rect cellRect(int col, int row) {
    final step = cellSize + squareLineWidth;
    return Rect.fromLTWH(
      squareLineWidth + col * step,
      squareLineWidth + row * step,
      cellSize,
      cellSize,
    );
  }

  /// The area of cell number [n] (1 is the centre; 2 is to its west, then the
  /// spiral goes clockwise: `spiralCell`, as the kit's `cellXY`).
  Rect cellRectFor(int n) {
    if (n < 1 || n > side * side) {
      throw ArgumentError.value(n, 'n', 'is not a cell of this square');
    }
    final cell = spiralCell(n);
    final half = (side - 1) ~/ 2;
    return cellRect(cell.x + half, cell.y + half);
  }

  /// The number of the cell at column [col], row [row].
  int numberAt(int col, int row) {
    final half = (side - 1) ~/ 2;
    return spiralNumberAt(col - half, row - half);
  }

  /// The cells that meet [view] (in the canvas's pixels) and [margin] cells
  /// beyond it on each side, limited to the square.
  SquareCellRange rangeOf(Rect view, int margin) {
    final step = cellSize + squareLineWidth;
    int index(double v) => ((v - squareLineWidth) / step).floor();
    int clamp(int v) => math.max(0, math.min(side - 1, v));
    return SquareCellRange(
      colMin: clamp(index(view.left) - margin),
      colMax: clamp(index(view.right) + margin),
      rowMin: clamp(index(view.top) - margin),
      rowMax: clamp(index(view.bottom) + margin),
    );
  }

  /// The number of the cell whose area holds [position] (canvas coordinates),
  /// or null on a gap, on the border or outside the grid. A cell's left and top
  /// edges are its own, its right and bottom edges are not (as
  /// [Rect.contains]).
  int? cellAt(Offset position) {
    final step = cellSize + squareLineWidth;
    final x = position.dx - squareLineWidth;
    final y = position.dy - squareLineWidth;
    if (x < 0 || y < 0) return null;
    final col = x ~/ step;
    final row = y ~/ step;
    if (col >= side || row >= side) return null;
    if (x - col * step >= cellSize || y - row * step >= cellSize) return null;
    final half = (side - 1) ~/ 2;
    return spiralNumberAt(col - half, row - half);
  }
}
