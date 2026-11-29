// ZOD-TST-007 criterion 3: the dense-scan oracle of the crossing comparison
// lives only in test code. Production code never imports it, and it stays
// independent of the code it checks.
import 'dart:io';

import 'package:test/test.dart';

import 'production_sources.dart';

const _support = 'apps/astro_mobile/integration_test/support';

/// An `import`, `export` or `part` directive, to its semicolon, so that the
/// URIs of a conditional import belong to it.
final _directive = RegExp(
  r'^\s*(?:import|export|part)\b[^;]*;',
  multiLine: true,
);

final _oracle = RegExp(
  r'integration_test/|crossing_(?:scan|comparison|runs)\.dart',
);

/// The paths of [sources] with a directive that reaches the oracle.
List<String> oracleImports(Map<String, String> sources) => [
  for (final MapEntry(key: path, value: source) in sources.entries)
    if (_directive.allMatches(source).any((m) => _oracle.hasMatch(m[0]!))) path,
];

/// The directives of [file], whitespace collapsed, `dart:` imports left out.
List<String> _packageDirectives(String file) => [
  for (final match in _directive.allMatches(File(file).readAsStringSync()))
    match[0]!.replaceAll(RegExp(r'\s+'), ' ').trim(),
].where((directive) => !directive.startsWith("import 'dart:")).toList();

void main() {
  test('the guard sees such an import', () {
    expect(
      oracleImports({
        'relative':
            "import '../integration_test/support/crossing_scan.dart';\n",
        'package': "import 'package:astro_mobile/crossing_comparison.dart';\n",
        'export': "export 'crossing_runs.dart';\n",
        'conditional':
            "import 'stub.dart'\n"
            "    if (dart.library.io) '../integration_test/a.dart';\n",
        'comment': "// see crossing_scan.dart\n",
        'other': "import 'package:astro_core/astro_core.dart';\n",
      }),
      ['relative', 'package', 'export', 'conditional'],
    );
  });

  test('no production file imports the crossing oracle', () {
    final sources = productionSources(Directory('.'));

    expect(sources, isNotEmpty);
    expect(oracleImports(sources), isEmpty);
  });

  test('the scan imports only the port, the body and the success type', () {
    expect(_packageDirectives('$_support/crossing_scan.dart'), [
      "import 'package:astro_core/astro_core.dart' "
          'show Body, EphemerisPort, EphemerisSuccess;',
    ]);
  });

  test('the comparison imports only the query API', () {
    expect(_packageDirectives('$_support/crossing_comparison.dart'), [
      "import 'package:astro_core/astro_core.dart' "
          'show Body, Crossing, CrossingQuery, CrossingQuerySuccess, '
          'EphemerisPort, SingleBody, queryCrossings;',
      "import 'crossing_scan.dart';",
    ]);
  });
}
