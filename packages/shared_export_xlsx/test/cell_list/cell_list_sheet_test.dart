import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/cell_list/cell_list_layout.dart';
import 'package:shared_export_xlsx/src/cell_list/cell_list_sheet.dart';
import 'package:shared_export_xlsx/src/cell_list/cell_list_text.dart';
import 'package:shared_export_xlsx/src/helper/helper_sheet.dart';
import 'package:shared_export_xlsx/src/ooxml/sheet.dart';
import 'package:shared_export_xlsx/src/ooxml/styles.dart';
import 'package:shared_export_xlsx/src/square/square_layout.dart';
import 'package:shared_export_xlsx/src/square/square_sheet.dart';
import 'package:shared_export_xlsx/src/square/square_sheet_input.dart';
import 'package:xml/xml.dart';

import '../support/formula_eval.dart';
import '../support/sheet_read.dart';
import '../support/workbook_eval.dart';
import '../support/xml_support.dart';

const _anchors = {
  SquareMode.numbers: 1.0,
  SquareMode.dates: 46383.0, // 2026-12-27, a Sunday
  SquareMode.datetime: 46383.25,
};

/// The three sheets of a file and an evaluator over them.
class Fixture {
  Fixture(
    this.mode, {
    this.size = 9,
    num? anchor,
    this.step = 4,
    this.squareName = 'Square',
    this.listName = 'Cell list',
    CellListText? text,
    bool rightToLeft = false,
  }) : input = SquareSheetInput(
         mode: mode,
         size: size,
         anchor: anchor ?? _anchors[mode]!,
         stepHours: step,
       ) {
    square = buildSquareSheet(input, sheetName: squareName);
    helper = buildHelperSheet(size: size);
    list = buildCellListSheet(
      input,
      text: text ?? CellListText(),
      sheetName: listName,
      squareSheetName: squareName,
      rightToLeft: rightToLeft,
    );
  }

  final SquareMode mode;
  final int size;
  final int step;
  final String squareName;
  final String listName;
  final SquareSheetInput input;
  late final SquareSheet square;
  late final XlsxSheet helper;
  late final XlsxSheet list;

  WorkbookEval eval({Map<String, num> overrides = const {}}) => WorkbookEval(
    [square.sheet, list, helper],
    names: {
      'Anchor': (squareName, SquareLayout.cellRef(size, 0)),
      if (mode == SquareMode.datetime) 'StepHours': (squareName, 'C4'),
    },
    overrides: overrides,
  );

  late final rows = readCells(list);

  String letter(CellListColumn c) => CellListLayout.columnLetter(mode, c);

  Written at(int k, CellListColumn c) =>
      rows[CellListLayout.rowOf(k)]![letter(c)]!;

  Object value(WorkbookEval e, int k, CellListColumn c) =>
      e.value(listName, '${letter(c)}${CellListLayout.rowOf(k)}');

  Iterable<(String, int, Written)> get formulaCells sync* {
    for (final r in rows.entries) {
      for (final c in r.value.entries) {
        if (c.value.formula != null) yield (c.key, r.key, c.value);
      }
    }
  }
}

