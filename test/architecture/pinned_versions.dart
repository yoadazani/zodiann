/// Helpers for the ZOD-NFR-016 pinning check (NFR-R3: "all libraries are pinned
/// to a fixed version"): every package dependency in a workspace pubspec is an
/// exact version, equal to the one `pubspec.lock` holds, from pub.dev.
///
/// Out of scope by design (docs/privacy/dependency-audit.md): the
/// `environment:` constraints (the SDKs are pinned by `.fvmrc` and CI), and
/// transitive packages (the committed lock pins them).
library;

import 'package:yaml/yaml.dart';

import 'dependency_audit.dart';

/// A bare version: `1.2.3`, with an optional `-pre` and `+build`.
final exactVersion = RegExp(
  r'^\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$',
);

const _pubDev = 'https://pub.dev';

const _sections = ['dependencies', 'dev_dependencies'];

/// The directory of a pubspec path (`apps/x/pubspec.yaml` to `apps/x`;
/// the root pubspec to `.`).
String pubspecDir(String pubspecPath) {
  final i = pubspecPath.lastIndexOf('/');
  return i < 0 ? '.' : pubspecPath.substring(0, i);
}

/// [relative] resolved against [base], both `/`-separated, with `.` and `..`
/// applied. Enough for the workspace's `../../packages/x` form.
String resolveRelative(String base, String relative) {
  final parts = <String>[
    ...base.split('/').where((p) => p.isNotEmpty && p != '.'),
  ];
  for (final part in relative.split('/')) {
    if (part.isEmpty || part == '.') continue;
    if (part == '..') {
      if (parts.isNotEmpty) parts.removeLast();
    } else {
      parts.add(part);
    }
  }
  return parts.isEmpty ? '.' : parts.join('/');
}

/// The member directories a root pubspec lists under `workspace:`.
List<String> workspaceMembers(String rootPubspec) {
  final doc = loadYaml(rootPubspec);
  final list = doc is YamlMap ? doc['workspace'] : null;
  if (list is! YamlList) return const [];
  return [for (final item in list) '$item'];
}

/// What is wrong with one pubspec, as `file: name: reason` lines. Empty when
/// it is clean. [pubspecPath] is `/`-separated and relative to the repo root;
/// [members] are the workspace member directories; [lock] is `pubspec.lock`.
List<String> pinViolations({
  required String pubspecPath,
  required String pubspecText,
  required Map<String, LockEntry> lock,
  required Set<String> members,
}) {
  final out = <String>[];
  void bad(String name, String reason) =>
      out.add('$pubspecPath: $name: $reason');

  final doc = loadYaml(pubspecText);
  if (doc is! YamlMap) return ['$pubspecPath: not a YAML map'];

  final isRoot = pubspecDir(pubspecPath) == '.';
  if (!isRoot && doc['resolution'] != 'workspace') {
    bad(
      'resolution',
      'a workspace member must declare "resolution: workspace"',
    );
  }

  final overrides = doc['dependency_overrides'];
  if (overrides is YamlMap && overrides.isNotEmpty) {
    bad('dependency_overrides', 'overrides defeat the pins: ${overrides.keys}');
  }

  for (final section in _sections) {
    final deps = doc[section];
    if (deps is! YamlMap) continue;
    for (final entry in deps.entries) {
      final name = '${entry.key}';
      final value = entry.value;
      if (value == null) {
        bad(name, 'no version constraint');
      } else if (value is String) {
        _checkVersion(name, value, lock, bad);
      } else if (value is YamlMap) {
        if (value.containsKey('sdk')) continue;
        if (value.containsKey('git')) {
          bad(name, 'a git dependency is not pinned to a pub.dev version');
        } else if (value.containsKey('path')) {
          final target = resolveRelative(
            pubspecDir(pubspecPath),
            '${value['path']}',
          );
          if (!members.contains(target)) {
            bad(name, 'path "${value['path']}" is not a workspace member');
          }
        } else {
          final hosted = value['hosted'];
          final url = hosted is YamlMap ? '${hosted['url']}' : '$hosted';
          if (hosted != null && url != _pubDev) {
            bad(name, 'hosted at "$url", not $_pubDev');
          }
          final version = value['version'];
          if (version is String) {
            _checkVersion(name, version, lock, bad);
          } else {
            bad(name, 'no version constraint');
          }
        }
      } else {
        bad(name, 'unrecognised dependency form: $value');
      }
    }
  }
  return out;
}

void _checkVersion(
  String name,
  String constraint,
  Map<String, LockEntry> lock,
  void Function(String, String) bad,
) {
  final text = constraint.trim();
  if (!exactVersion.hasMatch(text)) {
    bad(name, '"$constraint" is not an exact version');
    return;
  }
  final locked = lock[name];
  if (locked == null) {
    bad(name, 'has no entry in pubspec.lock');
  } else if (locked.version != text) {
    bad(name, 'pinned to $text but pubspec.lock holds ${locked.version}');
  }
}

/// Lock entries that do not come from pub.dev or the SDK, as lines.
List<String> lockViolations(Map<String, LockEntry> lock) {
  final out = <String>[];
  for (final e in lock.entries) {
    final source = e.value.source;
    if (source == 'sdk') continue;
    if (source != 'hosted') {
      out.add('pubspec.lock: ${e.key}: source "$source" is not hosted or sdk');
    } else if (e.value.url != _pubDev) {
      out.add(
        'pubspec.lock: ${e.key}: hosted at "${e.value.url}", not $_pubDev',
      );
    }
  }
  return out;
}
