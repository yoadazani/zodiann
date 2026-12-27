import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/helper/helper_layout.dart';
import 'package:shared_export_xlsx/src/helper/helper_sheet.dart';
import 'package:shared_export_xlsx/src/ooxml/cells.dart';
import 'package:shared_export_xlsx/src/ooxml/sheet.dart';
import 'package:shared_export_xlsx/src/ooxml/workbook.dart';
import 'package:xml/xml.dart';

import '../support/formula_eval.dart';
import '../support/xml_support.dart';

/// One written cell, read back from the serialized sheet XML.
class Written {
  Written(this.type, this.formula, this.value);
  final String? type;
  final String? formula;
  final String value;

  num get number => num.parse(value);
  bool get boolean => value == '1';
}

/// Rows of the sheet XML: row number to column letter to cell.
Map<int, Map<String, Written>> readCells(XlsxSheet sheet) {
  final doc = parseOoxml(sheet.toXml());
  final rows = <int, Map<String, Written>>{};
  for (final c in doc.findAllElements('c')) {
    final ref = c.getAttribute('r')!;
    final m = RegExp(r'^([A-Z]+)(\d+)$').firstMatch(ref)!;
    rows.putIfAbsent(int.parse(m[2]!), () => {})[m[1]!] = Written(
      c.getAttribute('t'),
      c.getElement('f')?.innerText,
      c.getElement('v')?.innerText ??
          c.findAllElements('t').firstOrNull?.innerText ??
          '',
    );
  }
  return rows;
}

/// The values of columns B to G of the row of step [k], evaluated from the
/// formulas only. Column A (the constant) is the sole input; each column is
/// evaluated in order and a reference resolves to the value evaluated here,
/// never to a cached one.
Map<HelperColumn, Object> evaluateRow(
  Map<String, Written> row,
  int k, {
  Map<HelperColumn, String>? formulaOverride,
}) {
  final sheetRow = HelperLayout.rowOf(k);
  final values = <String, Object>{'A$sheetRow': row['A']!.number};
  final out = <HelperColumn, Object>{HelperColumn.k: row['A']!.number};
  for (final column in HelperColumn.values.skip(1)) {
    final formula = formulaOverride?[column] ?? row[column.letter]!.formula!;
    final v = evaluateFormula(formula, (ref) {
      final got = values[ref];
      if (got == null) throw StateError('$ref is not evaluated yet');
      return got;
    });
    values['${column.letter}$sheetRow'] = v;
    out[column] = v;
  }
  return out;
}

