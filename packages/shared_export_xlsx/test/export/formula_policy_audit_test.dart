// EX-16 (ZOD-XLS-012): every formula the assembled export workbook stores,
// in all four places, calls only functions of the allow-list, and the package
// holds no macro, external link or dynamic-array metadata.
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/export/export_workbook.dart';
import 'package:shared_export_xlsx/src/ooxml/formula_policy.dart';
import 'package:shared_export_xlsx/src/square/square_sheet_input.dart';

import '../support/formula_eval.dart' show functionNames, supportedFunctions;
import '../support/formula_places.dart';
import '../support/workbook_bytes.dart';

const _anchors = {
  SquareMode.numbers: 1.0,
  SquareMode.dates: 46383.0, // 2026-12-27
  SquareMode.datetime: 46383.25,
};

List<int> _build(SquareMode mode, int size) => buildExportWorkbook(
  SquareSheetInput(
    mode: mode,
    size: size,
    anchor: _anchors[mode]!,
    stepHours: 6,
  ),
  exportedAt: DateTime.utc(2026, 12, 30, 12),
).build();

/// Every violation of EX-16 in [bytes], one readable line each.
List<String> auditWorkbook(List<int> bytes) {
  final w = readWorkbookFormulas(bytes);
  return [
    for (final p in w.places)
      for (final v in formulaViolations(p.text)) '$v in $p',
    ...packageViolations(partNames: w.partNames, contentTypes: w.contentTypes),
    ...w.arrayMarkers,
  ];
}

void main() {
  for (final mode in SquareMode.values) {
    for (final size in [3, 9, 61]) {
      group('${mode.name} ${size}x$size', () {
        late final List<int> bytes = _build(mode, size);

        test('uses only allowed functions and no macro or array parts', () {
          expect(auditWorkbook(bytes), isEmpty);
        });

        test('the audit saw every sheet and all four formula places', () {
          final w = readWorkbookFormulas(bytes);
          for (final place in [
            'cell',
            'conditional',
            'validation',
            'definedName',
          ]) {
            expect(w.inPlace(place), isNotEmpty, reason: place);
          }
          final withCells = {for (final p in w.inPlace('cell')) p.sheet};
          expect(
            withCells,
            containsAll(
              mode == SquareMode.numbers
                  ? ['Square', 'Cell list', 'Helper']
                  : ['Square', 'Cell list', 'Details', 'Helper'],
            ),
          );
        });
      });
    }
  }

  test('the evaluator knows only functions of the allow-list', () {
    expect(allowedFormulaFunctions.containsAll(supportedFunctions), isTrue);
    // The one allowed function no sheet uses and the evaluator does not know.
    expect(allowedFormulaFunctions.difference(supportedFunctions), {
      'ROUNDDOWN',
    });
  });

  test('the functions seen across all nine workbooks are allowed', () {
    final seen = <String>{
      for (final mode in SquareMode.values)
        for (final size in [3, 9, 61])
          for (final p in readWorkbookFormulas(_build(mode, size)).places)
            ...functionNames(p.text),
    };
    expect(seen, isNotEmpty);
    expect(allowedFormulaFunctions.containsAll(seen), isTrue, reason: '$seen');
  });

  group('mutations: every place and every marker is audited', () {
    final base = _build(SquareMode.dates, 9);
    const sq = 'xl/worksheets/sheet1.xml';

    Matcher flags(String what) => contains(contains(what));
    String esc(String f) => f
        .replaceAll("&", "&amp;")
        .replaceAll("<", "&lt;")
        .replaceAll(">", "&gt;");

    test('a cell formula', () {
      final w = readWorkbookFormulas(base);
      final f = w.inPlace('cell').firstWhere((p) => p.sheet == 'Square').text;
      final b = replaceInPart(base, sq, '<f>${esc(f)}</f>', '<f>SUM(B7)</f>');
      expect(auditWorkbook(b), flags('function SUM'));
    });

    test('a conditional-format formula', () {
      final f = readWorkbookFormulas(base).inPlace('conditional').first.text;
      final b = replaceInPart(
        base,
        sq,
        '<formula>${esc(f)}</formula>',
        '<formula>_xlfn.XLOOKUP(1,A1,B1)</formula>',
      );
      expect(auditWorkbook(b), flags('function _XLFN.XLOOKUP'));
    });

    test('a data-validation formula', () {
      final b = replaceInPart(base, sq, '<formula1>', '<formula1>SUM(1)+');
      expect(auditWorkbook(b), flags('function SUM'));
    });

    test('a defined name', () {
      final b = replaceInPart(
        base,
        'xl/workbook.xml',
        '</definedNames>',
        '<definedName name="Bad">LAMBDA(x,x)</definedName></definedNames>',
      );
      expect(auditWorkbook(b), flags('function LAMBDA'));
    });

    test('a Helper cell formula', () {
      final w = readWorkbookFormulas(base);
      final f = w.inPlace('cell').firstWhere((p) => p.sheet == 'Helper').text;
      final part = _partOf(base, 'Helper');
      final b = replaceInPart(
        base,
        part,
        '<f>${esc(f)}</f>',
        '<f>_xlfn._xlws.FILTER(A1:A9,B1:B9)</f>',
      );
      expect(auditWorkbook(b), flags('function _XLFN._XLWS.FILTER'));
    });

    test('an array formula and a cell-metadata attribute', () {
      final a = replaceInPart(base, sq, '<f>', '<f t="array" ref="A1">');
      expect(auditWorkbook(a), flags('t="array"'));
      final c = replaceInPart(base, sq, '<f>', '<f cm="1">');
      expect(auditWorkbook(c), flags('cm on f'));
    });

    test('a macro part, a metadata part and a macro content type', () {
      expect(
        auditWorkbook(addPart(base, 'xl/vbaProject.bin', 'x')),
        flags('part xl/vbaProject.bin'),
      );
      expect(
        auditWorkbook(addPart(base, 'xl/metadata.xml', '<metadata/>')),
        flags('part xl/metadata.xml'),
      );
      final b = replaceInPart(
        base,
        '[Content_Types].xml',
        'spreadsheetml.sheet.main+xml',
        'ms-excel.sheet.macroEnabled.main+xml',
      );
      expect(auditWorkbook(b), flags('macroEnabled'));
    });
  });
}

String _partOf(List<int> bytes, String sheet) =>
    readWorkbookBytes(bytes).sheet(sheet).part;
