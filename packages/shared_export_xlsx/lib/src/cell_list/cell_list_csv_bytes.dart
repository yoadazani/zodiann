/// The cell-list CSV built on a background isolate (ZOD-XLS-014).
library;

import 'dart:isolate';
import 'dart:typed_data';

import '../square/square_sheet_input.dart';
import 'cell_list_csv.dart';
import 'cell_list_text.dart';

/// The bytes of [buildCellListCsv] for [input], built on a separate isolate
/// (ARCH-1). Every argument is plain data, so it can be sent to the isolate.
/// The build cannot be stopped. Throws what the build throws, as the same
/// type.
Future<Uint8List> buildCellListCsvBytes(
  SquareSheetInput input, {
  CellListText? text,
}) => Isolate.run(() => buildCellListCsv(input, text: text));
