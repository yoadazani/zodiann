import 'dart:ui';

import 'package:feature_square/src/canvas/square_grid_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  geometryEqualityTests();
  test('the grid size is the cells, the 1 px gaps and the 1 px border', () {
    expect(SquareGridGeometry(side: 3, cellSize: 52).gridSize, 160);
    expect(SquareGridGeometry(side: 17, cellSize: 52).gridSize, 902);
    expect(SquareGridGeometry(side: 61, cellSize: 30).gridSize, 1892);
  });

  test('cell rects start inside the border and step by cell plus gap', () {
    final g = SquareGridGeometry(side: 3, cellSize: 52);
    expect(g.cellRect(0, 0), const Rect.fromLTWH(1, 1, 52, 52));
    expect(g.cellRect(1, 0), const Rect.fromLTWH(54, 1, 52, 52));
    expect(g.cellRect(2, 2), const Rect.fromLTWH(107, 107, 52, 52));
    expect(g.cellRect(2, 2).right + 1, g.gridSize);
  });

  test('the spiral orientation matches the design kit (cellXY)', () {
    // Column and row of cells 1 to 9 in a 3 x 3 square: 2 is west of the
    // centre, then clockwise (kit.js cellXY, y down).
    final g = SquareGridGeometry(side: 3, cellSize: 52);
    const expected = {
      1: (1, 1),
      2: (0, 1),
      3: (0, 0),
      4: (1, 0),
      5: (2, 0),
      6: (2, 1),
      7: (2, 2),
      8: (1, 2),
      9: (0, 2),
    };
    expected.forEach((n, colRow) {
      expect(g.cellRectFor(n), g.cellRect(colRow.$1, colRow.$2), reason: '$n');
    });
  });

  for (final side in [5, 61]) {
    test('every cell of a $side x $side square has its own rect', () {
      final g = SquareGridGeometry(side: side, cellSize: 30);
      final bounds = Offset.zero & Size.square(g.gridSize);
      final seen = <Rect>{};
      for (var n = 1; n <= side * side; n++) {
        final r = g.cellRectFor(n);
        expect(
          bounds.contains(r.topLeft) && bounds.contains(r.bottomRight),
          isTrue,
          reason: '$n',
        );
        expect(seen.add(r), isTrue, reason: 'cell $n repeats a rect');
      }
      expect(seen, hasLength(side * side));
    });
  }

  test('a side that is even or outside 3 to 61 is rejected', () {
    for (final side in [1, 2, 4, 63, 65, -3]) {
      expect(
        () => SquareGridGeometry(side: side, cellSize: 52),
        throwsArgumentError,
        reason: '$side',
      );
    }
  });

  test('a cell number outside the square is rejected', () {
    final g = SquareGridGeometry(side: 3, cellSize: 52);
    expect(() => g.cellRectFor(0), throwsArgumentError);
    expect(() => g.cellRectFor(10), throwsArgumentError);
  });
}

void geometryEqualityTests() {
  test('geometries of the same side and cell size are equal', () {
    expect(
      SquareGridGeometry(side: 9, cellSize: 52),
      SquareGridGeometry(side: 9, cellSize: 52),
    );
    expect(
      SquareGridGeometry(side: 9, cellSize: 52).hashCode,
      SquareGridGeometry(side: 9, cellSize: 52).hashCode,
    );
    expect(
      SquareGridGeometry(side: 9, cellSize: 52),
      isNot(SquareGridGeometry(side: 9, cellSize: 44)),
    );
    expect(
      SquareGridGeometry(side: 9, cellSize: 52),
      isNot(SquareGridGeometry(side: 11, cellSize: 52)),
    );
  });
}
