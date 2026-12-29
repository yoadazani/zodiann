/// The CSV file of the degree-crossings table (ZOD-XLS-013).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'crossing_table.dart';
import 'csv_encoder.dart';

/// The bytes of [table] as a CSV file: UTF-8 with a byte-order mark (Excel
/// needs it to read Hebrew), then [encodeCsv].
Uint8List buildCrossingTableCsv(CrossingTable table) {
  final text = encodeCsv(table.headers, table.rows);
  return Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(text)]);
}
