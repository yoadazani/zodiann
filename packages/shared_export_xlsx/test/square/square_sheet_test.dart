import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/helper/helper_layout.dart';
import 'package:shared_export_xlsx/src/helper/helper_sheet.dart';
import 'package:shared_export_xlsx/src/ooxml/styles.dart';
import 'package:shared_export_xlsx/src/square/square_highlight.dart';
import 'package:shared_export_xlsx/src/square/square_layout.dart';
import 'package:shared_export_xlsx/src/square/square_sheet.dart';
import 'package:shared_export_xlsx/src/square/square_sheet_input.dart';
import 'package:shared_export_xlsx/src/square/square_sheet_text.dart';
import 'package:xml/xml.dart';

import '../support/formula_eval.dart';
import '../support/sheet_read.dart';
import '../support/xml_support.dart';

/// The default anchors of the tests: 2026-12-27 as a date serial, the same
/// day at 06:00 as a moment, and the number 1.
const _anchors = {
  SquareMode.numbers: 1.0,
  SquareMode.dates: 46383.0,
  SquareMode.datetime: 46383.25,
};

SquareSheet build(
  SquareMode mode, {
  int size = 9,
  num? anchor,
  int step = 4,
  SquareSheetText text = const SquareSheetText(),
  String sheetName = 'Square',
}) => buildSquareSheet(
  SquareSheetInput(
    mode: mode,
    size: size,
    anchor: anchor ?? _anchors[mode]!,
    stepHours: step,
  ),
  text: text,
  sheetName: sheetName,
);

XmlElement root(SquareSheet s) => parseOoxml(s.sheet.toXml()).rootElement;

/// What a spreadsheet gives each cell: the formulas evaluated with the
/// Helper's constants and the named cells.
Object evaluate(String formula, num anchor, num step) {
  return evaluateFormula(formula, (ref) {
    if (ref == 'Anchor') return anchor;
    if (ref == 'StepHours') return step;
    final m = RegExp(r'^Helper!A(\d+)$').firstMatch(ref);
    if (m != null) return int.parse(m[1]!) - HelperLayout.firstDataRow;
    throw StateError('unexpected reference $ref');
  });
}

int _columnNumber(String letters) =>
    letters.codeUnits.fold(0, (n, c) => n * 26 + (c - 0x40));

