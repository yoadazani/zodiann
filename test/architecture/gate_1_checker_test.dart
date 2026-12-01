// ZOD-TST-017: the rules of the Gate 1 guard (gate_1.dart), on fixtures held in
// memory. gate_1_guard_test.dart applies them to the repository.
import 'package:test/test.dart';

import 'gate_1.dart';

const _path = 'packages/astro_core/test/a_test.dart';
const _marker = "'T-X'";

const GateTest _entry = (
  ids: ['T-X'],
  run: GateRun.core,
  path: _path,
  marker: _marker,
);

const _source = "test('T-X', () {});";

GateTest _at(GateRun run, String path) =>
    (ids: ['T-X'], run: run, path: path, marker: _marker);

const _pubspec = '''
workspace:
  - packages/astro_core
  - packages/gann_core
melos:
  scripts:
    test:prepare:
      description: p
      run: dart test --version
    test:dart:
      description: d
      run: dart run melos exec --dir-exists=test --no-flutter --ignore=ephemeris_astronomy "dart test" && dart run melos exec --scope=ephemeris_astronomy "dart test"
    test:flutter:
      description: f
      run: dart run melos exec --dir-exists=test --flutter "flutter test"
    test:
      description: t
      steps:
        - test:prepare
        - test:dart
        - test:flutter
''';

const _coreLine =
    'dart run tool/ci/timed.dart core-tests -- '
    'dart run melos exec --scope="astro_core,gann_core" "dart test"';

const _architectureLine =
    'dart run tool/ci/timed.dart architecture -- dart test test/architecture';

const _fullLine =
    'dart run tool/ci/timed.dart full-suite --budget-seconds 240 -- '
    'dart run melos run test';

const _workflow =
    '''
jobs:
  core:
    steps:
      - uses: an/action@v1
      - run: $_coreLine
      - run: $_architectureLine
  full:
    steps:
      - run: $_fullLine
''';

