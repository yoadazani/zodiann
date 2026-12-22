// ZOD-DAT-011 (DATA-5, DATA-6, DATA-7, DATA-8, NFR-R3): the standing guard
// behind docs/privacy/dependency-audit.md. The `checkers` group proves each
// checker on synthetic inputs; the `repository` group applies them to the
// real lock, ledger and plugin sources. Run from the workspace root with
// `dart test test/architecture`, never `flutter test`.
import 'dart:io';

import 'package:test/test.dart';

import 'dependency_audit.dart';

Directory _scratch() => Directory.systemTemp.createTempSync('dat011_');

void _write(Directory root, String path, String text) {
  final file = File('${root.path}/$path')..createSync(recursive: true);
  file.writeAsStringSync(text);
}

void main() {
  group('checkers', () {
    test('parseLock reads version and source, sdk entries included', () {
      const lock = '''
packages:
  async:
    dependency: transitive
    description:
      name: async
      sha256: "abc"
      url: "https://pub.dev"
    source: hosted
    version: "2.13.0"
  flutter:
    dependency: "direct main"
    description: flutter
    source: sdk
    version: "0.0.0"
sdks:
  dart: ">=3.14.0 <4.0.0"
''';
      final entries = parseLock(lock);
      expect(entries.keys, unorderedEquals(['async', 'flutter']));
      expect(entries['async']!.version, '2.13.0');
      expect(entries['async']!.source, 'hosted');
      expect(entries['flutter']!.source, 'sdk');
    });

    test('analyticsHits flags every listed analytics or crash family', () {
      const bad = [
        'firebase_core',
        'firebase_crashlytics',
        'sentry',
        'sentry_flutter',
        'crashlytics',
        'bugsnag_flutter',
        'appsflyer_sdk',
        'amplitude_flutter',
        'mixpanel_flutter',
        'posthog_flutter',
        'segment_analytics',
        'datadog_flutter_plugin',
        'instabug_flutter',
        'appcenter',
        'app_center_analytics',
        'matomo_tracker',
        'countly_flutter',
        'adjust_sdk',
        'google_mobile_ads',
        'google_analytics_flutter',
        'facebook_app_events',
        'flutter_branch_sdk',
        'onesignal_flutter',
        'wiredash',
      ];
      expect(analyticsHits(bad), unorderedEquals(bad));
    });

    test('analyticsHits leaves ordinary packages alone', () {
      expect(
        analyticsHits(['async', 'drift', 'share_plus', 'segments', 'adjust']),
        isEmpty,
      );
    });

    test('parseLedger reads name and version, skipping header rows', () {
      const md = '''
Some prose | with a pipe

| Package | Version | Source | Native code | Verdict | Basis |
|---|---|---|---|---|---|
| async | 2.13.0 | hosted | none | no network | pure Dart |
| share_plus | 13.3.1 | hosted | android, ios | no network | read 2026-12-22 |
''';
      expect(parseLedger(md), {'async': '2.13.0', 'share_plus': '13.3.1'});
    });

    test('parseLedger rejects a row with an empty verdict', () {
      const md = '''
| Package | Version | Source | Native code | Verdict | Basis |
|---|---|---|---|---|---|
| async | 2.13.0 | hosted | none |  | pure Dart |
''';
      expect(() => parseLedger(md), throwsFormatException);
    });

    test('missingLedgerRows reports absent and re-versioned packages', () {
      final problems = missingLedgerRows(
        {'async': '2.13.0', 'newpkg': '1.0.0', 'drift': '2.36.0'},
        {'async': '2.13.0', 'drift': '2.35.4'},
      );
      expect(problems, hasLength(2));
      expect(
        problems.firstWhere((p) => p.contains('newpkg')),
        contains('| newpkg | 1.0.0 |'),
      );
      expect(
        problems.firstWhere((p) => p.contains('drift')),
        allOf(contains('2.35.4'), contains('2.36.0')),
      );
      expect(
        missingLedgerRows({'async': '2.13.0'}, {'async': '2.13.0'}),
        isEmpty,
      );
    });

    test('resolvePackageRoot handles a relative and a file URI', () {
      final config = Directory.systemTemp.path;
      final relative = resolvePackageRoot('../packages/x', config);
      expect(relative.replaceAll(r'\', '/'), endsWith('/packages/x'));
      final file = Uri.directory(Directory.systemTemp.path)
          .resolve('cached/pkg-1.0.0')
          .toString();
      expect(
        resolvePackageRoot(file, config).replaceAll(r'\', '/'),
        endsWith('/cached/pkg-1.0.0'),
      );
      expect(file, startsWith('file:///'));
    });

    group('scanNative', () {
      late Directory root;
      setUp(() => root = _scratch());
      tearDown(() => root.deleteSync(recursive: true));

      test('flags a network API in plugin native source', () {
        _write(
          root,
          'android/src/Net.kt',
          'val c = java.net.URL("x").openConnection()\n',
        );
        final result = scanNative(root, label: 'p');
        expect(result.unexpected, isNotEmpty);
        expect(result.unexpected.first, contains('p/android/src/Net.kt:1'));
      });

      test('flags every listed native API', () {
        const lines = {
          'a.kt': 'HttpURLConnection c;',
          'b.java': 'import okhttp3.OkHttpClient;',
          'c.java': 'new java.net.Socket()',
          'd.swift': 'let s = URLSession.shared',
          'e.m': '[NSURLConnection sendSynchronousRequest:r]',
          'f.mm': '#import <CFNetwork/CFNetwork.h>',
        };
        for (final e in lines.entries) {
          _write(root, 'android/${e.key}', '${e.value}\n');
        }
        final files = scanNative(
          root,
          label: 'p',
        ).unexpected.map((h) => h.split(':').first).toSet();
        expect(files, hasLength(lines.length));
      });

      test('flags a network permission in a manifest', () {
        _write(
          root,
          'android/src/main/AndroidManifest.xml',
          '<manifest><uses-permission android:name="android.permission.INTERNET"/></manifest>',
        );
        expect(scanNative(root, label: 'p').unexpected, hasLength(1));
      });

      test('flags analytics and network artifacts in Gradle files', () {
        _write(
          root,
          'android/build.gradle',
          'dependencies {\n  implementation "com.google.firebase:firebase-analytics:1"\n'
              '  api "com.squareup.okhttp3:okhttp:4"\n}\n',
        );
        expect(scanNative(root, label: 'p').unexpected, hasLength(2));
      });

      test('ignores example, test, comment-only lines and lib/', () {
        _write(root, 'example/android/A.kt', 'HttpURLConnection c;\n');
        _write(root, 'android/src/test/T.kt', 'HttpURLConnection c;\n');
        _write(root, 'android/src/C.kt', '// HttpURLConnection is not used\n');
        _write(root, 'lib/x.dart', 'HttpClient();\n');
        expect(scanNative(root, label: 'p').unexpected, isEmpty);
      });

      test('an allowlisted hit is accepted and reported as used', () {
        _write(root, 'android/src/F.kt', 'import java.net.URLConnection\n');
        final key = scanNative(root, label: 'p').unexpected;
        expect(key, isEmpty); // URLConnection alone is not a flagged API
        _write(root, 'android/src/G.kt', 'c.openConnection()\n');
        final raw = scanNative(root, label: 'p');
        expect(raw.unexpected, hasLength(1));
        final allowed = scanNative(
          root,
          label: 'p',
          allow: {'p/android/src/G.kt|openConnection': 'reason'},
        );
        expect(allowed.unexpected, isEmpty);
        expect(allowed.used, {'p/android/src/G.kt|openConnection'});
      });
    });

    group('scanDart', () {
      late Directory root;
      setUp(() => root = _scratch());
      tearDown(() => root.deleteSync(recursive: true));

      test('flags network use in lib/ only', () {
        _write(root, 'lib/a.dart', 'final c = HttpClient();\n');
        _write(root, 'lib/b.dart', "import 'dart:html';\n");
        _write(root, 'lib/c.dart', "import 'package:http/http.dart';\n");
        _write(root, 'lib/d.dart', 'Socket.connect(h, 1);\n');
        _write(root, 'lib/e.dart', 'final w = WebSocket(u);\n');
        _write(root, 'lib/f.dart', 'final r = XMLHttpRequest();\n');
        _write(root, 'lib/g.dart', 'await window.fetch(u);\n');
        _write(root, 'lib/h.dart', '// HttpClient is mentioned\n');
        _write(root, 'test/t.dart', 'HttpClient();\n');
        _write(root, 'example/lib/e.dart', 'HttpClient();\n');
        final result = scanDart(root, label: 'p');
        expect(result.unexpected, hasLength(7));
        expect(result.unexpected.join('\n'), isNot(contains('h.dart')));
      });

      test('an allowlisted hit is accepted and reported as used', () {
        _write(root, 'lib/a.dart', 'final c = HttpClient();\n');
        final result = scanDart(
          root,
          label: 'p',
          allow: {r'p/lib/a.dart|\bHttpClient\b': 'reason'},
        );
        expect(result.unexpected, isEmpty);
        expect(result.used, hasLength(1));
      });
    });

    test('staleAllowlist names entries nothing matched', () {
      expect(staleAllowlist({'a|x': 'r', 'b|y': 'r'}, {'a|x'}), ['b|y']);
    });
  });
}
