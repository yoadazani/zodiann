import 'package:feature_square/feature_square.dart';
import 'package:flutter_test/flutter_test.dart';

int _left(int cell, {int side = 3}) =>
    squareCellStep(cell, side: side, dx: -1, dy: 0);
int _right(int cell, {int side = 3}) =>
    squareCellStep(cell, side: side, dx: 1, dy: 0);
int _up(int cell, {int side = 3}) =>
    squareCellStep(cell, side: side, dx: 0, dy: -1);
int _down(int cell, {int side = 3}) =>
    squareCellStep(cell, side: side, dx: 0, dy: 1);

void main() {
  test('each arrow moves one cell from the centre', () {
    expect(_left(1), 2);
    expect(_right(1), 6);
    expect(_up(1), 4);
    expect(_down(1), 8);
  });

  test('each arrow moves on the grid, not along the spiral', () {
    expect(_right(3, side: 5), 4);
    expect(_down(3, side: 5), 2);
  });

  test('a step past an edge stays', () {
    expect(_left(2), 2);
    expect(_up(4), 4);
    expect(_right(6), 6);
    expect(_down(8), 8);
  });

  test('a corner stays in both outward directions', () {
    expect((_left(3), _up(3)), (3, 3));
    expect((_right(5), _up(5)), (5, 5));
    expect((_right(7), _down(7)), (7, 7));
    expect((_left(9), _down(9)), (9, 9));
  });

  test('walking right from the west edge visits side cells then stops', () {
    const side = 61;
    var cell = 1;
    for (var i = 0; i < side; i++) {
      cell = _left(cell, side: side);
    }
    final visited = {cell};
    for (var i = 0; i < side - 1; i++) {
      final next = _right(cell, side: side);
      expect(next, isNot(cell));
      cell = next;
      visited.add(cell);
    }
    expect(visited, hasLength(side));
    expect(_right(cell, side: side), cell);
  });
}