void main() {
  group('the centre cell is the input', () {
    for (final mode in SquareMode.values) {
      test(
        '${mode.name}: a constant carrying the anchor, in the input style',
        () {
          final rows = readCells(build(mode).sheet);
          final centre = rows[10]!['E']!;
          expect(centre.formula, isNull);
          expect(centre.number, _anchors[mode]);
          expect(centre.style, switch (mode) {
            SquareMode.numbers => '${XlsxStyle.inputNumber}',
            SquareMode.dates => '${XlsxStyle.inputDate}',
            SquareMode.datetime => '${XlsxStyle.inputDateTime}',
          });
        },
      );
    }
  });

  group('every other cell is a live formula', () {
    for (final mode in SquareMode.values) {
      for (final size in [3, 9, 61]) {
        test('${mode.name} $size: text, style and exact cache', () {
          final anchor = _anchors[mode]!;
          final rows = readCells(build(mode, size: size).sheet);
          final gridStyle = switch (mode) {
            SquareMode.numbers => '${XlsxStyle.gridCell}',
            SquareMode.dates => '${XlsxStyle.gridDate}',
            SquareMode.datetime => '${XlsxStyle.gridDateTime}',
          };
          for (var k = 1; k < size * size; k++) {
            final cell =
                rows[SquareLayout.rowOf(size, k)]![SquareLayout.columnLetter(
                  SquareLayout.columnOf(size, k),
                )]!;
            final helperRef = HelperLayout.ref(
              HelperColumn.k,
              k,
              absolute: true,
            );
            final text = mode == SquareMode.datetime
                ? 'Anchor+$helperRef*StepHours/24'
                : 'Anchor+$helperRef';
            expect(cell.formula, text, reason: 'step $k');
            expect(cell.style, gridStyle, reason: 'style of step $k');
            final value = evaluate(cell.formula!, anchor, 4);
            // The cache is exactly what the formula gives (EX-15).
            expect(cell.number, value, reason: 'cache of step $k');
          }
        });
      }
    }

    test(
      'date-and-time: the cache uses the formula\'s order of operations',
      () {
        final rows = readCells(build(SquareMode.datetime, step: 6).sheet);
        // Step 1 sits west of the centre: D10.
        expect(rows[10]!['D']!.number, 46383.25 + (1 * 6) / 24);
      },
    );

    test(
      'date-and-time: every cache is bit-for-bit the formula\'s value, even '
      'where the rounding is exposed (a small anchor, a step of 7 hours)',
      () {
        for (final step in [7, 5, 11, 23]) {
          final rows = readCells(
            build(SquareMode.datetime, anchor: 61.1, step: step).sheet,
          );
          for (var k = 1; k < 81; k++) {
            final cell =
                rows[SquareLayout.rowOf(9, k)]![SquareLayout.columnLetter(
                  SquareLayout.columnOf(9, k),
                )]!;
            expect(
              cell.number,
              evaluate(cell.formula!, 61.1, step),
              reason: 'step $step, k $k',
            );
          }
        }
      },
    );

    test('a decimal and a negative anchor in numbers mode', () {
      for (final a in [0, -5, 2.5, 100]) {
        final rows = readCells(build(SquareMode.numbers, anchor: a).sheet);
        expect(rows[10]!['E']!.number, a);
        expect(rows[10]!['D']!.number, a + 1);
      }
    });
  });

  group(
    'geometry never depends on the value (the numeric-anchor decision)',
    () {
      for (final mode in SquareMode.values) {
        test(
          '${mode.name}: no function, no power, no geometry in any formula',
          () {
            final rows = readCells(build(mode, size: 9).sheet);
            final shape = mode == SquareMode.datetime
                ? RegExp(r'^Anchor\+Helper!\$A\$\d+\*StepHours/24$')
                : RegExp(r'^Anchor\+Helper!\$A\$\d+$');
            var formulas = 0;
            for (final row in rows.values) {
              for (final entry in row.entries) {
                final w = entry.value;
                final f = w.formula;
                if (f == null) continue;
                // The hidden mirror block (right of the grid) has its own
                // shape, asserted in the conditional-formatting group.
                if (_columnNumber(entry.key) > 9) continue;
                formulas++;
                // C3 mirrors the anchor; every other formula is the grid shape.
                if (f == 'Anchor') continue;
                expect(f, matches(shape));
                expect(functionNames(f), isEmpty);
                expect(f, isNot(contains('^')));
              }
            }
            expect(formulas, 80 + 1);
          },
        );
      }

      test('the Helper never mentions Anchor or StepHours', () {
        final rows = readCells(buildHelperSheet(size: 9));
        for (final row in rows.values) {
          for (final w in row.values) {
            final f = w.formula ?? '';
            expect(f, isNot(contains('Anchor')));
            expect(f, isNot(contains('StepHours')));
          }
        }
      });
    },
  );

  group('defined names', () {
    test('Anchor is the centre; StepHours exists only in date-and-time', () {
      expect(build(SquareMode.numbers).definedNames, {
        'Anchor': r'Square!$E$10',
      });
      expect(build(SquareMode.dates).definedNames, {'Anchor': r'Square!$E$10'});
      expect(build(SquareMode.datetime).definedNames, {
        'Anchor': r'Square!$E$10',
        'StepHours': r'Square!$C$4',
      });
    });

    test('a sheet name with a space is quoted in the names', () {
      final s = build(SquareMode.dates, sheetName: 'My Square');
      expect(s.definedNames['Anchor'], r"'My Square'!$E$10");
      expect(s.sheet.name, 'My Square');
    });

    test('a sheet name that reads as a cell reference is quoted', () {
      for (final n in ['A1', 'XFD1048576', 'R1C1', 'r2c3', 'RC']) {
        expect(
          build(SquareMode.dates, sheetName: n).definedNames['Anchor'],
          "'$n'!\$E\$10",
          reason: n,
        );
      }
      expect(
        build(SquareMode.dates, sheetName: 'Quadrat').definedNames['Anchor'],
        r'Quadrat!$E$10',
      );
    });

    test('the default sheet is visible and named Square', () {
      final s = build(SquareMode.dates).sheet;
      expect(s.name, 'Square');
      expect(s.hidden, isFalse);
    });
  });

  group('the header', () {
    test('mode, size and the live mirror of the anchor', () {
      final rows = readCells(build(SquareMode.dates).sheet);
      expect(rows[1]!['A']!.value, 'Mode: Dates');
      expect(rows[2]!['A']!.value, 'Size: 9 × 9');
      expect(rows[3]!['A']!.value, 'Anchor');
      expect(rows[3]!['C']!.formula, 'Anchor');
      expect(rows[3]!['C']!.number, 46383);
      expect(rows[3]!['C']!.style, '${XlsxStyle.headerDate}');
      expect(rows[4], isNull);
      expect(
        rows[5]!['A']!.value,
        'Change the amber center cell to move the square.',
      );
    });

    test('the mirror follows the mode\'s format', () {
      expect(
        readCells(build(SquareMode.numbers).sheet)[3]!['C']!.style,
        '${XlsxStyle.headerNumber}',
      );
      expect(
        readCells(build(SquareMode.datetime).sheet)[3]!['C']!.style,
        '${XlsxStyle.headerDateTime}',
      );
    });

    test('date-and-time has the StepHours cell with the square\'s step', () {
      final rows = readCells(build(SquareMode.datetime, step: 6).sheet);
      expect(rows[4]!['A']!.value, 'Step (hours)');
      expect(rows[4]!['C']!.formula, isNull);
      expect(rows[4]!['C']!.number, 6);
      expect(rows[4]!['C']!.style, '${XlsxStyle.stepInput}');
    });

    test('texts come from SquareSheetText', () {
      const text = SquareSheetText(
        modeLabel: 'Modus',
        modeDates: 'Daten',
        anchorLabel: 'Anker',
        hint: 'Hier ändern',
      );
      final rows = readCells(build(SquareMode.dates, text: text).sheet);
      expect(rows[1]!['A']!.value, 'Modus: Daten');
      expect(rows[3]!['A']!.value, 'Anker');
      expect(rows[5]!['A']!.value, 'Hier ändern');
    });
  });

  group('the validation of the anchor (EX-8, T-EX-6)', () {
    Map<String, String?> dv(XmlElement e) => {
      'type': e.getAttribute('type'),
      'sqref': e.getAttribute('sqref'),
      'f1': e.getElement('formula1')!.innerText,
      'f2': e.getElement('formula2')!.innerText,
      'prompt': e.getAttribute('prompt'),
      'showInput': e.getAttribute('showInputMessage'),
      'showError': e.getAttribute('showErrorMessage'),
      'error': e.getAttribute('error'),
    };

    test('numbers: a decimal that rejects text', () {
      final v = root(build(SquareMode.numbers))
          .findAllElements('dataValidation')
          .map(dv)
          .single;
      expect(v['type'], 'decimal');
      expect(v['sqref'], 'E10');
      expect(v['f1'], '-1E+15');
      expect(v['f2'], '1E+15');
      expect(v['prompt'], 'Change here');
      expect(v['showInput'], '1');
      expect(v['showError'], '1');
      expect(v['error'], 'Enter a number.');
    });

    test('dates: a date from the anchor floor to 9999-12-31', () {
      final v = root(build(SquareMode.dates))
          .findAllElements('dataValidation')
          .map(dv)
          .single;
      expect(v['type'], 'date');
      expect(v['f1'], '61');
      expect(v['f2'], '2958465');
      expect(v['prompt'], 'Change here');
      expect(v['error'], 'Enter a valid date.');
    });

    test('date-and-time: a decimal moment, and StepHours a whole 1 to 24', () {
      final all = root(build(SquareMode.datetime))
          .findAllElements('dataValidation')
          .map(dv)
          .toList();
      expect(all, hasLength(2));
      final anchor = all.singleWhere((v) => v['sqref'] == 'E10');
      expect(anchor['type'], 'decimal');
      expect(anchor['f1'], '61');
      expect(anchor['f2'], '2958465.99999999');
      expect(anchor['error'], 'Enter a valid date and time.');
      final step = all.singleWhere((v) => v['sqref'] == 'C4');
      expect(step['type'], 'whole');
      expect(step['f1'], '1');
      expect(step['f2'], '24');
    });

    test('the bounds are the ExcelDateLimits constants', () {
      // The strings above must follow the one definition.
      final v = root(build(SquareMode.dates))
          .findAllElements('dataValidation')
          .single;
      expect(v.getElement('formula1')!.innerText, '61');
    });
  });

  group('the legend (SQR-018, five entries)', () {
    test('swatches, marks and texts, below the grid', () {
      final rows = readCells(build(SquareMode.dates).sheet);
      final first = SquareLayout.legendFirstRow(9);
      expect(first, 16);
      final expected = [
        (XlsxStyle.swatchAxis, '+', 'Axes: 0°, 90°, 180°, 270°'),
        (XlsxStyle.swatchDiagonal, '×', 'Diagonals: 45°, 135°, 225°, 315°'),
        (XlsxStyle.swatchEighth, '', 'Eighths: other multiples of 22.5°'),
        (XlsxStyle.swatchCenter, '', 'Center'),
        (XlsxStyle.swatchToday, '', 'Today'),
      ];
      for (final (i, e) in expected.indexed) {
        final row = rows[first + i]!;
        expect(row['A']!.style, '${e.$1}', reason: 'swatch $i');
        expect(row['A']!.value, e.$2, reason: 'mark $i');
        expect(row['B']!.value, e.$3, reason: 'label $i');
      }
      expect(
        rows[first + 5]!['A']!.value,
        'Angle = 45° × i ÷ k, where k is the ring and i counts steps '
        'clockwise from the axis of cell 2, west of the center.',
      );
    });
  });

  group('free text is aligned left (a right-to-left text would run off the sheet)', () {
    // Excel and LibreOffice right-align right-to-left text that has no
    // alignment of its own; on the left-to-right Square sheet it then runs out
    // of column A and is cut. Found by the Excel and LibreOffice verification
    // of the Hebrew export.
    for (final mode in SquareMode.values) {
      test('the hint, the legend texts and the angle rule, $mode', () {
        final rows = readCells(build(mode).sheet);
        final note = '${XlsxStyle.note}';
        expect(rows[5]!['A']!.style, note, reason: 'hint');
        final first = SquareLayout.legendFirstRow(9);
        for (var i = 0; i < 5; i++) {
          expect(rows[first + i]!['B']!.style, note, reason: 'legend $i');
        }
        expect(rows[first + 5]!['A']!.style, note, reason: 'angle rule');
      });
    }
  });

  group('sizes and heights', () {
    test('every grid column is 10 characters wide; date-and-time 15', () {
      List<(String?, String?)> widths(SquareMode mode) =>
          root(build(mode))
              .findAllElements('col')
              .where((c) => int.parse(c.getAttribute('min')!) <= 9)
              .map((c) => (c.getAttribute('min'), c.getAttribute('width')))
              .toList();
      for (final mode in [SquareMode.numbers, SquareMode.dates]) {
        expect(widths(mode), [for (var c = 1; c <= 9; c++) ('$c', '10')]);
      }
      // Wide enough for `31.12.26 23:00` on one line, where an app (spike
      // F9: LibreOffice) shows the number format's line break as nothing.
      expect(widths(SquareMode.datetime), [
        for (var c = 1; c <= 9; c++) ('$c', '15'),
      ]);
    });

    test('date-and-time rows are taller; other modes use the default', () {
      final dt = root(build(SquareMode.datetime))
          .findAllElements('row')
          .where((r) => r.getAttribute('ht') != null)
          .map((r) => int.parse(r.getAttribute('r')!))
          .toList();
      expect(dt, [3, for (var r = 6; r <= 14; r++) r]);
      for (final mode in [SquareMode.numbers, SquareMode.dates]) {
        expect(
          root(build(mode))
              .findAllElements('row')
              .any((r) => r.getAttribute('ht') != null),
          isFalse,
        );
      }
    });
  });

  group('the colours: mirror block and conditional formats (ZOD-XLS-004)', () {
    test('one conditionalFormatting over the grid; 7, 7 and 3 rules', () {
      for (final (mode, count) in [
        (SquareMode.numbers, 3),
        (SquareMode.dates, 7),
        (SquareMode.datetime, 7),
      ]) {
        final cf = root(build(mode)).findAllElements('conditionalFormatting');
        expect(cf, hasLength(1), reason: mode.name);
        expect(cf.single.getAttribute('sqref'), 'A6:I14');
        final rules = cf.single.findElements('cfRule').toList();
        expect(rules, hasLength(count), reason: mode.name);
        expect(
          rules.map((r) => r.getAttribute('priority')),
          count == 3 ? ['5', '6', '7'] : ['1', '2', '3', '4', '5', '6', '7'],
        );
      }
    });

    test('dates: the seven rules, texts and dxfs', () {
      final rules = root(build(SquareMode.dates))
          .findAllElements('cfRule')
          .map(
            (r) => (
              r.getAttribute('priority'),
              r.getAttribute('dxfId'),
              r.getElement('formula')!.innerText,
            ),
          )
          .toList();
      expect(rules, [
        ('1', '4', 'AND(K6=1,INT(A6)=INT(NOW()))'),
        ('2', '5', 'AND(K6=2,INT(A6)=INT(NOW()))'),
        ('3', '6', 'AND(K6=3,INT(A6)=INT(NOW()))'),
        ('4', '3', 'INT(A6)=INT(NOW())'),
        ('5', '0', 'K6=1'),
        ('6', '1', 'K6=2'),
        ('7', '2', 'K6=3'),
      ]);
    });

    test(
      'date and time: the block of StepHours, read from C4 by reference',
      () {
        final rules = root(build(SquareMode.datetime))
            .findAllElements('cfRule')
            .map(
              (r) => (
                r.getAttribute('priority'),
                r.getAttribute('dxfId'),
                r.getElement('formula')!.innerText,
              ),
            )
            .toList();
        expect(rules, [
          ('1', '4', r'AND(K6=1,NOW()>=A6,NOW()<A6+$C$4/24)'),
          ('2', '5', r'AND(K6=2,NOW()>=A6,NOW()<A6+$C$4/24)'),
          ('3', '6', r'AND(K6=3,NOW()>=A6,NOW()<A6+$C$4/24)'),
          ('4', '3', r'AND(NOW()>=A6,NOW()<A6+$C$4/24)'),
          ('5', '0', 'K6=1'),
          ('6', '1', 'K6=2'),
          ('7', '2', 'K6=3'),
        ]);
      },
    );

    test('numbers: the three fill rules, priorities 5 to 7', () {
      final rules = root(build(SquareMode.numbers))
          .findAllElements('cfRule')
          .map(
            (r) => (
              r.getAttribute('priority'),
              r.getAttribute('dxfId'),
              r.getElement('formula')!.innerText,
            ),
          )
          .toList();
      expect(rules, [
        ('5', '0', 'K6=1'),
        ('6', '1', 'K6=2'),
        ('7', '2', 'K6=3'),
      ]);
    });

    test('the mirror block: a formula and an exact code per cell, hidden', () {
      for (final mode in SquareMode.values) {
        final s = build(mode);
        final rows = readCells(s.sheet);
        var mirror = 0;
        for (var k = 0; k < 81; k++) {
          final cell =
              rows[SquareLayout.rowOf(9, k)]![SquareLayout.columnLetter(
                SquareLayout.mirrorColumnOf(9, k),
              )]!;
          mirror++;
          expect(cell.formula, mirrorFormula(k));
          expect(
            cell.number,
            codeOfCategory(classifyHighlight(spiralCell(k + 1))),
            reason: 'step $k',
          );
        }
        expect(mirror, 81);
        final cols = root(s).getElement('cols')!.findElements('col');
        final hidden = [
          for (final c in cols)
            if (c.getAttribute('hidden') == '1')
              int.parse(c.getAttribute('min')!),
        ];
        expect(hidden, [for (var c = 11; c <= 19; c++) c]);
      }
    });

    test('the grid columns and the separator column are visible', () {
      final cols = root(build(SquareMode.dates))
          .getElement('cols')!
          .findElements('col');
      for (final c in cols) {
        if (int.parse(c.getAttribute('min')!) <= 10) {
          expect(c.getAttribute('hidden'), isNull);
        }
      }
    });

    test('the rules have no sheet prefix, no name and no Helper', () {
      for (final mode in SquareMode.values) {
        for (final r in root(build(mode)).findAllElements('cfRule')) {
          expect(
            r.getElement('formula')!.innerText,
            isNot(matches(RegExp('[!]|Anchor|StepHours|Helper'))),
          );
        }
      }
    });
  });

  group('the input is checked', () {
    test('an even or out-of-range size throws', () {
      for (final bad in [2, 4, 62, 63, 0, -1]) {
        expect(
          () =>
              SquareSheetInput(mode: SquareMode.numbers, size: bad, anchor: 1),
          throwsArgumentError,
        );
      }
    });

    test('a numbers anchor beyond the validation\'s own bound throws', () {
      SquareSheetInput(mode: SquareMode.numbers, size: 9, anchor: 1e15 - 100);
      for (final a in [2e15, -2e15]) {
        expect(
          () => SquareSheetInput(mode: SquareMode.numbers, size: 9, anchor: a),
          throwsArgumentError,
        );
      }
    });

    test('a non-finite anchor throws', () {
      expect(
        () => SquareSheetInput(
          mode: SquareMode.numbers,
          size: 9,
          anchor: double.nan,
        ),
        throwsArgumentError,
      );
    });
  });
}
