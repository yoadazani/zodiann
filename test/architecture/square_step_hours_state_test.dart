// ZOD-SET-004: the Square screen's step in hours is state (`SquareState.stepHours`,
// seeded from the saved default), never a constant. No `squareStepHours`
// identifier may come back, and no call may hard-code `stepHours: 4`. Runs from
// the workspace root.
import 'dart:io';

import 'package:test/test.dart';

void main() {
  const lib = 'packages/feature_square/lib';
  final files = Directory(lib)
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  test('the walk finds the square package sources', () {
    expect(files, isNotEmpty);
  });

  test('no squareStepHours constant', () {
    final offenders = [
      for (final f in files)
        if (f.readAsStringSync().contains('squareStepHours')) f.path,
    ];
    expect(offenders, isEmpty);
  });

  test('no call hard-codes the step', () {
    final literal = RegExp(r'stepHours:\s*\d');
    final offenders = [
      for (final f in files)
        // The factory defaults are the one place the number 4 is named.
        if (!f.path.endsWith('square_defaults.dart') &&
            literal.hasMatch(f.readAsStringSync()))
          f.path,
    ];
    expect(offenders, isEmpty);
  });

  test('the guard sees a hard-coded step', () {
    expect(RegExp(r'stepHours:\s*\d').hasMatch('f(stepHours: 4)'), isTrue);
    expect(
      RegExp(r'stepHours:\s*\d').hasMatch('f(stepHours: s.stepHours)'),
      isFalse,
    );
  });
}
