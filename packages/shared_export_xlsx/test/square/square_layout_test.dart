import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/square/square_layout.dart';

void main() {
  group('SquareLayout constants', () {
    test('five header rows, the grid from row 6, mirrors in C3 and C4', () {
      expect(SquareLayout.headerRows, 5);
      expect(SquareLayout.gridFirstRow, 6);
      expect(SquareLayout.anchorMirrorRef, r'$C$3');
      expect(SquareLayout.stepHoursRef, r'$C$4');
    });
  });

  group('SquareLayout for a size', () {
    final expected = {
      3: (centre: 2, anchor: r'$B$7', range: 'A6:C8', legend: 10),
      9: (centre: 5, anchor: r'$E$10', range: 'A6:I14', legend: 16),
      61: (centre: 31, anchor: r'$AE$36', range: 'A6:BI66', legend: 68),
    };
    for (final e in expected.entries) {
      test('size ${e.key}', () {
        expect(SquareLayout.centreIndex(e.key), e.value.centre);
        expect(SquareLayout.anchorRef(e.key), e.value.anchor);
        expect(SquareLayout.gridRange(e.key), e.value.range);
        expect(SquareLayout.legendFirstRow(e.key), e.value.legend);
      });
    }
  });

  group('the spiral on the grid', () {
    test('a hand-written 3x3 from SQ-8: 3 4 5 / 2 1 6 / 9 8 7', () {
      // 1 in the centre, 2 to its west, then clockwise: left, up, right, down.
      const grid = {
        3: 'A6', 4: 'B6', 5: 'C6', //
        2: 'A7', 1: 'B7', 6: 'C7', //
        9: 'A8', 8: 'B8', 7: 'C8',
      };
      for (final e in grid.entries) {
        expect(SquareLayout.cellRef(3, e.key - 1), e.value, reason: '${e.key}');
      }
    });

    for (final size in [3, 9, 43, 61]) {
      test(
        'size $size: every step sits where spiralCell and its inverse say',
        () {
          final centre = SquareLayout.centreIndex(size);
          final seen = <String>{};
          for (var k = 0; k < size * size; k++) {
            final cell = spiralCell(k + 1);
            expect(
              SquareLayout.rowOf(size, k),
              SquareLayout.gridFirstRow + centre - 1 + cell.y,
            );
            expect(SquareLayout.columnOf(size, k), centre + cell.x);
            // The inverse: the number at this offset is this step plus one.
            expect(spiralNumberAt(cell.x, cell.y), k + 1);
            expect(seen.add(SquareLayout.cellRef(size, k)), isTrue);
          }
          expect(seen, hasLength(size * size));
        },
      );
    }

    test('the centre step is the anchor cell', () {
      expect(SquareLayout.cellRef(9, 0), 'E10');
      expect(SquareLayout.cellRef(9, 0, absolute: true), r'$E$10');
    });

    test('the mirror block: one empty column right of the grid', () {
      expect(SquareLayout.mirrorFirstColumn(3), 5);
      expect(SquareLayout.mirrorRange(3), 'E6:G8');
      expect(SquareLayout.mirrorRange(9), 'K6:S14');
      expect(SquareLayout.mirrorRef(3, 0), 'F7'); // the centre is B7
      expect(SquareLayout.mirrorRef(3, 1), 'E7'); // west of the centre (cell 2)
      expect(SquareLayout.mirrorRef(3, 5), 'G7'); // east of it (cell 6)
      expect(SquareLayout.mirrorRef(9, 0), 'O10'); // the centre is E10
      expect(SquareLayout.mirrorRef(3, 0, absolute: true), r'$F$7');
      // The mirror of the grid's top-left cell A6 is the range's top-left.
      expect(SquareLayout.mirrorRange(9).split(':').first, 'K6');
    });

    for (final size in [3, 9, 61]) {
      test('size $size: every mirror cell is size + 1 columns right of its '
          'grid cell, on the same row, and outside the grid', () {
        final seen = <String>{};
        for (var k = 0; k < size * size; k++) {
          expect(
            SquareLayout.mirrorColumnOf(size, k),
            SquareLayout.columnOf(size, k) + size + 1,
          );
          expect(
            SquareLayout.mirrorColumnOf(size, k),
            inInclusiveRange(size + 2, 2 * size + 1),
          );
          expect(seen.add(SquareLayout.mirrorRef(size, k)), isTrue);
        }
        expect(seen, hasLength(size * size));
        expect(SquareLayout.mirrorColumnOf(size, 0) > size + 1, isTrue);
      });
    }

    test('the last mirror column of the largest square is 123 (Excel allows '
        '16384)', () {
      expect(2 * 61 + 1, 123);
      expect(SquareLayout.mirrorRange(61), endsWith(':DS66'));
    });

    test('a step outside the square throws', () {
      expect(() => SquareLayout.mirrorRef(3, 9), throwsRangeError);
      expect(() => SquareLayout.cellRef(3, 9), throwsRangeError);
      expect(() => SquareLayout.cellRef(3, -1), throwsRangeError);
    });
  });
}
