// ZOD-ABT-007: the Open-source licenses list is kept honest by tests. Every
// declared runtime dependency has a tag (or is named below as build-only), no
// tag names a package the project does not use, and every licence on a tag is
// the one the third-party inventory records for that package, the one found
// in the bundled font or vendored source, or the one the ZOD-FND-010 decision
// records for Swiss Ephemeris (plan D4, D4a, D5).
import 'dart:io';

import 'package:astro_mobile/src/about/about_licenses.dart';
import 'package:flutter_test/flutter_test.dart';

/// Packages that the pubspecs declare but that are build-time hook packages,
/// not shipped in the app (the hook runs when the native code is built).
const _buildOnly = {'hooks', 'code_assets', 'native_toolchain_c'};

/// The repository root, found by walking up from the test's working
/// directory (`flutter test` runs in `apps/astro_mobile`).
Directory _root() {
  var d = Directory.current.absolute;
  for (var i = 0; i < 6; i++) {
    if (File('${d.path}/pubspec.lock').existsSync() &&
        Directory('${d.path}/docs/licensing').existsSync()) {
      return d;
    }
    d = d.parent;
  }
  throw StateError('repository root not found from ${Directory.current}');
}

/// The hosted entries of a pubspec's `dependencies:` block: an entry with an
/// inline version value. Entries with a nested `path:`, `sdk:` or `git:` have
/// no inline value and are skipped.
Set<String> hostedDependencies(String pubspec) {
  final out = <String>{};
  var inBlock = false;
  for (final line in pubspec.replaceAll('\r', '').split('\n')) {
    if (line.startsWith('dependencies:')) {
      inBlock = true;
      continue;
    }
    if (!inBlock) continue;
    if (line.trim().isEmpty || line.trimLeft().startsWith('#')) continue;
    if (!line.startsWith(' ')) {
      inBlock = false; // the next top-level key ends the block
      continue;
    }
    final m = RegExp(r'^  ([a-z0-9_]+):\s*(\S.*)$').firstMatch(line);
    if (m != null && !m.group(2)!.startsWith('#')) out.add(m.group(1)!);
  }
  return out;
}

/// The licence column of every package row of the inventory's tables
/// (`| name | version | source | kind | scope | licence | ...`), by package.
Map<String, Set<String>> inventoryLicenses(String inventory) {
  final out = <String, Set<String>>{};
  for (final line in inventory.replaceAll('\r', '').split('\n')) {
    final m = RegExp(r'^\| ([a-z0-9_]+) \| (\S+) \| (hosted|sdk) \|')
        .firstMatch(line);
    if (m == null) continue;
    final cells = line.split('|').map((c) => c.trim()).toList();
    out.putIfAbsent(m.group(1)!, () => {}).add(cells[6]);
  }
  return out;
}

/// The declared hosted dependencies no tag covers and that are not build-only.
Set<String> uncovered(
  Set<String> declared,
  List<AboutLicense> tags,
  Set<String> buildOnly,
) {
  final covered = {for (final t in tags) ...t.packages};
  return declared.difference(covered).difference(buildOnly);
}

