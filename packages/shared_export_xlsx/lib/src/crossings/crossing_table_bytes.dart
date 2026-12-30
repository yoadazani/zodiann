/// The degree-crossings file built on a background isolate (ZOD-XLS-013).
library;

import 'dart:isolate';
import 'dart:typed_data';

import 'crossing_table.dart';
import 'crossing_table_sheet.dart';

/// The bytes of the `.xlsx` for [table], built on a separate isolate (ARCH-1):
/// the busiest filter is about 1,600 rows.
///
/// Every argument is plain data, so it can be sent to the isolate. Throws what
/// the build throws, as the same type.
Future<Uint8List> buildCrossingTableBytes(
  CrossingTable table, {
  required String sheetName,
  bool rightToLeft = false,
}) {
  return Isolate.run(
    () => buildCrossingTableWorkbook(
      table,
      sheetName: sheetName,
      rightToLeft: rightToLeft,
    ).build(),
  );
}
