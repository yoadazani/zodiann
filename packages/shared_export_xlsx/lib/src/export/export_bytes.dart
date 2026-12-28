/// The export file built on a background isolate (ZOD-XLS-009).
library;

import 'dart:isolate';
import 'dart:typed_data';

import '../cell_list/cell_list_layout.dart';
import '../cell_list/cell_list_text.dart';
import '../details/details_layout.dart';
import '../details/details_sheet_text.dart';
import '../square/square_sheet_input.dart';
import '../square/square_sheet_text.dart';
import 'export_workbook.dart';

/// The bytes of the `.xlsx` file for [input], built on a separate isolate so
/// the interface keeps drawing while a 61 by 61 square (3,721 cells) is
/// generated and packed (EX-5, ARCH-1: heavy computation runs in `Isolate.run`).
///
/// The arguments are those of [buildExportWorkbook] and the result is exactly
/// `buildExportWorkbook(...).build()`; every argument is plain data (enums,
/// numbers, strings, a date), so it can be sent to the isolate. The build
/// cannot be stopped and reports no progress fraction: it is expected to take
/// well under three seconds, and the "preparing" state that shows it is
/// indeterminate.
///
/// Throws what [buildExportWorkbook] throws (an [ArgumentError] for equal
/// sheet names), as the same type.
Future<Uint8List> buildExportBytes(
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
  return Isolate.run(
    () => buildExportWorkbook(
      input,
      exportedAt: exportedAt,
      squareText: squareText,
      cellListText: cellListText,
      detailsText: detailsText,
      squareSheetName: squareSheetName,
      cellListSheetName: cellListSheetName,
      detailsSheetName: detailsSheetName,
      rightToLeft: rightToLeft,
    ).build(),
  );
}
