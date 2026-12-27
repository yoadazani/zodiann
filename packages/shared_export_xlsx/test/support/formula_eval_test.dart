import 'package:flutter_test/flutter_test.dart';

import 'formula_eval.dart';

Object? ev(String f, [Map<String, Object?> cells = const {}]) =>
    evaluateFormula(f, (ref) => cells[ref]);

void main() {
  group('arithmetic and comparison', () {
    test('operators, precedence and parentheses', () {
      expect(ev('1+2*3'), 7);
      expect(ev('(1+2)*3'), 9);
      expect(ev('10-4-3'), 3);
      expect(ev('45*1/3'), 15);
      expect(ev('A1*A1', {'A1': 4}), 16);
    });

    test('comparisons give Booleans', () {
      expect(ev('A1>0', {'A1': 1}), isTrue);
      expect(ev('A1=0', {'A1': 1}), isFalse);
      expect(ev('A1>=1', {'A1': 1}), isTrue);
      expect(ev('A1<>1', {'A1': 1}), isFalse);
    });

    test('a Boolean never equals a number', () {
      expect(ev('TRUE=1'), isFalse);
      expect(ev('TRUE<>1'), isTrue);
    });

    test('TRUE and FALSE literals', () {
      expect(ev('TRUE'), isTrue);
      expect(ev('FALSE'), isFalse);
      expect(ev('NOT(FALSE)'), isTrue);
    });
  });

  group('functions', () {
    test('SQRT is exact for a perfect square', () {
      expect(ev('SQRT(49)'), 7);
    });

    test('MOD takes the sign of the divisor', () {
      expect(ev('MOD(7,3)'), 1);
      expect(ev('MOD(-1,3)'), 2);
      expect(ev('MOD(0,5)'), 0);
    });

    test('MOD by zero is #DIV/0!', () {
      expect(ev('MOD(5,0)'), isA<FormulaError>());
    });

    test('ROUNDUP goes away from zero', () {
      expect(ev('ROUNDUP(0.2,0)'), 1);
      expect(ev('ROUNDUP(2,0)'), 2);
      expect(ev('ROUNDUP(-0.2,0)'), -1);
    });

    test('IF evaluates only the chosen branch', () {
      expect(ev('IF(TRUE,1,MOD(1,0))'), 1);
      expect(ev('IF(FALSE,MOD(1,0),2)'), 2);
    });

    test('AND evaluates every argument: an error in one is the result', () {
      expect(ev('AND(FALSE,MOD(0,0)=0)'), isA<FormulaError>());
      expect(ev('AND(TRUE,TRUE)'), isTrue);
      expect(ev('AND(TRUE,FALSE)'), isFalse);
    });

    test('an error propagates through NOT and arithmetic', () {
      expect(ev('NOT(MOD(1,0)=0)'), isA<FormulaError>());
      expect(ev('1+MOD(1,0)'), isA<FormulaError>());
    });
  });

  group('what the evaluator refuses', () {
    test('a function outside the allowed set throws', () {
      expect(() => ev('SUM(1,2)'), throwsUnsupportedError);
      expect(() => ev('IFERROR(1,2)'), throwsUnsupportedError);
    });

    test('the power operator throws', () {
      expect(() => ev('2^2'), throwsUnsupportedError);
    });

    test('a malformed formula throws a FormatException', () {
      expect(() => ev('1+'), throwsFormatException);
      expect(() => ev('IF(1,2'), throwsFormatException);
    });
  });

  group('functionNames', () {
    test('lists every function used, upper case, without cell references', () {
      expect(functionNames('IF(A1=0,0,ROUNDUP((SQRT(A1+1)-1)/2,0))'), {
        'IF',
        'ROUNDUP',
        'SQRT',
      });
      expect(functionNames('A1+B2'), isEmpty);
    });
  });

  group('names and sheet-qualified references', () {
    test('a defined name resolves through the lookup', () {
      expect(ev('Anchor+1', {'Anchor': 41}), 42);
      expect(
        ev('Anchor+A5*StepHours/24', {'Anchor': 10, 'A5': 6, 'StepHours': 4}),
        10 + 6 * 4 / 24,
      );
    });

    test('a sheet prefix and dollar signs reach the lookup as Sheet!A1', () {
      final seen = <String>[];
      evaluateFormula(r'Helper!$A$5+Square!$C$3', (ref) {
        seen.add(ref);
        return 1;
      });
      expect(seen, ['Helper!A5', 'Square!C3']);
    });

    test('a quoted sheet name is passed without quotes', () {
      final seen = <String>[];
      evaluateFormula("'My Sheet'!A1*2", (ref) {
        seen.add(ref);
        return 3;
      });
      expect(seen, ['My Sheet!A1']);
    });

    test('an unknown name still fails', () {
      expect(() => ev('Nope+1'), throwsStateError);
    });

    test('a sheet-qualified name is not mistaken for a function', () {
      expect(functionNames(r'Anchor+Helper!$A$7'), isEmpty);
    });
  });
}
