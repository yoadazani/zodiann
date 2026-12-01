// ZOD-TST-004, ACC-5: "The regression test for the double precession
// correction (T-EPH-1) remains mandatory." This guard fails the build when the
// regression test or the device T-EPH-1 gate is removed, skipped or, for the
// regression test, loosened.
import 'dart:io';

import 'package:test/test.dart';

import 'permanence.dart';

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

String? _read(String path) {
  final file = File(path);
  return file.existsSync() ? file.readAsStringSync() : null;
}

void main() {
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
