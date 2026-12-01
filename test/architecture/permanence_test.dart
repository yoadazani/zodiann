// ZOD-TST-004, ZOD-TST-017: the permanence rules the guards share.
import 'package:test/test.dart';

import 'permanence.dart';

void main() {
  test('the guard sees a removed, unmarked, commented-out or skipped test', () {
    expect(permanenceProblems(null, mustContain: 'x'), ['missing']);
    expect(permanenceProblems('y', mustContain: 'x'), ['lacks "x"']);
    expect(permanenceProblems('// x', mustContain: 'x'), ['lacks "x"']);
    expect(permanenceProblems('/* x\n */', mustContain: 'x'), ['lacks "x"']);
    expect(permanenceProblems('// x', mustContain: '// x'), isEmpty);
    for (final source in [
      'x skip: true',
      "@Skip('r') x",
      "x onPlatform: {'windows': Skip()}",
      "@TestOn('vm') x",
      "x testOn: 'windows'",
      'x solo: true',
      "x markTestSkipped('r')",
    ]) {
      expect(permanenceProblems(source, mustContain: 'x'), [
        'disabled',
      ], reason: source);
    }
    expect(permanenceProblems('x', mustContain: 'x'), isEmpty);
  });
}
