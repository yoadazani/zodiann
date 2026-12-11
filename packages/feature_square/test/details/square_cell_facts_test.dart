import 'package:feature_square/feature_square.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show CompassDirection, HighlightCategory;

void main() {
  test('cell 139, the reference', () {
    final f = SquareCellFacts.of(139);
    expect(f.n, 139);
    expect(f.spiral.ring, 6);
    expect(f.spiral.angle, 90);
    expect(f.category, HighlightCategory.axis);
    expect(f.direction, CompassDirection.north);
    expect((f.spiral.x, f.spiral.y), (0, -6));
    expect((f.isMultipleOf45, f.isMultipleOf22Half), (true, true));
    expect(squareSquaredText(139), '139² = 19,321');
    expect(squareRootText(139), '√139 = 11.7898');
  });

  test('ring 1 names all eight directions', () {
    expect([
      for (var n = 2; n <= 9; n++) SquareCellFacts.of(n).direction,
    ], CompassDirection.values);
  });

  test('eighth, none and centre have no direction', () {
    final eighth = SquareCellFacts.of(10); // 337.5°
    expect(
      (eighth.category, eighth.direction),
      (HighlightCategory.eighth, null),
    );
    expect((eighth.isMultipleOf45, eighth.isMultipleOf22Half), (false, true));
    final none = SquareCellFacts.of(26); // 330°
    expect((none.category, none.direction), (null, null));
    expect((none.isMultipleOf45, none.isMultipleOf22Half), (false, false));
    final center = SquareCellFacts.of(1);
    expect(center.isCenter, isTrue);
    expect((center.isMultipleOf45, center.isMultipleOf22Half), (null, null));
    expect(center.direction, isNull);
  });

  test('every cell of the largest square agrees with its angle', () {
    for (var n = 2; n <= 3721; n++) {
      final f = SquareCellFacts.of(n);
      final i = f.spiral.stepsFromAxis!, k = f.spiral.ring;
      // Integer oracle: angle = 45·i/k.
      expect(f.isMultipleOf45, i % k == 0, reason: '$n');
      expect(f.isMultipleOf22Half, (2 * i) % k == 0, reason: '$n');
      expect(f.direction != null, i % k == 0, reason: '$n');
    }
  });

  test('a cell below 1 is refused', () {
    expect(() => SquareCellFacts.of(0), throwsArgumentError);
  });

  test('the squared and square root texts', () {
    expect(squareRootText(4), '√4 = 2.0000');
    expect(squareRootText(2), '√2 = 1.4142');
    expect(squareSquaredText(1), '1² = 1');
    expect(squareSquaredText(3721), '3,721² = 13,845,841');
    expect(squareRootText(3721), '√3,721 = 61.0000');
  });

  test('angles have at most two decimals and no trailing zeros', () {
    expect(
      [
        for (final d in [0.0, 90.0, 100.0, 330.0, 337.5, 45 / 7])
          squareAngleNumber(d),
      ],
      ['0', '90', '100', '330', '337.5', '6.43'],
    );
  });
}
