/// The `.xlsx` workbook of the degree-crossings table (ZOD-XLS-013).
library;

import '../ooxml/cells.dart';
import '../ooxml/sheet.dart';
import '../ooxml/styles.dart';
import '../ooxml/workbook.dart';
import 'crossing_table.dart';

// Column widths in characters, from the longest English text of each column:
// the date and time, the body, the sign, the degree, the motion.
const List<double> _widths = [22, 12, 12, 8, 16];
const double _otherWidth = 14;

/// One visible sheet named [sheetName] holding [table]: a bold, frozen header
/// row and a row per crossing, every cell static text (the same text the
/// table shows, so a spreadsheet cannot reformat a date). [rightToLeft] lays
/// the sheet out right to left (L-16).
///
/// The workbook has no formula, so it does not ask Excel to recalculate when
/// it opens (that would make closing it prompt to save).
///
/// Throws [ArgumentError] when [sheetName] is not a legal sheet name.
XlsxWorkbook buildCrossingTableWorkbook(
  CrossingTable table, {
  required String sheetName,
  bool rightToLeft = false,
}) {
  final sheet = XlsxSheet(sheetName, rightToLeft: rightToLeft);
  for (var c = 0; c < table.headers.length; c++) {
    sheet
      ..set(1, c + 1, XlsxText(table.headers[c], style: XlsxStyle.headerLabel))
      ..setColumnWidth(c + 1, c < _widths.length ? _widths[c] : _otherWidth);
  }
  for (var r = 0; r < table.rows.length; r++) {
    for (var c = 0; c < table.headers.length; c++) {
      sheet.set(r + 2, c + 1, XlsxText(table.rows[r][c]));
    }
  }
  sheet.freezeHeaderRow();
  return XlsxWorkbook(fullCalcOnLoad: false)..sheets.add(sheet);
}
