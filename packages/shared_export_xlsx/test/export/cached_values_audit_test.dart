// EX-15 and T-EX-5 (the part a test can check): every formula cell of the
// assembled workbook carries a cache that equals what recalculating its
// formula gives at the export moment, and a viewer that does not calculate
// shows the right values. See the plan, decision D1: today's cell on the
// Details sheet reads the clock, so it is compared at the export moment only.
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/cell_list/cell_list_layout.dart';
import 'package:shared_export_xlsx/src/details/details_layout.dart';
import 'package:shared_export_xlsx/src/export/export_workbook.dart';
import 'package:shared_export_xlsx/src/ooxml/excel_dates.dart';
import 'package:shared_export_xlsx/src/square/square_layout.dart';
import 'package:shared_export_xlsx/src/square/square_sheet_input.dart';

import '../support/cache_audit.dart';
import '../support/workbook_bytes.dart';
import '../support/workbook_eval.dart';

const _anchors = {
  SquareMode.numbers: 1.0,
  SquareMode.dates: 46383.0, // 2026-12-27
  SquareMode.datetime: 46383.25, // 06:00, binary-exact
};

class Case {
  Case(this.name, this.mode, this.size, this.at, {this.step = 6});

  final String name;
  final SquareMode mode;
  final int size;
  final DateTime at;
  final int step;

  SquareSheetInput get input => SquareSheetInput(
    mode: mode,
    size: size,
    anchor: _anchors[mode]!,
    stepHours: step,
  );

  num get now => excelSerialOfWallClock(at);
  List<int> get bytes => buildExportWorkbook(input, exportedAt: at).build();
}

// 2026-12-30 12:00: three days after the anchor (dates) and 78 hours after it
// (date-and-time).
final _inside = DateTime.utc(2026, 12, 30, 12);
final _before = DateTime.utc(2026, 12, 20, 12);
final _after = DateTime.utc(2027, 6, 30, 12);

final cases = [
  Case('numbers 9x9', SquareMode.numbers, 9, _inside),
  Case('numbers 3x3', SquareMode.numbers, 3, _inside),
  Case('dates 9x9', SquareMode.dates, 9, _inside),
  Case('date-and-time 9x9 step 6', SquareMode.datetime, 9, _inside),
  Case('dates 9x9, before the anchor', SquareMode.dates, 9, _before),
  Case('dates 9x9, after the last cell', SquareMode.dates, 9, _after),
  Case('date-and-time, after the last block', SquareMode.datetime, 9, _after),
  Case('dates 61x61', SquareMode.dates, 61, _inside),
  // The rest of the 3 modes x 3 sizes (3x3, 9x9, 61x61) matrix.
  Case('dates 3x3', SquareMode.dates, 3, _inside),
  Case('date-and-time 3x3 step 6', SquareMode.datetime, 3, _inside),
  Case('numbers 61x61', SquareMode.numbers, 61, _inside),
  Case('date-and-time 61x61 step 6', SquareMode.datetime, 61, _inside),
];

