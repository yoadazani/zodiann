/// Where the data of the hidden `Helper` sheet lives (ZOD-XLS-002). The
/// Square, Cell list and conditional-formatting code point at the Helper
/// only through this file, so the layout has one owner.
library;

/// The columns of the Helper sheet, in order: the step `k` (a constant), then
/// the ring, the index in the ring, the angle and the three highlight flags.
enum HelperColumn {
  k('k'),
  ring('Ring'),
  ringIndex('Index'),
  angle('Angle'),
  blue('Blue'),
  yellow('Yellow'),
  gray('Gray');

  const HelperColumn(this.header);

  /// The header text. It stays English in every language: the Helper is a hidden
  /// sheet the formulas read (L-15, ZOD-XLS-016).
  final String header;

  /// The 1-based column number, 1 (`A`) to 7 (`G`).
  int get number => index + 1;

  /// The column letter, `A` to `G`.
  String get letter => String.fromCharCode(0x41 + index);
}

/// The row and reference rules of the Helper sheet.
abstract final class HelperLayout {
  /// The sheet name; it stays English in every language (L-15).
  static const sheetName = 'Helper';

  /// Row 1 holds the headers.
  static const headerRow = 1;

  /// The row of step 0, the centre.
  static const firstDataRow = 2;

  /// The row of step [k] (the cell number minus 1). Throws [RangeError] for a
  /// negative [k].
  static int rowOf(int k) {
    if (k < 0) throw RangeError.range(k, 0, null, 'k');
    return firstDataRow + k;
  }

  /// The number of rows of a Helper for a [size] by [size] square: the header
  /// and `size * size` steps.
  static int rowCount(int size) => headerRow + size * size;

  /// A reference to [column] on the row of step [k], qualified with the sheet
  /// name, e.g. `Helper!B9`, or `Helper!$B$9` when [absolute].
  static String ref(HelperColumn column, int k, {bool absolute = false}) {
    final row = rowOf(k);
    return absolute
        ? '$sheetName!\$${column.letter}\$$row'
        : '$sheetName!${column.letter}$row';
  }
}
