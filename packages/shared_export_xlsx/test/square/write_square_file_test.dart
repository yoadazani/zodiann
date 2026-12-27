// Writes a probe workbook (the visible Square sheet and the hidden Helper) for
// the manual three-app check. Skipped unless ZODIANN_XLSX_SQUARE_OUT names the
// output path. ZODIANN_XLSX_SQUARE_MODE (numbers, dates or datetime; default
// dates), ZODIANN_XLSX_SQUARE_SIZE (odd, 3 to 61; default 9) and
// ZODIANN_XLSX_SQUARE_ANCHOR (the Excel value; default 46383, 46383.25 and 1
// by mode) choose the square:
//
//   ZODIANN_XLSX_SQUARE_OUT=/path/square.xlsx \
//     .fvm/flutter_sdk/bin/flutter test test/square/write_square_file_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/helper/helper_sheet.dart';
import 'package:shared_export_xlsx/src/ooxml/workbook.dart';
import 'package:shared_export_xlsx/src/square/square_sheet.dart';
import 'package:shared_export_xlsx/src/square/square_sheet_input.dart';
import 'package:xml/xml.dart';

List<int> _build(SquareSheetInput input) {
  final square = buildSquareSheet(input);
  final book = XlsxWorkbook()
    ..sheets.add(square.sheet)
    ..sheets.add(buildHelperSheet(size: input.size));
  book.definedNames.addAll(square.definedNames);
  return book.build();
}

void main() {
  final env = Platform.environment;
  final out = env['ZODIANN_XLSX_SQUARE_OUT'];
  final mode = SquareMode.values.firstWhere(
    (m) => m.name == (env['ZODIANN_XLSX_SQUARE_MODE'] ?? 'dates'),
  );
  final size = int.tryParse(env['ZODIANN_XLSX_SQUARE_SIZE'] ?? '') ?? 9;
  final anchor =
      num.tryParse(env['ZODIANN_XLSX_SQUARE_ANCHOR'] ?? '') ??
      switch (mode) {
        SquareMode.numbers => 1,
        SquareMode.dates => 46383,
        SquareMode.datetime => 46383.25,
      };
  final step = int.tryParse(env['ZODIANN_XLSX_SQUARE_STEP'] ?? '') ?? 4;

  test(
    'writes the probe file, reads it back and builds it identically twice',
    () {
      final input = SquareSheetInput(
        mode: mode,
        size: size,
        anchor: anchor,
        stepHours: step,
      );
      final bytes = _build(input);
      File(out!).writeAsBytesSync(bytes);
      expect(_build(input), bytes);

      final back = ZipDecoder().decodeBytes(
        File(out).readAsBytesSync(),
        verify: true,
      );
      expect(back.files, hasLength(7));
      for (final f in back.files) {
        XmlDocument.parse(utf8.decode(f.content as List<int>));
      }
    },
    skip: out == null ? 'set ZODIANN_XLSX_SQUARE_OUT to write the file' : false,
  );
}
