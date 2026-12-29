// EX-16: the allow-list and the scanner (ZOD-XLS-012).
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/src/ooxml/formula_policy.dart';

void main() {
  test('the allow-list is exactly the reviewed set of 17 functions', () {
    expect(allowedFormulaFunctions, {
      'IF',
      'AND',
      'NOT',
      'SQRT',
      'MOD',
      'ROUNDUP',
      'ROUNDDOWN',
      'INT',
      'NOW',
      'CHOOSE',
      'WEEKDAY',
      'ADDRESS',
      'ROW',
      'COLUMN',
      'INDEX',
      'MATCH',
      'ISNUMBER',
    });
    expect(allowedFormulaFunctions, hasLength(17));
  });

  group('formulaViolations accepts', () {
    for (final f in [
      'IF(AND(B7>0,NOT(C7)),SQRT(B7),0)',
      '=MOD(INT(NOW()),7)',
      'ROUNDDOWN(1.5,0)',
      "'Cell list'!A1+1",
      r'INDEX($A$1:$A$9,MATCH(B2,$A$1:$A$9,0))',
      'IF(1,"SUM(x)",0)',
      "'Data (1)'!A1+1",
      'IF(1,"a""b(",0)',
      '#REF!',
      'IF(1,#N/A,0)',
      'Sheet!#REF!',
      'IF(1,"#",0)',
      'IF(1,"{",0)',
      'mod(5,2)',
      '-1E+15',
    ]) {
      test(f, () => expect(formulaViolations(f), isEmpty));
    }
  });

  group('formulaViolations reports', () {
    final cases = <String, List<String>>{
      'SUM(A1:A3)': ['function SUM'],
      'sum (A1)': ['function SUM'],
      '_xlfn.XLOOKUP(A1,B:B,C:C)': ['function _XLFN.XLOOKUP'],
      '_xlfn._xlws.FILTER(A1:A9,B1:B9)': ['function _XLFN._XLWS.FILTER'],
      'LET(x,1,x)': ['function LET'],
      'SEQUENCE(3)': ['function SEQUENCE'],
      'IF(1,SUM(A1),AVERAGE(A1))': ['function AVERAGE', 'function SUM'],
      'SUM(A1)+SUM(B1)': ['function SUM'],
      'A1#': ['spill reference'],
      'IF(1,2,3)#': ['spill reference'],
      '@A1': ['implicit intersection'],
      '{1,2,3}': ['array constant'],
      '[1]Sheet1!A1': ['external reference'],
      "'[1]My Sheet'!A1": ['external reference'],
      r"'C:\d\[b.xlsx]S'!A1": ['external reference'],
      'my_#': ['spill reference'],
      'x.#': ['spill reference'],
    };
    cases.forEach((f, expected) {
      test(f, () => expect(formulaViolations(f), expected));
    });
  });

  group('packageViolations', () {
    const okParts = [
      '[Content_Types].xml',
      'xl/workbook.xml',
      'xl/worksheets/sheet1.xml',
      'xl/styles.xml',
    ];
    const okTypes = [
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml',
    ];

    test('is empty for the real part list shape', () {
      expect(
        packageViolations(partNames: okParts, contentTypes: okTypes),
        isEmpty,
      );
    });

    for (final part in [
      'xl/vbaProject.bin',
      'xl/metadata.xml',
      'xl/externalLinks/externalLink1.xml',
      'xl/macrosheets/sheet1.xml',
      'xl/dialogsheets/sheet1.xml',
      'xl/activeX/activeX1.xml',
    ]) {
      test('flags $part', () {
        expect(
          packageViolations(
            partNames: [...okParts, part],
            contentTypes: okTypes,
          ),
          isNotEmpty,
        );
      });
    }

    test('flags a macro-enabled content type', () {
      expect(
        packageViolations(
          partNames: okParts,
          contentTypes: [
            'application/vnd.ms-excel.sheet.macroEnabled.main+xml',
          ],
        ),
        isNotEmpty,
      );
    });
  });
}
