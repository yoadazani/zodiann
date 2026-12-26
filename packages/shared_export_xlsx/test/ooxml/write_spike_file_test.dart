// Writes the spike file for the manual three-app check. Skipped unless
// ZODIANN_XLSX_SPIKE_OUT names the output path:
//
//   ZODIANN_XLSX_SPIKE_OUT=/path/spike.xlsx \
//     .fvm/flutter_sdk/bin/flutter test test/ooxml/write_spike_file_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/src/ooxml/spike_workbook.dart';
import 'package:xml/xml.dart';

void main() {
  final out = Platform.environment['ZODIANN_XLSX_SPIKE_OUT'];

  test(
    'writes the spike file and reads it back',
    () {
      final bytes = buildSpikeWorkbook().build();
      File(out!).writeAsBytesSync(bytes);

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
    skip: out == null ? 'set ZODIANN_XLSX_SPIKE_OUT to write the file' : false,
  );
}
