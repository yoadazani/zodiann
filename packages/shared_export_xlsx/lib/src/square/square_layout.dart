/// Where the parts of the `Square` sheet live (ZOD-XLS-003). The conditional
/// formats, the Cell list and the Details sheet point at the Square only
/// through this file, so the layout has one owner.
library;

import 'package:gann_core/gann_core.dart';

import '../ooxml/xml_text.dart';

/// The row and column rules of the `Square` sheet for a square of a given
/// `size`. Step `k` is the spec's step count: the centre is 0 and the cell
/// number is `k + 1`.
abstract final class SquareLayout {
  /// Rows 1 to 5 hold the header: mode, size, anchor, step and the hint.
  static const headerRows = 5;

  /// The first row of the grid.
  static const gridFirstRow = headerRows + 1;

  /// The live mirror of the anchor in the header.
  static const anchorMirrorRef = r'$C$3';

  /// The `StepHours` parameter cell (date-and-time mode).
  static const stepHoursRef = r'$C$4';

  /// The 1-based row and column of the centre inside the grid.
  static int centreIndex(int size) => (size - 1) ~/ 2 + 1;

  /// The sheet row of step [k] of a [size] square.
  static int rowOf(int size, int k) =>
      gridFirstRow + centreIndex(size) - 1 + _cell(size, k).y;

  /// The 1-based sheet column of step [k].
  static int columnOf(int size, int k) => centreIndex(size) + _cell(size, k).x;

  /// The column letters of a 1-based column.
  static String columnLetter(int column) => columnLetters(column);

  /// The A1 reference of step [k], `$`-anchored when [absolute].
  static String cellRef(int size, int k, {bool absolute = false}) =>
      _ref(rowOf(size, k), columnOf(size, k), absolute);

  /// The reference of the anchor cell, `$E$10` for a 9x9 square.
  static String anchorRef(int size) => cellRef(size, 0, absolute: true);

  /// The whole grid, `A6:I14` for a 9x9 square.
  static String gridRange(int size) =>
      '${_ref(gridFirstRow, 1, false)}:'
      '${_ref(gridFirstRow + size - 1, size, false)}';

  /// The first column of the hidden mirror block (ZOD-XLS-004): the grid
  /// fills columns 1 to [size], column `size + 1` stays empty.
  static int mirrorFirstColumn(int size) => size + 2;

  /// The 1-based sheet column of step [k]'s mirror cell: on the grid cell's
  /// row, `size + 1` columns to its right.
  static int mirrorColumnOf(int size, int k) => columnOf(size, k) + size + 1;

  /// The A1 reference of step [k]'s mirror cell, `$`-anchored when
  /// [absolute].
  static String mirrorRef(int size, int k, {bool absolute = false}) =>
      _ref(rowOf(size, k), mirrorColumnOf(size, k), absolute);

  /// The whole mirror block, `K6:S14` for a 9x9 square. Its top-left cell is
  /// the mirror of the grid's top-left cell, which the conditional-format
  /// formulas rely on.
  static String mirrorRange(int size) =>
      '${_ref(gridFirstRow, mirrorFirstColumn(size), false)}:'
      '${_ref(gridFirstRow + size - 1, 2 * size + 1, false)}';

  /// The first legend row: one empty row below the grid.
  static int legendFirstRow(int size) => gridFirstRow + size + 1;

  static String _ref(int row, int column, bool absolute) => absolute
      ? '\$${columnLetters(column)}\$$row'
      : '${columnLetters(column)}$row';

  static SpiralCell _cell(int size, int k) {
    if (k < 0 || k >= size * size) {
      throw RangeError.range(k, 0, size * size - 1, 'k');
    }
    return spiralCell(k + 1);
  }
}
