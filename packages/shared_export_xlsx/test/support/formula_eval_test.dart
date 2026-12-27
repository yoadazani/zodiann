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

  group('INT and NOW (the today rules)', () {
    test('INT rounds down, also below zero', () {
      expect(ev('INT(46383.7)'), 46383);
      expect(ev('INT(A1)', {'A1': -1.5}), -2);
      expect(ev('INT(A1)', {'A1': 5}), 5);
    });

    test('NOW is the injected clock; without one it throws', () {
      expect(evaluateFormula('INT(NOW())', (_) => null, now: 46383.75), 46383);
      expect(evaluateFormula('NOW()>=A1', (_) => 46383, now: 46383.75), isTrue);
      expect(
        evaluateFormula('NOW()<A1+4/24', (_) => 46383.5, now: 46383.75),
        isFalse,
      );
      expect(() => ev('NOW()'), throwsStateError);
    });

    test('both are reported as functions; an unknown one still throws', () {
      expect(functionNames('AND(INT(A1)=INT(NOW()),B1=1)'), {
        'AND',
        'INT',
        'NOW',
      });
      expect(() => ev('TODAY()'), throwsA(isA<UnsupportedError>()));
    });
  });

  group('evaluateRule shifts the references of a rule', () {
    test('a relative reference moves with the cell, an absolute one stays', () {
      final seen = <String>[];
      evaluateRule(
        r'AND(K6=1,A6>$C$4)',
        topLeft: 'A6',
        cell: 'C8',
        lookup: (ref) {
          seen.add(ref);
          return 1;
        },
      );
      expect(seen, ['M8', 'C8', 'C4']);
    });

    test('a mixed reference keeps its fixed part', () {
      final seen = <String>[];
      evaluateRule(
        r'A$6+$A6',
        topLeft: 'A6',
        cell: 'B9',
        lookup: (ref) {
          seen.add(ref);
          return 1;
        },
      );
      expect(seen, ['B6', 'A9']);
    });

    test('the clock reaches the rule', () {
      expect(
        evaluateRule(
          'INT(A6)=INT(NOW())',
          topLeft: 'A6',
          cell: 'B6',
          lookup: (_) => 46383,
          now: 46383.9,
        ),
        isTrue,
      );
    });
  });

  group('Cell list functions (ZOD-XLS-005)', () {
    test('string literals, with a doubled quote', () {
      expect(ev('"a"'), 'a');
      expect(ev('"a""b"'), 'a"b');
      expect(ev('""'), '');
    });

    test('CHOOSE picks by a 1-based index', () {
      expect(ev('CHOOSE(2,"a","b")'), 'b');
      expect(ev('CHOOSE(1,10,20,30)'), 10);
      expect(ev('CHOOSE(A1+1,"x","y")', {'A1': 1}), 'y');
      expect(ev('CHOOSE(9,"a","b")'), isA<FormulaError>());
      expect(ev('CHOOSE(0,"a","b")'), isA<FormulaError>());
    });

    test('an error in an unselected CHOOSE or IF branch is dropped', () {
      expect(ev('IF(1=1,5,MOD(1,0))'), 5);
      expect(ev('CHOOSE(1,5,MOD(1,0))'), 5);
    });

    test('WEEKDAY counts Sunday as 1', () {
      expect(ev('WEEKDAY(61)'), 5); // 1 March 1900, a Thursday
      expect(ev('WEEKDAY(61.75)'), 5);
      // 2023-03-12 is a Sunday: serial 44997.
      expect(ev('WEEKDAY(44997)'), 1);
      expect(ev('WEEKDAY(44998)'), 2);
      expect(ev('WEEKDAY(45003)'), 7);
    });

    test('ROW and COLUMN read a reference, also across sheets', () {
      expect(ev('ROW(B7)'), 7);
      expect(ev('COLUMN(B7)'), 2);
      expect(ev(r'ROW(Square!$E$10)'), 10);
      expect(ev(r"COLUMN('Cell list'!$AB$3)"), 28);
    });

    test('ADDRESS builds a relative A1 text', () {
      expect(ev('ADDRESS(ROW(B7),COLUMN(B7),4)'), 'B7');
      expect(ev(r'ADDRESS(ROW(Square!$E$10),COLUMN(Square!$E$10),4)'), 'E10');
      expect(ev('ADDRESS(1,28,4)'), 'AB1');
      expect(() => ev('ADDRESS(1,1,1)'), throwsUnsupportedError);
    });

    test('string comparison and text results', () {
      expect(ev('"a"="a"'), isTrue);
      expect(ev('"a"="b"'), isFalse);
      expect(ev('IF(1<0,"","x")'), 'x');
      expect(ev('IF(1>0,"","x")'), '');
    });

    test('a sheet name with an escaped apostrophe is one reference', () {
      final seen = <String>[];
      evaluateFormula("'It''s'!A1", (r) {
        seen.add(r);
        return 1;
      });
      expect(seen, ["It's!A1"]);
    });

    test('text in arithmetic is #VALUE!', () {
      expect(ev('"a"+1'), isA<FormulaError>());
    });

    test('a function outside the set still throws', () {
      expect(() => ev('TEXT(1,"d")'), throwsUnsupportedError);
    });
  });

  group('lookup functions (ZOD-XLS-006)', () {
    final column = {
      'A1': 10,
      'A2': 5,
      'A3': 7,
      'B1': 'x',
      'B2': 'y',
      'B3': 'z',
    };

    test('INDEX returns the n-th cell of a one-column range', () {
      expect(ev('INDEX(A1:A3,2)', column), 5);
      expect(ev(r'INDEX($B$1:$B$3,3)', column), 'z');
      expect(ev('INDEX(A1:A3,4)', column), isA<FormulaError>());
      expect(ev('INDEX(A1:A3,0)', column), isA<FormulaError>());
    });

    test('MATCH finds an exact value, 1-based; a missing one is #N/A', () {
      expect(ev('MATCH(7,A1:A3,0)', column), 3);
      expect(ev('MATCH("Y",B1:B3,0)', column), 2);
      expect(ev('MATCH(99,A1:A3,0)', column), const FormulaError('#N/A'));
      expect(ev('INDEX(B1:B3,MATCH(5,A1:A3,0))', column), 'y');
    });

    test('ISNUMBER of an error is FALSE, as in the three apps', () {
      expect(ev('ISNUMBER(MOD(1,0))'), false);
      expect(ev('IF(ISNUMBER(MOD(1,0)),1,2)'), 2);
    });

    test('ISNUMBER is true for numbers only', () {
      expect(ev('ISNUMBER(3)'), true);
      expect(ev('ISNUMBER("")'), false);
      expect(ev('ISNUMBER(A1)', column), true);
      expect(ev('ISNUMBER(B1)', column), false);
    });

    test('a sheet-qualified quoted range reaches the lookup cell by cell', () {
      final seen = <String>[];
      final v = evaluateFormula(r"INDEX('It''s'!$H$2:$H$4,2)", (ref) {
        seen.add(ref);
        return 'v$ref';
      });
      expect(v, "vIt's!H3");
      expect(seen, ["It's!H2", "It's!H3", "It's!H4"]);
    });

    test('a range over several columns is refused', () {
      expect(() => ev('INDEX(A1:B3,1)', column), throwsUnsupportedError);
    });

    test('>= and <= keep working (regression)', () {
      expect(ev('IF(3>=3,1,0)'), 1);
      expect(ev('IF(3<=2,1,0)'), 0);
    });
  });
}
