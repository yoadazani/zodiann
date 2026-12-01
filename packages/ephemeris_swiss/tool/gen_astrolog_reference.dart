// ZOD-TST-006: writes the Astrolog reference (ACC-3) at every instant of the
// Horizons dataset. Manual, offline once Astrolog is downloaded, and Windows
// only: it runs the official Windows command-line build.
//
// Astrolog is GPL v2 and is never committed. Download it into a new, empty,
// SHORT folder outside the repository: from a long path the program cannot hold
// its data path and silently uses its built-in ephemeris instead. In
// PowerShell:
//
//   $d="$env:TEMP\zal"; New-Item -ItemType Directory $d
//   curl.exe -o "$d.zip" https://www.astrolog.org/ftp/ast80cli.zip
//   Expand-Archive "$d.zip" $d
//
// Then, from this package's root:
//
//   fvm dart run tool/gen_astrolog_reference.dart "$env:TEMP\zal.zip" "$env:TEMP\zal"
//
// A file that is not the pinned one is refused (tool/astrolog/astrolog.dart).
// Reads ../astro_core/test/fixtures/horizons_reference.json and writes
// ../astro_core/test/fixtures/astrolog_reference.json.
import 'dart:convert';
import 'dart:io';

import 'astrolog/astrolog.dart';

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln(
      'usage: gen_astrolog_reference <ast80cli.zip> <extracted folder>',
    );
    exitCode = 2;
    return;
  }
  if (!Platform.isWindows) {
    throw UnsupportedError('this tool runs the Windows build of Astrolog');
  }
  final directory = Directory(args[1]).absolute;
  checkAstrologEnvironment(Platform.environment);
  checkAstrologFiles(File(args[0]), directory);

  final packageRoot = Platform.script.resolve('../');
  File fixture(String name) =>
      File.fromUri(packageRoot.resolve('../astro_core/test/fixtures/$name'));
  final horizons = jsonDecode(
    fixture('horizons_reference.json').readAsStringSync(),
  ) as Map<String, Object?>;

  // The same program and settings without the ephemeris files.
  final noFiles = Directory.systemTemp.createTempSync('al');
  try {
    for (final name in ['astrolog.exe', 'astrolog.as']) {
      File('${directory.path}\\$name').copySync('${noFiles.path}\\$name');
    }
    final reference = buildAstrologReference(
      horizons: horizons,
      generatedOn: DateTime.now().toUtc().toIso8601String().substring(0, 10),
      run: (arguments, {required withDataFiles}) {
        final folder = withDataFiles ? directory.path : noFiles.path;
        final result = Process.runSync(
          '$folder\\astrolog.exe',
          arguments,
          workingDirectory: folder,
        );
        if (result.exitCode != 0) {
          throw StateError(
            'Astrolog exited ${result.exitCode}: ${result.stderr}',
          );
        }
        return result.stdout as String;
      },
    );
    fixture('astrolog_reference.json').writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(reference)}\n',
    );
    stdout.writeln(
      'wrote ${(reference['entries']! as List<Object?>).length} entries and '
      '${(reference['node']! as List<Object?>).length} node rows',
    );
  } finally {
    noFiles.deleteSync(recursive: true);
  }
}
