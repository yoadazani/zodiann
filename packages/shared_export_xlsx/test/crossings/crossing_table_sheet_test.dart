import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart';

import '../support/workbook_bytes.dart';

CrossingTable _table(int rows) => CrossingTable(
  headers: const ['Local date and time', 'Body', 'Sign', 'Degree', 'Motion'],
  rows: [
    for (var i = 0; i < rows; i++)
      ['05.01.2026  14:30', 'Mars', 'Aries', '${i % 30}°', '℞ Retrograde'],
  ],
);

String _part(Uint8List bytes, String name) {
  final file = ZipDecoder().decodeBytes(bytes).findFile(name)!;
  return String.fromCharCodes(file.content as List<int>);
}

void main() {
  test('one sheet with the header and every row as text cells', () {
    final book = readWorkbookBytes(
      buildCrossingTableWorkbook(
        _table(3),
        sheetName: 'Degree crossings',
      ).build(),
    );
    expect(book.sheets.map((s) => s.name), ['Degree crossings']);
    final cells = book.sheet('Degree crossings').cells;
    expect(cells.keys, [1, 2, 3, 4]);
    expect(cells[1]!['A']!.value, 'Local date and time');
    expect(cells[2]!['A']!.value, '05.01.2026  14:30');
    expect(cells[4]!['D']!.value, '2°');
    expect(cells[2]!['E']!.value, '℞ Retrograde');
  });

  test('no cell has a formula', () {
    final book = readWorkbookBytes(
      buildCrossingTableWorkbook(_table(5), sheetName: 'S').build(),
    );
    for (final row in book.sheet('S').cells.values) {
      for (final cell in row.values) {
        expect(cell.formula, isNull);
      }
    }
  });

  test('the header is bold-styled and the header row is frozen', () {
    final bytes = buildCrossingTableWorkbook(_table(1), sheetName: 'S').build();
    final cells = readWorkbookBytes(bytes).sheet('S').cells;
    expect(cells[1]!['A']!.style, '${XlsxStyle.headerLabel}');
    expect(cells[2]!['A']!.style, isNot('${XlsxStyle.headerLabel}'));
    expect(
      _part(bytes, 'xl/worksheets/sheet1.xml'),
      contains('state="frozen"'),
    );
  });

  test('right to left only when asked', () {
    final rtl = buildCrossingTableWorkbook(
      _table(1),
      sheetName: 'S',
      rightToLeft: true,
    ).build();
    final ltr = buildCrossingTableWorkbook(_table(1), sheetName: 'S').build();
    expect(_part(rtl, 'xl/worksheets/sheet1.xml'), contains('rightToLeft="1"'));
    expect(
      _part(ltr, 'xl/worksheets/sheet1.xml'),
      isNot(contains('rightToLeft')),
    );
  });

  test('the file does not ask Excel to recalculate on open', () {
    final bytes = buildCrossingTableWorkbook(_table(1), sheetName: 'S').build();
    expect(_part(bytes, 'xl/workbook.xml'), isNot(contains('fullCalcOnLoad')));
  });

  test('2,600 rows are all present', () {
    final book = readWorkbookBytes(
      buildCrossingTableWorkbook(_table(2600), sheetName: 'S').build(),
    );
    expect(book.sheet('S').cells.length, 2601);
  });

  test('an illegal sheet name throws', () {
    expect(
      () => buildCrossingTableWorkbook(_table(1), sheetName: 'a:b'),
      throwsArgumentError,
    );
  });
}
