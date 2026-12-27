// Writes a probe export workbook (Square, Cell list, Details and the hidden
// Helper, through buildExportWorkbook) for the LibreOffice and manual
// three-app check. Skipped unless ZODIANN_XLSX_EXPORT_OUT names the output
// path. ZODIANN_XLSX_EXPORT_MODE (numbers, dates or datetime; default dates),
// ZODIANN_XLSX_EXPORT_SIZE (odd, 3 to 61; default 9), ZODIANN_XLSX_EXPORT_ANCHOR
// (the Excel value), ZODIANN_XLSX_EXPORT_STEP (hours; default 4) and
// ZODIANN_XLSX_EXPORT_AT (the export moment as UTC-flagged wall-clock fields,
// ISO 8601 such as 2026-12-30T12:00:00Z; default the device clock) choose the
// file:
//
//   ZODIANN_XLSX_EXPORT_OUT=/path/export.xlsx \
//     .fvm/flutter_sdk/bin/flutter test test/export/write_export_file_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/export/export_workbook.dart';
import 'package:shared_export_xlsx/src/square/square_sheet_input.dart';

import '../support/workbook_bytes.dart';

void main() {
  final env = Platform.environment;
  final out = env['ZODIANN_XLSX_EXPORT_OUT'];
  final mode = SquareMode.values.firstWhere(
    (m) => m.name == (env['ZODIANN_XLSX_EXPORT_MODE'] ?? 'dates'),
  );
  final size = int.tryParse(env['ZODIANN_XLSX_EXPORT_SIZE'] ?? '') ?? 9;
  final anchor =
      num.tryParse(env['ZODIANN_XLSX_EXPORT_ANCHOR'] ?? '') ??
      switch (mode) {
        SquareMode.numbers => 1,
        SquareMode.dates => 46383,
        SquareMode.datetime => 46383.25,
      };
  final step = int.tryParse(env['ZODIANN_XLSX_EXPORT_STEP'] ?? '') ?? 4;
  final at = env['ZODIANN_XLSX_EXPORT_AT'];
  // The export moment is the device's wall-clock fields flagged UTC (the
  // convention of gann_core and of buildExportWorkbook): keep copyWith, not
  // toUtc().
  final exportedAt = at != null
      ? DateTime.parse(at)
      : DateTime.now().copyWith(isUtc: true);

  test('the assembled workbook reads back in order with the flag on', () {
    final bytes = buildExportWorkbook(
      SquareSheetInput(mode: SquareMode.dates, size: 9, anchor: 46383),
      exportedAt: DateTime.utc(2026, 12, 30, 12),
    ).build();
    final book = readWorkbookBytes(bytes);
    expect(
      [for (final s in book.sheets) s.name],
      ['Square', 'Cell list', 'Details', 'Helper'],
    );
    expect(
      [for (final s in book.sheets) s.hidden],
      [false, false, false, true],
    );
    expect(book.calcPr['fullCalcOnLoad'], '1');
  });

  test(
    'writes the probe file for the chosen square',
    () {
      final input = SquareSheetInput(
        mode: mode,
        size: size,
        anchor: anchor,
        stepHours: step,
      );
      File(out!).writeAsBytesSync(
        buildExportWorkbook(input, exportedAt: exportedAt).build(),
      );
    },
    skip: out == null ? 'set ZODIANN_XLSX_EXPORT_OUT to write the file' : false,
  );
}
