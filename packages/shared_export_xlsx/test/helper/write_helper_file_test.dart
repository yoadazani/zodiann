// Writes a probe workbook (a visible placeholder sheet and the hidden Helper)
// for the manual three-app check. Skipped unless ZODIANN_XLSX_HELPER_OUT names
// the output path; ZODIANN_XLSX_HELPER_SIZE (odd, 3 to 61, default 61) sets
// the size:
//
//   ZODIANN_XLSX_HELPER_OUT=/path/helper.xlsx \
//     .fvm/flutter_sdk/bin/flutter test test/helper/write_helper_file_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/src/helper/helper_sheet.dart';
import 'package:shared_export_xlsx/src/ooxml/cells.dart';
import 'package:shared_export_xlsx/src/ooxml/sheet.dart';
import 'package:shared_export_xlsx/src/ooxml/workbook.dart';
import 'package:xml/xml.dart';

List<int> _build(int size) =>
    (XlsxWorkbook()
          ..sheets.add(
            XlsxSheet('Square')..set(1, 1, const XlsxText('Helper probe')),
          )
          ..sheets.add(buildHelperSheet(size: size)))
        .build();

void main() {
  final out = Platform.environment['ZODIANN_XLSX_HELPER_OUT'];
  final size =
      int.tryParse(Platform.environment['ZODIANN_XLSX_HELPER_SIZE'] ?? '') ??
      61;

  test(
    'writes the probe file, reads it back and builds it identically twice',
    () {
      final bytes = _build(size);
      File(out!).writeAsBytesSync(bytes);
      expect(_build(size), bytes);

      final back = ZipDecoder().decodeBytes(
        File(out).readAsBytesSync(),
        verify: true,
      );
      expect(back.files, hasLength(7));
      for (final f in back.files) {
        // Throws on a malformed part.
        XmlDocument.parse(utf8.decode(f.content as List<int>));
      }
    },
    skip: out == null ? 'set ZODIANN_XLSX_HELPER_OUT to write the file' : false,
  );
}