void main() {
  test('the checker sees a missing, skipped, misplaced or unmarked test', () {
    expect(entryProblems(_entry, _source), isEmpty);
    for (final source in [
      null,
      "test('T-X', () {}, skip: true);",
      "// test('T-X', () {});",
      "test('other', () {});",
    ]) {
      expect(entryProblems(_entry, source), isNotEmpty, reason: '$source');
    }

    for (final misplaced in [
      _at(GateRun.core, 'packages/ephemeris_swiss/test/a_test.dart'),
      _at(GateRun.fullSuite, 'apps/astro_mobile/integration_test/a_test.dart'),
      _at(GateRun.fullSuite, 'tool/a_test.dart'),
      _at(GateRun.phone, 'apps/astro_mobile/test/a_test.dart'),
      _at(GateRun.core, 'packages/astro_core/test/a.dart'),
    ]) {
      expect(
        entryProblems(misplaced, _source),
        hasLength(1),
        reason: misplaced.path,
      );
    }

    for (final placed in [
      _at(GateRun.core, 'packages/gann_core/test/a_test.dart'),
      _at(GateRun.core, 'test/architecture/a_test.dart'),
      _at(GateRun.fullSuite, 'test/tool/a_test.dart'),
      _at(GateRun.fullSuite, 'apps/astro_mobile/test/a_test.dart'),
      _at(GateRun.fullSuite, 'packages/ephemeris_swiss/test/x/a_test.dart'),
      _at(GateRun.phone, 'apps/astro_mobile/integration_test/a_test.dart'),
    ]) {
      expect(entryProblems(placed, _source), isEmpty, reason: placed.path);
    }
  });

  test('the checker sees an uncovered ID, an unlisted accuracy test and an '
      'undocumented path', () {
    List<String> problems({
      List<GateTest> tests = const [_entry],
      Set<String> ids = const {'T-X'},
      List<String> accuracyTests = const [_path],
      String document = 'see `$_path`',
    }) => manifestProblems(
      tests,
      ids: ids,
      accuracyTests: accuracyTests,
      document: document,
    );

    expect(problems(), isEmpty);
    expect(problems(ids: {'T-X', 'T-Y'}), [startsWith('T-Y: ')]);
    // A phone test does not cover an ID: it cannot block a pull request.
    const phone = 'apps/astro_mobile/integration_test/a_test.dart';
    expect(
      problems(
        tests: [_at(GateRun.phone, phone)],
        document: phone,
        accuracyTests: [],
      ),
      [startsWith('T-X: ')],
    );
    expect(problems(accuracyTests: [_path, 'test/accuracy/b_test.dart']), [
      startsWith('test/accuracy/b_test.dart: '),
    ]);
    expect(problems(document: 'nothing'), [startsWith('$_path: ')]);
  });

  test('the checker sees a narrowed pipeline', () {
    List<String> problems({
      String pubspec = _pubspec,
      String workflow = _workflow,
      List<String> testConfigs = const [],
      List<String> members = const [
        'packages/astro_core',
        'packages/gann_core',
      ],
    }) => pipelineProblems(
      pubspec: pubspec,
      workflow: workflow,
      testConfigs: testConfigs,
      members: members,
    );

    expect(problems(), isEmpty);
    for (final (from, to) in [
      ('        - test:flutter\n', ''),
      ('        - test:prepare\n', ''),
      (
        '        - test:prepare\n        - test:dart\n',
        '        - test:dart\n        - test:prepare\n',
      ),
      ('run: dart test --version', 'run: dart test --help'),
      ('--ignore=ephemeris_astronomy ', ''),
      (' && dart run melos exec --scope=ephemeris_astronomy "dart test"', ''),
      ('"dart test"', '"dart test -x slow"'),
      ('"flutter test"', '"flutter test --name x"'),
      (
        '      description: d\n',
        '      description: d\n      packageFilters: {scope: astro_core}\n',
      ),
      ('  scripts:\n', '  ignore: [packages/gann_core]\n  scripts:\n'),
    ]) {
      final narrowed = _pubspec.replaceFirst(from, to);
      expect(narrowed, isNot(_pubspec), reason: from);
      expect(problems(pubspec: narrowed), hasLength(1), reason: to);
    }
    for (final (from, to) in [
      (_coreLine, '$_coreLine -x slow'),
      (_architectureLine, '$_architectureLine --name x'),
      (_fullLine, 'echo no tests'),
    ]) {
      final narrowed = _workflow.replaceFirst(from, to);
      expect(narrowed, isNot(_workflow), reason: from);
      expect(problems(workflow: narrowed), hasLength(1), reason: to);
    }
    // A setting can narrow the run without any command changing.
    for (final narrowed in [
      'env:\n  MELOS_PACKAGES: astro_core\n$_workflow',
      _workflow.replaceFirst(
        '  full:\n',
        '  full:\n    env:\n      MELOS_PACKAGES: astro_core\n',
      ),
      _workflow.replaceFirst(
        '      - run: $_fullLine',
        '      - env:\n          MELOS_PACKAGES: astro_core\n'
            '        run: $_fullLine',
      ),
      _workflow.replaceFirst(
        '      - run: $_fullLine',
        '      - run: echo "MELOS_PACKAGES=astro_core" >> "\$GITHUB_ENV"\n'
            '      - run: $_fullLine',
      ),
      'env:\n  DART_TEST_CONFIG: narrow.yaml\n$_workflow',
    ]) {
      expect(narrowed, isNot(_workflow));
      expect(problems(workflow: narrowed), hasLength(1), reason: narrowed);
    }
    expect(
      problems(workflow: 'env:\n  MELOS_SDK_PATH: /sdk\n$_workflow'),
      isEmpty,
    );
    expect(problems(testConfigs: ['dart_test.yaml']), [
      startsWith('dart_test.yaml: '),
    ]);
    // Melos runs only the members the workspace lists.
    expect(
      problems(pubspec: _pubspec.replaceFirst('  - packages/gann_core\n', '')),
      [startsWith('pubspec.yaml: the workspace must list packages/gann_core')],
    );
    expect(
      problems(
        members: ['packages/astro_core', 'packages/gann_core', 'packages/new'],
      ),
      [startsWith('pubspec.yaml: the workspace must list packages/new')],
    );
    expect(
      problems(
        pubspec: _pubspec.replaceFirst(
          'workspace:\n  - packages/astro_core\n  - packages/gann_core\n',
          '',
        ),
      ),
      hasLength(2),
    );
  });

  test('gateSection reads only the Gate 1 section', () {
    expect(
      gateSection('## 8. A\r\nx\r\n## 9. Gate 1\r\ny\r\n### z\r\n## 10. B\r\n'),
      '## 9. Gate 1\ny\n### z',
    );
    expect(gateSection('## 9. Gate 1\ny'), '## 9. Gate 1\ny');
    expect(gateSection('## 8. A\nGate 1'), '');
  });
}
