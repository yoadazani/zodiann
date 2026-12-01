// ZOD-TST-017: which tests Gate 1 is, and the rules the guard
// (gate_1_guard_test.dart) holds them to. docs/ci.md section 9 describes the
// same group for a reader; a test is added to both.
import 'package:yaml/yaml.dart';

import 'permanence.dart';

/// Where a test runs: the `Core` check, the `Full suite` check (both block a
/// merge), or a phone, on the release checklist.
enum GateRun { core, fullSuite, phone }

/// One file of the group: the specification's IDs it belongs to, where it runs,
/// and a literal piece of its source that must stay.
typedef GateTest = ({
  List<String> ids,
  GateRun run,
  String path,
  String marker,
});

/// The specification's accuracy tests of Gate 1.
const gateIds = {
  'T-EPH-1',
  'T-EPH-2',
  'T-EPH-3',
  'T-CRS-1',
  'T-CRS-2',
  'T-CRS-3',
  'T-ASP-1',
  'T-GAN-1',
  'T-GAN-2',
  'T-GAN-3',
  'T-GAN-4',
  'T-FMT-1',
  'ACC-1',
  'ACC-2',
  'ACC-3',
  'ACC-4',
  'ACC-5',
};

const _core = 'packages/astro_core/test';
const _gann = 'packages/gann_core/test/accuracy';
const _swiss = 'packages/ephemeris_swiss/test';
const _backup = 'packages/ephemeris_astronomy/test';
const _app = 'apps/astro_mobile/test';
const _device = 'apps/astro_mobile/integration_test';
const _architecture = 'test/architecture';

/// The same file holds three comparisons over the host Swiss library.
const _hostSwiss = '$_swiss/accuracy/swiss_host_accuracy_test.dart';

