import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/helper/helper_layout.dart';
import 'package:shared_export_xlsx/src/helper/helper_sheet.dart';
import 'package:shared_export_xlsx/src/ooxml/sheet.dart';
import 'package:shared_export_xlsx/src/ooxml/styles.dart';
import 'package:shared_export_xlsx/src/square/square_highlight.dart';
import 'package:shared_export_xlsx/src/square/square_layout.dart';
import 'package:shared_export_xlsx/src/square/square_sheet.dart';
import 'package:shared_export_xlsx/src/square/square_sheet_input.dart';

import '../support/formula_eval.dart';
import '../support/sheet_read.dart';
import '../support/workbook_eval.dart';

const _anchors = {
  SquareMode.numbers: 1.0,
  SquareMode.dates: 46383.0,
  SquareMode.datetime: 46383.25,
};

/// A clock far before every grid: no cell is today.
const _farNow = 2.0;

class Built {
  Built(this.mode, this.size, {num? anchor, this.step = 4})
    : anchor = anchor ?? _anchors[mode]!,
      square = buildSquareSheet(
        SquareSheetInput(
          mode: mode,
          size: size,
          anchor: anchor ?? _anchors[mode]!,
          stepHours: step,
        ),
      ),
      helper = buildHelperSheet(size: size);

  final SquareMode mode;
  final int size;
  final num anchor;
  final int step;
  final SquareSheet square;
  final XlsxSheet helper;

  late final List<WrittenRule> rules = readRules(square.sheet);

  /// A fresh evaluator; [anchorValue] and [stepValue] are what the user typed.
  WorkbookEval eval({num? anchorValue, num? stepValue}) => WorkbookEval(
    [square.sheet, helper],
    names: {
      'Anchor': ('Square', SquareLayout.cellRef(size, 0)),
      if (mode == SquareMode.datetime) 'StepHours': ('Square', 'C4'),
    },
    overrides: {
      if (anchorValue != null) 'Anchor': anchorValue,
      if (stepValue != null) 'StepHours': stepValue,
    },
  );

  /// The dxf of the first true rule for step [k] (what a spreadsheet shows),
  /// or null when no rule is true.
  int? dxfOf(WorkbookEval wb, int k, num now) {
    final ref = SquareLayout.cellRef(size, k);
    for (final r in rules) {
      final topLeft = r.sqref.split(':').first;
      final v = evaluateRule(
        r.formula,
        topLeft: topLeft,
        cell: ref,
        lookup: wb.ruleLookup('Square'),
        now: now,
      );
      if (v is! bool) throw StateError('rule ${r.priority} gave $v at $ref');
      if (v) return r.dxf;
    }
    return null;
  }
}

/// The fill a dxf carries.
String fillOfDxf(int? dxf) => switch (dxf) {
  XlsxDxf.blue || XlsxDxf.todayBlue => 'blue',
  XlsxDxf.yellow || XlsxDxf.todayYellow => 'yellow',
  XlsxDxf.gray || XlsxDxf.todayGray => 'gray',
  _ => 'none',
};

bool hasTodayBorder(int? dxf) => const {
  XlsxDxf.today,
  XlsxDxf.todayBlue,
  XlsxDxf.todayYellow,
  XlsxDxf.todayGray,
}.contains(dxf);

String appFill(int k) => switch (classifyHighlight(spiralCell(k + 1))) {
  HighlightCategory.axis => 'blue',
  HighlightCategory.diagonal => 'yellow',
  HighlightCategory.eighth => 'gray',
  null => 'none',
};

