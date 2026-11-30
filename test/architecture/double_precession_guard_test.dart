// ZOD-TST-004, ACC-5: "The regression test for the double precession
// correction (T-EPH-1) remains mandatory." This guard fails the build when the
// regression test or the device T-EPH-1 gate is removed, skipped or, for the
// regression test, loosened.
import 'dart:io';

import 'package:test/test.dart';

const _regression =
    'apps/astro_mobile/test/accuracy/double_precession_test.dart';

const _deviceGate =
    'apps/astro_mobile/integration_test/swiss_ephemeris_accuracy_test.dart';

/// What the regression test must keep: its marker, its cases for both sources,
/// its judgement and its tolerances.
const _pinned = [
  '// PERMANENT (ACC-5)',
  "group('ACC-5: no double precession correction'",
  'position chain adds nothing to the library longitude',
  'enum _Source { primary, backup }',
  'for (final source in _Source.values)',
  '_expectNoAddedCorrection(port, rows)',
  '_expectNoAddedCorrection(bad, rows)',
  'fails clearly',
  'const _replayTolerance = 1e-9;',
  'const _nodeTolerance = 0.01;',
  // Where the tolerances are used.
  'tolerance: _replayTolerance,',
  'tolerance: _nodeTolerance,',
  'if (error.abs() > row.tolerance)',
];

/// Any way of switching a test off, or of running only some of them.
final _disabled = RegExp(
  r'\bskip\s*:|@Skip\b|\bSkip\(|@TestOn\b|\bsolo\s*:|markTestSkipped',
);

final _lineComment = RegExp(r'^\s*//.*$', multiLine: true);

final _blockComment = RegExp(r'/\*.*?\*/', dotAll: true);

/// What is wrong with [source], which must contain [mustContain] outside its
/// comments, unless [mustContain] is itself a comment. A null [source] is a
/// missing file.
List<String> permanenceProblems(String? source, {required String mustContain}) {
  if (source == null) return ['missing'];
  final searched = mustContain.startsWith('//')
      ? source
      : source.replaceAll(_lineComment, '').replaceAll(_blockComment, '');
  return [
    if (!searched.contains(mustContain)) 'lacks "$mustContain"',
    if (_disabled.hasMatch(source)) 'disabled',
  ];
}

String? _read(String path) {
  final file = File(path);
  return file.existsSync() ? file.readAsStringSync() : null;
}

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
      'x solo: true',
      "x markTestSkipped('r')",
    ]) {
      expect(permanenceProblems(source, mustContain: 'x'), [
        'disabled',
      ], reason: source);
    }
    expect(permanenceProblems('x', mustContain: 'x'), isEmpty);
  });

  test('ACC-5: the double-precession regression test stays in the suite', () {
    final source = _read(_regression);

    expect(
      [
        for (final pinned in _pinned)
          ...permanenceProblems(source, mustContain: pinned),
      ],
      isEmpty,
      reason: _regression,
    );
  });

  test('ACC-5: the device gate T-EPH-1 stays in the suite', () {
    expect(
      permanenceProblems(_read(_deviceGate), mustContain: "'T-EPH-1 / ACC-1: "),
      isEmpty,
      reason: _deviceGate,
    );
  });
}
