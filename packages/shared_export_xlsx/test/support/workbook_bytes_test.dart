import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/src/ooxml/cells.dart';
import 'package:shared_export_xlsx/src/ooxml/sheet.dart';
import 'package:shared_export_xlsx/src/ooxml/workbook.dart';

import 'workbook_bytes.dart';
import 'workbook_eval.dart';

List<int> _book() {
  final main = XlsxSheet("It's here")
    ..set(1, 1, const XlsxNumber(5))
    ..set(2, 1, const XlsxFormula('Anchor*2', cached: 10));
  final hidden = XlsxSheet('Helper', hidden: true)
    ..set(1, 1, const XlsxText('k'))
    ..set(2, 1, const XlsxFormula('2+3', cached: 5));
  return (XlsxWorkbook()
        ..sheets.addAll([main, hidden])
        ..definedNames['Anchor'] = "'It''s here'!\$A\$1")
      .build();
}

void main() {
  test('order, hidden state, names and calcPr read back from the bytes', () {
    final book = readWorkbookBytes(_book());
    expect([for (final s in book.sheets) s.name], ["It's here", 'Helper']);
    expect([for (final s in book.sheets) s.hidden], [false, true]);
    expect(book.names, {'Anchor': ("It's here", 'A1')});
    expect(book.calcPr['fullCalcOnLoad'], '1');
    expect(book.sheet('Helper').cells[2]!['A']!.formula, '2+3');
    expect(book.sheet("It's here").cells[2]!['A']!.value, '10');
  });

  test('the evaluator resolves a quoted name and takes an override', () {
    final book = readWorkbookBytes(_book());
    final plain = WorkbookEval.fromRead(book, now: 0);
    expect(plain.value("It's here", 'A2'), 10);
    expect(plain.value('Helper', 'A2'), 5);
    final typed = WorkbookEval.fromRead(
      book,
      now: 0,
      overrides: const {'Anchor': 7},
    );
    expect(typed.value("It's here", 'A2'), 14);
  });

  test('rewriteSheetValue changes one cached value and the file reopens', () {
    final bytes = _book();
    final changed = rewriteSheetValue(bytes, "It's here", 'A2', '11');
    final back = readWorkbookBytes(changed);
    expect(back.sheet("It's here").cells[2]!['A']!.value, '11');
    expect(back.sheet("It's here").cells[1]!['A']!.value, '5');
    expect(back.sheet('Helper').cells[2]!['A']!.value, '5');
    expect(
      () => rewriteSheetValue(bytes, 'Helper', 'A1', '1'),
      throwsStateError,
      reason: 'an inline text has no <v> to rewrite',
    );
  });
}
