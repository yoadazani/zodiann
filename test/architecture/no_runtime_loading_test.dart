// ZOD-NFR-016 (NFR-R3: "no external scripts at runtime beyond the declared
// dependencies"). Production Dart sources do not load code or resources
// dynamically, the pubspec assets and fonts are bundled files, and the Android
// and iOS config we own declares no dynamic version or fetch capability.
//
// Owned by ZOD-FND-007 in no_network_test.dart and only referenced here:
// NetworkImage, Image.network, NetworkAssetBundle, package:http and
// package:google_fonts imports, the iOS NSAppTransportSecurity key, and the
// http / dio / google_fonts closure check. Like those, this is a tripwire, not
// proof (docs/privacy/dependency-audit.md, "Not covered"): it cannot see
// reflection, string-built names, or the Flutter engine.
//
// Run from the repo root with `dart test`, never `flutter test`.
import 'dart:io';

import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import 'dart_source.dart';
import 'pinned_versions.dart';
import 'production_sources.dart';

/// Dynamic code loading and URL literals in production Dart.
final _dartRules = <String, RegExp>{
  'dart:mirrors': RegExp(r'dart:mirrors'),
  'Isolate.spawnUri': RegExp(r'\bIsolate\.spawnUri\b'),
  'deferred import': RegExp(r'\bdeferred\s+as\b'),
  'loadLibrary': RegExp(r'\bloadLibrary\s*\('),
  'DynamicLibrary': RegExp(r'\bDynamicLibrary\.(open|process|executable)\b'),
  'URL literal': RegExp(r'\b(https?|wss?)://'),
};

/// `file:line: rule` for each hit in [source] (comments removed, strings kept).
List<String> dartHits(String path, String source) {
  final lines = stripDartComments(source).split('\n');
  return [
    for (var i = 0; i < lines.length; i++)
      for (final rule in _dartRules.entries)
        if (rule.value.hasMatch(lines[i])) '$path:${i + 1}: ${rule.key}',
  ];
}

