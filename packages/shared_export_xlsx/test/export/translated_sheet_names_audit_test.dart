// ZOD-XLS-016: the strict evaluator recalculates a workbook whose Square, Cell
// list and Details sheets carry non-ASCII, always-quoted names (Hebrew) and
// finds every cache as written, so a translated name breaks no reference.
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/export/export_workbook.dart';
import 'package:shared_export_xlsx/src/square/square_sheet_input.dart';

import 'package:shared_export_xlsx/src/ooxml/excel_dates.dart';

import '../support/cache_audit.dart';
import '../support/workbook_bytes.dart';

const _anchors = {
  SquareMode.numbers: 1.0,
  SquareMode.dates: 46383.0,
  SquareMode.datetime: 46383.25,
};

const _square = 'ריבוע';
const _cellList = 'רשימת תאים';
const _details = 'פרטים';

void main() {
  final at = DateTime.utc(2026, 12, 30, 12);
  for (final mode in SquareMode.values) {
    test('${mode.name}: every cache survives translated sheet names', () {
      final bytes = buildExportWorkbook(
        SquareSheetInput(
          mode: mode,
          size: 9,
          anchor: _anchors[mode]!,
          stepHours: 6,
        ),
        exportedAt: at,
        squareSheetName: _square,
        cellListSheetName: _cellList,
        detailsSheetName: _details,
        rightToLeft: true,
      ).build();
      expect(readWorkbookBytes(bytes).sheets.map((s) => s.name), [
        _square,
        _cellList,
        _details,
        'Helper',
      ]);
      expect(auditCaches(bytes, now: excelSerialOfWallClock(at)), isEmpty);
    });
  }
}
