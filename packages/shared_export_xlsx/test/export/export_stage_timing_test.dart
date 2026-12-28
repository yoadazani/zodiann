// ZOD-XLS-009: where the time of a 61x61 export goes, on the host. A probe, not
// a test of behavior: skipped unless ZODIANN_XLSX_TIMING=1; it prints one line
// per stage and asserts only that the bytes are not empty.
//
//   ZODIANN_XLSX_TIMING=1 \
//     .fvm/flutter_sdk/bin/flutter test test/export/export_stage_timing_test.dart
//
// The ZIP packing is reported as build() minus the sum of the sheets' toXml
// times: an approximation, because the part builders are private and the
// remaining non-ZIP work (content types, workbook xml, styles) counts in it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/export/export_workbook.dart';
import 'package:shared_export_xlsx/src/square/square_sheet_input.dart';

void main() {
  final enabled = Platform.environment['ZODIANN_XLSX_TIMING'] == '1';
  final exportedAt = DateTime.utc(2026, 12, 30, 12);

  for (final mode in SquareMode.values) {
    test('stage times, $mode at 61x61', () {
      final input = SquareSheetInput(
        mode: mode,
        size: 61,
        anchor: switch (mode) {
          SquareMode.numbers => 1,
          SquareMode.dates => 46383,
          SquareMode.datetime => 46383.25,
        },
      );
      // One warm-up so the figures are not the first call of the process.
      buildExportWorkbook(input, exportedAt: exportedAt).build();

      final sw = Stopwatch()..start();
      final book = buildExportWorkbook(input, exportedAt: exportedAt);
      final buildSheets = sw.elapsedMilliseconds;

      sw.reset();
      var xmlTotal = 0;
      final perSheet = <String>[];
      for (final (i, s) in book.sheets.indexed) {
        final t = Stopwatch()..start();
        final xml = s.toXml(tabSelected: i == 0);
        perSheet.add(
          '${s.name} ${t.elapsedMilliseconds} ms ${xml.length} chars',
        );
        xmlTotal += t.elapsedMilliseconds;
      }

      sw.reset();
      final bytes = book.build();
      final whole = sw.elapsedMilliseconds;

      // ignore: avoid_print
      print(
        'XLS009 host ${mode.name} 61x61: sheets built $buildSheets ms; '
        'toXml ${perSheet.join(', ')} (sum $xmlTotal ms); '
        'build() $whole ms, so zip and the rest about ${whole - xmlTotal} ms; '
        '${bytes.length} bytes',
      );
      expect(bytes, isNotEmpty);
    }, skip: enabled ? false : 'set ZODIANN_XLSX_TIMING=1');
  }
}