/// The group.
const gateTests = <GateTest>[
  // Core.
  (
    ids: ['T-EPH-2'],
    run: GateRun.core,
    path: '$_core/accuracy/t_eph_2_mean_node_test.dart',
    marker: "'T-EPH-2: mean node equals the spec formula'",
  ),
  (
    ids: ['T-EPH-3'],
    run: GateRun.core,
    path: '$_core/ephemeris/body_motion_test.dart',
    marker: "'a negative speed is retrograde for every physical body'",
  ),
  // ZOD-EPH-005's exactness suite: in the group because it is an accuracy test.
  (
    ids: [],
    run: GateRun.core,
    path: '$_core/accuracy/zodiac_position_exact_test.dart',
    marker: "'matches exact arithmetic around every whole minute'",
  ),
  (
    ids: ['T-CRS-1'],
    run: GateRun.core,
    path: '$_core/accuracy/t_crs_1_crossing_precision_test.dart',
    marker: "'T-CRS-1: ",
  ),
  (
    ids: ['T-CRS-2', 'ACC-4'],
    run: GateRun.core,
    path: '$_core/crossings/crossings_dense_scan_test.dart',
    marker: "'the rows match a one-minute scan across a retrograde loop'",
  ),
  (
    ids: ['T-CRS-2', 'ACC-4'],
    run: GateRun.core,
    path: '$_architecture/crossing_oracle_isolation_test.dart',
    marker: "'no production file imports the crossing oracle'",
  ),
  (
    ids: ['T-CRS-3'],
    run: GateRun.core,
    path: '$_core/accuracy/t_crs_3_zero_boundary_test.dart',
    marker: "group('T-CRS-3'",
  ),
  (
    ids: ['T-ASP-1'],
    run: GateRun.core,
    path: '$_core/accuracy/t_asp_1_aspect_boundary_test.dart',
    marker: "group('T-ASP-1'",
  ),
  (
    ids: ['T-GAN-1'],
    run: GateRun.core,
    path: '$_gann/t_gan_1_spiral_test.dart',
    marker: "'cell 1 is the center and cell 2 is directly left of it'",
  ),
  (
    ids: ['T-GAN-2'],
    run: GateRun.core,
    path: '$_gann/t_gan_2_ring_counts_test.dart',
    marker: "'9×9 square (rings 1–4): 16 blue, 16 yellow, 16 gray'",
  ),
  (
    ids: ['T-GAN-3'],
    run: GateRun.core,
    path: '$_gann/t_gan_3_axes_test.dart',
    marker:
        "'only the diagonals are yellow and only the axes are blue (61×61)'",
  ),
  (
    ids: ['T-GAN-4'],
    run: GateRun.core,
    path: '$_gann/t_gan_4_date_mapping_test.dart',
    marker: "group('anchor cell is the anchor date'",
  ),
  (
    ids: ['T-FMT-1'],
    run: GateRun.core,
    path: '$_gann/t_fmt_1_date_format_test.dart',
    marker: "group('literal spot checks'",
  ),
  (
    ids: ['ACC-1'],
    run: GateRun.core,
    path: '$_core/accuracy/horizons_reference_test.dart',
    marker: "'every body at every shared instant, once'",
  ),
  (
    ids: ['ACC-1'],
    run: GateRun.core,
    path: '$_core/accuracy/mean_node_vs_swiss_test.dart',
    marker:
        "'the formula is within 0.01 degrees of Swiss at every shared instant'",
  ),
  (
    ids: ['ACC-1'],
    run: GateRun.core,
    path: '$_core/accuracy/reference_dates_test.dart',
    marker: "group('reference_dates.json'",
  ),
  (
    ids: ['ACC-3'],
    run: GateRun.core,
    path: '$_core/accuracy/astrolog_reference_test.dart',
    marker: "'ACC-3: the matched run is within 1 arcsecond of Horizons'",
  ),
  (
    ids: ['ACC-5'],
    run: GateRun.core,
    path: '$_architecture/double_precession_guard_test.dart',
    marker: "'ACC-5: the double-precession regression test stays in the suite'",
  ),
  // Full suite.
  (
    ids: ['T-EPH-1', 'ACC-1'],
    run: GateRun.fullSuite,
    path: _hostSwiss,
    marker: "'T-EPH-1 / ACC-1: the adapter at each instant",
  ),
  (
    ids: ['T-EPH-3'],
    run: GateRun.fullSuite,
    path: _hostSwiss,
    marker: r'retrograde from $day over the host library',
  ),
  (
    ids: ['ACC-3'],
    run: GateRun.fullSuite,
    path: _hostSwiss,
    marker:
        "'ACC-3: the adapter within 1 arcsecond of Astrolog at the same TT'",
  ),
  (
    ids: ['ACC-1'],
    run: GateRun.fullSuite,
    path: '$_swiss/horizons_reference_time_test.dart',
    marker: "'from 1972 the TT is the one the app conversion gives'",
  ),
  (
    ids: ['ACC-2'],
    run: GateRun.fullSuite,
    path: '$_backup/accuracy/acc_2_backup_horizons_test.dart',
    marker: "'ACC-2: all ten bodies",
  ),
  (
    ids: ['ACC-2'],
    run: GateRun.fullSuite,
    path: '$_backup/mean_node_vs_swiss_test.dart',
    marker: "'the node of this adapter is within 0.01 degrees of Swiss",
  ),
  (
    ids: ['ACC-2'],
    run: GateRun.fullSuite,
    path: '$_app/backup_reference_test.dart',
    marker: "'610 rows: ten bodies at 61 instants'",
  ),
  (
    ids: ['T-EPH-1', 'ACC-5'],
    run: GateRun.fullSuite,
    path: '$_app/accuracy/double_precession_test.dart',
    marker: "group('ACC-5: no double precession correction'",
  ),
  (
    ids: ['ACC-1'],
    run: GateRun.fullSuite,
    path: '$_app/horizons_reference_match_test.dart',
    marker: "'every const entry equals the dataset entry",
  ),
  (
    ids: ['ACC-3'],
    run: GateRun.fullSuite,
    path: '$_app/astrolog_reference_match_test.dart',
    marker: "'every const entry equals the fixture row",
  ),
  (
    ids: ['T-CRS-2', 'ACC-4'],
    run: GateRun.fullSuite,
    path: '$_app/crossings/crossing_comparison_test.dart',
    marker: "group('compareCrossings'",
  ),
  (
    ids: ['T-CRS-2', 'ACC-4'],
    run: GateRun.fullSuite,
    path: '$_app/crossings/crossing_runs_test.dart',
    marker: "'nothing selected means every body in both passes'",
  ),
  (
    ids: ['T-CRS-2', 'ACC-4'],
    run: GateRun.fullSuite,
    path: '$_app/crossings/crossing_scan_test.dart',
    marker: "'finds each degree of a retrograde loop across 0",
  ),
  (
    ids: ['T-EPH-3'],
    run: GateRun.fullSuite,
    path: '$_app/retrograde/retrograde_windows_test.dart',
    marker: "'the table holds the three published windows'",
  ),
  // Phone: the release checklist.
  (
    ids: ['T-EPH-1', 'ACC-1'],
    run: GateRun.phone,
    path: '$_device/swiss_ephemeris_accuracy_test.dart',
    marker: "'T-EPH-1 / ACC-1: ",
  ),
  (
    ids: ['ACC-1'],
    run: GateRun.phone,
    path: '$_device/swiss_mean_node_test.dart',
    marker: "'the mean node at every shared instant, at the dataset TT'",
  ),
  (
    ids: ['ACC-2'],
    run: GateRun.phone,
    path: '$_device/astronomy_accuracy_test.dart',
    marker: "'ACC-2 gate: all ten bodies",
  ),
  (
    ids: ['ACC-2'],
    run: GateRun.phone,
    path: '$_device/backup_suite_test.dart',
    marker: "group('astronomy_accuracy', accuracy.main)",
  ),
  (
    ids: ['ACC-3'],
    run: GateRun.phone,
    path: '$_device/astrolog_cross_check_test.dart',
    marker: "'ACC-3: the adapter on this device",
  ),
  (
    ids: ['T-EPH-3'],
    run: GateRun.phone,
    path: '$_device/retrograde_marking_test.dart',
    marker: r"retrograde from $day'",
  ),
  (
    ids: ['T-CRS-1'],
    run: GateRun.phone,
    path: '$_device/crossing_solver_test.dart',
    marker: "'T-CRS-1: every body over 2023'",
  ),
  (
    ids: ['T-CRS-2', 'ACC-4'],
    run: GateRun.phone,
    path: '$_device/crossing_completeness_test.dart',
    marker: r"test('${pass.name}: ${body.name}'",
  ),
];

