// ZOD-DAT-011 (DATA-5, DATA-6, DATA-7, DATA-8, NFR-R3): the standing guard
// behind docs/privacy/dependency-audit.md. The `checkers` group proves each
// checker on synthetic inputs; the `repository` group applies them to the
// real lock, ledger and plugin sources. Run from the workspace root with
// `dart test test/architecture`, never `flutter test`.
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import 'dependency_audit.dart';

const _ledgerPath = 'docs/privacy/dependency-audit.md';

/// Dart hits in hosted closure packages that were read and are harmless: the
/// code is web-only, Linux-only, build-time or tooling, or not a network call.
/// Key: `package/path|token`. See the ledger's Findings section.
const _dartAllow = <String, String>{
  'async/lib/src/async_cache.dart|\\bfetch\\(':
      'AsyncCache.fetch memoises a callback; not a network call',
  'cross_file/lib/src/types/html.dart|\\bXMLHttpRequest\\b':
      'web implementation, not built for Android or iOS',
  'dbus/lib/src/dbus_client.dart|\\bRawSocket\\b':
      'Linux D-Bus over a unix socket, not built for Android or iOS',
  'dbus/lib/src/dbus_server.dart|\\bRawSocket\\b':
      'Linux D-Bus over a unix socket, not built for Android or iOS',
  'drift/lib/src/web/channel_legacy_dummy.dart|dart:html':
      'web stub, not built for Android or iOS',
  'intl/lib/src/http_request_data_reader.dart|\\bfetch\\(':
      'loads locale data over http on the web; the app imports neither',
  'intl/lib/src/web.dart|\\bfetch\\(':
      'web locale data loader; the app does not import it',
  'package_config/lib/src/util_io.dart|\\bHttpClient\\b': 'build tooling reads a package config over http; no Zodiann code imports it',
  'sqlite3/lib/src/hook/compile/description.dart|\\bfetch\\(':
      'build hook (D5): downloads the SQLite library at build time',
  'sqlite3/lib/src/hook/compile/description.dart|\\bHttpClient\\b':
      'build hook (D5): downloads the SQLite library at build time',
  'sqlite3/lib/src/wasm/js_interop/fetch.dart|\\bfetch\\(':
      'web (wasm) implementation, not built for Android or iOS',
  'sqlite3/lib/src/wasm/sqlite3.dart|\\bfetch\\(':
      'web (wasm) implementation, not built for Android or iOS',
  'vm_service/lib/vm_service_io.dart|\\bWebSocket\\b':
      'debug client; only integration tests import it, never lib/',
  'web/lib/src/dom/html.dart|\\bfetch\\(': 'browser bindings, web only',
  'web/lib/src/dom/websockets.dart|\\bWebSocket\\b':
      'browser bindings, web only',
  'web/lib/src/dom/xhr.dart|\\bXMLHttpRequest\\b': 'browser bindings, web only',
  'web/lib/src/helpers/events/events.dart|\\bXMLHttpRequest\\b':
      'browser bindings, web only',
  'web/lib/src/helpers/events/events.dart|\\bWebSocket\\b':
      'browser bindings, web only',
  'web/lib/src/helpers/extensions.dart|\\bXMLHttpRequest\\b':
      'browser bindings, web only',
  'web/lib/src/helpers/http.dart|\\bXMLHttpRequest\\b':
      'browser bindings, web only',
};

/// Native hits in closure packages that were read and are harmless.
const _nativeAllow = <String, String>{
  'file_picker_darwin/darwin/file_picker_darwin/Sources/file_picker_darwin/PickerTemporaryFiles.swift|URL(':
      'URL(fileURLWithPath: NSTemporaryDirectory()) wrapped across two lines: '
      'a local temp path; the plugin has no URLSession, NSURLConnection or CFNetwork',
};

