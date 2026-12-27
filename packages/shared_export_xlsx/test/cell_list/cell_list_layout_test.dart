import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/cell_list/cell_list_layout.dart';
import 'package:shared_export_xlsx/src/cell_list/cell_list_text.dart';

void main() {
  group('columns by mode (D8)', () {
    test('numbers', () {
      expect(CellListLayout.columns(SquareMode.numbers), [
        CellListColumn.number,
        CellListColumn.square,
        CellListColumn.squareRoot,
        CellListColumn.ring,
        CellListColumn.angle,
        CellListColumn.direction,
        CellListColumn.highlight,
        CellListColumn.position,
      ]);
    });

    test('dates', () {
      expect(CellListLayout.columns(SquareMode.dates), [
        CellListColumn.number,
        CellListColumn.date,
        CellListColumn.weekday,
        CellListColumn.ring,
        CellListColumn.angle,
        CellListColumn.direction,
        CellListColumn.highlight,
        CellListColumn.position,
      ]);
    });

    test('date and time adds the time column after the weekday', () {
      expect(CellListLayout.columns(SquareMode.datetime), [
        CellListColumn.number,
        CellListColumn.date,
        CellListColumn.weekday,
        CellListColumn.time,
        CellListColumn.ring,
        CellListColumn.angle,
        CellListColumn.direction,
        CellListColumn.highlight,
        CellListColumn.position,
      ]);
    });

    test('columnNumber is 1-based and refuses a column the mode lacks', () {
      expect(
        CellListLayout.columnNumber(SquareMode.numbers, CellListColumn.number),
        1,
      );
      expect(
        CellListLayout.columnNumber(SquareMode.numbers, CellListColumn.ring),
        4,
      );
      expect(
        CellListLayout.columnNumber(SquareMode.datetime, CellListColumn.ring),
        5,
      );
      expect(
        () => CellListLayout.columnNumber(
          SquareMode.dates,
          CellListColumn.square,
        ),
        throwsArgumentError,
      );
      expect(
        () => CellListLayout.columnNumber(
          SquareMode.numbers,
          CellListColumn.time,
        ),
        throwsArgumentError,
      );
    });
  });

  group('rows and ranges', () {
    test('row 1 is the header and step k is on row k + 2', () {
      expect(CellListLayout.headerRow, 1);
      expect(CellListLayout.firstDataRow, 2);
      expect(CellListLayout.rowOf(0), 2);
      expect(CellListLayout.rowOf(3720), 3722);
      expect(() => CellListLayout.rowOf(-1), throwsRangeError);
    });

    test('the filter range covers the header and every data row', () {
      expect(CellListLayout.dataRange(SquareMode.numbers, 61), 'A1:H3722');
      expect(CellListLayout.dataRange(SquareMode.dates, 61), 'A1:H3722');
      expect(CellListLayout.dataRange(SquareMode.datetime, 61), 'A1:I3722');
      expect(CellListLayout.dataRange(SquareMode.numbers, 3), 'A1:H10');
    });
  });

  group('the label column (D10)', () {
    test('it is two empty columns after the table: K, K, L', () {
      expect(CellListLayout.labelColumn(SquareMode.numbers), 11);
      expect(CellListLayout.labelColumn(SquareMode.dates), 11);
      expect(CellListLayout.labelColumn(SquareMode.datetime), 12);
      expect(CellListLayout.labelColumnLetter(SquareMode.numbers), 'K');
      expect(CellListLayout.labelColumnLetter(SquareMode.datetime), 'L');
    });

    test('the fixed rows', () {
      expect(CellListLayout.labelRow(CellListLabel.weekday, 0), 2);
      expect(CellListLayout.labelRow(CellListLabel.weekday, 6), 8);
      expect(CellListLayout.labelRow(CellListLabel.direction, 0), 9);
      expect(CellListLayout.labelRow(CellListLabel.direction, 7), 16);
      expect(CellListLayout.labelRow(CellListLabel.between), 17);
      expect(CellListLayout.labelRow(CellListLabel.center), 18);
      expect(CellListLayout.labelRow(CellListLabel.axis), 19);
      expect(CellListLayout.labelRow(CellListLabel.diagonal), 20);
      expect(CellListLayout.labelRow(CellListLabel.eighth), 21);
      expect(CellListLayout.labelRowCount, 21);
    });

    test('an index outside its group is refused', () {
      expect(
        () => CellListLayout.labelRow(CellListLabel.weekday, 7),
        throwsRangeError,
      );
      expect(
        () => CellListLayout.labelRow(CellListLabel.direction, 8),
        throwsRangeError,
      );
      expect(
        () => CellListLayout.labelRow(CellListLabel.between, 1),
        throwsRangeError,
      );
    });

    test('an absolute reference to a label', () {
      expect(
        CellListLayout.labelRef(
          SquareMode.numbers,
          CellListLabel.weekday,
          index: 2,
        ),
        r'$K$4',
      );
      expect(
        CellListLayout.labelRef(SquareMode.datetime, CellListLabel.center),
        r'$L$18',
      );
    });
  });

  group('CellListText', () {
    test('the English defaults have seven weekdays and eight directions', () {
      final t = CellListText();
      expect(t.weekdays, hasLength(7));
      expect(t.weekdays.first, 'Sunday');
      expect(t.directions, hasLength(8));
      expect(t.directions.first, 'west');
      expect(t.directions[7], 'south-west');
      expect(t.directionBetween, 'Between the axes and the diagonals');
    });

    test('a weekday list that is not seven long is refused', () {
      expect(
        () => CellListText(weekdays: List.of(['a', 'b'])),
        throwsArgumentError,
      );
    });

    test('a direction list that is not eight long is refused', () {
      expect(
        () => CellListText(directions: List.of(['a'])),
        throwsArgumentError,
      );
    });

    test('the label groups cover rows 2 to labelRowCount exactly once', () {
      final rows = <int>[];
      for (final (label, count) in CellListLayout.labelGroups) {
        for (var i = 0; i < count; i++) {
          rows.add(CellListLayout.labelRow(label, i));
        }
      }
      expect(rows, [for (var r = 2; r <= CellListLayout.labelRowCount; r++) r]);
    });

    test('labelText gives the text of every label row', () {
      final t = CellListText();
      expect(t.labelText(CellListLabel.weekday, 1), 'Monday');
      expect(t.labelText(CellListLabel.direction, 2), 'north');
      expect(t.labelText(CellListLabel.between), t.directionBetween);
      expect(t.labelText(CellListLabel.center), t.directionCenter);
      expect(t.labelText(CellListLabel.axis), t.highlightAxis);
      expect(t.labelText(CellListLabel.diagonal), t.highlightDiagonal);
      expect(t.labelText(CellListLabel.eighth), t.highlightEighth);
    });
  });
}
