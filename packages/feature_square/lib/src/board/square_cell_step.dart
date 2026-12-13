import 'package:gann_core/gann_core.dart' show spiralCell, spiralNumberAt;

/// The number of the cell [dx] columns and [dy] rows from [cell] on the board
/// of a [side] × [side] square, stopping at its edges (SQ-19). The move is on
/// the grid, not along the spiral; [dy] grows downward, as on screen.
int squareCellStep(
  int cell, {
  required int side,
  required int dx,
  required int dy,
}) {
  final from = spiralCell(cell);
  final half = (side - 1) ~/ 2;
  return spiralNumberAt(
    (from.x + dx).clamp(-half, half),
    (from.y + dy).clamp(-half, half),
  );
}
