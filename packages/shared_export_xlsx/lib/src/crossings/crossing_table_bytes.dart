/// The degree-crossings file built on a background isolate (ZOD-XLS-013).
library;

import 'dart:isolate';
import 'dart:typed_data';

import 'crossing_export_file_name.dart';
import 'crossing_table.dart';
import 'crossing_table_csv.dart';
import 'crossing_table_sheet.dart';

/// The bytes of the file for [table] in [format], built on a separate isolate
/// (ARCH-1): a Moon search over the longest range is about 33,000 rows.
///
/// [sheetName] and [rightToLeft] apply to the `.xlsx` only. Every argument is
/// plain data, so it can be sent to the isolate. Throws what the build throws,
/// as the same type.
Future<Uint8List> buildCrossingTableBytes(
  CrossingTable table,
  CrossingExportFormat format, {
  required String sheetName,
  bool rightToLeft = false,
}) {
  return Isolate.run(
    () => switch (format) {
      CrossingExportFormat.csv => buildCrossingTableCsv(table),
      CrossingExportFormat.xlsx => buildCrossingTableWorkbook(
        table,
        sheetName: sheetName,
        rightToLeft: rightToLeft,
      ).build(),
    },
  );
}