void main() {
  group('the mirror block follows the Helper (EX-14, EX-15)', () {
    // Every supported size and mode: the formula text, evaluated from the
    // Helper's own written formulas, equals both the written cache and the
    // app's classification.
    for (final size in [for (var n = 3; n <= 61; n += 2) n]) {
      test('size $size, all modes', () {
        for (final mode in SquareMode.values) {
          final b = Built(mode, size);
          final wb = b.eval();
          final rows = readCells(b.square.sheet);
          for (var k = 0; k < size * size; k++) {
            final code = codeOfCategory(classifyHighlight(spiralCell(k + 1)));
            final ref = SquareLayout.mirrorRef(size, k);
            final written =
                rows[SquareLayout.rowOf(size, k)]![SquareLayout.columnLetter(
                  SquareLayout.mirrorColumnOf(size, k),
                )]!;
            expect(written.formula, mirrorFormula(k), reason: '$ref');
            expect(wb.value('Square', ref), code, reason: '${mode.name} $ref');
            expect(written.number, code, reason: 'cache of ${mode.name} $ref');
          }
        }
      });
    }

    test('the mirror formula reads the Helper flags of its own row only', () {
      expect(
        mirrorFormula(0),
        r'IF(Helper!$E$2,1,IF(Helper!$F$2,2,IF(Helper!$G$2,3,0)))',
      );
      expect(
        mirrorFormula(80),
        r'IF(Helper!$E$82,1,IF(Helper!$F$82,2,IF(Helper!$G$82,3,0)))',
      );
      expect(
        mirrorFormula(5),
        contains(HelperLayout.ref(HelperColumn.blue, 5, absolute: true)),
      );
    });
  });

  group('T-EX-4: the fill of every cell is the app\'s', () {
    for (final size in [9, 61]) {
      for (final mode in SquareMode.values) {
        test('${mode.name} $size', () {
          final b = Built(mode, size);
          final wb = b.eval();
          final counts = <String, int>{};
          for (var k = 0; k < size * size; k++) {
            final dxf = b.dxfOf(wb, k, _farNow);
            expect(fillOfDxf(dxf), appFill(k), reason: 'step $k');
            expect(hasTodayBorder(dxf), isFalse, reason: 'step $k');
            counts.update(fillOfDxf(dxf), (n) => n + 1, ifAbsent: () => 1);
          }
          if (size == 9) {
            expect(counts['blue'], 16);
            expect(counts['yellow'], 16);
            expect(counts['gray'], 16);
            expect(counts['none'], 81 - 48);
          }
        });
      }
    }

    test('the centre is never filled', () {
      for (final mode in SquareMode.values) {
        final b = Built(mode, 9);
        expect(b.dxfOf(b.eval(), 0, _farNow), isNull);
      }
    });
  });

  group('the geometry does not follow the anchor (EX-11, Option A)', () {
    List<String> fills(Built b, WorkbookEval wb) => [
      for (var k = 0; k < b.size * b.size; k++)
        fillOfDxf(b.dxfOf(wb, k, _farNow)),
    ];

    test('numbers: 1, 100, 0, -5 and 2.5 give the same fills', () {
      final b = Built(SquareMode.numbers, 9);
      final base = fills(b, b.eval());
      for (final a in [100, 0, -5, 2.5, 1e6]) {
        final wb = b.eval(anchorValue: a);
        // The grid cells really do follow the anchor ...
        expect(wb.value('Square', SquareLayout.cellRef(9, 7)), a + 7);
        // ... and the colours do not.
        expect(fills(b, wb), base, reason: 'anchor $a');
      }
      expect(base, [for (var k = 0; k < 81; k++) appFill(k)]);
    });

    test('dates: another anchor gives the same fills', () {
      final b = Built(SquareMode.dates, 9);
      final base = fills(b, b.eval());
      for (final a in [61, 50000, 2900000]) {
        expect(fills(b, b.eval(anchorValue: a)), base, reason: 'anchor $a');
      }
    });

    test('date and time: another anchor or step gives the same fills', () {
      final b = Built(SquareMode.datetime, 9);
      final base = fills(b, b.eval());
      expect(fills(b, b.eval(anchorValue: 50000.5, stepValue: 6)), base);
    });

    test('the mirror codes and the Helper never see the anchor', () {
      final b = Built(SquareMode.dates, 9);
      final rows = readCells(b.square.sheet);
      for (var k = 0; k < 81; k++) {
        final w =
            rows[SquareLayout.rowOf(9, k)]![SquareLayout.columnLetter(
              SquareLayout.mirrorColumnOf(9, k),
            )]!;
        expect(w.formula, isNot(contains('Anchor')));
        expect(w.formula, isNot(contains('StepHours')));
      }
    });
  });

  group('the today mark, dates mode (EX-13)', () {
    const day = 46383; // 2026-12-27
    for (final size in [9, 61]) {
      test('size $size: the cell of today, and it moves with the clock', () {
        final b = Built(SquareMode.dates, size, anchor: day - 3);
        final wb = b.eval();
        for (final (now, todayK) in [
          (day + 0.5, 3),
          (day + 1.5, 4), // the next day: the mark moves, no cell is edited
          (day + 0.0, 3), // the first moment of the day
          (day + 0.99999, 3), // the last moment of the day
          (day - 3 + 0.25, 0), // today is the centre
        ]) {
          for (var k = 0; k < size * size; k++) {
            final dxf = b.dxfOf(wb, k, now);
            expect(hasTodayBorder(dxf), k == todayK, reason: 'now $now k $k');
            expect(fillOfDxf(dxf), appFill(k), reason: 'now $now k $k');
          }
        }
      });
    }

    test('no cell is marked when the clock is outside the grid', () {
      final b = Built(SquareMode.dates, 9, anchor: 46383.0);
      final wb = b.eval();
      for (final now in [46383.0 - 100, 46383.0 + 200]) {
        for (var k = 0; k < 81; k++) {
          expect(hasTodayBorder(b.dxfOf(wb, k, now)), isFalse);
        }
      }
    });

    test('a blue, a yellow and a gray today cell keep their fill', () {
      final b = Built(SquareMode.dates, 9, anchor: 46380.0);
      final wb = b.eval();
      for (var k = 1; k < 81; k++) {
        final today = 46380 + k + 0.5;
        final dxf = b.dxfOf(wb, k, today);
        expect(hasTodayBorder(dxf), isTrue);
        expect(fillOfDxf(dxf), appFill(k));
        expect(dxf, switch (appFill(k)) {
          'blue' => XlsxDxf.todayBlue,
          'yellow' => XlsxDxf.todayYellow,
          'gray' => XlsxDxf.todayGray,
          _ => XlsxDxf.today,
        });
      }
    });
  });

  group('the centre cell that is also today (SQ-7)', () {
    test('it gets the turquoise border only; its amber style is static', () {
      for (final mode in [SquareMode.dates, SquareMode.datetime]) {
        final b = Built(mode, 9);
        final wb = b.eval();
        final now = _anchors[mode]! + 0.01;
        expect(b.dxfOf(wb, 0, now), XlsxDxf.today);
        // The rule that wins is the border-only one: no highlight rule is
        // true for the centre.
        for (final r in b.rules.where((r) => r.dxf != XlsxDxf.today)) {
          final v = evaluateRule(
            r.formula,
            topLeft: r.sqref.split(':').first,
            cell: SquareLayout.cellRef(9, 0),
            lookup: wb.ruleLookup('Square'),
            now: now,
          );
          expect(v, isFalse, reason: 'rule ${r.priority}');
        }
        final centre = readCells(b.square.sheet)[10]!['E']!;
        expect(
          centre.style,
          isIn(['${XlsxStyle.inputDate}', '${XlsxStyle.inputDateTime}']),
        );
      }
    });

    test('the centre keeps its amber style in numbers mode too', () {
      final b = Built(SquareMode.numbers, 9);
      expect(
        readCells(b.square.sheet)[10]!['E']!.style,
        '${XlsxStyle.inputNumber}',
      );
    });
  });

  group('the today mark, date and time mode (the today half of T-EX-3)', () {
    const a = 46383.25;

    test('a cell is today for now in [V, V + step/24), by its own rule', () {
      final b = Built(SquareMode.datetime, 9);
      final wb = b.eval();
      for (final k in [0, 1, 5, 40, 80]) {
        final v = wb.value('Square', SquareLayout.cellRef(9, k)) as num;
        expect(hasTodayBorder(b.dxfOf(wb, k, v)), isTrue, reason: 'V, k $k');
        expect(hasTodayBorder(b.dxfOf(wb, k, v + 1 / 24)), isTrue);
        expect(hasTodayBorder(b.dxfOf(wb, k, v + 4 / 24)), isFalse);
        expect(hasTodayBorder(b.dxfOf(wb, k, v - 0.001)), isFalse);
      }
    });

    test('exactly one cell is marked for a clock strictly inside a block', () {
      final b = Built(SquareMode.datetime, 9);
      final wb = b.eval();
      for (final k in [1, 7, 33, 80]) {
        final v = wb.value('Square', SquareLayout.cellRef(9, k)) as num;
        final marked = [
          for (var j = 0; j < 81; j++)
            if (hasTodayBorder(b.dxfOf(wb, j, v + 1 / 24))) j,
        ];
        expect(marked, [k]);
      }
    });

    test('StepHours 4 to 6 moves every block and the mark', () {
      final b = Built(SquareMode.datetime, 9);
      final wb4 = b.eval();
      final wb6 = b.eval(stepValue: 6);
      const k = 10;
      final v4 = wb4.value('Square', SquareLayout.cellRef(9, k)) as num;
      final v6 = wb6.value('Square', SquareLayout.cellRef(9, k)) as num;
      expect(v6, a + k * 6 / 24);
      // 5 hours after the cell's moment: inside its block at step 6, but
      // already in the next block at step 4.
      expect(hasTodayBorder(b.dxfOf(wb6, k, v6 + 5 / 24)), isTrue);
      expect(hasTodayBorder(b.dxfOf(wb4, k, v4 + 5 / 24)), isFalse);
      final marked4 = [
        for (var j = 0; j < 81; j++)
          if (hasTodayBorder(b.dxfOf(wb4, j, v4 + 5 / 24))) j,
      ];
      expect(marked4, [k + 1]);
    });
  });

  group('numbers mode has no today mark', () {
    test('three rules, fills only, whatever the clock', () {
      final b = Built(SquareMode.numbers, 9);
      expect(b.rules.map((r) => r.dxf), [
        XlsxDxf.blue,
        XlsxDxf.yellow,
        XlsxDxf.gray,
      ]);
      for (final r in b.rules) {
        expect(r.formula, isNot(contains('NOW')));
        expect(r.formula, isNot(contains('INT')));
      }
      final wb = b.eval();
      for (final now in [_farNow, 1.0, 46383.0, 1e6]) {
        for (var k = 0; k < 81; k++) {
          expect(hasTodayBorder(b.dxfOf(wb, k, now)), isFalse);
        }
      }
    });
  });

  group('the rules are portable (EX-16, F7)', () {
    test('only AND, INT and NOW; the mirror only IF; no ^ anywhere', () {
      const allowed = {
        'IF',
        'AND',
        'NOT',
        'SQRT',
        'MOD',
        'ROUNDUP',
        'INT',
        'NOW',
      };
      for (final mode in SquareMode.values) {
        final b = Built(mode, 9);
        for (final r in b.rules) {
          expect(
            functionNames(r.formula).difference({'AND', 'INT', 'NOW'}),
            isEmpty,
          );
          expect(r.formula, isNot(contains('^')));
          // Same sheet, no defined name: Google Sheets may drop such a rule.
          expect(r.formula, isNot(contains('!')));
          expect(r.formula, isNot(contains('Anchor')));
          expect(r.formula, isNot(contains('StepHours')));
          expect(r.formula, isNot(contains('Helper')));
        }
        final rows = readCells(b.square.sheet);
        for (final row in rows.values) {
          for (final w in row.values) {
            final f = w.formula;
            if (f == null) continue;
            expect(functionNames(f).difference(allowed), isEmpty, reason: f);
            expect(f, isNot(contains('^')));
          }
        }
      }
    });

    test('the number of rules does not depend on the size', () {
      for (final size in [3, 9, 61]) {
        expect(Built(SquareMode.dates, size).rules, hasLength(7));
        expect(Built(SquareMode.datetime, size).rules, hasLength(7));
        expect(Built(SquareMode.numbers, size).rules, hasLength(3));
      }
    });
  });
}
