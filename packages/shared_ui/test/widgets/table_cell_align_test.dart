// ZOD-ABT-002: the opt-in top-aligned, wrapping cell mode of ZodiannTable
// (about.html `.tbl td { white-space: normal; padding-block: 10px;
// vertical-align: top }`). The default mode is pinned in table_test.dart.
import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/button_harness.dart' show pumpInApp;
import '../support/load_bundled_fonts.dart';

const _cols = [
  ZodiannTableColumn(label: 'a', width: 200),
  ZodiannTableColumn(label: 'b', width: 200),
];

Key _k(int row, int col) => Key('r$row c$col');

Widget _box(int row, int col, double h) =>
    SizedBox(key: _k(row, col), width: 10, height: h);

Widget _table(ZodiannTableCellAlign align, {double h0 = 60, double h1 = 10}) =>
    SizedBox(
      width: 400,
      child: ZodiannTable(
        columns: _cols,
        cellAlign: align,
        rows: [
          ZodiannTableRow(cells: [_box(0, 0, h0), _box(0, 1, h1)]),
          ZodiannTableRow(cells: [_box(1, 0, 10), _box(1, 1, 10)]),
        ],
      ),
    );

double _top(WidgetTester t, int row, int col) =>
    t.getTopLeft(find.byKey(_k(row, col))).dy -
    t.getTopLeft(find.byType(ZodiannTableRow).at(row)).dy;

void main() {
  setUpAll(loadBundledFonts);

  group('top', () {
    testWidgets('every cell starts at the row top plus the block padding', (
      tester,
    ) async {
      await pumpInApp(tester, _table(ZodiannTableCellAlign.top));
      expect(ZodiannSize.tableCellBlockPadding, 10);
      expect(_top(tester, 0, 0), 10);
      expect(_top(tester, 0, 1), 10);
    });

    testWidgets('the row is the tallest cell plus both paddings, and a '
        'divider', (tester) async {
      await pumpInApp(tester, _table(ZodiannTableCellAlign.top));
      final row = tester.getRect(find.byType(ZodiannTableRow).first);
      expect(row.height, 60 + 20 + ZodiannSize.hairline);
    });

    testWidgets('a short row keeps the 44 minimum, last row included', (
      tester,
    ) async {
      await pumpInApp(tester, _table(ZodiannTableCellAlign.top));
      final first = tester.getRect(find.byType(ZodiannTableRow).at(1));
      // The last row has no divider: 44 - 1.
      expect(first.height, ZodiannSize.tableRow - ZodiannSize.hairline);
      expect(_top(tester, 1, 0), 10);
    });

    testWidgets('a long text wraps to several lines, none ellipsized', (
      tester,
    ) async {
      const text =
          'When the files are missing, with a message and a few more words';
      await pumpInApp(
        tester,
        SizedBox(
          width: 400,
          child: ZodiannTable(
            columns: const [
              ZodiannTableColumn(label: 'a', width: 120),
              ZodiannTableColumn(label: 'b', width: 120),
            ],
            cellAlign: ZodiannTableCellAlign.top,
            rows: const [
              ZodiannTableRow(cells: [Text(text), Text('x')]),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final box = tester.renderObject<RenderBox>(find.text(text));
      final p = tester.renderObject<RenderParagraph>(find.text(text));
      expect(p.didExceedMaxLines, isFalse);
      expect(box.size.height, greaterThan(2 * 14));
      expect(box.size.width, lessThanOrEqualTo(120 - 2 * 16));
    });

    testWidgets('the start edge mirrors in RTL', (tester) async {
      await pumpInApp(tester, _table(ZodiannTableCellAlign.top), hebrew: true);
      final tableRight = tester.getTopRight(find.byType(ZodiannTable)).dx;
      // Column 0 is at the start (right) edge: its cell ends 16 inside it.
      expect(tester.getTopRight(find.byKey(_k(0, 0))).dx, tableRight - 16 - 0);
      expect(
        tester.getTopLeft(find.byKey(_k(0, 1))).dx,
        lessThan(tester.getTopLeft(find.byKey(_k(0, 0))).dx),
      );
    });

    testWidgets('an end-aligned column keeps its end edge', (tester) async {
      await pumpInApp(
        tester,
        SizedBox(
          width: 400,
          child: ZodiannTable(
            columns: const [
              ZodiannTableColumn(label: 'a', width: 200),
              ZodiannTableColumn(
                label: 'b',
                width: 200,
                alignment: ZodiannTableAlign.end,
              ),
            ],
            cellAlign: ZodiannTableCellAlign.top,
            rows: [
              ZodiannTableRow(cells: [_box(0, 0, 10), _box(0, 1, 10)]),
            ],
          ),
        ),
      );
      final left = tester.getTopLeft(find.byType(ZodiannTable)).dx;
      expect(tester.getTopRight(find.byKey(_k(0, 1))).dx, left + 400 - 16);
    });
  });

  group('center (default)', () {
    testWidgets('cells are centred in the 44 row, as before', (tester) async {
      await pumpInApp(tester, _table(ZodiannTableCellAlign.center, h0: 10));
      // 44 - 1 divider = 43 content; a 10 high cell centred: 16.5.
      expect(_top(tester, 0, 0), closeTo(16.5, 0.01));
      expect(_top(tester, 0, 1), closeTo(16.5, 0.01));
      final row = tester.getRect(find.byType(ZodiannTableRow).first);
      expect(row.height, ZodiannSize.tableRow);
    });

    testWidgets('omitting cellAlign is the centre mode', (tester) async {
      await pumpInApp(
        tester,
        SizedBox(
          width: 400,
          child: ZodiannTable(
            columns: _cols,
            rows: [
              ZodiannTableRow(cells: [_box(0, 0, 10), _box(0, 1, 10)]),
            ],
          ),
        ),
      );
      expect(_top(tester, 0, 0), closeTo(16.5, 0.01));
    });
  });

  testWidgets('a standalone row takes cellAlign itself', (tester) async {
    await pumpInApp(
      tester,
      SizedBox(
        width: 400,
        child: ZodiannTableRow(
          columns: _cols,
          cellAlign: ZodiannTableCellAlign.top,
          isLast: true,
          cells: [_box(0, 0, 10), _box(0, 1, 10)],
        ),
      ),
    );
    expect(_top(tester, 0, 0), 10);
  });

  testWidgets('a row inside a table that passes its own cellAlign asserts', (
    tester,
  ) async {
    final errors = <Object>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (details) => errors.add(details.exception);
    addTearDown(() => FlutterError.onError = previous);
    await pumpInApp(
      tester,
      SizedBox(
        width: 400,
        child: ZodiannTable(
          columns: _cols,
          rows: [
            ZodiannTableRow(
              cellAlign: ZodiannTableCellAlign.top,
              cells: [_box(0, 0, 10), _box(0, 1, 10)],
            ),
          ],
        ),
      ),
    );
    expect(errors.first, isA<AssertionError>());
    expect(errors.first.toString(), contains('must not pass its own'));
  });
}
