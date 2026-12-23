// ZOD-NFR-016 (NFR-R3): every package dependency is an exact version equal to
// the one pubspec.lock holds, from pub.dev; nothing overrides the lock.
// Run from the repo root with `dart test`, never `flutter test`.
import 'dart:io';

import 'package:test/test.dart';

import 'dependency_audit.dart';
import 'pinned_versions.dart';

const _lock = '''
packages:
  alpha:
    dependency: "direct main"
    description:
      name: alpha
      sha256: "abc"
      url: "https://pub.dev"
    source: hosted
    version: "1.2.3"
  flutter:
    dependency: "direct main"
    description: flutter
    source: sdk
    version: "0.0.0"
''';

final _members = {'apps/app', 'packages/lib'};

List<String> _check(String body, {String path = 'apps/app/pubspec.yaml'}) =>
    pinViolations(
      pubspecPath: path,
      pubspecText: 'name: x\nresolution: workspace\n$body',
      lock: parseLock(_lock),
      members: _members,
    );

void main() {
  group('pinViolations', () {
    test('an exact version equal to the lock passes', () {
      expect(_check('dependencies:\n  alpha: 1.2.3\n'), isEmpty);
    });

    test('the SDK entry and a workspace path pass', () {
      expect(
        _check(
          'dependencies:\n'
          '  flutter:\n    sdk: flutter\n'
          '  lib:\n    path: ../../packages/lib\n',
        ),
        isEmpty,
      );
    });

    test('environment constraints are not dependencies', () {
      expect(
        _check('environment:\n  sdk: ^3.14.0\n  flutter: ">=3.50.0"\n'),
        isEmpty,
      );
    });

    for (final constraint in [
      '^1.2.3',
      '">=1.0.0 <2.0.0"',
      'any',
      '">=1.2.3"',
      '"1.2"',
    ]) {
      test('$constraint is not exact', () {
        final v = _check('dependencies:\n  alpha: $constraint\n');
        expect(v, hasLength(1));
        expect(v.single, contains('alpha'));
      });
    }

    test('an empty constraint fails', () {
      expect(_check('dependencies:\n  alpha:\n'), hasLength(1));
    });

    test('an exact version that differs from the lock fails', () {
      final v = _check('dev_dependencies:\n  alpha: 1.2.4\n');
      expect(v.single, contains('pubspec.lock holds 1.2.3'));
    });

    test('a dependency with no lock entry fails, it is not skipped', () {
      final v = _check('dependencies:\n  beta: 2.0.0\n');
      expect(v.single, contains('no entry in pubspec.lock'));
    });

    test('a git dependency fails', () {
      final v = _check(
        'dependencies:\n  alpha:\n    git: https://example.com/a.git\n',
      );
      expect(v.single, contains('git'));
    });

    test('a hosted map with another URL fails', () {
      final v = _check(
        'dependencies:\n  alpha:\n    hosted: https://example.com\n'
        '    version: 1.2.3\n',
      );
      expect(v.single, contains('not https://pub.dev'));
    });

    test('a hosted map at pub.dev with an exact version passes', () {
      expect(
        _check(
          'dependencies:\n  alpha:\n    hosted:\n      name: alpha\n'
          '      url: https://pub.dev\n    version: 1.2.3\n',
        ),
        isEmpty,
      );
    });

    test('a path that is not a workspace member fails', () {
      final v = _check('dependencies:\n  other:\n    path: ../other\n');
      expect(v.single, contains('not a workspace member'));
    });

    test('dependency_overrides fail', () {
      final v = _check('dependency_overrides:\n  alpha: 1.2.3\n');
      expect(v.single, contains('dependency_overrides'));
    });

    test('a member without resolution: workspace fails', () {
      final v = pinViolations(
        pubspecPath: 'apps/app/pubspec.yaml',
        pubspecText: 'name: x\n',
        lock: parseLock(_lock),
        members: _members,
      );
      expect(v.single, contains('resolution: workspace'));
    });

    test('the root pubspec needs no resolution key', () {
      final v = pinViolations(
        pubspecPath: 'pubspec.yaml',
        pubspecText: 'name: x\ndev_dependencies:\n  alpha: 1.2.3\n',
        lock: parseLock(_lock),
        members: _members,
      );
      expect(v, isEmpty);
    });
  });

  group('lockViolations', () {
    test('hosted at pub.dev and sdk entries pass', () {
      expect(lockViolations(parseLock(_lock)), isEmpty);
    });

    test('a hosted entry at another URL fails', () {
      final lock = _lock.replaceAll('https://pub.dev', 'https://example.com');
      expect(lockViolations(parseLock(lock)).single, contains('alpha'));
    });

    test('a git or path entry fails', () {
      final lock = _lock.replaceAll('source: hosted', 'source: git');
      expect(lockViolations(parseLock(lock)).single, contains('git'));
    });
  });

  group('resolveRelative', () {
    test('applies .. segments', () {
      expect(resolveRelative('apps/app', '../../packages/lib'), 'packages/lib');
      expect(resolveRelative('.', 'packages/lib'), 'packages/lib');
    });
  });

  group('the repository', () {
    final lock = parseLock(File('pubspec.lock').readAsStringSync());
    final members = workspaceMembers(File('pubspec.yaml').readAsStringSync());
    final pubspecs = [
      'pubspec.yaml',
      for (final m in members) '$m/pubspec.yaml',
    ];

    test('the root lists the ten workspace members', () {
      expect(members, hasLength(10));
      for (final m in members) {
        expect(File('$m/pubspec.yaml').existsSync(), isTrue, reason: m);
      }
    });

    test('no pubspec.yaml in the repo escapes the workspace check', () {
      const skipped = [
        '/build/',
        '/.dart_tool/',
        '/.git/',
        '/.fvm/',
        '/ios/Pods/',
      ];
      final found = [
        for (final f in Directory(
          '.',
        ).listSync(recursive: true, followLinks: false))
          if (f is File &&
              f.path.replaceAll(r'\', '/').endsWith('/pubspec.yaml'))
            f.path.replaceAll(r'\', '/').substring(2),
      ].where((p) => !skipped.any((s) => '/$p'.contains(s))).toList();
      expect(found, unorderedEquals(pubspecs));
    });

    test('every package dependency is exact and equals pubspec.lock', () {
      final violations = [
        for (final path in pubspecs)
          ...pinViolations(
            pubspecPath: path,
            pubspecText: File(path).readAsStringSync(),
            lock: lock,
            members: members.toSet(),
          ),
      ];
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('pubspec.lock holds only pub.dev and SDK packages', () {
      expect(lockViolations(lock), isEmpty);
    });
  });
}
