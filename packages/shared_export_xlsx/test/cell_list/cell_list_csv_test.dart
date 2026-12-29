import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/cell_list/cell_list_csv.dart';
import 'package:shared_export_xlsx/src/cell_list/cell_list_layout.dart';
import 'package:shared_export_xlsx/src/cell_list/cell_list_sheet.dart';
import 'package:shared_export_xlsx/src/cell_list/cell_list_text.dart';
import 'package:shared_export_xlsx/src/ooxml/excel_dates.dart';
import 'package:shared_export_xlsx/src/square/square_sheet_input.dart';

import '../support/sheet_read.dart';

// 2026-12-27 (a Sunday) and the same day at 06:00.
const _anchors = {
  SquareMode.numbers: 1,
  SquareMode.dates: 46383,
  SquareMode.datetime: 46383.25,
};

SquareSheetInput _input(
  SquareMode mode,
  int size, {
  num? anchor,
  int step = 4,
}) => SquareSheetInput(
  mode: mode,
  size: size,
  anchor: anchor ?? _anchors[mode]!,
  stepHours: step,
);

String _isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

void main() {
  group('columns', () {
    test('numbers mode', () {
      expect(cellListCsvTable(_input(SquareMode.numbers, 3)).headers, [
        'Number',
        'Square',
        'Square root',
        'Ring',
        'Angle',
        'Direction',
        'Highlight',
        'Position',
      ]);
    });

    test('dates mode swaps square and root for date and day', () {
      expect(cellListCsvTable(_input(SquareMode.dates, 3)).headers, [
        'Number',
        'Date',
        'Day',
        'Ring',
        'Angle',
        'Direction',
        'Highlight',
        'Position',
      ]);
    });

    test('date and time mode adds the time', () {
      expect(cellListCsvTable(_input(SquareMode.datetime, 3)).headers, [
        'Number',
        'Date',
        'Day',
        'Time',
        'Ring',
        'Angle',
        'Direction',
        'Highlight',
        'Position',
      ]);
    });

    test('a translation changes headers and labels only', () {
      final text = CellListText(
        headerNumber: 'מספר',
        directionCenter: 'מרכז',
        weekdays: const ['א', 'ב', 'ג', 'ד', 'ה', 'ו', 'ש'],
      );
      final t = cellListCsvTable(_input(SquareMode.dates, 3), text: text);
      final en = cellListCsvTable(_input(SquareMode.dates, 3));
      expect(t.headers.first, 'מספר');
      expect(t.rows.first[t.headers.indexOf('Direction')], 'מרכז');
      expect(t.rows.first[2], 'א'); // 2026-12-27 is a Sunday
      expect(t.rows.length, en.rows.length);
      expect(t.rows[1][0], en.rows[1][0]);
    });
  });

  group('rows', () {
    test('one row per cell in spiral order, the centre first', () {
      final t = cellListCsvTable(_input(SquareMode.numbers, 5));
      expect(t.rows, hasLength(25));
      expect(t.rows.first.sublist(0, 3), ['1', '1', '1']);
      expect(t.rows[1][0], '2');
      expect(t.rows.first[t.headers.indexOf('Direction')], 'Center');
    });

    test('a position is the cell address in the Square sheet', () {
      final t = cellListCsvTable(_input(SquareMode.numbers, 3));
      final position = t.headers.indexOf('Position');
      expect(t.rows.map((r) => r[position]).toSet(), hasLength(9));
      expect(t.rows.first[position], matches(RegExp(r'^[A-Z]+\d+$')));
    });
  });

  group('number text', () {
    test('is invariant: no grouping, no trailing .0', () {
      final t = cellListCsvTable(_input(SquareMode.numbers, 9, anchor: 1));
      final square = t.headers.indexOf('Square');
      final root = t.headers.indexOf('Square root');
      expect(t.rows[1][square], '4');
      expect(t.rows[1][root], '1.4142135623730951');
      expect(t.rows[80][square], '6561');
      expect(t.rows[80][root], '9');
      // A 45 degree and a 22.5 degree style angle keep their fraction.
      final angle = t.headers.indexOf('Angle');
      expect(
        t.rows.map((r) => r[angle]).where((a) => a.contains('.')),
        isNotEmpty,
      );
      expect(t.rows.expand((r) => r), everyElement(isNot(contains('.0,'))));
      expect(t.rows.expand((r) => r).where((f) => f.endsWith('.0')), isEmpty);
    });

    test('a whole number of any size has no .0 or exponent below 1e21', () {
      final t = cellListCsvTable(
        _input(SquareMode.numbers, 3, anchor: 1000000000000000.0),
      );
      expect(t.rows[0][0], '1000000000000000');
      expect(t.rows[1][0], '1000000000000001');
      expect(t.rows.expand((r) => r), everyElement(isNot(endsWith('.0'))));
    });

    test('a negative anchor writes a leading minus and an empty root', () {
      final t = cellListCsvTable(_input(SquareMode.numbers, 3, anchor: -4));
      final root = t.headers.indexOf('Square root');
      // Values -4 .. 4 in spiral order from the centre.
      expect(t.rows.map((r) => r[0]), [
        '-4',
        '-3',
        '-2',
        '-1',
        '0',
        '1',
        '2',
        '3',
        '4',
      ]);
      expect(t.rows[0][root], '');
      expect(t.rows[3][root], '');
      expect(t.rows[4][root], '0');
      expect(t.rows[8][root], '2');
      expect(t.rows[4][1], '0'); // 0 squared, never "-0" or "0.0"
    });
  });

  group('dates', () {
    test('ISO date, never a locale reading', () {
      final t = cellListCsvTable(_input(SquareMode.dates, 3));
      final date = t.headers.indexOf('Date');
      expect(t.rows[0][date], '2026-12-27');
      expect(t.rows[1][date], '2026-12-28');
    });

    test('the weekday is the calendar weekday', () {
      final t = cellListCsvTable(_input(SquareMode.dates, 3));
      final day = t.headers.indexOf('Day');
      expect(t.rows.take(7).map((r) => r[day]), [
        'Sunday',
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday',
      ]);
    });

    test('2000-02-29 is a Tuesday', () {
      final serial = excelSerialOfDate(DateTime.utc(2000, 2, 29));
      final t = cellListCsvTable(_input(SquareMode.dates, 3, anchor: serial));
      expect(t.rows[0][1], '2000-02-29');
      expect(t.rows[0][2], 'Tuesday');
      expect(t.rows[1][1], '2000-03-01');
      expect(t.rows[1][2], 'Wednesday');
    });

    test('1900-03-01 is a Thursday, the first date the sheet has right', () {
      final serial = excelSerialOfDate(DateTime.utc(1900, 3, 1));
      expect(serial, 61);
      final t = cellListCsvTable(_input(SquareMode.dates, 3, anchor: 61));
      expect(t.rows[0][1], '1900-03-01');
      expect(t.rows[0][2], 'Thursday');
    });

    test(
      '1900-01-01 is a Monday, where the xlsx Cell list shows Sunday (D7)',
      () {
        // A grid that ends before serial 60 still exports: centre 1 .. 9.
        final t = cellListCsvTable(_input(SquareMode.dates, 3, anchor: 1));
        expect(t.rows[0][1], '1900-01-01');
        expect(t.rows[0][2], 'Monday'); // the true weekday
        expect(t.rows[1][1], '1900-01-02');
        expect(t.rows[1][2], 'Tuesday');
        // The sheet's cached weekday for serial 1 is the Excel-bug one.
        final cells = readCells(
          buildCellListSheet(_input(SquareMode.dates, 3, anchor: 1)),
        );
        final letter = CellListLayout.columnLetter(
          SquareMode.dates,
          CellListColumn.weekday,
        );
        expect(cells[CellListLayout.rowOf(0)]![letter]!.value, 'Sunday');
      },
    );

    test('time is HH:mm and the date follows the minute', () {
      final t = cellListCsvTable(_input(SquareMode.datetime, 3));
      final date = t.headers.indexOf('Date');
      final time = t.headers.indexOf('Time');
      expect(t.rows[0][date], '2026-12-27');
      expect(t.rows[0][time], '06:00');
      expect(t.rows[1][time], '10:00');
      expect(t.rows[5][date], '2026-12-28'); // 06:00 + 5 * 4 h = 02:00 next day
      expect(t.rows[5][time], '02:00');
    });

    test('a sub-minute anchor cannot show 00:00 on the previous day', () {
      // 06:00:00 less a tenth of a second, as the sheet's formulas read it.
      final t = cellListCsvTable(
        _input(SquareMode.datetime, 3, anchor: 46383.25 - 0.1 / 86400),
      );
      expect(t.rows[0][1], '2026-12-27');
      expect(t.rows[0][3], '06:00');
    });
  });

  group('parity with the xlsx Cell list (serial 61 and later)', () {
    for (final mode in SquareMode.values) {
      for (final size in [3, 9, 61]) {
        test('${mode.name} $size x $size', () {
          final input = _input(mode, size);
          final csv = cellListCsvTable(input);
          final cells = readCells(buildCellListSheet(input));
          final columns = CellListLayout.columns(mode);
          expect(csv.rows, hasLength(size * size));
          for (var k = 0; k < size * size; k++) {
            final row = cells[CellListLayout.rowOf(k)]!;
            for (var i = 0; i < columns.length; i++) {
              final column = columns[i];
              final cached = row[CellListLayout.columnLetter(mode, column)]!;
              final field = csv.rows[k][i];
              final reason = 'k=$k ${column.name}';
              switch (column) {
                case CellListColumn.number ||
                    CellListColumn.square ||
                    CellListColumn.ring ||
                    CellListColumn.angle:
                  expect(num.parse(field), cached.number, reason: reason);
                case CellListColumn.squareRoot:
                  if (cached.type == 'str') {
                    expect(field, cached.value, reason: reason);
                  } else {
                    expect(num.parse(field), cached.number, reason: reason);
                  }
                case CellListColumn.date:
                  expect(
                    field,
                    _isoDate(excelDateOfSerial(cached.number.floor())),
                    reason: reason,
                  );
                case CellListColumn.time:
                  final minutes = (cached.number * 1440).round();
                  final hh = (minutes ~/ 60).toString().padLeft(2, '0');
                  final mm = (minutes % 60).toString().padLeft(2, '0');
                  expect(field, '$hh:$mm', reason: reason);
                case CellListColumn.weekday ||
                    CellListColumn.direction ||
                    CellListColumn.highlight ||
                    CellListColumn.position:
                  expect(field, cached.value, reason: reason);
              }
            }
          }
        });
      }
    }
  });

  group('file', () {
    test('starts with the UTF-8 byte-order mark', () {
      final bytes = buildCellListCsv(_input(SquareMode.numbers, 3));
      expect(bytes.sublist(0, 3), [0xEF, 0xBB, 0xBF]);
    });

    test('CRLF line ends, header first, size squared plus one lines', () {
      final bytes = buildCellListCsv(_input(SquareMode.dates, 9));
      final text = utf8.decode(bytes.sublist(3));
      expect(text, endsWith('\r\n'));
      expect(text.contains(RegExp(r'(?<!\r)\n')), isFalse);
      final lines = text.split('\r\n')..removeLast();
      expect(lines, hasLength(9 * 9 + 1));
      expect(
        lines.first,
        'Number,Date,Day,Ring,Angle,Direction,Highlight,Position',
      );
    });

    test('a text with a comma or a quote is quoted', () {
      final text = CellListText(
        headerRing: 'Ring, "inner"',
        directionCenter: 'Mid,point',
      );
      final bytes = buildCellListCsv(_input(SquareMode.numbers, 3), text: text);
      final out = utf8.decode(bytes.sublist(3));
      expect(out, contains('"Ring, ""inner"""'));
      expect(out, contains('"Mid,point"'));
    });

    test('Hebrew text survives the encoding', () {
      final text = CellListText(directionCenter: 'מרכז');
      final bytes = buildCellListCsv(_input(SquareMode.numbers, 3), text: text);
      expect(utf8.decode(bytes.sublist(3)), contains('מרכז'));
    });

    test('the largest square has 3,721 data lines', () {
      final bytes = buildCellListCsv(_input(SquareMode.datetime, 61));
      final lines = utf8.decode(bytes.sublist(3)).split('\r\n')..removeLast();
      expect(lines, hasLength(3721 + 1));
    });
  });

  group('file name', () {
    test('adds _cell-list and the csv extension to the xlsx name', () {
      expect(
        cellListCsvFileName(SquareMode.dates, 43),
        'gann-square-of-nine_dates_43x43_cell-list.csv',
      );
      expect(
        cellListCsvFileName(SquareMode.numbers, 9),
        'gann-square-of-nine_numbers_9x9_cell-list.csv',
      );
      expect(
        cellListCsvFileName(SquareMode.datetime, 61),
        'gann-square-of-nine_datetime_61x61_cell-list.csv',
      );
    });

    test('refuses a size the workbook cannot hold', () {
      expect(
        () => cellListCsvFileName(SquareMode.numbers, 4),
        throwsArgumentError,
      );
      expect(
        () => cellListCsvFileName(SquareMode.numbers, 63),
        throwsArgumentError,
      );
    });
  });
}
