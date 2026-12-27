// Writes a probe workbook (Square, Cell list, Details and the hidden Helper)
// for the LibreOffice and manual three-app check. Skipped unless
// ZODIANN_XLSX_DETAILS_OUT names the output path. ZODIANN_XLSX_DETAILS_MODE
// (numbers, dates or datetime; default dates), ZODIANN_XLSX_DETAILS_SIZE (odd,
// 3 to 61; default 9), ZODIANN_XLSX_DETAILS_ANCHOR (the Excel value),
// ZODIANN_XLSX_DETAILS_STEP (hours; default 4) and
// ZODIANN_XLSX_DETAILS_AT (the export moment as UTC-flagged wall-clock fields,
// ISO 8601 such as 2026-12-30T12:00:00Z; default the device clock) choose the
// file:
//
//   ZODIANN_XLSX_DETAILS_OUT=/path/details.xlsx \
//     .fvm/flutter_sdk/bin/flutter test test/details/write_details_file_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/cell_list/cell_list_sheet.dart';
import 'package:shared_export_xlsx/src/details/details_sheet.dart';
import 'package:shared_export_xlsx/src/helper/helper_sheet.dart';
import 'package:shared_export_xlsx/src/ooxml/workbook.dart';
import 'package:shared_export_xlsx/src/square/square_sheet.dart';
import 'package:shared_export_xlsx/src/square/square_sheet_input.dart';
import 'package:xml/xml.dart';

List<int> _build(SquareSheetInput input, DateTime exportedAt) {
  final square = buildSquareSheet(input);
  final book = XlsxWorkbook()
    ..sheets.add(square.sheet)
    ..sheets.add(buildCellListSheet(input))
    ..sheets.add(buildDetailsSheet(input, exportedAt: exportedAt))
    ..sheets.add(buildHelperSheet(size: input.size));
  book.definedNames.addAll(square.definedNames);
  return book.build();
}

void main() {
  final env = Platform.environment;
  final out = env['ZODIANN_XLSX_DETAILS_OUT'];
  final mode = SquareMode.values.firstWhere(
    (m) => m.name == (env['ZODIANN_XLSX_DETAILS_MODE'] ?? 'dates'),
  );
  final size = int.tryParse(env['ZODIANN_XLSX_DETAILS_SIZE'] ?? '') ?? 9;
  final anchor =
      num.tryParse(env['ZODIANN_XLSX_DETAILS_ANCHOR'] ?? '') ??
      switch (mode) {
        SquareMode.numbers => 1,
        SquareMode.dates => 46383,
        SquareMode.datetime => 46383.25,
      };
  final step = int.tryParse(env['ZODIANN_XLSX_DETAILS_STEP'] ?? '') ?? 4;
  final at = env['ZODIANN_XLSX_DETAILS_AT'];
  final exportedAt = at != null
      ? DateTime.parse(at)
      : DateTime.now().copyWith(isUtc: true);

  test('the four sheets build in order and the workbook reopens', () {
    final input = SquareSheetInput(
      mode: SquareMode.dates,
      size: 9,
      anchor: 46383,
    );
    final when = DateTime.utc(2026, 12, 30, 12);
    final bytes = _build(input, when);
    final back = ZipDecoder().decodeBytes(
      Uint8List.fromList(bytes),
      verify: true,
    );
    final workbook = utf8.decode(
      back.files.firstWhere((f) => f.name == 'xl/workbook.xml').content
          as List<int>,
    );
    final sheets = XmlDocument.parse(workbook)
        .findAllElements('sheet')
        .toList();
    expect(
      [for (final s in sheets) s.getAttribute('name')],
      ['Square', 'Cell list', 'Details', 'Helper'],
    );
    expect(sheets[3].getAttribute('state'), 'hidden');
    for (final s in sheets.take(3)) {
      expect(s.getAttribute('state'), isNull);
    }
    expect(_build(input, when), bytes, reason: 'a build is deterministic');
    for (final f in back.files) {
      XmlDocument.parse(utf8.decode(f.content as List<int>));
    }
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
      File(out!).writeAsBytesSync(_build(input, exportedAt));
    },
    skip: out == null
        ? 'set ZODIANN_XLSX_DETAILS_OUT to write the file'
        : false,
  );
}