void main() {
  group('structure', () {
    test('a size 3 Helper is hidden, named Helper and has 9 data rows', () {
      final s = buildHelperSheet(size: 3);
      expect(s.name, 'Helper');
      expect(s.hidden, isTrue);
      final rows = readCells(s);
      expect(rows.keys.toList()..sort(), [for (var r = 1; r <= 10; r++) r]);
    });

    test('headers, constants and formulas are where the layout says', () {
      final rows = readCells(buildHelperSheet(size: 3));
      expect(
        [for (final c in HelperColumn.values) rows[1]![c.letter]!.value],
        ['k', 'Ring', 'Index', 'Angle', 'Blue', 'Yellow', 'Gray'],
      );
      for (var k = 0; k < 9; k++) {
        final row = rows[HelperLayout.rowOf(k)]!;
        expect(row['A']!.formula, isNull, reason: 'k is a constant');
        expect(row['A']!.number, k);
        for (final c in HelperColumn.values.skip(1)) {
          expect(row[c.letter]!.formula, isNotNull, reason: '${c.name} row $k');
        }
      }
    });

    test('the formulas are the planned text for step 0 (row 2)', () {
      final row = readCells(buildHelperSheet(size: 3))[2]!;
      expect(row['B']!.formula, 'IF(A2=0,0,ROUNDUP((SQRT(A2+1)-1)/2,0))');
      expect(
        row['C']!.formula,
        'IF(B2=0,0,MOD(A2-(2*B2-1)*(2*B2-1)-(B2-1),8*B2))',
      );
      expect(row['D']!.formula, 'IF(B2=0,0,45*C2/B2)');
      expect(row['E']!.formula, 'IF(B2=0,FALSE,AND(B2>0,MOD(C2,2*B2)=0))');
      expect(row['F']!.formula, 'IF(B2=0,FALSE,AND(NOT(E2),MOD(C2,B2)=0))');
      expect(
        row['G']!.formula,
        'IF(B2=0,FALSE,AND(NOT(E2),NOT(F2),MOD(2*C2,B2)=0))',
      );
    });

    test('Boolean columns are t="b" and the others are not', () {
      final rows = readCells(buildHelperSheet(size: 9));
      for (final row in rows.entries.where((e) => e.key >= 2)) {
        for (final c in HelperColumn.values) {
          final isBool = const {
            HelperColumn.blue,
            HelperColumn.yellow,
            HelperColumn.gray,
          }.contains(c);
          final w = row.value[c.letter]!;
          expect(w.type, isBool ? 'b' : isNull, reason: '${c.name} ${row.key}');
          if (isBool) expect(const ['0', '1'], contains(w.value));
        }
      }
    });

    test('an even, too small or too large size throws', () {
      for (final bad in [-1, 0, 1, 2, 4, 10, 62, 63, 99]) {
        expect(() => buildHelperSheet(size: bad), throwsArgumentError);
      }
    });

    test('a workbook with a visible first sheet and the Helper serializes', () {
      final wb = XlsxWorkbook()
        ..sheets.add(XlsxSheet('Square')..set(1, 1, const XlsxNumber(1)))
        ..sheets.add(buildHelperSheet(size: 9));
      expect(wb.build(), isNotEmpty);
    });
  });

  group('every row against gann_core', () {
    for (final size in [3, 9, 43, 61]) {
      test('size $size: evaluated formulas and cached values', () {
        final rows = readCells(buildHelperSheet(size: size));
        expect(rows.length, HelperLayout.rowCount(size));
        for (var k = 0; k < size * size; k++) {
          final row = rows[HelperLayout.rowOf(k)]!;
          // gann_core's own k is the ring; the Helper's k is the number - 1.
          final cell = spiralCell(k + 1);
          final category = classifyHighlight(cell);
          final expected = <HelperColumn, Object>{
            HelperColumn.ring: cell.ring,
            HelperColumn.ringIndex: cell.stepsFromAxis ?? 0,
            HelperColumn.angle: cell.angle ?? 0,
            HelperColumn.blue: category == HighlightCategory.axis,
            HelperColumn.yellow: category == HighlightCategory.diagonal,
            HelperColumn.gray: category == HighlightCategory.eighth,
          };
          final evaluated = evaluateRow(row, k);
          for (final c in expected.keys) {
            expect(evaluated[c], expected[c], reason: 'step $k ${c.name}');
            // The written cache is what the formula gives.
            final w = row[c.letter]!;
            final cached = w.type == 'b' ? w.boolean : w.number;
            expect(cached, evaluated[c], reason: 'cache of step $k ${c.name}');
          }
        }
      });
    }

    test('T-EX-4: a 9x9 square has 16 blue, 16 yellow and 16 gray', () {
      final rows = readCells(buildHelperSheet(size: 9));
      var blue = 0, yellow = 0, gray = 0;
      for (var k = 0; k < 81; k++) {
        final v = evaluateRow(rows[HelperLayout.rowOf(k)]!, k);
        if (v[HelperColumn.blue] == true) blue++;
        if (v[HelperColumn.yellow] == true) yellow++;
        if (v[HelperColumn.gray] == true) gray++;
      }
      expect([blue, yellow, gray], [16, 16, 16]);
    });
  });

  group('the centre row and the guard', () {
    test('Blue, Yellow and Gray are FALSE, not errors, at step 0', () {
      final v = evaluateRow(readCells(buildHelperSheet(size: 3))[2]!, 0);
      expect(v[HelperColumn.blue], isFalse);
      expect(v[HelperColumn.yellow], isFalse);
      expect(v[HelperColumn.gray], isFalse);
    });

    test('without the guard the spec formula is #DIV/0! at step 0', () {
      // The spec's literal formula, defined here only (Decision 2).
      const unguarded = {
        HelperColumn.blue: 'AND(B2>0,MOD(C2,2*B2)=0)',
        HelperColumn.yellow: 'AND(B2>0,NOT(E2),MOD(C2,B2)=0)',
      };
      final v = evaluateRow(
        readCells(buildHelperSheet(size: 3))[2]!,
        0,
        formulaOverride: unguarded,
      );
      expect(v[HelperColumn.blue], isA<FormulaError>());
      expect(v[HelperColumn.yellow], isA<FormulaError>());
    });
  });

  group('the allowed formula set (EX-16)', () {
    test('only IF, AND, NOT, SQRT, MOD and ROUNDUP; no ^, Anchor or sheet', () {
      final rows = readCells(buildHelperSheet(size: 9));
      final names = <String>{};
      for (final row in rows.values) {
        for (final w in row.values) {
          final f = w.formula;
          if (f == null) continue;
          names.addAll(functionNames(f));
          expect(f, isNot(contains('^')));
          expect(f.toLowerCase(), isNot(contains('anchor')));
          expect(f, isNot(contains('!')));
        }
      }
      expect(names, {'IF', 'AND', 'NOT', 'SQRT', 'MOD', 'ROUNDUP'});
    });
  });
}