void main() {
  final root = _root();
  String read(String p) => File('${root.path}/$p').readAsStringSync();

  group('the scanners', () {
    test(
      'hostedDependencies keeps hosted entries and skips path, sdk, git',
      () {
        const sample = '''
name: sample
dependencies:
  # a comment
  astro_core:
    path: ../astro_core
  flutter:
    sdk: flutter
  gitty:
    git: https://example.invalid/x.git
  go_router: 18.1.4
  intl:   0.20.3

dev_dependencies:
  flutter_test:
    sdk: flutter
  lints: 6.1.0
''';
        expect(hostedDependencies(sample), {'go_router', 'intl'});
      },
    );

    test('inventoryLicenses reads the licence cell of a package row', () {
      const sample = '''
| Package | Version | Source | Lock kind | Scope | License (as read) | Match |
|---|---|---|---|---|---|---|
| meta | 1.19.0 | hosted | transitive | runtime closure | BSD-3-Clause | variant V1 | Copyright |
| flutter | 0.0.0 | sdk | transitive | runtime closure | BSD-3-Clause | exact | x |
| Flutter SDK 3.50.0 (framework) | pinned | BSD-3-Clause | x |
''';
      expect(inventoryLicenses(sample), {
        'meta': {'BSD-3-Clause'},
        'flutter': {'BSD-3-Clause'},
      });
    });

    test('uncovered finds a declared dependency that has no tag', () {
      final tags = kAboutLicenses.where((t) => t.name != 'drift').toList();
      expect(uncovered({'drift', 'sqlite3', 'hooks'}, tags, _buildOnly), {
        'drift',
      });
    });
  });

  group('the list against the declared dependencies', () {
    late Set<String> declared;
    setUpAll(() {
      declared = {
        ...hostedDependencies(read('apps/astro_mobile/pubspec.yaml')),
        for (final d in Directory('${root.path}/packages').listSync())
          if (d is Directory && File('${d.path}/pubspec.yaml').existsSync())
            ...hostedDependencies(
              File('${d.path}/pubspec.yaml').readAsStringSync(),
            ),
      };
    });

    test('the scan finds the dependencies it should (not vacuous)', () {
      expect(declared.length, greaterThanOrEqualTo(14));
      expect(
        declared,
        containsAll([
          'share_plus',
          'file_picker',
          'flutter_timezone',
          'drift',
          'ffi',
        ]),
      );
    });

    test('every declared runtime dependency has a tag', () {
      expect(
        uncovered(declared, kAboutLicenses, _buildOnly),
        isEmpty,
        reason: 'add a tag to kAboutLicenses (and a row to the inventory)',
      );
    });

    test('every tag package is in the lock, and none is build-only', () {
      final lock = read('pubspec.lock').replaceAll('\r', '');
      for (final t in kAboutLicenses) {
        for (final p in t.packages) {
          expect(lock, contains('\n  $p:\n'), reason: '${t.name}: $p');
          expect(_buildOnly, isNot(contains(p)), reason: p);
        }
      }
    });

    test('the SDK dependencies are covered: a Flutter tag stands for flutter '
        'and flutter_localizations', () {
      final flutter = kAboutLicenses.singleWhere((t) => t.name == 'Flutter');
      expect(flutter.packages, contains('flutter'));
      expect(
        read('apps/astro_mobile/pubspec.yaml'),
        contains('flutter_localizations:'),
      );
    });

    test(
      'the build-only packages are used only under hook/, never at runtime',
      () {
        final used = RegExp(
          r"import 'package:(hooks|code_assets|native_toolchain_c)/",
        );
        for (final d in Directory('${root.path}/packages').listSync()) {
          if (d is! Directory) continue;
          for (final f
              in Directory('${d.path}/lib').existsSync()
                  ? Directory('${d.path}/lib').listSync(recursive: true)
                  : <FileSystemEntity>[]) {
            if (f is File && f.path.endsWith('.dart')) {
              expect(
                used.hasMatch(f.readAsStringSync()),
                isFalse,
                reason: '${f.path} imports a build-hook package at runtime',
              );
            }
          }
        }
      },
    );

    test('no two tags share a name', () {
      final names = kAboutLicenses.map((t) => t.name).toList();
      expect(names.toSet().length, names.length);
    });

    test('the list is the 22 agreed tags, each with a licence id', () {
      expect(kAboutLicenses.length, 22);
      for (final t in kAboutLicenses) {
        expect(t.licenseId, isNotEmpty, reason: t.name);
        expect(t.label, '${t.name} \u00B7 ${t.licenseId}');
      }
    });
  });

  group('every licence on a tag is the recorded one', () {
    test('package tags match the third-party inventory', () {
      final inv = inventoryLicenses(
        read('docs/licensing/third-party-inventory.md'),
      );
      for (final t in kAboutLicenses.where(
        (t) => t.kind == AboutLicenseKind.package,
      )) {
        expect(t.packages, isNotEmpty, reason: t.name);
        for (final p in t.packages) {
          final found = inv[p];
          expect(found, isNotNull, reason: 'no inventory row for $p');
          expect(found!.length, 1, reason: '$p has conflicting rows: $found');
          expect(
            found.single.split(' ').first,
            t.licenseId,
            reason:
                '${t.name}: the tag says ${t.licenseId}, the inventory row of '
                '$p says ${found.single}',
          );
        }
      }
    });

    test('a package tag never names an Unverified licence', () {
      final inv = inventoryLicenses(
        read('docs/licensing/third-party-inventory.md'),
      );
      for (final t in kAboutLicenses.where(
        (t) => t.kind == AboutLicenseKind.package,
      )) {
        for (final p in t.packages) {
          expect(inv[p]!.single, isNot(startsWith('Unverified')), reason: p);
        }
      }
    });

    test('font tags match the OFL.txt shipped with each family', () {
      final fonts = kAboutLicenses.where(
        (t) => t.kind == AboutLicenseKind.font,
      );
      expect(fonts.length, 5);
      for (final t in fonts) {
        expect(t.licenseId, 'OFL-1.1', reason: t.name);
        final ofl = read(
          'packages/shared_ui/assets/fonts/${t.fontDir}/OFL.txt',
        );
        expect(ofl, contains('SIL OPEN FONT LICENSE Version 1.1'));
        expect(ofl, contains(RegExp(r'^Copyright', multiLine: true)));
      }
    });

    test('every bundled font family has a tag', () {
      final tagged = {
        for (final t in kAboutLicenses)
          if (t.kind == AboutLicenseKind.font) t.fontDir,
      };
      final onDisk = {
        for (final d in Directory(
          '${root.path}/packages/shared_ui/assets/fonts',
        ).listSync())
          if (d is Directory)
            d.uri.pathSegments.where((s) => s.isNotEmpty).last,
      };
      expect(tagged, onDisk);
    });

    test('astronomy-engine is the vendored MIT source', () {
      final t = kAboutLicenses.singleWhere((t) => t.name == 'astronomy-engine');
      expect(t.licenseId, 'MIT');
      expect(
        read('native/astronomy_c/upstream/LICENSE'),
        startsWith('MIT License'),
      );
    });

    test('Swiss Ephemeris says what the ZOD-FND-010 decision records', () {
      final t = kAboutLicenses.singleWhere((t) => t.name == 'Swiss Ephemeris');
      final decision = read(
        'docs/decisions/ZOD-FND-010-swiss-ephemeris-license.md',
      );
      // The status line: decided, path A, AGPL. When ZOD-REL-003 changes the
      // path this line changes and this test fails: update the tag then.
      expect(
        decision,
        contains(RegExp(r'Status: DECIDED [0-9-]+ \(path A, AGPL\)')),
        reason: 'the decision record changed; revisit the Swiss Ephemeris tag',
      );
      // The tag names no version: the vendor notice names none (FND-015 Q5).
      expect(t.licenseId, 'AGPL');
      expect(
        read('docs/decisions/ZOD-FND-015-agpl-application.md'),
        contains('without a version number'),
      );
    });
  });
}