void main() {
  for (final c in cases) {
    group(c.name, () {
      late final List<int> bytes = c.bytes;

      test(
        'every sheet has formula cells, so the audit cannot walk nothing',
        () {
          final counts = countFormulaCells(bytes);
          expect(counts.keys, ['Square', 'Cell list', 'Details', 'Helper']);
          for (final e in counts.entries) {
            if (c.mode == SquareMode.numbers && e.key == 'Details') {
              continue; // numbers mode keeps the Details cells static
            }
            expect(e.value, greaterThan(0), reason: e.key);
          }
        },
      );

      test(
        'recalculation at the export moment leaves every cache as written',
        () {
          expect(auditCaches(bytes, now: c.now), isEmpty);
        },
      );
    });
  }

  renamedAndTamperedToday();

  group('the audit can fail', () {
    final c = cases[2]; // dates 9x9
    test('one tampered cache is reported, and only that cell', () {
      final bytes = c.bytes;
      final book = readWorkbookBytes(bytes);
      // One cell of each kind of cache: a number, a text and a Boolean.
      final targets = <(String, String, String)>[];
      for (final s in book.sheets) {
        String? number, text, boolean;
        for (final r in s.cells.entries) {
          for (final cell in r.value.entries) {
            final w = cell.value;
            if (w.formula == null) continue;
            final ref = '${cell.key}${r.key}';
            if (w.type == null) number ??= ref;
            if (w.type == 'str') text ??= ref;
            if (w.type == 'b') boolean ??= ref;
          }
        }
        for (final (kind, ref) in [
          ('number', number),
          ('str', text),
          ('b', boolean),
        ]) {
          if (ref != null) targets.add((s.name, ref, kind));
        }
      }
      expect(
        {for (final t in targets) t.$3},
        {'number', 'str', 'b'},
        reason: 'the workbook has all three cache types',
      );
      for (final (sheet, ref, kind) in targets) {
        final was = book
            .sheet(sheet)
            .cells[int.parse(ref.replaceAll(RegExp(r'[A-Z]+'), ''))]![ref
                .replaceAll(RegExp(r'\d+'), '')]!
            .value;
        final tampered = switch (kind) {
          'str' => 'tampered',
          'b' => was == '1' ? '0' : '1',
          _ => '987654',
        };
        final changed = rewriteSheetValue(bytes, sheet, ref, tampered);
        final found = auditCaches(changed, now: c.now);
        expect(found, hasLength(1), reason: '$sheet!$ref: $found');
        expect(found.single.sheet, sheet);
        expect(found.single.ref, ref);
      }
    });
  });

  group('the live Anchor moves the caches that depend on it', () {
    test('dates: exactly the anchor-dependent cells differ', () {
      final c = cases[2];
      final moved = auditCaches(
        c.bytes,
        now: c.now,
        overrides: {'Anchor': 47000},
      );
      final bySheet = <String, Set<String>>{};
      for (final m in moved) {
        (bySheet[m.sheet] ??= {}).add(m.ref);
      }
      final book = readWorkbookBytes(c.bytes);
      final n = c.size * c.size;
      // Every Square grid cell and the Cell list's Number, date and day
      // columns change; the Helper and the Cell list's geometry do not.
      expect(bySheet.keys.toSet(), {'Square', 'Cell list', 'Details'});
      expect(bySheet['Square']!.length, greaterThanOrEqualTo(n - 1));
      for (final ref in bySheet['Square']!) {
        final m = RegExp(r'^([A-Z]+)(\d+)$').firstMatch(ref)!;
        final row = int.parse(m[2]!);
        expect(
          ref == 'C3' || row >= SquareLayout.gridFirstRow,
          isTrue,
          reason:
              'only the anchor mirror, the grid and its mirror change: $ref',
        );
      }
      final geometry = [
        for (final col in [
          CellListColumn.ring,
          CellListColumn.angle,
          CellListColumn.direction,
          CellListColumn.highlight,
          CellListColumn.position,
        ])
          CellListLayout.columnLetter(c.mode, col),
      ];
      for (final ref in bySheet['Cell list']!) {
        final letter = RegExp(r'^[A-Z]+').firstMatch(ref)!.group(0)!;
        expect(
          geometry,
          isNot(contains(letter)),
          reason: 'geometry is fixed: $ref',
        );
      }
      final detailRows = {
        DetailsLayout.rowOf(c.mode, DetailsField.anchor),
        DetailsLayout.rowOf(c.mode, DetailsField.todayCell),
        DetailsLayout.rowOf(c.mode, DetailsField.todayPosition),
      };
      for (final ref in bySheet['Details']!) {
        expect(detailRows, contains(int.parse(ref.substring(1))), reason: ref);
      }
      expect(book.sheet('Helper').cells, isNotEmpty);
    });

    test('dates: a recalculated grid cell is the new anchor plus k days', () {
      final c = cases[2];
      final book = readWorkbookBytes(c.bytes);
      final eval = WorkbookEval.fromRead(
        book,
        now: c.now,
        overrides: const {'Anchor': 47000},
      );
      for (final k in [0, 1, 5, 40, 80]) {
        expect(
          eval.value('Square', SquareLayout.cellRef(c.size, k)),
          47000 + k,
        );
      }
    });
  });

  group('a viewer that does not calculate (reads only the cached values)', () {
    for (final c in cases.where((c) => c.at == _inside)) {
      test(c.name, () {
        final book = readWorkbookBytes(c.bytes);
        final square = book.sheet('Square').cells;
        num shown(int k) {
          final ref = SquareLayout.cellRef(c.size, k);
          final m = RegExp(r'^([A-Z]+)(\d+)$').firstMatch(ref)!;
          final w = square[int.parse(m[2]!)]![m[1]!]!;
          expect(w.hasValue, isTrue, reason: ref);
          return w.number;
        }

        final anchor = _anchors[c.mode]!;
        final stepDays = c.mode == SquareMode.datetime ? c.step / 24 : 1;
        for (var k = 0; k < c.size * c.size; k++) {
          expect(shown(k), anchor + k * stepDays, reason: 'cell $k');
        }

        // The Cell list: the Number column of each row.
        final list = book.sheet('Cell list').cells;
        final numberCol = CellListLayout.columnLetter(
          c.mode,
          CellListColumn.number,
        );
        for (var k = 0; k < c.size * c.size; k++) {
          final w = list[CellListLayout.rowOf(k)]![numberCol]!;
          expect(
            w.number,
            c.mode == SquareMode.numbers ? anchor + k : k + 1,
            reason: 'row of cell $k',
          );
        }

        // The Details sheet.
        final d = book.sheet('Details').cells;
        Object at(DetailsField f) {
          final w = d[DetailsLayout.rowOf(c.mode, f)]!['B']!;
          return w.type == 'str' || w.type == 'inlineStr' ? w.value : w.number;
        }

        expect(at(DetailsField.anchor), anchor);
        expect(at(DetailsField.size), '${c.size} × ${c.size}');
        expect(at(DetailsField.created), excelSerialOfDate(c.at));
        if (c.mode != SquareMode.numbers) {
          final today = c.mode == SquareMode.dates ? 4 : 14;
          expect(
            at(DetailsField.todayCell),
            today <= c.size * c.size ? today : 'Not in this square',
          );
        }
      });
    }
  });
}

