// ZOD-XLS-010: the export status UI stays on its side of the seam, and the
// export build stays off the UI isolate. Runs from the workspace root.
//
//  * `apps/astro_mobile/lib/src/export/` imports no file, temp-directory or
//    share code (that is the delivery of ZOD-XLS-011, which lives in
//    `lib/src/export_files/`);
//  * the app reaches the builders only through `buildExportBytes` (ARCH-1: the
//    build runs on a background isolate), never `buildExportWorkbook`;
//  * `shared_export_xlsx` is a runtime dependency of the app.
import 'dart:io';

import 'package:test/test.dart';

const _exportDir = 'apps/astro_mobile/lib/src/export';
const _appLib = 'apps/astro_mobile/lib';

final _import = RegExp(r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''');

/// The URIs imported or exported by [source], one per directive.
List<String> importsOf(String source) => [
  for (final line in source.split('\n'))
    if (_import.firstMatch(line) case final m?) m.group(1)!,
];

/// The imports of [uris] that the export UI must not have.
List<String> forbiddenInExportUi(List<String> uris) => [
  for (final u in uris)
    if (u == 'dart:io' ||
        u.startsWith('package:share_plus/') ||
        u.startsWith('package:path_provider/') ||
        u.startsWith('package:file_picker/') ||
        u.startsWith('package:path/'))
      u,
];

/// The imports of [uris] that reach the builders on the calling isolate.
List<String> directBuilderImports(List<String> uris) => [
  for (final u in uris)
    if (u.contains('export_workbook.dart') ||
        u.contains('shared_export_xlsx/src/'))
      u,
];

List<File> _dartFiles(String dir) => Directory(dir).existsSync()
    ? Directory(dir)
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList()
    : [];

void main() {
  group('the scanners (controls)', () {
    test('importsOf reads import and export directives, not comments', () {
      expect(
        importsOf(
          "import 'dart:io';\n// import 'package:share_plus/share_plus.dart';\n"
          'export "a.dart";\nfinal x = 1;',
        ),
        ['dart:io', 'a.dart'],
      );
    });

    test('the export UI refuses files, directories and the share sheet', () {
      expect(
        forbiddenInExportUi([
          'dart:io',
          'package:share_plus/share_plus.dart',
          'package:path_provider/path_provider.dart',
          'package:flutter/foundation.dart',
        ]),
        [
          'dart:io',
          'package:share_plus/share_plus.dart',
          'package:path_provider/path_provider.dart',
        ],
      );
    });

    test('a direct import of the workbook builder is found', () {
      expect(
        directBuilderImports([
          'package:shared_export_xlsx/shared_export_xlsx.dart',
          'package:shared_export_xlsx/src/export/export_workbook.dart',
        ]),
        ['package:shared_export_xlsx/src/export/export_workbook.dart'],
      );
    });
  });

  group('the export UI', () {
    final files = _dartFiles(_exportDir);

    test('it is read', () {
      expect(files, isNotEmpty, reason: _exportDir);
    });

    test('imports no file, directory or share code (ZOD-XLS-011)', () {
      for (final f in files) {
        expect(
          forbiddenInExportUi(importsOf(f.readAsStringSync())),
          isEmpty,
          reason: f.path,
        );
      }
    });
  });

  group('the app', () {
    test('reaches the builders only through buildExportBytes (ARCH-1)', () {
      final files = _dartFiles(_appLib);
      expect(files.length, greaterThan(50), reason: 'lib not read');
      for (final f in files) {
        expect(
          directBuilderImports(importsOf(f.readAsStringSync())),
          isEmpty,
          reason: f.path,
        );
        final source = f.readAsStringSync();
        expect(
          source.contains('buildExportWorkbook('),
          isFalse,
          reason: '${f.path} calls buildExportWorkbook',
        );
      }
    });

    test('only the backup and the export delivery import the share sheet', () {
      final allowed = ['/lib/src/backup/', '/lib/src/export_files/'];
      for (final f in _dartFiles(_appLib)) {
        final path = f.path.replaceAll('\\', '/');
        if (importsOf(f.readAsStringSync())
            .any((u) => u.startsWith('package:share_plus/'))) {
          expect(allowed.any(path.contains), isTrue, reason: f.path);
        }
      }
    });

    test('shared_export_xlsx is a runtime dependency', () {
      final pubspec = File('apps/astro_mobile/pubspec.yaml').readAsStringSync();
      final runtime = RegExp(
        r'^dependencies:\r?\n([\s\S]*?)^dev_dependencies:',
        multiLine: true,
      ).firstMatch(pubspec)!.group(1)!;
      final dev = pubspec.substring(pubspec.indexOf('\ndev_dependencies:'));
      expect(runtime, contains('shared_export_xlsx:'));
      expect(
        dev.split('\nflutter:').first,
        isNot(contains('shared_export_xlsx')),
      );
    });
  });
}