/// Bundled-file problems in a pubspec's `flutter: assets:` and `fonts:`.
/// [exists] says whether a repo-relative path is a file or directory.
List<String> assetViolations(
  String pubspecPath,
  String pubspecText,
  bool Function(String) exists,
) {
  final out = <String>[];
  final flutter = (loadYaml(pubspecText) as YamlMap)['flutter'];
  if (flutter is! YamlMap) return out;
  final entries = <String>[
    for (final a in (flutter['assets'] as YamlList?) ?? const [])
      a is YamlMap ? '${a['path']}' : '$a',
    for (final family in (flutter['fonts'] as YamlList?) ?? const [])
      for (final font
          in ((family as YamlMap)['fonts'] as YamlList?) ?? const [])
        '${(font as YamlMap)['asset']}',
  ];
  for (final entry in entries) {
    final absolute =
        entry.startsWith('/') ||
        entry.startsWith(r'\') ||
        RegExp(r'^[A-Za-z][A-Za-z0-9+.-]*:').hasMatch(entry);
    if (absolute) {
      out.add('$pubspecPath: "$entry" is not a relative bundled path');
    } else if (!exists(resolveRelative(pubspecDir(pubspecPath), entry))) {
      out.add('$pubspecPath: "$entry" does not exist in the repo');
    }
  }
  return out;
}

final _gradleDynamic = [
  RegExp(r'''[:"']\+["']'''),
  RegExp(r'''\d\.\+["']'''),
  RegExp(r'latest\.(release|integration)'),
];

/// Dynamic dependency versions in a Gradle script.
List<String> gradleHits(String path, String text) {
  final lines = text.split('\n');
  return [
    for (var i = 0; i < lines.length; i++)
      if (!lines[i].trimLeft().startsWith('//') &&
          _gradleDynamic.any((re) => re.hasMatch(lines[i])))
        '$path:${i + 1}: dynamic dependency version',
  ];
}

Iterable<File> _filesUnder(String dir, bool Function(String) take) =>
    Directory(dir)
        .listSync(recursive: true, followLinks: false)
        .whereType<File>()
        .where((f) {
          final p = normalizeScanPath(f.path);
          return !p.contains('/build/') && !p.contains('/.gradle/') && take(p);
        });

void main() {
  group('dartHits', () {
    String one(String source) => dartHits('x.dart', source).join('\n');

    test('flags the dynamic-loading constructs', () {
      for (final code in [
        "import 'dart:mirrors';",
        "await Isolate.spawnUri(Uri.file('a'), [], null);",
        "import 'package:a/a.dart' deferred as a;",
        'await lib.loadLibrary();',
        "DynamicLibrary.open('libx.so');",
        'DynamicLibrary.process();',
      ]) {
        expect(one(code), isNotEmpty, reason: code);
      }
    });

    test('a URL in a string literal fails', () {
      expect(
        one("final u = 'https://example.com/a';"),
        contains('URL literal'),
      );
    });

    test('a URL in any comment form passes', () {
      for (final code in [
        '// see https://example.com',
        '/// see https://example.com',
        'final a = 1; // https://example.com',
        '/* https://example.com\n   still https://example.com */\nfinal a = 1;',
      ]) {
        expect(one(code), isEmpty, reason: code);
      }
    });

    test('// inside a string is not a comment', () {
      expect(one("final u = 'x//y'; final v = 'ws://h';"), contains('URL'));
      expect(one("final u = 'a//b';"), isEmpty);
    });

    test('plain code passes', () {
      expect(one('final a = Isolate.run(() => 1);'), isEmpty);
    });
  });

  group('assetViolations', () {
    List<String> check(String yaml, bool Function(String) exists) =>
        assetViolations('packages/p/pubspec.yaml', yaml, exists);

    test('existing relative assets and fonts pass', () {
      expect(
        check(
          'flutter:\n  assets:\n    - assets/a.json\n'
          '  fonts:\n    - family: F\n      fonts:\n        - asset: assets/f.ttf\n',
          (p) =>
              p == 'packages/p/assets/a.json' || p == 'packages/p/assets/f.ttf',
        ),
        isEmpty,
      );
    });

    test('an absolute path, a URL and a missing file fail', () {
      final v = check(
        'flutter:\n  assets:\n    - /abs/a.json\n    - https://x.com/a.json\n'
        '    - assets/missing.json\n'
        '  fonts:\n    - family: F\n      fonts:\n        - asset: http://x.com/f.ttf\n',
        (_) => false,
      );
      expect(v, hasLength(4));
    });

    test('a pubspec with no flutter section passes', () {
      expect(check('name: x\n', (_) => false), isEmpty);
    });
  });

  group('gradleHits', () {
    test('flags + and latest versions, not fixed ones or comments', () {
      expect(gradleHits('b.gradle', 'implementation("a:b:1.+")'), hasLength(1));
      expect(gradleHits('b.gradle', 'implementation "a:b:+"'), hasLength(1));
      expect(
        gradleHits('b.gradle', "classpath 'a:b:latest.release'"),
        hasLength(1),
      );
      expect(gradleHits('b.gradle', 'implementation("a:b:1.2.3")'), isEmpty);
      expect(gradleHits('b.gradle', '// implementation("a:b:1.+")'), isEmpty);
      expect(gradleHits('b.gradle', 'id("x") version "9.3.1"'), isEmpty);
    });
  });

  group('the repository', () {
    test('production Dart loads nothing dynamically and holds no URL', () {
      final sources = productionSources(Directory('.'));
      expect(sources, isNotEmpty);
      final hits = [
        for (final e in sources.entries) ...dartHits(e.key, e.value),
      ];
      expect(hits, isEmpty, reason: hits.join('\n'));
    });

    test('every pubspec asset and font is a bundled relative file', () {
      final pubspecs = [
        'pubspec.yaml',
        for (final m in workspaceMembers(
          File('pubspec.yaml').readAsStringSync(),
        ))
          '$m/pubspec.yaml',
      ];
      final violations = [
        for (final p in pubspecs)
          ...assetViolations(
            p,
            File(p).readAsStringSync(),
            (path) => File(path).existsSync() || Directory(path).existsSync(),
          ),
      ];
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('the Android build files declare no dynamic version', () {
      final files = _filesUnder(
        'apps/astro_mobile/android',
        (p) => p.endsWith('.gradle') || p.endsWith('.kts'),
      ).toList();
      expect(files, isNotEmpty);
      final hits = [
        for (final f in files)
          ...gradleHits(normalizeScanPath(f.path), f.readAsStringSync()),
      ];
      expect(hits, isEmpty, reason: hits.join('\n'));
    });

    test('the Android manifests allow no cleartext traffic', () {
      final files = _filesUnder(
        'apps/astro_mobile/android',
        (p) => p.endsWith('AndroidManifest.xml'),
      ).toList();
      expect(files, isNotEmpty);
      for (final f in files) {
        final text = f.readAsStringSync();
        expect(text, isNot(contains('usesCleartextTraffic')), reason: f.path);
        expect(text, isNot(contains('networkSecurityConfig')), reason: f.path);
      }
    });

    test('the iOS Info.plist declares no background fetch mode', () {
      final plist = File('apps/astro_mobile/ios/Runner/Info.plist')
          .readAsStringSync();
      expect(plist, isNot(contains('UIBackgroundModes')));
    });
  });
}
