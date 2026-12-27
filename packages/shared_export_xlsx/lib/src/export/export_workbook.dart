/// The whole export workbook: Square, Cell list, Details and the hidden Helper
/// (ZOD-XLS-007).
library;

import '../cell_list/cell_list_layout.dart';
import '../cell_list/cell_list_sheet.dart';
import '../cell_list/cell_list_text.dart';
import '../details/details_layout.dart';
import '../details/details_sheet.dart';
import '../details/details_sheet_text.dart';
import '../helper/helper_layout.dart';
import '../helper/helper_sheet.dart';
import '../ooxml/workbook.dart';
import '../square/square_sheet.dart';
import '../square/square_sheet_input.dart';
import '../square/square_sheet_text.dart';

/// Builds the export workbook for [input]: the visible sheets Square, Cell
/// list and Details in that order (Appendix E), then the hidden Helper. Every
/// formula carries its cached result and the workbook is flagged to
/// recalculate on open (EX-15); the flag cannot be turned off here.
///
/// [exportedAt] is the moment of the export as wall-clock fields (a
/// UTC-flagged [DateTime], in the device's zone); it gives the creation date
/// and the cached value of today's cell. The sheet names and texts are passed
/// through (ZOD-XLS-016 supplies the translations); [rightToLeft] applies to
/// the Cell list and the Details sheet only, never to the Square grid or the
/// Helper.
///
/// Throws [ArgumentError] when two of the sheet names (the Helper's included)
/// are equal without regard to case.
XlsxWorkbook buildExportWorkbook(
  SquareSheetInput input, {
  required DateTime exportedAt,
  SquareSheetText squareText = const SquareSheetText(),
  CellListText? cellListText,
  DetailsSheetText detailsText = const DetailsSheetText(),
  String squareSheetName = 'Square',
  String cellListSheetName = CellListLayout.sheetName,
  String detailsSheetName = DetailsLayout.sheetName,
  bool rightToLeft = false,
}) {
  final names = {
    'Square': squareSheetName,
    'Cell list': cellListSheetName,
    'Details': detailsSheetName,
    'Helper': HelperLayout.sheetName,
  };
  final seen = <String, String>{};
  for (final e in names.entries) {
    final earlier = seen[e.value.toLowerCase()];
    if (earlier != null) {
      throw ArgumentError.value(
        e.value,
        '${e.key} sheet name',
        'must differ from the $earlier sheet name',
      );
    }
    seen[e.value.toLowerCase()] = e.key;
  }

  final square = buildSquareSheet(
    input,
    text: squareText,
    sheetName: squareSheetName,
  );
  final book = XlsxWorkbook()
    ..sheets.add(square.sheet)
    ..sheets.add(
      buildCellListSheet(
        input,
        text: cellListText,
        sheetName: cellListSheetName,
        squareSheetName: squareSheetName,
        rightToLeft: rightToLeft,
      ),
    )
    ..sheets.add(
      buildDetailsSheet(
        input,
        exportedAt: exportedAt,
        text: detailsText,
        sheetName: detailsSheetName,
        squareSheetName: squareSheetName,
        cellListSheetName: cellListSheetName,
        rightToLeft: rightToLeft,
      ),
    )
    ..sheets.add(buildHelperSheet(size: input.size));
  book.definedNames.addAll(square.definedNames);
  return book;
}