const _coreFolders = [
  'packages/astro_core/test/',
  'packages/gann_core/test/',
  'test/architecture/',
];

/// The root package's tests and every member's.
final _fullSuiteFolder = RegExp(r'^(test|(apps|packages)/[^/]+/test)/');

/// What is wrong with [entry], whose file holds [source] (null if missing).
List<String> entryProblems(GateTest entry, String? source) {
  final path = entry.path;
  final looked = switch (entry.run) {
    GateRun.core => _coreFolders.any(path.startsWith),
    GateRun.fullSuite => _fullSuiteFolder.hasMatch(path),
    GateRun.phone => path.startsWith('apps/astro_mobile/integration_test/'),
  };
  return [
    for (final problem in permanenceProblems(source, mustContain: entry.marker))
      '$path: $problem',
    if (!path.endsWith('_test.dart')) '$path: not a _test.dart file',
    if (!looked) '$path: not where the ${entry.run.name} run looks',
  ];
}

/// What [tests] leave out: an ID with no test in CI, an accuracy test that is
/// not listed, a listed path that [document] does not name.
List<String> manifestProblems(
  List<GateTest> tests, {
  required Set<String> ids,
  required Iterable<String> accuracyTests,
  required String document,
}) {
  final inCi = {
    for (final test in tests)
      if (test.run != GateRun.phone) ...test.ids,
  };
  final listed = {for (final test in tests) test.path};
  return [
    for (final id in ids)
      if (!inCi.contains(id)) '$id: no test of it runs in CI',
    for (final path in accuracyTests)
      if (!listed.contains(path)) '$path: not in the manifest',
    for (final path in listed)
      if (!document.contains(path)) '$path: not in docs/ci.md section 9',
  ];
}

