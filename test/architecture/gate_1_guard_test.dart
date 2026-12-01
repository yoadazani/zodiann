// ZOD-TST-017: Gate 1, "the core passes every accuracy test", held in place.
// A test listed in gate_1.dart cannot be removed, switched off, moved where its
// check does not look, or left out of the documentation, and the pipeline cannot
// be narrowed. docs/ci.md section 9. The rules are tested on fixtures in
// gate_1_checker_test.dart. Runs in `Core` and `Full suite`.
//
// ci_workflow_test.dart reads this file with the permanence rules, so it holds
// no text that matches the pattern for a switched-off test.
import 'dart:io';

import 'package:test/test.dart';

import 'gate_1.dart';

String? _read(String path) {
  final file = File(path);
  return file.existsSync() ? file.readAsStringSync() : null;
}

/// The workspace root and every member, as path prefixes with forward slashes.
List<String> _members() => [
  '',
  for (final folder in ['apps', 'packages'])
    for (final member in Directory(folder).listSync().whereType<Directory>())
      '${member.path.replaceAll(r'\', '/')}/',
];

void main() {
  test('every Gate 1 test is present and runs', () {
    expect([
      for (final entry in gateTests) ...entryProblems(entry, _read(entry.path)),
    ], isEmpty);
  });

  test('every ID is covered, every accuracy test listed, every path '
      'documented', () {
    final accuracyTests = [
      for (final member in _members())
        if (Directory('${member}test/accuracy').existsSync())
          for (final file in Directory(
            '${member}test/accuracy',
          ).listSync(recursive: true).whereType<File>())
            if (file.path.endsWith('_test.dart'))
              file.path.replaceAll(r'\', '/'),
    ];

    expect(accuracyTests, isNotEmpty);
    expect(
      manifestProblems(
        gateTests,
        ids: gateIds,
        accuracyTests: accuracyTests,
        document: gateSection(_read('docs/ci.md')!),
      ),
      isEmpty,
    );
  });

  test('the pipeline runs the whole suite', () {
    expect(
      pipelineProblems(
        pubspec: _read('pubspec.yaml')!,
        workflow: _read('.github/workflows/ci.yml')!,
        testConfigs: [
          for (final member in _members())
            if (File('${member}dart_test.yaml').existsSync())
              '${member}dart_test.yaml',
        ],
        members: [
          for (final member in _members())
            if (member.isNotEmpty && File('${member}pubspec.yaml').existsSync())
              member.substring(0, member.length - 1),
        ],
      ),
      isEmpty,
    );
  });
}