void renamedAndTamperedToday() {
  group('quoted sheet names and right to left', () {
    for (final mode in SquareMode.values) {
      test('${mode.name}: the audit passes with renamed sheets', () {
        final c = cases.firstWhere((c) => c.mode == mode && c.size == 9);
        final bytes = buildExportWorkbook(
          c.input,
          exportedAt: c.at,
          squareSheetName: 'Mi cuadrado',
          cellListSheetName: "It's a list",
          detailsSheetName: 'Datos',
          rightToLeft: true,
        ).build();
        final book = readWorkbookBytes(bytes);
        expect(
          [for (final s in book.sheets) s.name],
          ['Mi cuadrado', "It's a list", 'Datos', 'Helper'],
        );
        expect(book.names['Anchor']!.$1, 'Mi cuadrado');
        expect(countFormulaCells(bytes).values, everyElement(greaterThan(0)));
        expect(auditCaches(bytes, now: c.now), isEmpty);
      });
    }
  });

  test('a wrong cache in the volatile today cells is reported alone', () {
    final c = cases[2]; // dates 9x9
    final bytes = c.bytes;
    for (final (field, tampered) in [
      (DetailsField.todayCell, '77'),
      (DetailsField.todayPosition, 'ZZ99'),
    ]) {
      final ref = 'B${DetailsLayout.rowOf(c.mode, field)}';
      final found = auditCaches(
        rewriteSheetValue(bytes, 'Details', ref, tampered),
        now: c.now,
      );
      expect(found.map((m) => '${m.sheet}!${m.ref}'), ['Details!$ref']);
    }
  });
}