/// Packages with network-capable code that the app must never import
/// directly (the ledger explains each).
const _neverImported = [
  'package:package_config/',
  'package:vm_service/',
  'package:web/',
  'package:dbus/',
  'package:intl/src/http_request_data_reader',
  'package:sqlite3/src/hook/',
];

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
      expect(entries['async']!.url, 'https://pub.dev');
      expect(entries['flutter']!.source, 'sdk');
      expect(entries['flutter']!.url, '');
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

      test('flags a permission written across several lines', () {
        _write(
          root,
          'android/src/main/AndroidManifest.xml',
          '<manifest>\n  <uses-permission\n      android:name="android.permission.INTERNET"\n  />\n</manifest>',
        );
        final result = scanNative(root, label: 'p');
        expect(result.unexpected, hasLength(1));
        expect(result.unexpected.single, contains('AndroidManifest.xml:2'));
      });

      test('ignores a permission inside an XML comment', () {
        _write(
          root,
          'android/src/main/AndroidManifest.xml',
          '<manifest>\n<!-- <uses-permission android:name="android.permission.INTERNET"/> -->\n</manifest>',
        );
        expect(scanNative(root, label: 'p').unexpected, isEmpty);
      });

      test('flags the extra network APIs', () {
        const lines = {
          'a.kt': 'val t = URL(x).readText()',
          'b.java': 'in = url.openStream();',
          'c.java': 'HttpsURLConnection c;',
          'd.swift': 'let n = NWConnection(host: h, port: p, using: .tcp)',
          'e.swift': 'let c = URLSessionConfiguration.default',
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

      test('flags network use in lib/ and hook/ only', () {
        _write(root, 'lib/a.dart', 'final c = HttpClient();\n');
        _write(root, 'lib/b.dart', "import 'dart:html';\n");
        _write(root, 'lib/c.dart', "import 'package:http/http.dart';\n");
        _write(root, 'lib/d.dart', 'Socket.connect(h, 1);\n');
        _write(root, 'lib/e.dart', 'final w = WebSocket(u);\n');
        _write(root, 'lib/f.dart', 'final r = XMLHttpRequest();\n');
        _write(root, 'lib/g.dart', 'await window.fetch(u);\n');
        _write(root, 'lib/i.dart', 'final s = SecureSocket.connect(h, 1);\n');
        _write(root, 'lib/j.dart', 'final d = RawDatagramSocket.bind(a, 1);\n');
        _write(root, 'lib/k.dart', 'final h = HttpServer.bind(a, 1);\n');
        _write(root, 'lib/l.dart', "import 'package:dio/dio.dart';\n");
        _write(root, 'hook/build.dart', 'final c = HttpClient();\n');
        _write(root, 'lib/h.dart', '// HttpClient is mentioned\n');
        _write(root, 'test/t.dart', 'HttpClient();\n');
        _write(root, 'example/lib/e.dart', 'HttpClient();\n');
        final result = scanDart(root, label: 'p');
        expect(result.unexpected, hasLength(12));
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

  group('repository', () {
    late Map<String, LockEntry> lock;
    late Map<String, String> closure; // runtime closure, lock packages only
    late Map<String, String> roots;

    setUpAll(() {
      lock = parseLock(File('pubspec.lock').readAsStringSync());
      final result = Process.runSync(Platform.resolvedExecutable, [
        'pub',
        'deps',
        '--json',
      ]);
      expect(result.exitCode, 0, reason: '${result.stderr}');
      final deps = jsonDecode(result.stdout as String) as Map<String, Object?>;
      final nodes = {
        for (final n
            in (deps['packages']! as List<Object?>)
                .cast<Map<String, Object?>>())
          n['name']! as String: n,
      };
      final seen = <String>{};
      final queue = ['astro_mobile'];
      while (queue.isNotEmpty) {
        final name = queue.removeLast();
        if (!seen.add(name)) continue;
        queue.addAll(
          ((nodes[name]!['directDependencies'] ?? const <Object?>[])
                  as List<Object?>)
              .cast<String>(),
        );
      }
      closure = {
        for (final name in seen)
          if (lock.containsKey(name)) name: lock[name]!.version,
      };
      final config = jsonDecode(
        File('.dart_tool/package_config.json').readAsStringSync(),
      ) as Map<String, Object?>;
      roots = {
        for (final p
            in (config['packages']! as List<Object?>)
                .cast<Map<String, Object?>>())
          p['name']! as String: resolvePackageRoot(
            p['rootUri']! as String,
            '.dart_tool',
          ),
      };
    });

    test('DATA-8: no analytics or crash-reporting package in pubspec.lock', () {
      expect(lock.length, greaterThan(100), reason: 'the lock was not read');
      expect(analyticsHits(lock.keys), isEmpty);
    });

    test('DATA-8: every runtime package has a ledger row at its version', () {
      expect(closure.length, greaterThan(50), reason: 'closure not read');
      final ledger = parseLedger(File(_ledgerPath).readAsStringSync());
      expect(missingLedgerRows(closure, ledger), isEmpty);
    });

    /// The closure packages whose sources are scanned: everything but the
    /// Flutter SDK packages, whose app-facing network APIs are guarded in the
    /// app's own code by no_network_test.dart.
    Iterable<MapEntry<String, Directory>> scanned() sync* {
      for (final name in closure.keys) {
        if (lock[name]!.source == 'sdk') continue;
        final root = roots[name];
        expect(root, isNotNull, reason: '$name has no package root');
        final dir = Directory(root!);
        expect(dir.existsSync(), isTrue, reason: '$name is not in the cache');
        yield MapEntry(name, dir);
      }
    }

    test('DATA-7/8: plugin native code, manifests and Gradle files', () {
      final unexpected = <String>[];
      final used = <String>{};
      for (final e in scanned()) {
        final r = scanNative(e.value, label: e.key, allow: _nativeAllow);
        unexpected.addAll(r.unexpected);
        used.addAll(r.used);
      }
      expect(unexpected, isEmpty, reason: unexpected.join('\n'));
      expect(staleAllowlist(_nativeAllow, used), isEmpty);
    });

    test('DATA-8: dependency Dart sources', () {
      final unexpected = <String>[];
      final used = <String>{};
      for (final e in scanned()) {
        final r = scanDart(e.value, label: e.key, allow: _dartAllow);
        unexpected.addAll(r.unexpected);
        used.addAll(r.used);
      }
      expect(unexpected, isEmpty, reason: unexpected.join('\n'));
      expect(staleAllowlist(_dartAllow, used), isEmpty);
    });

    test('the ledger names every allowlisted file', () {
      final ledger = File(_ledgerPath).readAsStringSync();
      for (final key in [..._dartAllow.keys, ..._nativeAllow.keys]) {
        expect(ledger, contains(key.split('|').first), reason: key);
      }
    });

    test('no workspace source imports a network-capable unused package', () {
      final hits = <String>[];
      for (final parent in ['apps', 'packages']) {
        for (final dir in Directory(parent).listSync().whereType<Directory>()) {
          final lib = Directory('${dir.path}/lib');
          if (!lib.existsSync()) continue;
          for (final f in lib.listSync(recursive: true).whereType<File>()) {
            if (!f.path.endsWith('.dart')) continue;
            final text = f.readAsStringSync();
            for (final prefix in _neverImported) {
              if (text.contains(prefix)) hits.add('${f.path}: $prefix');
            }
          }
        }
      }
      expect(hits, isEmpty, reason: hits.join('\n'));
    });
  });
}