void main() {
  group('every formula recomputes to its cached value (EX-15)', () {
    for (final mode in SquareMode.values) {
      for (final size in [3, 9, 61]) {
        test('${mode.name} $size', () {
          final f = Fixture(mode, size: size);
          final e = f.eval();
          var n = 0;
          for (final (col, row, cell) in f.formulaCells) {
            final v = e.value(f.listName, '$col$row');
            n++;
            if (cell.type == 'str') {
              expect(v, cell.value, reason: '$col$row');
            } else {
              expect(v, isA<num>(), reason: '$col$row is $v');
              expect(v, cell.number, reason: '$col$row');
            }
          }
          expect(n, greaterThan(size * size * 4));
        });
      }
    }
  });

  group('columns and headers', () {
    for (final mode in SquareMode.values) {
      test('${mode.name}: header row in layout order', () {
        final f = Fixture(mode);
        final text = CellListText();
        final header = f.rows[1]!;
        final cols = CellListLayout.columns(mode);
        for (final (i, c) in cols.indexed) {
          final ref = CellListLayout.columnNumber(mode, c);
          expect(ref, i + 1);
          expect(header[f.letter(c)]!.value, text.header(c));
        }
        expect(header.length, cols.length);
      });
    }

    test('square and square root only in numbers mode (decision 1)', () {
      for (final mode in [SquareMode.dates, SquareMode.datetime]) {
        final f = Fixture(mode);
        final all = f.rows.values.expand((r) => r.values).map((w) => w.value);
        expect(all, isNot(contains('Square')));
        expect(all, isNot(contains('Square root')));
      }
      expect(Fixture(SquareMode.numbers).rows[1]!['B']!.value, 'Square');
    });
  });

  group('known values', () {
    test('numbers, anchor 1: step 8 is cell 9', () {
      final f = Fixture(SquareMode.numbers);
      final e = f.eval();
      expect(f.value(e, 8, CellListColumn.number), 9);
      expect(f.value(e, 8, CellListColumn.square), 81);
      expect(f.value(e, 8, CellListColumn.squareRoot), 3);
      expect(f.value(e, 8, CellListColumn.ring), 1);
      expect(f.value(e, 8, CellListColumn.angle), 315);
      expect(f.value(e, 8, CellListColumn.direction), 'south-west');
      expect(f.value(e, 8, CellListColumn.highlight), 'Diagonal');
      expect(f.value(e, 8, CellListColumn.position), 'D11');
    });

    test('the centre has a ring of 0, the Center label and no highlight', () {
      final f = Fixture(SquareMode.numbers);
      final e = f.eval();
      expect(f.value(e, 0, CellListColumn.ring), 0);
      expect(f.value(e, 0, CellListColumn.direction), 'Center');
      expect(f.value(e, 0, CellListColumn.highlight), '');
      expect(f.value(e, 0, CellListColumn.position), 'E10');
    });

    test('a 22.5 degree cell is between the axes and the diagonals', () {
      final f = Fixture(SquareMode.numbers);
      final e = f.eval();
      expect(f.value(e, 11, CellListColumn.angle), 22.5);
      expect(
        f.value(e, 11, CellListColumn.direction),
        'Between the axes and the diagonals',
      );
      expect(f.value(e, 11, CellListColumn.highlight), 'Eighth');
    });

    test('the axis cell of step 1 is west and Axis', () {
      final f = Fixture(SquareMode.numbers);
      final e = f.eval();
      expect(f.value(e, 1, CellListColumn.direction), 'west');
      expect(f.value(e, 1, CellListColumn.highlight), 'Axis');
    });

    test('the square root cell has the four-digit style', () {
      final f = Fixture(SquareMode.numbers);
      expect(f.at(2, CellListColumn.squareRoot).style, '20');
    });
  });

  group('the geometry does not follow the anchor (EX-11, EX-14)', () {
    for (final mode in SquareMode.values) {
      test('${mode.name}: a new Anchor moves values, not the geometry', () {
        final f = Fixture(mode, size: 9);
        final base = f.eval();
        final moved = f.eval(
          overrides: {
            'Anchor': switch (mode) {
              SquareMode.numbers => 100,
              SquareMode.dates => 50000,
              SquareMode.datetime => 50000.5,
            },
          },
        );
        const geometry = [
          CellListColumn.ring,
          CellListColumn.angle,
          CellListColumn.direction,
          CellListColumn.highlight,
          CellListColumn.position,
        ];
        for (var k = 0; k < 81; k++) {
          for (final c in geometry) {
            expect(f.value(moved, k, c), f.value(base, k, c), reason: '$c $k');
          }
        }
        expect(
          f.value(moved, 8, CellListColumn.number),
          mode == SquareMode.numbers ? 108 : 9,
        );
        if (mode == SquareMode.numbers) {
          expect(f.value(moved, 8, CellListColumn.square), 108 * 108);
        } else {
          expect(
            f.value(moved, 8, CellListColumn.date),
            isNot(f.value(base, 8, CellListColumn.date)),
          );
        }
      });
    }
  });

  group('a negative anchor typed after the export (D6)', () {
    test('no error anywhere; the root is empty where N is negative', () {
      final f = Fixture(SquareMode.numbers, size: 9);
      for (final a in [-50, 100, -0.5, 0]) {
        final e = f.eval(overrides: {'Anchor': a});
        for (var k = 0; k < 81; k++) {
          for (final c in CellListLayout.columns(SquareMode.numbers)) {
            expect(f.value(e, k, c), isNot(isA<FormulaError>()), reason: '$a');
          }
          final n = a + k;
          expect(f.value(e, k, CellListColumn.number), n);
          expect(f.value(e, k, CellListColumn.square), n * n);
          final root = f.value(e, k, CellListColumn.squareRoot);
          if (n < 0) {
            expect(root, '');
          } else {
            expect(root, isA<num>());
          }
        }
      }
    });

    test('the formula text does not depend on the exported anchor', () {
      final a = Fixture(SquareMode.numbers, anchor: 1);
      final b = Fixture(SquareMode.numbers, anchor: -50);
      final fa = [for (final (c, r, w) in a.formulaCells) '$c$r${w.formula}'];
      final fb = [for (final (c, r, w) in b.formulaCells) '$c$r${w.formula}'];
      expect(fb, fa);
      // The cache of a negative export is empty text where N is negative.
      expect(b.at(0, CellListColumn.squareRoot).type, 'str');
      expect(b.at(0, CellListColumn.squareRoot).value, '');
      expect(b.at(60, CellListColumn.squareRoot).type, isNull);
    });
  });

  group('dates', () {
    test('the weekday of every row matches the calendar', () {
      final f = Fixture(SquareMode.dates, size: 9, anchor: 40000);
      final e = f.eval();
      final names = CellListText().weekdays;
      for (var k = 0; k < 81; k++) {
        final serial = 40000 + k;
        final day = DateTime.utc(1899, 12, 30).add(Duration(days: serial));
        expect(
          f.value(e, k, CellListColumn.weekday),
          names[day.weekday % 7],
          reason: 'k=$k',
        );
        expect(f.value(e, k, CellListColumn.date), serial);
        expect(f.value(e, k, CellListColumn.number), k + 1);
      }
    });

    test('the date column has the date style', () {
      final f = Fixture(SquareMode.dates);
      expect(f.at(3, CellListColumn.date).style, '2');
    });
  });

  group('date and time', () {
    for (final step in [4, 6, 1, 24]) {
      test('the time column is the minute of the day (step $step)', () {
        final f = Fixture(SquareMode.datetime, step: step, anchor: 46383.25);
        final e = f.eval();
        for (var k = 0; k < 81; k++) {
          final t = f.value(e, k, CellListColumn.time) as num;
          final minutes = t * 1440;
          final expected = ((6 * 60 + k * step * 60) % 1440);
          expect(minutes.round(), expected, reason: 'k=$k');
          expect((minutes - minutes.round()).abs(), lessThan(1e-6));
          // A viewer that truncates to the minute (LibreOffice) must not show
          // 09:59 for 10:00: the time is a whole minute to within a nanosecond.
          final seconds = t * 86400;
          expect(
            (seconds - seconds.round()).abs(),
            lessThan(1e-9),
            reason: 'k=$k',
          );
          final day = (46383.25 + k * step / 24).floor();
          expect(f.value(e, k, CellListColumn.date), day);
        }
        expect(f.at(2, CellListColumn.time).style, '19');
        expect(f.at(2, CellListColumn.date).style, '2');
      });
    }
  });

  group('a sub-minute anchor (review)', () {
    test('date, weekday and time come from one moment', () {
      // 19:59:45 plus 4 hours is 23:59:45: still the same day, at 23:59.
      final anchor = 46383 + (19 * 3600 + 59 * 60 + 45) / 86400;
      final f = Fixture(SquareMode.datetime, anchor: anchor);
      final e = f.eval();
      expect(f.value(e, 1, CellListColumn.date), 46383);
      expect(f.value(e, 1, CellListColumn.weekday), 'Sunday');
      expect(f.value(e, 1, CellListColumn.time), 1439 / 1440);
      // The next cell is 03:59:45 the next day.
      expect(f.value(e, 2, CellListColumn.date), 46384);
      expect(f.value(e, 2, CellListColumn.weekday), 'Monday');
      expect(f.value(e, 2, CellListColumn.time), 239 / 1440);
    });

    test('a whole-minute anchor is unchanged', () {
      final f = Fixture(SquareMode.datetime);
      final e = f.eval();
      expect(f.value(e, 1, CellListColumn.time), 600 / 1440);
    });
  });

  group('the direction of every 45 degree cell (review)', () {
    test('agrees with CompassDirection', () {
      final f = Fixture(SquareMode.numbers, size: 21);
      final e = f.eval();
      final names = CellListText().directions;
      for (var k = 1; k < 441; k++) {
        final angle = spiralCell(k + 1).angle!;
        final d = CompassDirection.atAngle(angle);
        if (d == null) continue;
        expect(f.value(e, k, CellListColumn.direction), names[d.index]);
      }
    });
  });

  group('sorting and filtering (Review Focus)', () {
    final ref = RegExp(
      r"((?:'(?:[^']|'')+'|[A-Za-z_][A-Za-z0-9_]*)!)?(\$?)([A-Z]{1,3})(\$?)(\d+)",
    );
    for (final mode in SquareMode.values) {
      test('${mode.name}: only own-row relative references', () {
        final f = Fixture(mode, size: 9);
        for (final (col, row, cell) in f.formulaCells) {
          final stripped = cell.formula!.replaceAll(RegExp(r'""'), '');
          for (final m in ref.allMatches(stripped)) {
            final qualified = m[1] != null;
            final absolute = m[2] == r'$' && m[4] == r'$';
            if (qualified) {
              expect(absolute, isTrue, reason: '$col$row ${m[0]}');
            } else if (!absolute) {
              expect(int.parse(m[5]!), row, reason: '$col$row ${m[0]}');
            }
          }
        }
      });
    }

    for (final mode in SquareMode.values) {
      test('${mode.name}: the header sits at the right of a right-to-left '
          'sheet and at the left of a left-to-right one (D4)', () {
        // A right-to-left sheet puts each filter arrow at the left edge of a
        // header, so a left-aligned Hebrew header would run under it.
        for (final rtl in [true, false]) {
          final f = Fixture(mode, rightToLeft: rtl);
          final expected = rtl
              ? XlsxStyle.headerLabelRtl
              : XlsxStyle.headerLabel;
          for (final c in readCells(f.list)[1]!.values) {
            expect(c.style, '$expected', reason: 'rtl=$rtl');
          }
        }
      });
    }

    for (final mode in SquareMode.values) {
      test('${mode.name}: frozen header, filter range, direction flag', () {
        final f = Fixture(mode, size: 61, rightToLeft: true);
        final r = parseOoxml(f.list.toXml()).rootElement;
        final view = r.findAllElements('sheetView').single;
        expect(view.getAttribute('rightToLeft'), '1');
        final pane = view.getElement('pane')!;
        expect(pane.getAttribute('state'), 'frozen');
        expect(pane.getAttribute('activePane'), 'bottomLeft');
        expect(pane.getAttribute('ySplit'), '1');
        final range = CellListLayout.dataRange(mode, 61);
        expect(
          r.findAllElements('autoFilter').single.getAttribute('ref'),
          range,
        );
        expect(range, mode == SquareMode.datetime ? 'A1:I3722' : 'A1:H3722');
        final off = Fixture(mode);
        expect(
          parseOoxml(off.list.toXml())
              .findAllElements('sheetView')
              .single
              .getAttribute('rightToLeft'),
          isNull,
        );
      });
    }
  });

  group('portable functions (EX-16)', () {
    const expected = {
      SquareMode.numbers: {
        'IF',
        'SQRT',
        'MOD',
        'CHOOSE',
        'ADDRESS',
        'ROW',
        'COLUMN',
      },
      SquareMode.dates: {
        'IF',
        'MOD',
        'CHOOSE',
        'WEEKDAY',
        'ADDRESS',
        'ROW',
        'COLUMN',
      },
      SquareMode.datetime: {
        'IF',
        'MOD',
        'CHOOSE',
        'WEEKDAY',
        'INT',
        'ADDRESS',
        'ROW',
        'COLUMN',
      },
    };
    const allowed = {
      'IF',
      'AND',
      'NOT',
      'SQRT',
      'MOD',
      'ROUNDUP',
      'INT',
      'NOW',
      'CHOOSE',
      'WEEKDAY',
      'ADDRESS',
      'ROW',
      'COLUMN',
    };
    for (final mode in SquareMode.values) {
      test('${mode.name}: exactly the expected function set, no ^', () {
        final f = Fixture(mode);
        final used = <String>{};
        for (final (_, _, cell) in f.formulaCells) {
          used.addAll(functionNames(cell.formula!));
          expect(cell.formula, isNot(contains('^')));
          expect(cell.formula, isNot(contains('&')));
        }
        expect(used, expected[mode]);
        expect(allowed.containsAll(used), isTrue);
      });
    }
  });

  group('labels live in cells (D10)', () {
    for (final mode in SquareMode.values) {
      test('${mode.name}: translated labels, identical formulas', () {
        final en = Fixture(mode);
        final he = Fixture(
          mode,
          text: CellListText(
            headerNumber: 'מספר',
            weekdays: const ['א', 'ב', 'ג', 'ד', 'ה', 'ו', 'ש'].toList(),
            directions: List.generate(8, (i) => 'כיוון $i'),
            directionBetween: 'בין',
            directionCenter: 'מרכז',
            highlightAxis: 'ציר',
            highlightDiagonal: 'אלכסון',
            highlightEighth: 'שמינית',
          ),
        );
        List<String> formulas(Fixture f) => [
          for (final (c, r, w) in f.formulaCells) '$c$r=${w.formula}',
        ];
        expect(formulas(he), formulas(en));
        final col = CellListLayout.labelColumnLetter(mode);
        expect(he.rows[2]![col]!.value, 'א');
        expect(en.rows[2]![col]!.value, 'Sunday');
        expect(he.rows[18]![col]!.value, 'מרכז');
        expect(he.rows[1]!['A']!.value, 'מספר');
        // The only string literal in a formula is the empty text.
        for (final (_, _, w) in en.formulaCells) {
          expect(
            RegExp(r'"([^"]|"")*"').allMatches(w.formula!).map((m) => m[0]),
            everyElement('""'),
          );
        }
      });

      test('${mode.name}: the label column is hidden, past the filter', () {
        final f = Fixture(mode);
        final r = parseOoxml(f.list.toXml()).rootElement;
        final col = CellListLayout.labelColumn(mode);
        final hidden = r
            .findAllElements('col')
            .where((c) => c.getAttribute('hidden') == '1')
            .map((c) => int.parse(c.getAttribute('min')!))
            .toList();
        expect(hidden, [col]);
        final tableColumns = CellListLayout.columns(mode).length;
        expect(col, greaterThan(tableColumns + 1));
      });
    }

    test('the letter in the formulas follows the mode', () {
      final dt = Fixture(SquareMode.datetime);
      final others = [Fixture(SquareMode.numbers), Fixture(SquareMode.dates)];
      final dtText = dt.formulaCells.map((c) => c.$3.formula!).join();
      expect(dtText, contains(r'$L$2'));
      expect(dtText, isNot(contains(r'$K$')));
      for (final f in others) {
        final text = f.formulaCells.map((c) => c.$3.formula!).join();
        expect(text, contains(r'$K$'));
        expect(text, isNot(contains(r'$L$')));
      }
    });
  });

  group('sheet names', () {
    test('a quoted Square name is used in every reference', () {
      for (final name in ['Square plan', 'A1', "It's"]) {
        final f = Fixture(SquareMode.dates, squareName: name, listName: 'L');
        final q = name == "It's" ? "'It''s'" : "'$name'";
        expect(f.at(3, CellListColumn.date).formula, startsWith('$q!'));
        final e = f.eval();
        for (final (col, row, cell) in f.formulaCells) {
          final v = e.value('L', '$col$row');
          cell.type == 'str' ? expect(v, cell.value) : expect(v, cell.number);
        }
      }
    });

    test('the Cell list cannot share a name with the Square or Helper', () {
      final input = SquareSheetInput(
        mode: SquareMode.numbers,
        size: 9,
        anchor: 1,
      );
      expect(
        () => buildCellListSheet(
          input,
          sheetName: 'square',
          squareSheetName: 'Square',
        ),
        throwsArgumentError,
      );
      expect(
        () => buildCellListSheet(input, sheetName: 'HELPER'),
        throwsArgumentError,
      );
    });
  });

  group('the smallest grid', () {
    for (final mode in SquareMode.values) {
      test('${mode.name} 3x3: label rows lie below the data', () {
        final f = Fixture(mode, size: 3);
        expect(
          CellListLayout.dataRange(mode, 3),
          mode == SquareMode.datetime ? 'A1:I10' : 'A1:H10',
        );
        final col = CellListLayout.labelColumnLetter(mode);
        for (var row = 11; row <= 21; row++) {
          expect(f.rows[row]![col], isNotNull, reason: 'row $row');
          for (final c in CellListLayout.columns(mode)) {
            expect(f.rows[row]![f.letter(c)], isNull, reason: 'row $row');
          }
        }
        final r = parseOoxml(f.list.toXml()).rootElement;
        expect(
          r.findAllElements('autoFilter').single.getAttribute('ref'),
          CellListLayout.dataRange(mode, 3),
        );
      });
    }
  });
}
