import 'package:feature_square/feature_square.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareConfig;

void main() {
  group('squareShownCell', () {
    test('the picked cell wins, then today inside the square, else 1', () {
      expect(squareShownCell(picked: 7, today: 5, size: 3), 7);
      expect(squareShownCell(picked: null, today: 5, size: 3), 5);
      expect(squareShownCell(picked: null, today: 9, size: 3), 9);
      expect(squareShownCell(picked: null, today: null, size: 3), 1);
      expect(squareShownCell(picked: null, today: 10, size: 3), 1);
    });
  });

  group('squareSideForCells', () {
    test('rounds up to the next odd side', () {
      const cases = {
        9: 3,
        10: 5,
        25: 5,
        26: 7,
        81: 9,
        289: 17,
        290: 19,
        3721: 61,
      };
      cases.forEach((cells, side) {
        expect(squareSideForCells(cells), side, reason: '$cells cells');
      });
    });

    test('gives the smallest odd side that holds every count', () {
      for (var n = minCustomCells; n <= maxCustomCells; n++) {
        final s = squareSideForCells(n);
        expect(s.isOdd, isTrue, reason: '$n');
        expect(s * s >= n, isTrue, reason: '$n');
        expect((s - 2) * (s - 2) < n, isTrue, reason: '$n');
      }
    });

    test('throws outside 9 to 3,721', () {
      expect(() => squareSideForCells(8), throwsArgumentError);
      expect(() => squareSideForCells(3722), throwsArgumentError);
    });

    test('the limits are the smallest and largest squares', () {
      expect(minCustomCells, SquareConfig.minSize * SquareConfig.minSize);
      expect(maxCustomCells, SquareConfig.maxSize * SquareConfig.maxSize);
    });
  });

  group('parseSquareCells', () {
    test('accepts plain digits in range', () {
      for (final text in ['290', ' 290 ', '0290', '9', '3721']) {
        final r = parseSquareCells(text);
        expect(r, isA<SquareCellsParsed>(), reason: text);
        expect((r as SquareCellsParsed).cells, int.parse(text.trim()));
      }
    });

    test('rejects everything else', () {
      for (final text in [
        '',
        ' ',
        '8',
        '3722',
        '-5',
        '+290',
        '12.5',
        '1,089',
        'abc',
        '٢٩٠',
        '9' * 30,
      ]) {
        expect(parseSquareCells(text), isA<SquareCellsInvalid>(), reason: text);
      }
    });
  });

  test('squareSizePresets are 9, 13, 17 and 21', () {
    expect(squareSizePresets, [9, 13, 17, 21]);
  });

  test('squareSizeIsCustom: the choice or a non-preset side', () {
    expect(squareSizeIsCustom(size: 17, customSize: true), isTrue);
    expect(squareSizeIsCustom(size: 19, customSize: false), isTrue);
    expect(squareSizeIsCustom(size: 17, customSize: false), isFalse);
  });
}
