// ZOD-FND-004: pins the shape of .github/workflows/ci.yml so a later edit
// cannot quietly weaken the pipeline: triggers, required job names, pinned
// actions, read-only permissions, the core job's scope and strictness, and
// the pinned Flutter SDK. Runs from the workspace root on every
// `melos run test`.
import 'dart:io';

import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import 'permanence.dart';
import 'pure_dart_test.dart' show corePackages;

const _workflowPath = '.github/workflows/ci.yml';

Map<String, Object?> _asMap(Object? node) => {
  for (final entry in (node! as YamlMap).entries)
    entry.key as String: entry.value,
};

List<Map<String, Object?>> _steps(Map<String, Object?> job) => [
  for (final step in job['steps']! as YamlList) _asMap(step),
];

/// Every `run:` script of the job, joined: the commands the job executes.
String _commands(Map<String, Object?> job) =>
    _steps(job).map((step) => (step['run'] as String?) ?? '').join('\n');

/// The dependency step: the committed pubspec.lock is the pin (ZOD-NFR-016).
const _pubGet = 'flutter pub get --enforce-lockfile';

void main() {
  late Map<String, Object?> workflow;
  late Map<String, Object?> jobs;

  setUpAll(() {
    final file = File(_workflowPath);
    expect(file.existsSync(), isTrue, reason: '$_workflowPath must exist');
    workflow = _asMap(loadYaml(file.readAsStringSync()));
    jobs = _asMap(workflow['jobs']);
  });

  // ZOD-TST-017: the Gate 1 guard pins the pipeline; this pins the guard.
  test('the Gate 1 guard stays in the suite', () {
    final guard = File('test/architecture/gate_1_guard_test.dart');

    expect(
      permanenceProblems(
        guard.existsSync() ? guard.readAsStringSync() : null,
        mustContain: "'every Gate 1 test is present and runs'",
      ),
      isEmpty,
    );
  });

  group('triggers (O4)', () {
    test('push and pull_request both target main only', () {
      final on = _asMap(workflow['on']);

      expect(on.keys, unorderedEquals(['push', 'pull_request']));
      for (final event in ['push', 'pull_request']) {
        final config = _asMap(on[event]);
        expect(config.keys, ['branches'], reason: '$event keys');
        expect(config['branches'], ['main'], reason: '$event branches');
      }
    });
  });

  group('workflow', () {
    test('every step shares one shell: bash (Git Bash on Windows)', () {
      final defaults = _asMap(_asMap(workflow['defaults'])['run']);
      expect(defaults['shell'], 'bash');
    });
    test('permissions are read-only', () {
      expect(_asMap(workflow['permissions']), {'contents': 'read'});
    });

    test('concurrency groups by ref and never cancels main', () {
      final concurrency = _asMap(workflow['concurrency']);

      expect(concurrency['group'], r'ci-${{ github.ref }}');
      expect(
        concurrency['cancel-in-progress'],
        r"${{ github.ref != 'refs/heads/main' }}",
      );
    });

    test('every action is pinned to a full commit SHA', () {
      final sha = RegExp(r'^[\w.-]+/[\w.-]+@[0-9a-f]{40}$');
      final uses = [
        for (final job in jobs.values)
          for (final step in _steps(_asMap(job)))
            if (step['uses'] case final String action) action,
      ];

      expect(uses, isNotEmpty);
      for (final action in uses) {
        expect(action, matches(sha), reason: action);
      }
    });
  });

  group('jobs', () {
    test('Core, Lint and Full suite exist with their required names', () {
      expect(jobs.keys, unorderedEquals(['core', 'lint', 'full']));
      expect(_asMap(jobs['core'])['name'], 'Core');
      expect(_asMap(jobs['lint'])['name'], 'Lint');
      expect(_asMap(jobs['full'])['name'], 'Full suite');
    });

    test('core and lint run on ubuntu-latest, the full suite on windows-latest, all with a timeout (O1)', () {
      for (final entry in jobs.entries) {
        final job = _asMap(entry.value);
        expect(
          job['runs-on'],
          entry.key == 'full' ? 'windows-latest' : 'ubuntu-latest',
          reason: entry.key,
        );
        expect(job['timeout-minutes'], isA<int>(), reason: entry.key);
      }
    });

    test('no job waits for another, so each check reports on its own', () {
      for (final entry in jobs.entries) {
        expect(_asMap(entry.value).containsKey('needs'), isFalse);
      }
    });

    test('every job pins Flutter from .fvmrc and points Melos at it', () {
      for (final entry in jobs.entries) {
        final job = _asMap(entry.value);
        final commands = _commands(job);
        final fvmrc = File('.fvmrc').readAsStringSync();
        final version = RegExp(r'"flutter":\s*"([^"]+)"').firstMatch(fvmrc)![1];

        expect(commands, contains('.fvmrc'), reason: entry.key);
        expect(commands, contains('MELOS_SDK_PATH'), reason: entry.key);
        expect(
          File(_workflowPath).readAsStringSync(),
          isNot(contains(version!)),
          reason: 'the version lives only in .fvmrc',
        );
      }
    });

    test('dependencies come from flutter pub get, then the l10n restore', () {
      for (final entry in jobs.entries) {
        final commands = _commands(_asMap(entry.value));

        expect(commands, isNot(contains('dart pub get')), reason: entry.key);
        expect(commands, contains(_pubGet), reason: entry.key);
        // ZOD-NFR-016: CI refuses a pubspec.lock that would change.
        expect(
          RegExp(
            r'^\s*flutter pub get\s*$',
            multiLine: true,
          ).hasMatch(commands),
          isFalse,
          reason: '${entry.key}: every pub get must enforce the lockfile',
        );
        expect(
          commands.indexOf(_pubGet),
          lessThan(
            commands.indexOf('git checkout -- packages/shared_ui/lib/l10n'),
          ),
          reason: '${entry.key}: restore after pub get',
        );
        expect(commands, contains('git status --porcelain'));
      }
    });
  });

  group('core job (ARCH-2, L-8, O3)', () {
    late String commands;

    setUpAll(() => commands = _commands(_asMap(jobs['core'])));

    test('analyzes every core package with warnings fatal', () {
      final analyze = commands
          .split('\n')
          .firstWhere((line) => line.contains('dart analyze'));

      expect(analyze, contains('--fatal-warnings'));
      for (final package in corePackages) {
        expect(analyze, contains('packages/$package'));
      }
    });

    test('tests every core package and the architecture guards', () {
      final test = commands
          .split('\n')
          .firstWhere((line) => line.contains('dart test'));

      expect(test, contains(corePackages.join(',')));
      expect(commands, contains('dart test test/architecture'));
    });

    test('runs no Flutter tests', () {
      expect(commands, isNot(contains('flutter test')));
      expect(commands, isNot(contains('test:flutter')));
    });

    test('warns when the three timed steps exceed the 300 s budget', () {
      expect(commands, matches(RegExp(r'\bt > 300\b')));
      expect(commands, contains('budget 300 s'));
      expect(commands, contains('::warning title=CI runtime budget::'));
    });
  });

  group('lint and full jobs', () {
    test('lint runs melos run lint', () {
      expect(_commands(_asMap(jobs['lint'])), contains('melos run lint'));
    });

    test('full runs melos run test', () {
      expect(_commands(_asMap(jobs['full'])), contains('melos run test'));
    });

    // ZOD-FND-016: the cache only stores the folder where the sqlite3 build
    // hook keeps its download. The hook still checks the file's SHA-256 on
    // every use, so nothing here may hand it a file it did not check.
    test('full restores the SQLite library before the tests', () {
      final steps = _steps(_asMap(jobs['full']));
      int indexWhere(bool Function(Map<String, Object?>) test) =>
          steps.indexWhere(test);
      bool runs(Map<String, Object?> step, String text) =>
          ((step['run'] as String?) ?? '').contains(text);

      final caches = [
        for (final step in steps)
          if ((step['uses'] as String?)?.startsWith('actions/cache@') ?? false)
            step,
      ];
      expect(caches, hasLength(1));
      final cache = caches.single;
      expect(cache.containsKey('if'), isFalse);
      expect(_asMap(cache['with']), {
        'path': '.dart_tool/hooks_runner/shared/sqlite3',
        'key': r"sqlite3-${{ runner.os }}-${{ hashFiles('pubspec.lock') }}",
        'restore-keys': r'sqlite3-${{ runner.os }}-',
      });
      final at = steps.indexOf(cache);
      expect(at, greaterThan(indexWhere((s) => runs(s, _pubGet))));
      expect(at, lessThan(indexWhere((s) => runs(s, 'melos run test'))));
    });

    test('nothing else in full touches the SQLite folder or the cache', () {
      const shown = 'Show the reused files';
      const banned = [
        'cp',
        'mv',
        'rm',
        'curl',
        'wget',
        '>',
        'tee',
        'unzip',
        'tar',
        'Invoke-',
        'cache',
      ];
      final steps = _steps(_asMap(jobs['full']));
      for (final step in steps) {
        final uses = (step['uses'] as String?) ?? '';
        expect(uses, isNot(startsWith('actions/cache/')), reason: uses);
        final text = [
          step['name'],
          step['run'],
          step['with'],
          step['env'],
        ].join('\n');
        if (uses.startsWith('actions/cache@') || step['name'] == shown) {
          continue;
        }
        expect(text, isNot(contains('hooks_runner')), reason: '$step');
      }
      final shows = steps.where((step) => step['name'] == shown).toList();
      expect(shows, hasLength(1));
      final run = shows.single['run'] as String;
      expect(shows.single['if'], 'always()');
      for (final word in banned) {
        expect(run, isNot(contains(word)), reason: word);
      }
      expect(
        steps.indexOf(shows.single),
        greaterThan(steps.indexWhere((s) => s['name'] == 'Full test suite')),
      );
    });
    test(
      'full applies the 240 s runtime budget (O3: 1.5 x 144 s, rounded up)',
      () {
        expect(
          _commands(_asMap(jobs['full'])),
          matches(RegExp(r'full-suite --budget-seconds 240 --')),
        );
      },
    );
  });

  group('a failing step cannot be neutralised (acceptance criterion 1)', () {
    Iterable<(String, Map<String, Object?>)> allSteps() => [
      for (final entry in jobs.entries)
        for (final step in _steps(_asMap(entry.value))) (entry.key, step),
    ];

    bool isTimed(Map<String, Object?> step) =>
        ((step['run'] as String?) ?? '').contains('tool/ci/timed.dart');

    test('no job or step is conditional except `always()` reporting', () {
      for (final entry in jobs.entries) {
        expect(
          _asMap(entry.value).containsKey('if'),
          isFalse,
          reason: '${entry.key}: a conditional job would not report',
        );
      }
      for (final (job, step) in allSteps()) {
        if (step.containsKey('if')) {
          expect(step['if'], 'always()', reason: '$job: ${step['name']}');
          expect(
            isTimed(step),
            isFalse,
            reason: '$job: timed steps run always',
          );
        }
      }
    });

    test('no step ignores its own failure', () {
      for (final (job, step) in allSteps()) {
        expect(
          step.containsKey('continue-on-error'),
          isFalse,
          reason: '$job: ${step['name']}',
        );
        if (isTimed(step)) {
          expect(step['run'], isNot(contains('|| true')), reason: job);
          expect(step['run'], isNot(contains('||')), reason: job);
        }
      }
    });

    test('every timed step wraps exactly one command and nothing follows', () {
      for (final (job, step) in allSteps().where((s) => isTimed(s.$2))) {
        final lines = (step['run']! as String)
            .trim()
            .split('\n')
            .where((line) => line.trim().isNotEmpty);

        expect(lines, hasLength(1), reason: '$job: ${step['name']}');
        expect(lines.single, isNot(contains(';')), reason: job);
        expect(lines.single, isNot(contains('&&')), reason: job);
      }
    });

    test('Flutter comes from .fvmrc through the flutter-action input', () {
      for (final entry in jobs.entries) {
        final action = _steps(_asMap(entry.value)).singleWhere(
          (step) =>
              (step['uses'] as String?)?.startsWith(
                'subosito/flutter-action@',
              ) ??
              false,
        );

        expect(
          _asMap(action['with'])['flutter-version'],
          r'${{ steps.fvm.outputs.version }}',
          reason: entry.key,
        );
      }
    });
  });
}
