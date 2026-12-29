// EX-16 (ZOD-XLS-012): in a debug or test build the sheet writer asserts that
// every formula it writes is inside the allow-list. The asserts fire when the
// sheet is serialized, never in a constructor or a setter.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/src/ooxml/cells.dart';
import 'package:shared_export_xlsx/src/ooxml/sheet.dart';
import 'package:shared_export_xlsx/src/ooxml/workbook.dart';

final throwsAssertion = throwsA(isA<AssertionError>());

XlsxSheet validated({String f1 = '1', String f2 = '9'}) =>
    XlsxSheet('S')..addValidation(
      type: XlsxValidationType.whole,
      range: 'C1',
      formula1: f1,
      formula2: f2,
      errorTitle: 'Bad',
      error: 'No',
    );

void main() {
  for (final (name, cell) in <(String, XlsxCell)>[
    ('number', const XlsxFormula('SUM(1)', cached: 1)),
    ('bool', const XlsxBoolFormula('=SUM(1)>0', cached: true)),
    ('text', const XlsxTextFormula('LET(x,1,x)', cached: '')),
  ]) {
    test('a $name formula outside the list is rejected at write time', () {
      final s = XlsxSheet('S');
      s.set(1, 1, cell); // the setter accepts it
      expect(s.toXml, throwsAssertion);
    });
  }

  test('a conditional-format formula outside the list is rejected', () {
    final s = XlsxSheet('S')
      ..addConditionalFormat(
        range: 'A1',
        formula: '=_xlfn.XLOOKUP(1,A1,B1)',
        dxf: 0,
        priority: 1,
      );
    expect(s.toXml, throwsAssertion);
  });

  test('a validation bound outside the list is rejected', () {
    expect(validated().toXml, returnsNormally);
    expect(validated(f1: 'SUM(1)').toXml, throwsAssertion);
    expect(validated(f2: 'SUM(1)').toXml, throwsAssertion);
  });

  test(
    'a defined name outside the list is rejected when the book is built',
    () {
      XlsxWorkbook book(String ref) => XlsxWorkbook()
        ..sheets.add(XlsxSheet('S'))
        ..definedNames['X'] = ref;
      expect(book(r'S!$A$1').build, returnsNormally);
      expect(book('SUM(1)').build, throwsAssertion);
    },
  );

  test('allowed formulas, with or without the leading =, are written', () {
    final s = XlsxSheet('S')
      ..set(1, 1, const XlsxFormula(' =IF(1,2,3)', cached: 2))
      ..set(2, 1, const XlsxFormula('MOD(5,2)', cached: 1));
    expect(s.toXml, returnsNormally);
  });
}
