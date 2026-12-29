/// Where the parts of the `Cell list` sheet live (ZOD-XLS-005): the columns of
/// each mode, the rows, the AutoFilter range and the hidden label column. The
/// builder, the Details sheet and the localization all go through this file.
library;

import 'package:gann_core/gann_core.dart';

import '../ooxml/xml_text.dart';

/// A column of the table. Which of them a sheet has depends on the mode.
enum CellListColumn {
  number,
  square,
  squareRoot,
  date,
  weekday,
  time,
  ring,
  angle,
  direction,
  highlight,
  position,
}

/// A text a formula of the sheet selects from, kept in a cell of the hidden
/// label column so the formulas are identical in every language (D10).
enum CellListLabel {
  /// Seven names, Sunday first.
  weekday,

  /// Eight compass names, in `CompassDirection` order (west first).
  direction,
  between,
  center,
  axis,
  diagonal,
  eighth,
}

abstract final class CellListLayout {
  /// The English sheet name; ZOD-XLS-016 passes the translated one.
  static const sheetName = 'Cell list';

  /// Row 1 holds the headers.
  static const headerRow = 1;

  /// The row of step 0, the centre.
  static const firstDataRow = 2;

  /// The row of step [k] (the cell number minus 1): the spiral order. Throws
  /// [RangeError] for a negative [k].
  static int rowOf(int k) {
    if (k < 0) throw RangeError.range(k, 0, null, 'k');
    return firstDataRow + k;
  }

  /// The ordered columns of [mode].
  static List<CellListColumn> columns(SquareMode mode) => switch (mode) {
    SquareMode.numbers => const [
      CellListColumn.number,
      CellListColumn.square,
      CellListColumn.squareRoot,
      ..._tail,
    ],
    SquareMode.dates => const [
      CellListColumn.number,
      CellListColumn.date,
      CellListColumn.weekday,
      ..._tail,
    ],
    SquareMode.datetime => const [
      CellListColumn.number,
      CellListColumn.date,
      CellListColumn.weekday,
      CellListColumn.time,
      ..._tail,
    ],
  };

  static const _tail = [
    CellListColumn.ring,
    CellListColumn.angle,
    CellListColumn.direction,
    CellListColumn.highlight,
    CellListColumn.position,
  ];

  /// The 1-based sheet column of [column]. Throws [ArgumentError] when [mode]
  /// has no such column.
  static int columnNumber(SquareMode mode, CellListColumn column) {
    final i = columns(mode).indexOf(column);
    if (i < 0) {
      throw ArgumentError.value(
        column,
        'column',
        'not in a ${mode.name} sheet',
      );
    }
    return i + 1;
  }

  /// The column letters of [column].
  static String columnLetter(SquareMode mode, CellListColumn column) =>
      columnLetters(columnNumber(mode, column));

  /// The AutoFilter range: the header and every row of a [size] square, e.g.
  /// `A1:H3722`.
  static String dataRange(SquareMode mode, int size) =>
      'A$headerRow:${columnLetters(columns(mode).length)}'
      '${headerRow + size * size}';

  /// The hidden label column: two empty columns after the table (11, `K`, for
  /// numbers and dates; 12, `L`, for date and time).
  static int labelColumn(SquareMode mode) => columns(mode).length + 3;

  static String labelColumnLetter(SquareMode mode) =>
      columnLetters(labelColumn(mode));

  /// The label groups in row order, with the number of rows of each: the one
  /// table the label cells and the formula references both come from.
  static const labelGroups = <(CellListLabel, int)>[
    (CellListLabel.weekday, 7),
    (CellListLabel.direction, 8),
    (CellListLabel.between, 1),
    (CellListLabel.center, 1),
    (CellListLabel.axis, 1),
    (CellListLabel.diagonal, 1),
    (CellListLabel.eighth, 1),
  ];

  /// The last row of the label block (the rows start at 2).
  static final labelRowCount =
      firstDataRow - 1 + labelGroups.fold(0, (n, g) => n + g.$2);

  /// The row of [label] in the label column; [index] picks the weekday (0 to
  /// 6) or the compass name (0 to 7). Throws [RangeError] for an index
  /// outside the group.
  static int labelRow(CellListLabel label, [int index = 0]) {
    var first = firstDataRow;
    var count = 0;
    for (final (l, n) in labelGroups) {
      if (l == label) {
        count = n;
        break;
      }
      first += n;
    }
    if (index < 0 || index >= count) {
      throw RangeError.range(index, 0, count - 1, 'index');
    }
    return first + index;
  }

  /// The absolute reference of a label, e.g. `$K$4`.
  static String labelRef(
    SquareMode mode,
    CellListLabel label, {
    int index = 0,
  }) => '\$${labelColumnLetter(mode)}\$${labelRow(label, index)}';
}
