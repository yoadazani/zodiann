// ZOD-UI-015: the golden manifest. Pure Dart (`dart:io`, `dart:convert` and
// `package:crypto` only), so `test/architecture` can read it in the `Core`
// job without Flutter.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// The paths added, changed and removed between two manifests.
typedef ManifestDiff = ({
  List<String> added,
  List<String> changed,
  List<String> removed,
});

/// Relative posix path (below [images]) to the lowercase sha256 of every
/// `.png` under [images], sorted by path. A missing directory is empty.
Map<String, String> hashImages(Directory images) {
  if (!images.existsSync()) return {};
  final root = images.absolute.uri.path;
  final hashes = <String, String>{};
  for (final entity in images.listSync(recursive: true)) {
    if (entity is! File || !entity.path.toLowerCase().endsWith('.png')) {
      continue;
    }
    final relative = Uri.file(entity.absolute.path).path.substring(root.length);
    hashes[Uri.decodeComponent(relative)] = sha256
        .convert(entity.readAsBytesSync())
        .toString();
  }
  return {for (final k in hashes.keys.toList()..sort()) k: hashes[k]!};
}

/// One `<sha256>  <path>` line per entry, sorted, `\n` endings, trailing
/// newline.
String renderManifest(Map<String, String> hashes) {
  final paths = hashes.keys.toList()..sort();
  return [for (final p in paths) '${hashes[p]}  $p\n'].join();
}

final _line = RegExp(r'^([0-9a-f]{64}) {2}(\S.*)$');

/// The inverse of [renderManifest]. Throws [FormatException] on a malformed
/// or unsorted line.
Map<String, String> parseManifest(String text) {
  final hashes = <String, String>{};
  String? previous;
  for (final line in const LineSplitter().convert(text)) {
    final match = _line.firstMatch(line);
    if (match == null) {
      throw FormatException('malformed manifest line', line);
    }
    final path = match.group(2)!;
    if (previous != null && previous.compareTo(path) >= 0) {
      throw FormatException('manifest is not sorted at', path);
    }
    previous = path;
    hashes[path] = match.group(1)!;
  }
  return hashes;
}

/// What differs between [before] and [after], each list sorted.
ManifestDiff diffManifests(
  Map<String, String> before,
  Map<String, String> after,
) {
  final added = <String>[];
  final changed = <String>[];
  for (final path in after.keys) {
    if (!before.containsKey(path)) {
      added.add(path);
    } else if (before[path] != after[path]) {
      changed.add(path);
    }
  }
  final removed = [
    for (final path in before.keys)
      if (!after.containsKey(path)) path,
  ];
  return (
    added: added..sort(),
    changed: changed..sort(),
    removed: removed..sort(),
  );
}

/// One `UPDATES.md` entry: the date, the reason and every path. [adopt]
/// marks a regeneration taken from a CI artifact.
String formatUpdateEntry({
  required DateTime date,
  required String reason,
  required ManifestDiff diff,
  bool adopt = false,
}) {
  final day = date.toIso8601String().substring(0, 10);
  final buffer = StringBuffer('## $day${adopt ? ' (adopt)' : ''}\n\n')
    ..writeln('Reason: $reason\n');
  void list(String title, List<String> paths) {
    if (paths.isEmpty) return;
    buffer.writeln('$title:');
    for (final path in paths) {
      buffer.writeln('- `$path`');
    }
    buffer.writeln();
  }

  list('Added', diff.added);
  list('Changed', diff.changed);
  list('Removed', diff.removed);
  return buffer.toString();
}
