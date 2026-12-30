import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/cell_list/cell_list_layout.dart';
import 'package:shared_export_xlsx/src/cell_list/cell_list_sheet.dart';
import 'package:shared_export_xlsx/src/details/details_layout.dart';
import 'package:shared_export_xlsx/src/details/details_sheet.dart';
import 'package:shared_export_xlsx/src/details/details_sheet_text.dart';
import 'package:shared_export_xlsx/src/helper/helper_sheet.dart';
import 'package:shared_export_xlsx/src/ooxml/cells.dart';
import 'package:shared_export_xlsx/src/ooxml/excel_dates.dart';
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
  SquareMode.datetime: 46383.25, // 06:00, binary-exact
};

const _label = 'Not in this square';

/// The four sheets of a file and an evaluator over them.
class Fixture {
  Fixture(
    this.mode, {
    this.size = 9,
    num? anchor,
    this.step = 4,
    DateTime? exportedAt,
    this.listName = 'Cell list',
    this.detailsName = 'Details',
    this.squareName = 'Square',
  }) : exportedAt = exportedAt ?? DateTime.utc(2026, 12, 30, 12, 0),
       input = SquareSheetInput(
         mode: mode,
         size: size,
         anchor: anchor ?? _anchors[mode]!,
         stepHours: step,
       ) {
    square = buildSquareSheet(input, sheetName: squareName);
    helper = buildHelperSheet(size: size);
    list = buildCellListSheet(
      input,
      sheetName: listName,
      squareSheetName: squareName,
    );
    details = buildDetailsSheet(
      input,
      exportedAt: this.exportedAt,
      sheetName: detailsName,
      squareSheetName: squareName,
      cellListSheetName: listName,
    );
  }

  final SquareMode mode;
  final int size;
  final int step;
  final DateTime exportedAt;
  final String listName;
  final String detailsName;
  final String squareName;
  final SquareSheetInput input;
  late final SquareSheet square;
  late final XlsxSheet helper;
  late final XlsxSheet list;
  late final XlsxSheet details;

  num get now => excelSerialOfWallClock(exportedAt);

  Map<String, (String, String)> get names => {
    'Anchor': (squareName, SquareLayout.cellRef(size, 0)),
    if (mode == SquareMode.datetime) 'StepHours': (squareName, 'C4'),
  };

  WorkbookEval eval({
    Map<String, num> overrides = const {},
    num? clock,
    XlsxSheet? sortedList,
  }) => WorkbookEval(
    [square.sheet, sortedList ?? list, details, helper],
    names: names,
    overrides: overrides,
    now: clock ?? now,
  );

  late final cells = readCells(details);

  String ref(DetailsField f, [String column = 'B']) =>
      '$column${DetailsLayout.rowOf(mode, f)}';

  Written at(DetailsField f, [String column = 'B']) =>
      cells[DetailsLayout.rowOf(mode, f)]![column]!;

  Object value(WorkbookEval e, DetailsField f) => e.value(detailsName, ref(f));

  Iterable<Written> get formulaCells => [
    for (final r in cells.values)
      for (final c in r.values)
        if (c.formula != null) c,
  ];
}

/// The Cell list with its data rows in reverse order, as a sort descending on
/// the first column leaves it: every formula is the same text, only the rows
/// moved (every reference in them is absolute).
XlsxSheet reversed(Fixture f) {
  final rows = readCells(f.list);
  final sheet = XlsxSheet(f.listName);
  final last = f.size * f.size;
  for (var k = 0; k < last; k++) {
    final from = CellListLayout.rowOf(k);
    final to = CellListLayout.rowOf(last - 1 - k);
    for (final c in [CellListColumn.number, CellListColumn.position]) {
      final letter = CellListLayout.columnLetter(f.mode, c);
      final w = rows[from]![letter]!;
      final col = CellListLayout.columnNumber(f.mode, c);
      sheet.set(
        to,
        col,
        w.type == 'str'
            ? XlsxTextFormula(w.formula!, cached: w.value)
            : XlsxFormula(w.formula!, cached: w.number),
      );
    }
  }
  return sheet;
}

