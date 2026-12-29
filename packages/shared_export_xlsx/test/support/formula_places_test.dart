import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/src/ooxml/cells.dart';
import 'package:shared_export_xlsx/src/ooxml/sheet.dart';
import 'package:shared_export_xlsx/src/ooxml/workbook.dart';

import 'formula_places.dart';
import 'workbook_bytes.dart';

List<int> _book() {
  final s = XlsxSheet('Data')
    ..set(1, 1, const XlsxFormula('=1+1', cached: 2))
    ..addConditionalFormat(range: 'A1:B2', formula: 'A1>1', dxf: 0, priority: 1)
    ..addValidation(
      type: XlsxValidationType.whole,
      range: 'C1',
      formula1: '1',
      formula2: '9',
      errorTitle: 'Bad',
      error: 'No',
    );
  return (XlsxWorkbook()
        ..sheets.add(s)
        ..definedNames['Anchor'] = r'Data!$A$1')
      .build();
}

void main() {
  test('reads the four formula places, the parts and the content types', () {
    final w = readWorkbookFormulas(_book());
    expect(w.inPlace('cell').map((p) => p.text), ['1+1']);
    expect(w.inPlace('conditional').map((p) => p.text), ['A1>1']);
    expect(w.inPlace('validation').map((p) => p.text), ['1', '9']);
    expect(w.inPlace('definedName').map((p) => p.text), [r'Data!$A$1']);
    expect(w.inPlace('cell').single.sheet, 'Data');
    expect(w.partNames, contains('xl/workbook.xml'));
    expect(w.contentTypes, isNotEmpty);
    expect(w.arrayMarkers, isEmpty);
  });

  test('reports an array formula and a cell-metadata attribute', () {
    final array = replaceInPart(
      _book(),
      'xl/worksheets/sheet1.xml',
      '<f>',
      '<f t="array" ref="A1">',
    );
    expect(readWorkbookFormulas(array).arrayMarkers, ['Data: f t="array"']);
    final cm = replaceInPart(
      _book(),
      'xl/worksheets/sheet1.xml',
      '<f>',
      '<f cm="1">',
    );
    expect(readWorkbookFormulas(cm).arrayMarkers, ['Data: cm on f']);
  });

  test('addPart adds a part and replaceInPart rejects an absent text', () {
    final b = addPart(_book(), 'xl/vbaProject.bin', 'x');
    expect(readWorkbookFormulas(b).partNames, contains('xl/vbaProject.bin'));
    expect(
      () => replaceInPart(_book(), 'xl/workbook.xml', 'nope-nope', 'x'),
      throwsStateError,
    );
  });
}
