// ZOD-UI-015, test only: the pure functions of the golden coverage guard. They
// read library source as text, so a new public widget is found without being
// built. Known limits (docs/ui-goldens.md): a widget that extends a custom
// base class instead of `StatelessWidget` or `StatefulWidget` is not found,
// and re-exports made through other files are not followed.
import 'dart:io';

String _stripComments(String source) => source
    .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
    .replaceAll(RegExp(r'//.*$', multiLine: true), '');

final _widgetHeader = RegExp(
  r'class\s+(\w+)(?:<[^>]*>)?\s+extends\s+(?:StatelessWidget|StatefulWidget)\b',
);
final _preferredSize = RegExp(
  r'class\s+(\w+)(?:<[^>]*>)?[^{;]*\bimplements\b[^{;]*\bPreferredSizeWidget\b',
);

/// The public (not `_`-prefixed) widget classes declared in [source].
Set<String> discoverPublicWidgets(String source) {
  final text = _stripComments(source);
  return {
    for (final match in [
      ..._widgetHeader.allMatches(text),
      ..._preferredSize.allMatches(text),
    ])
      if (!match.group(1)!.startsWith('_')) match.group(1)!,
  };
}

final _export = RegExp(
  "export\\s+(?:\"([^\"]+)\"|'([^']+)')\\s*"
  r'(?:(show|hide)\s+([^;]+?))?\s*;',
);

/// The widgets a library file exports. [declaredByFile] maps the path as
/// written in an export clause (for example `src/widgets/zodiann_banner.dart`)
/// to the widgets that file declares. Only files named by an export
/// contribute; `show` limits the names and `hide` removes them.
Set<String> exportedNames(
  String exportsSource,
  Map<String, Set<String>> declaredByFile,
) {
  final names = <String>{};
  for (final match in _export.allMatches(_stripComments(exportsSource))) {
    final declared = declaredByFile[match.group(1) ?? match.group(2)!];
    if (declared == null) continue;
    final listed = {
      for (final name in (match.group(4) ?? '').split(','))
        if (name.trim().isNotEmpty) name.trim(),
    };
    switch (match.group(3)) {
      case 'show':
        names.addAll(declared.intersection(listed));
      case 'hide':
        names.addAll(declared.difference(listed));
      default:
        names.addAll(declared);
    }
  }
  return names;
}

/// The public widgets of the package whose `lib/` is [lib]: every widget
/// declared in a file that `shared_ui.dart` exports (a path anywhere under
/// `lib/`, in either quote style), narrowed by `show` and `hide`. An exported
/// file that cannot be read is an error, never a silent skip.
Set<String> discoverRepositoryWidgets(Directory lib) {
  final exports = File('${lib.path}/shared_ui.dart').readAsStringSync();
  final declared = <String, Set<String>>{};
  for (final match in _export.allMatches(_stripComments(exports))) {
    final path = match.group(1) ?? match.group(2)!;
    if (path.startsWith('package:') || path.startsWith('dart:')) continue;
    final file = File('${lib.path}/$path');
    if (!file.existsSync()) {
      throw StateError(
        'shared_ui.dart exports $path, which cannot be read, so the golden '
        'coverage guard cannot tell which widgets it declares.',
      );
    }
    declared[path] = discoverPublicWidgets(file.readAsStringSync());
  }
  return exportedNames(exports, declared);
}

/// What is wrong with the coverage, one line per problem; empty when sound.
List<String> coverageProblems({
  required Set<String> discovered,
  required Set<String> covered,
  required Map<String, String> exclusions,
}) {
  final problems = <String>[];
  for (final name in discovered.difference({...covered, ...exclusions.keys})) {
    problems.add(
      '$name is a public widget with no golden: add a GoldenSpec that '
      'covers it (docs/ui-goldens.md, "Adding a component").',
    );
  }
  for (final MapEntry(key: name, value: reason) in exclusions.entries) {
    if (!discovered.contains(name)) {
      problems.add('Exclusion $name is not a public widget (stale entry).');
    }
    if (reason.trim().length < 20) {
      problems.add('Exclusion $name needs a reason of at least 20 characters.');
    }
    if (covered.contains(name)) {
      problems.add('$name is both covered and excluded.');
    }
  }
  for (final name in covered.difference(discovered)) {
    if (!exclusions.containsKey(name)) {
      problems.add('A spec covers $name, which is not a public widget.');
    }
  }
  return problems;
}
