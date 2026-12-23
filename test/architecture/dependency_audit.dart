/// Helpers for the ZOD-DAT-011 dependency audit (DATA-5..DATA-8): parse
/// `pubspec.lock` and the reviewed ledger, flag analytics and crash-reporting
/// packages, and scan plugin native sources, manifests, Gradle files and Dart
/// sources for network use.
///
/// The scans are tripwires, not proof (see docs/privacy/dependency-audit.md):
/// every hit must be an explicit allowlist entry with a reason, and an
/// allowlist entry nothing matches is reported as stale.
library;

import 'dart:io';

/// One `pubspec.lock` entry.
class LockEntry {
  const LockEntry(this.version, this.source, {this.url = ''});
  final String version;
  final String source;

  /// The `description.url` of a hosted entry; empty for an sdk entry.
  final String url;
}

/// The packages of a `pubspec.lock` text: name to version and source.
Map<String, LockEntry> parseLock(String lock) {
  final entries = <String, LockEntry>{};
  String? name;
  String? version;
  String? source;
  String? url;
  void flush() {
    if (name != null) {
      entries[name!] = LockEntry(version ?? '', source ?? '', url: url ?? '');
    }
    name = version = source = url = null;
  }

  var inPackages = false;
  for (final line in lock.split('\n')) {
    final text = line.trimRight();
    if (!text.startsWith(' ') && text.isNotEmpty) {
      if (inPackages) flush();
      inPackages = text == 'packages:';
      continue;
    }
    if (!inPackages) continue;
    final header = RegExp(r'^  ([A-Za-z0-9_]+):$').firstMatch(text);
    if (header != null) {
      flush();
      name = header.group(1);
      continue;
    }
    final urlField = RegExp(r'^      url: "?([^"]*)"?$').firstMatch(text);
    if (urlField != null) {
      url = urlField.group(1);
      continue;
    }
    final field = RegExp(r'^    (version|source): "?([^"]*)"?$')
        .firstMatch(text);
    if (field != null) {
      if (field.group(1) == 'version') {
        version = field.group(2);
      } else {
        source = field.group(2);
      }
    }
  }
  if (inPackages) flush();
  return entries;
}

final _analytics = RegExp(
  r'^(firebase|sentry|crashlytics|bugsnag|appsflyer|amplitude|mixpanel|'
  r'posthog|segment(_|$)|datadog|instabug|appcenter|app_center|matomo|'
  r'countly|adjust_sdk|google_mobile_ads|google_analytics|facebook_|'
  r'flutter_branch_sdk|onesignal|wiredash)',
);

/// The names among [names] that are an analytics, crash-reporting, advertising
/// or attribution package.
List<String> analyticsHits(Iterable<String> names) => [
  for (final name in names)
    if (_analytics.hasMatch(name)) name,
];

final _versionLike = RegExp(r'^\d+\.\d+');

/// The reviewed ledger: package name to audited version. A package row has at
/// least six cells (package, version, source, native code, verdict, basis) and
/// a version in the second cell; a row with an empty verdict or basis throws a
/// [FormatException]. Other table rows and prose are ignored.
Map<String, String> parseLedger(String markdown) {
  final ledger = <String, String>{};
  for (final line in markdown.split('\n')) {
    final text = line.trim();
    if (!text.startsWith('|')) continue;
    final cells = text
        .substring(1, text.endsWith('|') ? text.length - 1 : text.length)
        .split('|')
        .map((c) => c.trim())
        .toList();
    if (cells.length < 2 || !_versionLike.hasMatch(cells[1])) continue;
    if (cells.length < 6 || cells[4].isEmpty || cells[5].isEmpty) {
      throw FormatException('Ledger row without a verdict and basis: $text');
    }
    ledger[cells[0].replaceAll('`', '')] = cells[1];
  }
  return ledger;
}

/// One message per [closure] package that has no ledger row at its locked
/// version, each carrying a row stub to paste into the ledger.
List<String> missingLedgerRows(
  Map<String, String> closure,
  Map<String, String> ledger,
) => [
  for (final e in closure.entries)
    if (ledger[e.key] != e.value)
      ledger[e.key] == null
          ? '${e.key} ${e.value} has no ledger row. Review it, then add: '
                '| ${e.key} | ${e.value} | hosted | ? | ? | ? |'
          : '${e.key} is locked at ${e.value} but the ledger audited '
                '${ledger[e.key]}. Re-review it, then change the row to: '
                '| ${e.key} | ${e.value} | hosted | ? | ? | ? |',
];

