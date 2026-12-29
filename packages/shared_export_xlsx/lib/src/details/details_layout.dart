/// Where the parts of the `Details` sheet live (ZOD-XLS-006): one row per
/// field, the label in column A and the value in column B.
library;

import 'package:gann_core/gann_core.dart';

/// The fields of the sheet, in row order. [step] and [limitNoTimeZone] exist in
/// date-and-time mode only. The two limits rows (ZOD-XLS-017) come after the
/// reading note; [notAdvice] stays last and apart from them.
enum DetailsField {
  mode,
  size,
  anchor,
  step,
  todayCell,
  todayPosition,
  spiralDirection,
  angleRule,
  created,
  readingNote,
  limitReExport,
  limitNoTimeZone,
  notAdvice,
}

abstract final class DetailsLayout {
  /// The English sheet name; ZOD-XLS-016 passes the translated one.
  static const sheetName = 'Details';

  static const labelColumn = 1;
  static const valueColumn = 2;

  /// The letter of [valueColumn].
  static const valueLetter = 'B';

  /// The hidden column that holds the text the today formulas return when
  /// today is not in the square (the label cell pattern of the Cell list).
  static const hiddenLabelColumn = 4;

  /// The hidden label cell, written in the date modes only.
  static const hiddenLabelRef = r'$D$1';

  /// The fields of a sheet in [mode], in row order.
  static List<DetailsField> fields(SquareMode mode) => [
    for (final f in DetailsField.values)
      if ((f != DetailsField.step && f != DetailsField.limitNoTimeZone) ||
          mode == SquareMode.datetime)
        f,
  ];

  /// The 1-based row of [field]. Throws [ArgumentError] for a field the mode
  /// does not have.
  static int rowOf(SquareMode mode, DetailsField field) {
    final i = fields(mode).indexOf(field);
    if (i < 0) {
      throw ArgumentError.value(field, 'field', 'not in a ${mode.name} sheet');
    }
    return i + 1;
  }
}
