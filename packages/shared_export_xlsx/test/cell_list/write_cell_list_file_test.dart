// Writes a probe workbook (Square, Cell list and the hidden Helper) for the
// LibreOffice and manual three-app check. Skipped unless
// ZODIANN_XLSX_LIST_OUT names the output path. ZODIANN_XLSX_LIST_MODE
// (numbers, dates or datetime; default numbers), ZODIANN_XLSX_LIST_SIZE (odd,
// 3 to 61; default 9), ZODIANN_XLSX_LIST_ANCHOR (the Excel value; default 1,
// 46383 and 46383.25 by mode), ZODIANN_XLSX_LIST_STEP (hours; default 4) and
// ZODIANN_XLSX_LIST_RTL (1 for a right-to-left Cell list) choose the file:
//
//   ZODIANN_XLSX_LIST_OUT=/path/list.xlsx \
//     .fvm/flutter_sdk/bin/flutter test test/cell_list/write_cell_list_file_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/cell_list/cell_list_sheet.dart';
import 'package:shared_export_xlsx/src/helper/helper_sheet.dart';
import 'package:shared_export_xlsx/src/ooxml/workbook.dart';
import 'package:shared_export_xlsx/src/square/square_sheet.dart';
import 'package:shared_export_xlsx/src/square/square_sheet_input.dart';
import 'package:xml/xml.dart';

List<int> _build(SquareSheetInput input, {bool rightToLeft = false}) {
  final square = buildSquareSheet(input);
  final book = XlsxWorkbook()
    ..sheets.add(square.sheet)
    ..sheets.add(buildCellListSheet(input, rightToLeft: rightToLeft))
    ..sheets.add(buildHelperSheet(size: input.size));
  book.definedNames.addAll(square.definedNames);
  return book.build();
}

void main() {
  final env = Platform.environment;
  final out = env['ZODIANN_XLSX_LIST_OUT'];
  final mode = SquareMode.values.firstWhere(
    (m) => m.name == (env['ZODIANN_XLSX_LIST_MODE'] ?? 'numbers'),
  );
  final size = int.tryParse(env['ZODIANN_XLSX_LIST_SIZE'] ?? '') ?? 9;
  final anchor =
      num.tryParse(env['ZODIANN_XLSX_LIST_ANCHOR'] ?? '') ??
      switch (mode) {
        SquareMode.numbers => 1,
        SquareMode.dates => 46383,
        SquareMode.datetime => 46383.25,
      };
  final step = int.tryParse(env['ZODIANN_XLSX_LIST_STEP'] ?? '') ?? 4;
  final rtl = env['ZODIANN_XLSX_LIST_RTL'] == '1';

  test('the three sheets build in order and the workbook reopens', () {
    final input = SquareSheetInput(
      mode: SquareMode.dates,
      size: 9,
      anchor: 46383,
    );
    final bytes = _build(input);
    final back = ZipDecoder().decodeBytes(
      Uint8List.fromList(bytes),
      verify: true,
    );
    final workbook = utf8.decode(
      back.files.firstWhere((f) => f.name == 'xl/workbook.xml').content
          as List<int>,
    );
    final doc = XmlDocument.parse(workbook);
    final sheets = doc.findAllElements('sheet').toList();
    expect(
      [for (final s in sheets) s.getAttribute('name')],
      ['Square', 'Cell list', 'Helper'],
    );
    expect(sheets[2].getAttribute('state'), 'hidden');
    expect(sheets[1].getAttribute('state'), isNull);
    expect(_build(input), bytes, reason: 'a build is deterministic');
    for (final f in back.files) {
      XmlDocument.parse(utf8.decode(f.content as List<int>));
    }
  });

  test('the 61 x 61 file builds, and its time is reported', () {
    final input = SquareSheetInput(
      mode: SquareMode.datetime,
      size: 61,
      anchor: 46383.25,
    );
    final watch = Stopwatch()..start();
    final bytes = _build(input, rightToLeft: true);
    watch.stop();
    // ignore: avoid_print
    print(
      '61x61 date-and-time build: ${watch.elapsedMilliseconds} ms, '
      '${bytes.length} bytes',
    );
    expect(bytes, isNotEmpty);
  });

  test('writes the probe file for the chosen square', () {
    final input = SquareSheetInput(
      mode: mode,
      size: size,
      anchor: anchor,
      stepHours: step,
    );
    File(out!).writeAsBytesSync(_build(input, rightToLeft: rtl));
  }, skip: out == null ? 'set ZODIANN_XLSX_LIST_OUT to write the file' : false);
}