/// The Gate 1 section of [markdown], or nothing.
String gateSection(String markdown) {
  final lines = markdown.replaceAll('\r\n', '\n').split('\n');
  final start = lines.indexWhere((line) => line.startsWith('## 9. Gate 1'));
  if (start < 0) return '';
  final end = lines.indexWhere((line) => line.startsWith('## '), start + 1);
  return lines.sublist(start, end < 0 ? lines.length : end).join('\n');
}

/// The Melos scripts `melos run test` is made of.
const _testScripts = {
  'test:prepare': 'dart test --version',
  'test:dart':
      'dart run melos exec --dir-exists=test --no-flutter '
      '--ignore=ephemeris_astronomy "dart test" && '
      'dart run melos exec --scope=ephemeris_astronomy "dart test"',
  'test:flutter':
      'dart run melos exec --dir-exists=test --flutter "flutter test"',
};

/// The workflow steps that run the Gate 1 tests.
const _testRuns = [
  'dart run tool/ci/timed.dart core-tests -- '
      'dart run melos exec --scope="astro_core,gann_core" "dart test"',
  'dart run tool/ci/timed.dart architecture -- dart test test/architecture',
  'dart run tool/ci/timed.dart full-suite --budget-seconds 240 -- '
      'dart run melos run test',
];

/// A setting that makes Melos or package:test run less than it is asked to,
/// wherever the workflow names it; the SDK path is the one allowed.
final _narrowingSetting = RegExp(
  r'\b(MELOS_(?!SDK_PATH\b)\w+|DART_TEST_CONFIG)\b',
);

/// How the pipeline would run less than the whole group: [pubspec] is the root
/// one (the workspace and the Melos scripts), [workflow] the CI workflow,
/// [testConfigs] the `dart_test.yaml` files of the workspace, and [members] the
/// folders of the packages under `apps/` and `packages/`.
List<String> pipelineProblems({
  required String pubspec,
  required String workflow,
  required Iterable<String> testConfigs,
  required Iterable<String> members,
}) {
  final root = loadYaml(pubspec) as YamlMap;
  final workspace = {...?(root['workspace'] as YamlList?)};
  final melos = root['melos'] as YamlMap;
  final scripts = melos['scripts'] as YamlMap;
  Map<Object?, Object?> script(String name) =>
      (scripts[name] as YamlMap?) ?? const {};
  final steps = script('test')['steps'];
  final jobs = (loadYaml(workflow) as YamlMap)['jobs'] as YamlMap;
  final runs = {
    for (final job in jobs.values)
      for (final step in (job as YamlMap)['steps'] as YamlList)
        if ((step as YamlMap)['run'] case final String run) run.trim(),
  };
  bool onlyKeys(Map<Object?, Object?> map, Set<String> allowed) =>
      map.keys.every(allowed.contains);
  return [
    for (final member in members)
      if (!workspace.contains(member))
        'pubspec.yaml: the workspace must list $member, or Melos does not run '
            'its tests',
    if (melos.containsKey('ignore'))
      'pubspec.yaml: Melos must not ignore a package',
    if (steps is! YamlList ||
        steps.join(',') != _testScripts.keys.join(',') ||
        !onlyKeys(script('test'), {'description', 'steps'}))
      'pubspec.yaml: the test script must run exactly ${_testScripts.keys}',
    for (final MapEntry(key: name, value: command) in _testScripts.entries)
      if (script(name)['run'] != command ||
          !onlyKeys(script(name), {'description', 'run'}))
        'pubspec.yaml: $name must run exactly `$command`',
    for (final run in _testRuns)
      if (!runs.contains(run)) '.github/workflows/ci.yml: no step runs `$run`',
    for (final setting in {
      for (final match in _narrowingSetting.allMatches(workflow)) match[0]!,
    })
      '.github/workflows/ci.yml: $setting can leave tests out',
    for (final path in testConfigs)
      '$path: a test configuration can leave tests out',
  ];
}