void main() {
  group('the static fields', () {
    test('mode, size, direction, rule, note and the disclaimer are text', () {
      final f = Fixture(SquareMode.dates);
      const t = DetailsSheetText();
      expect(f.at(DetailsField.mode).value, 'Dates');
      expect(f.at(DetailsField.size).value, '9 × 9');
      expect(f.at(DetailsField.spiralDirection).value, t.spiralDirection);
      expect(f.at(DetailsField.angleRule).value, t.angleRule);
      expect(f.at(DetailsField.readingNote).value, t.readingNote);
      final d = f.at(DetailsField.notAdvice);
      expect(d.value, t.disclaimer);
      expect(d.formula, isNull);
      expect(d.type, 'inlineStr');
      for (final field in DetailsLayout.fields(f.mode)) {
        expect(f.at(field, 'A').value, t.label(field), reason: '$field');
      }
    });

    test(
      'the file limits are text rows before the disclaimer (ZOD-XLS-017)',
      () {
        const t = DetailsSheetText();
        for (final mode in SquareMode.values) {
          final f = Fixture(mode);
          final reExport = f.at(DetailsField.limitReExport);
          expect(reExport.value, t.limitReExport, reason: mode.name);
          expect(reExport.formula, isNull);
          expect(reExport.type, 'inlineStr');
          expect(
            f.at(DetailsField.limitReExport, 'A').value,
            t.labelLimitReExport,
          );
          final fields = DetailsLayout.fields(mode);
          expect(fields.last, DetailsField.notAdvice);
          expect(f.at(DetailsField.notAdvice).value, t.disclaimer);
          if (mode == SquareMode.datetime) {
            final tz = f.at(DetailsField.limitNoTimeZone);
            expect(tz.value, t.limitNoTimeZone);
            expect(tz.formula, isNull);
            expect(
              f.at(DetailsField.limitNoTimeZone, 'A').value,
              t.labelLimitNoTimeZone,
            );
          } else {
            expect(fields, isNot(contains(DetailsField.limitNoTimeZone)));
          }
        }
      },
    );

    test('the creation date is the serial of the export day, d.m.yyyy', () {
      final f = Fixture(SquareMode.dates, exportedAt: DateTime.utc(2027, 3, 5));
      final c = f.at(DetailsField.created);
      expect(c.formula, isNull);
      expect(c.number, excelSerialOfDate(DateTime.utc(2027, 3, 5)));
      expect(c.style, '${XlsxStyle.date}');
    });
  });

  group('the anchor and the step are live', () {
    test('the anchor is =Anchor with its cached value, in the mode style', () {
      for (final mode in SquareMode.values) {
        final f = Fixture(mode);
        final a = f.at(DetailsField.anchor);
        expect(a.formula, 'Anchor');
        expect(a.number, _anchors[mode]);
        expect(
          a.style,
          '${switch (mode) {
            SquareMode.numbers => XlsxStyle.headerNumber,
            SquareMode.dates => XlsxStyle.headerDate,
            SquareMode.datetime => XlsxStyle.headerDateTime,
          }}',
        );
        expect(f.value(f.eval(), DetailsField.anchor), _anchors[mode]);
      }
    });

    test('the step row exists in date-and-time mode only, as =StepHours', () {
      final f = Fixture(SquareMode.datetime, step: 6);
      final s = f.at(DetailsField.step);
      expect(s.formula, 'StepHours');
      expect(s.number, 6);
      expect(f.value(f.eval(), DetailsField.step), 6);
      for (final mode in [SquareMode.numbers, SquareMode.dates]) {
        final g = Fixture(mode);
        expect(g.formulaCells.where((c) => c.formula == 'StepHours'), isEmpty);
      }
    });
  });

  group("today's cell and its position", () {
    void expectToday(Fixture f, {int? k, WorkbookEval? e, bool cached = true}) {
      final ev = e ?? f.eval();
      final number = f.value(ev, DetailsField.todayCell);
      final position = f.value(ev, DetailsField.todayPosition);
      if (k == null) {
        expect(number, _label);
        expect(position, _label);
      } else {
        expect(number, k + 1);
        expect(position, SquareLayout.cellRef(f.size, k));
      }
      if (cached) {
        final n = f.at(DetailsField.todayCell);
        final p = f.at(DetailsField.todayPosition);
        expect(k == null ? n.value : n.number, k == null ? _label : k + 1);
        expect(p.value, k == null ? _label : SquareLayout.cellRef(f.size, k));
        expect(p.type, 'str');
        expect(n.type, k == null ? 'str' : isNull);
      }
    }

    test('dates: three days after the anchor is cell 4', () {
      expectToday(Fixture(SquareMode.dates), k: 3);
    });

    test('dates: before the anchor and after the last cell show the label', () {
      expectToday(
        Fixture(SquareMode.dates, exportedAt: DateTime.utc(2026, 12, 26)),
        k: null,
      );
      expectToday(
        Fixture(SquareMode.dates, exportedAt: DateTime.utc(2026, 12, 27)),
        k: 0,
      );
      // 3x3: the last cell is anchor + 8 days.
      expectToday(
        Fixture(
          SquareMode.dates,
          size: 3,
          exportedAt: DateTime.utc(2027, 1, 4),
        ),
        k: 8,
      );
      expectToday(
        Fixture(
          SquareMode.dates,
          size: 3,
          exportedAt: DateTime.utc(2027, 1, 5),
        ),
        k: null,
      );
    });

    test('date-and-time, step 6, anchor 06:00: the blocks', () {
      DateTime at(int day, int h, int m) => DateTime.utc(2026, 12, day, h, m);
      Fixture g(DateTime t) =>
          Fixture(SquareMode.datetime, size: 3, step: 6, exportedAt: t);
      expectToday(g(at(27, 19, 0)), k: 2); // 13 hours in: block 3
      expectToday(g(at(27, 18, 0)), k: 2); // exactly 12 hours: block 3
      expectToday(g(at(27, 17, 59)), k: 1); // 11:59 in: block 2
      expectToday(g(at(27, 6, 0)), k: 0); // the anchor itself
      expectToday(g(at(27, 5, 0)), k: null); // before the anchor
      expectToday(g(at(29, 11, 0)), k: 8); // the last block, 53 hours in
      expectToday(g(at(29, 12, 0)), k: null); // 54 hours: past the last
    });

    test('numbers mode: static text, no clock anywhere in the sheet', () {
      final f = Fixture(SquareMode.numbers);
      for (final field in [
        DetailsField.todayCell,
        DetailsField.todayPosition,
      ]) {
        final c = f.at(field);
        expect(c.formula, isNull);
        expect(c.value, 'Numbers mode has no today');
      }
      expect(f.formulaCells.where((c) => c.formula!.contains('NOW')), isEmpty);
      expect(f.cells[1]!.containsKey('D'), isFalse, reason: 'no hidden label');
    });

    test('moving the Anchor in the file moves today (EX-10)', () {
      final f = Fixture(SquareMode.dates);
      // The anchor moves three days back: today is cell 7.
      expectToday(
        f,
        k: 6,
        e: f.eval(overrides: {'Anchor': 46380}),
        cached: false,
      );
      // Far in the past: today falls past the last cell.
      expectToday(
        f,
        k: null,
        e: f.eval(overrides: {'Anchor': 40000}),
        cached: false,
      );
      // A fractional anchor typed later counts as its day, like the Square.
      expectToday(
        f,
        k: 3,
        e: f.eval(overrides: {'Anchor': 46383.7}),
        cached: false,
      );
      // Export at 19:00 (13 hours after the 06:00 anchor: cell 3); a 12:00
      // anchor puts the same moment 7 hours in, cell 2.
      final g = Fixture(
        SquareMode.datetime,
        size: 3,
        step: 6,
        exportedAt: DateTime.utc(2026, 12, 27, 19),
      );
      expectToday(
        g,
        k: 1,
        e: g.eval(overrides: {'Anchor': 46383.5}),
        cached: false,
      );
    });

    test('a sorted Cell list gives the same position', () {
      for (final mode in [SquareMode.dates, SquareMode.datetime]) {
        final f = Fixture(mode, size: 5, step: 6);
        final sorted = reversed(f);
        final e = f.eval(sortedList: sorted);
        final k = f.value(f.eval(), DetailsField.todayCell);
        expect(f.value(e, DetailsField.todayCell), k);
        expect(
          f.value(e, DetailsField.todayPosition),
          f.value(f.eval(), DetailsField.todayPosition),
        );
        expect(f.value(e, DetailsField.todayPosition), isNot(_label));
      }
    });

    test('the number agrees with the app\'s own today rule (SQ-6)', () {
      final zone = FixedOffsetTimeZone(0);
      final datesAnchor = OffsetDateTime(DateTime.utc(2026, 12, 27), 0);
      final timeAnchor = OffsetDateTime(DateTime.utc(2026, 12, 27, 6), 0);
      // Whole minutes away from the block edges at 6, 12, 18, 00 hours.
      final samples = [
        for (var hours = -30; hours <= 200; hours += 23)
          DateTime.utc(2026, 12, 27, 6, 1).add(Duration(hours: hours)),
      ];
      for (final t in samples) {
        final d = Fixture(SquareMode.dates, size: 5, exportedAt: t);
        final dates = d.value(d.eval(), DetailsField.todayCell);
        final app = todayCellInDatesMode(datesAnchor, t, zone);
        final ok = app != null && app <= 25;
        expect(dates, ok ? app : _label, reason: '$t dates');

        final g = Fixture(SquareMode.datetime, size: 5, step: 6, exportedAt: t);
        final appT = nowCellInDateTimeMode(timeAnchor, t, stepHours: 6);
        final okT = appT != null && appT <= 25;
        expect(
          g.value(g.eval(), DetailsField.todayCell),
          okT ? appT : _label,
          reason: '$t datetime',
        );
      }
    });
  });

  group('names, limits and the allow-list', () {
    test('rightToLeft is written on the sheet view', () {
      final input = SquareSheetInput(
        mode: SquareMode.dates,
        size: 3,
        anchor: 46383,
      );
      final xml = buildDetailsSheet(
        input,
        exportedAt: DateTime.utc(2026, 12, 30),
        rightToLeft: true,
      ).toXml();
      expect(xml, contains('rightToLeft="1"'));
      expect(
        buildDetailsSheet(
          input,
          exportedAt: DateTime.utc(2026, 12, 30),
        ).toXml(),
        isNot(contains('rightToLeft')),
      );
    });

    test('a right-to-left export reads its text values right to left (D2)', () {
      // A Hebrew sentence that starts with a Latin word ("Zodiann ...") is read
      // left to right by the default reading order and its closing period lands
      // at the wrong end; an explicit reading order fixes it.
      final input = SquareSheetInput(
        mode: SquareMode.dates,
        size: 3,
        anchor: 46383,
      );
      final rtl = buildDetailsSheet(
        input,
        exportedAt: DateTime.utc(2026, 12, 30),
        rightToLeft: true,
      ).toXml();
      final ltr = buildDetailsSheet(
        input,
        exportedAt: DateTime.utc(2026, 12, 30),
      ).toXml();
      expect(rtl, contains('s="${XlsxStyle.detailTextRtl}"'));
      expect(rtl, isNot(contains('s="${XlsxStyle.detailText}"')));
      expect(ltr, contains('s="${XlsxStyle.detailText}"'));
      expect(ltr, isNot(contains('s="${XlsxStyle.detailTextRtl}"')));
    });

    test('a sheet name that collides throws', () {
      final input = SquareSheetInput(
        mode: SquareMode.dates,
        size: 3,
        anchor: 46383,
      );
      final when = DateTime.utc(2026, 12, 30);
      for (final name in ['square', 'Cell list', 'HELPER', 'helper']) {
        expect(
          () => buildDetailsSheet(input, exportedAt: when, sheetName: name),
          throwsArgumentError,
          reason: name,
        );
      }
    });

    test('a Cell list name with an apostrophe is quoted in the lookup', () {
      final f = Fixture(SquareMode.dates, listName: "It's");
      final formula = f.at(DetailsField.todayPosition).formula!;
      expect(formula, contains("'It''s'!"));
      expect(
        f.value(f.eval(), DetailsField.todayPosition),
        SquareLayout.cellRef(9, 3),
      );
    });

    test('exportedAt outside the Excel range throws; the last day works', () {
      final input = SquareSheetInput(
        mode: SquareMode.dates,
        size: 3,
        anchor: 46383,
      );
      expect(
        () => buildDetailsSheet(input, exportedAt: DateTime.utc(1899, 12, 31)),
        throwsArgumentError,
      );
      final late = buildDetailsSheet(
        input,
        exportedAt: DateTime.utc(9999, 12, 31),
      );
      expect(
        readCells(late)[DetailsLayout.rowOf(
              SquareMode.dates,
              DetailsField.created,
            )]!['B']!
            .number,
        2958465,
      );
    });

    test('only allow-listed functions are used', () {
      const allowed = {'IF', 'AND', 'INT', 'NOW', 'INDEX', 'MATCH', 'ISNUMBER'};
      for (final mode in SquareMode.values) {
        final f = Fixture(mode);
        for (final c in f.formulaCells) {
          expect(
            allowed.containsAll(functionNames(c.formula!)),
            isTrue,
            reason: c.formula,
          );
        }
      }
    });

    test('the date-and-time Anchor row is two lines tall (its format breaks the line)', () {
      // The Anchor value is shown as "d.m.yy" on one line and "hh:mm" on the
      // next; a row of the default height showed only the date in Excel.
      for (final (mode, minHeight) in [
        (SquareMode.datetime, 30.0),
        (SquareMode.dates, null),
        (SquareMode.numbers, null),
      ]) {
        final f = Fixture(mode);
        final doc = parseOoxml(f.details.toXml());
        final row = doc
            .findAllElements('row')
            .firstWhere(
              (r) =>
                  int.parse(r.getAttribute('r')!) ==
                  DetailsLayout.rowOf(mode, DetailsField.anchor),
            );
        final ht = double.tryParse(row.getAttribute('ht') ?? '');
        if (minHeight == null) {
          expect(ht, isNull, reason: '${mode.name} keeps the default height');
        } else {
          expect(ht, greaterThanOrEqualTo(minHeight), reason: mode.name);
        }
      }
    });

    test('wrapped rows have an explicit height of at least two lines', () {
      final f = Fixture(SquareMode.dates);
      final doc = parseOoxml(f.details.toXml());
      final heights = {
        for (final r in doc.findAllElements('row'))
          int.parse(r.getAttribute('r')!): double.tryParse(
            r.getAttribute('ht') ?? '',
          ),
      };
      for (final field in [
        DetailsField.angleRule,
        DetailsField.readingNote,
        DetailsField.notAdvice,
      ]) {
        expect(
          heights[DetailsLayout.rowOf(f.mode, field)],
          greaterThanOrEqualTo(30),
          reason: '$field',
        );
      }
    });

    test(
      'the two limits rows are tall enough for their text (ZOD-XLS-017)',
      () {
        const t = DetailsSheetText();
        final f = Fixture(SquareMode.datetime);
        final doc = parseOoxml(f.details.toXml());
        final heights = {
          for (final r in doc.findAllElements('row'))
            int.parse(r.getAttribute('r')!): double.tryParse(
              r.getAttribute('ht') ?? '',
            ),
        };
        for (final (field, text) in [
          (DetailsField.limitReExport, t.limitReExport),
          (DetailsField.limitNoTimeZone, t.limitNoTimeZone),
        ]) {
          expect(
            heights[DetailsLayout.rowOf(f.mode, field)],
            greaterThanOrEqualTo((text.length / 64).ceil() * 15.0),
            reason: '$field',
          );
        }
      },
    );
  });

  group('every formula recomputes to its cached value (EX-15)', () {
    for (final mode in SquareMode.values) {
      for (final size in [3, 9]) {
        test('${mode.name} $size', () {
          final f = Fixture(mode, size: size, step: 6);
          final e = f.eval();
          var n = 0;
          for (final r in f.cells.entries) {
            for (final c in r.value.entries) {
              final cell = c.value;
              if (cell.formula == null) continue;
              final v = e.value(f.detailsName, '${c.key}${r.key}');
              n++;
              if (cell.type == 'str') {
                expect(v, cell.value, reason: '${c.key}${r.key}');
              } else {
                expect(v, cell.number, reason: '${c.key}${r.key}');
              }
            }
          }
          expect(
            n,
            mode == SquareMode.numbers
                ? 1
                : 3 + (mode == SquareMode.datetime ? 1 : 0),
          );
        });
      }
    }
  });
}
