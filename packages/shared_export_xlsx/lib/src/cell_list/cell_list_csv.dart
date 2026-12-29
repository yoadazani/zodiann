/// The Square of Nine "Cell list" as a plain CSV file (ZOD-XLS-014): the
/// columns of the xlsx `Cell list` sheet (ZOD-XLS-005) as static values, no
/// formulas and no formatting, for a user who only wants the data.
///
/// The values use the arithmetic of the sheet's cached values; a parity test
/// compares the two. The sheet itself is not changed. Differences from the
/// sheet, all deliberate:
///
/// - A date is ISO text (`yyyy-mm-dd`) and a time is `HH:mm`, so a
///   spreadsheet cannot read `05.01.2026` as May 1 or January 5 by its
///   locale (the rule of the crossings CSV, ZOD-XLS-013).
/// - The weekday is the true calendar weekday. The sheet's weekday follows
///   Excel's 1900 leap-year bug and is a day off before 1900-03-01 (serial 1,
///   1900-01-01, shows Sunday; it was a Monday). The CSV has no Excel date
///   system and shows the real one.
/// - `Position` is the cell's address in the Square sheet of the xlsx export
///   (`SquareLayout.cellRef`), the same text as in the sheet. The CSV holds no
///   Square sheet; the address is the cell's place in that grid, not a
///   position in this file.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:gann_core/gann_core.dart';

import '../crossings/csv_encoder.dart';
import '../export/export_file_name.dart';
import '../ooxml/excel_dates.dart';
import '../square/square_layout.dart';
import '../square/square_sheet_input.dart';
import 'cell_list_layout.dart';
import 'cell_list_text.dart';

/// The headers and the rows of the cell list of [input], in the order of the
/// `Cell list` sheet's columns for the mode: one row per cell, in spiral
/// order (the centre first). [text] gives the headers and labels (English by
/// default, as the sheet's).
({List<String> headers, List<List<String>> rows}) cellListCsvTable(
  SquareSheetInput input, {
  CellListText? text,
}) {
  final t = text ?? CellListText();
  final mode = input.mode;
  final size = input.size;
  final columns = CellListLayout.columns(mode);
  final rows = <List<String>>[];

  for (var k = 0; k < size * size; k++) {
    final cell = spiralCell(k + 1);
    final ring = cell.ring;
    final ringIndex = cell.stepsFromAxis ?? 0;
    // The cell's value, as the Square sheet's formula gives it.
    final num value = switch (mode) {
      SquareMode.numbers || SquareMode.dates => input.anchor + k,
      SquareMode.datetime => input.anchor + (k * input.stepHours) / 24,
    };

    // Date and time come from one moment in date-and-time mode: the value to
    // the nearest second, cut to whole minutes (as the sheet does).
    final minutes = ((value * 86400 + 0.5).floor() / 60).floor();
    final day = mode == SquareMode.datetime
        ? (minutes / 1440).floor()
        : value.floor();
    final DateTime? date = mode == SquareMode.numbers
        ? null
        : excelDateOfSerial(day);

    String field(CellListColumn column) => switch (column) {
      CellListColumn.number =>
        mode == SquareMode.numbers ? _number(value) : '${k + 1}',
      CellListColumn.square => _number(value * value),
      CellListColumn.squareRoot => value < 0 ? '' : _number(math.sqrt(value)),
      CellListColumn.date => _isoDate(date!),
      // Sunday first, as `CellListText.weekdays`; Dart's Sunday is 7.
      CellListColumn.weekday => t.weekdays[date!.weekday % 7],
      CellListColumn.time => _time(minutes % 1440),
      CellListColumn.ring => '$ring',
      CellListColumn.angle => _number(cell.angle ?? 0),
      CellListColumn.direction =>
        ring == 0
            ? t.directionCenter
            : ringIndex % ring == 0
            ? t.directions[ringIndex ~/ ring]
            : t.directionBetween,
      CellListColumn.highlight => switch (classifyHighlight(cell)) {
        HighlightCategory.axis => t.highlightAxis,
        HighlightCategory.diagonal => t.highlightDiagonal,
        HighlightCategory.eighth => t.highlightEighth,
        _ => '',
      },
      CellListColumn.position => SquareLayout.cellRef(size, k),
    };

    rows.add([for (final c in columns) field(c)]);
  }
  return (headers: [for (final c in columns) t.header(c)], rows: rows);
}

/// The bytes of the cell list of [input] as a CSV file: UTF-8 with a
/// byte-order mark (Excel needs it to read Hebrew), then [encodeCsv].
Uint8List buildCellListCsv(SquareSheetInput input, {CellListText? text}) {
  final table = cellListCsvTable(input, text: text);
  final csv = encodeCsv(table.headers, table.rows);
  return Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(csv)]);
}

/// `gann-square-of-nine_<mode>_<size>x<size>_cell-list.csv`, for example
/// `gann-square-of-nine_dates_43x43_cell-list.csv`: the xlsx name (EX-4) with
/// a `_cell-list` part and the `.csv` extension, so the two files of one
/// square sit side by side and cannot be mistaken for each other. Never
/// translated.
///
/// Throws [ArgumentError] for a [size] the workbook cannot hold, as
/// [exportFileName] does.
String cellListCsvFileName(SquareMode mode, int size) {
  final xlsx = exportFileName(mode, size);
  return '${xlsx.substring(0, xlsx.length - '.xlsx'.length)}_cell-list.csv';
}

/// A number as invariant text: `.` as the decimal separator, no grouping, an
/// whole number without `.0` or an exponent (and `-0` as `0`; from 1e21 Dart's own text is used), a fractional one in
/// Dart's shortest round-trip form.
String _number(num n) {
  if (n is int) return '$n';
  final d = n.toDouble();
  if (d == 0) return '0';
  if (d == d.truncateToDouble() && d.abs() < 1e21) return d.toStringAsFixed(0);
  return '$d';
}

String _isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

String _time(int minuteOfDay) =>
    '${(minuteOfDay ~/ 60).toString().padLeft(2, '0')}:'
    '${(minuteOfDay % 60).toString().padLeft(2, '0')}';