/// The package directory for a `package_config.json` `rootUri`, which is
/// either relative to [configDir] or a `file:///` URI (Windows drive letters
/// included). No trailing separator.
String resolvePackageRoot(String rootUri, String configDir) {
  final uri = Uri.parse(rootUri);
  final resolved = uri.hasScheme
      ? uri
      : Directory(configDir).absolute.uri.resolveUri(uri);
  var path = resolved.toFilePath();
  while (path.length > 1 && (path.endsWith('/') || path.endsWith(r'\'))) {
    path = path.substring(0, path.length - 1);
  }
  return path;
}

/// A scan result: hits no allowlist entry covers, and the allowlist keys that
/// matched something.
class ScanResult {
  const ScanResult(this.unexpected, this.used);
  final List<String> unexpected;
  final Set<String> used;
}

/// Allowlist keys no scan matched.
List<String> staleAllowlist(Map<String, String> allow, Set<String> used) => [
  for (final key in allow.keys)
    if (!used.contains(key)) key,
];

const _skipDirs = {
  'example',
  'test',
  'androidTest',
  'integration_test',
  'android_test_runner',
  'build',
  '.dart_tool',
  '.git',
};

const _nativeExtensions = {
  '.kt',
  '.java',
  '.swift',
  '.m',
  '.mm',
  '.h',
  '.c',
  '.cc',
  '.cpp',
};

final _nativeApis = {
  'HttpURLConnection': RegExp(r'\bHttpURLConnection\b'),
  'okhttp': RegExp(r'okhttp', caseSensitive: false),
  'java.net.Socket': RegExp(r'java\.net\.Socket'),
  'java.net.URL(': RegExp(r'java\.net\.URL\('),
  'URLSession': RegExp(r'\bURLSession\b'),
  'NSURLConnection': RegExp(r'\bNSURLConnection\b'),
  'CFNetwork': RegExp(r'\bCFNetwork\b'),
  'openConnection': RegExp(r'\bopenConnection\b'),
  'HttpsURLConnection': RegExp(r'\bHttpsURLConnection\b'),
  'openStream': RegExp(r'\bopenStream\b'),
  // A URL value (Kotlin, Java, Swift). File URLs are local paths, not a
  // connection, so `URL(fileURLWithPath:)` and `URL(filePath:)` do not count.
  'URL(': RegExp(r'(^|[^A-Za-z0-9_.])URL\((?!fileURLWithPath|filePath)'),
  'NWConnection': RegExp(r'\bNWConnection\b'),
  'URLSessionConfiguration': RegExp(r'\bURLSessionConfiguration\b'),
};

final _gradleArtifacts = {
  'firebase': RegExp(r'firebase', caseSensitive: false),
  'play-services': RegExp(r'play-services'),
  'okhttp': RegExp(r'okhttp', caseSensitive: false),
  'crashlytics': RegExp(r'crashlytics', caseSensitive: false),
};

final _networkPermission = RegExp(
  r'android\.permission\.(INTERNET|ACCESS_NETWORK_STATE|ACCESS_WIFI_STATE|'
  r'CHANGE_NETWORK_STATE)',
);

/// Patterns for Dart sources, named by their regex source.
final _dartApis = {
  for (final source in [
    r'\bHttpClient\b',
    r'\bSocket\.connect\b',
    r'\bRawSocket\b',
    r'\bRawSecureSocket\b',
    r'\bSecureSocket\b',
    r'\bRawDatagramSocket\b',
    r'\bHttpServer\b',
    r'package:dio/',
    r'\bServerSocket\b',
    r'\bWebSocket\b',
    r'\bXMLHttpRequest\b',
    r'dart:html',
    r'package:http/',
    r'\bfetch\(',
  ])
    source: RegExp(source),
};

String _rel(String path, String root) {
  final p = path.replaceAll(r'\', '/');
  final r = root.replaceAll(r'\', '/');
  final prefix = r.endsWith('/') ? r : '$r/';
  return p.startsWith(prefix) ? p.substring(prefix.length) : p;
}

bool _commentOnly(String line) {
  final t = line.trimLeft();
  return t.startsWith('//') ||
      t.startsWith('/*') ||
      t.startsWith('*') ||
      t.startsWith('<!--');
}

Iterable<File> _files(
  Directory root, {
  required bool Function(String) skip,
}) sync* {
  for (final entity in root.listSync()) {
    final name = entity.uri.pathSegments.where((s) => s.isNotEmpty).last;
    if (entity is Directory) {
      if (skip(name) || name.startsWith('example')) continue;
      yield* _files(entity, skip: skip);
    } else if (entity is File) {
      yield entity;
    }
  }
}

ScanResult _scan(
  Iterable<File> files,
  Directory root,
  String label,
  Map<String, String> allow,
  List<(bool Function(File), Map<String, RegExp>)> rules,
) {
  final unexpected = <String>[];
  final used = <String>{};
  for (final file in files) {
    final rel = _rel(file.path, root.path);
    for (final (applies, patterns) in rules) {
      if (!applies(file)) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (_commentOnly(lines[i])) continue;
        for (final api in patterns.entries) {
          if (!api.value.hasMatch(lines[i])) continue;
          final key = '$label/$rel|${api.key}';
          if (allow.containsKey(key)) {
            used.add(key);
          } else {
            unexpected.add('$label/$rel:${i + 1}: ${api.key}');
          }
        }
      }
    }
  }
  return ScanResult(unexpected, used);
}

/// Scans a package at [root] outside `lib/` (native sources, manifests, Gradle
/// files) for network APIs, network permissions and analytics or network Maven
/// artifacts. [label] prefixes every path (normally the package name); [allow]
/// maps `label/relative/path|token` to the reason the hit is harmless.
ScanResult scanNative(
  Directory root, {
  required String label,
  Map<String, String> allow = const {},
}) {
  final files = _files(
    root,
    skip: (name) => _skipDirs.contains(name) || name == 'lib',
  ).toList();
  bool ext(File f) => _nativeExtensions.any(f.path.endsWith);
  bool gradle(File f) =>
      f.path.endsWith('.gradle') || f.path.endsWith('.gradle.kts');
  final result = _scan(files, root, label, allow, [
    (ext, _nativeApis),
    (gradle, _gradleArtifacts),
  ]);
  final unexpected = [...result.unexpected];
  final used = {...result.used};
  for (final file in files.where(
    (f) => f.path.endsWith('AndroidManifest.xml'),
  )) {
    // Whole-file match: a tag and its attributes may span several lines.
    final text = file.readAsStringSync().replaceAllMapped(
      RegExp(r'<!--.*?-->', dotAll: true),
      (m) => m[0]!.replaceAll(RegExp(r'[^\n]'), ' '),
    );
    final rel = _rel(file.path, root.path);
    for (final name in _permissionNames) {
      for (final m in _permissionRegex(name).allMatches(text)) {
        final key = '$label/$rel|$name';
        if (allow.containsKey(key)) {
          used.add(key);
        } else {
          final line = '\n'.allMatches(text.substring(0, m.start)).length + 1;
          unexpected.add('$label/$rel:$line: $name');
        }
      }
    }
  }
  return ScanResult(unexpected, used);
}

const _permissionNames = [
  'android.permission.INTERNET',
  'android.permission.ACCESS_NETWORK_STATE',
  'android.permission.ACCESS_WIFI_STATE',
  'android.permission.CHANGE_NETWORK_STATE',
];

RegExp _permissionRegex(String name) {
  assert(_networkPermission.hasMatch(name));
  return RegExp('uses-permission[^>]*${RegExp.escape(name)}');
}

/// Scans `lib/` and `hook/` of the package at [root] for network use in Dart. See
/// [scanNative] for [label] and [allow]; a key's token is the regex source.
ScanResult scanDart(
  Directory root, {
  required String label,
  Map<String, String> allow = const {},
}) {
  // lib/ is the package's code; hook/ is its build hook (it runs at build
  // time, not in the app, but a download there is still worth reporting).
  final files = [
    for (final dir in ['lib', 'hook'])
      if (Directory('${root.path}/$dir').existsSync())
        ..._files(
          Directory('${root.path}/$dir'),
          skip: (_) => false,
        ).where((f) => f.path.endsWith('.dart')),
  ];
  return _scan(files, root, label, allow, [((File _) => true, _dartApis)]);
}
