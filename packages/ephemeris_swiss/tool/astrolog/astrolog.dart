// ZOD-TST-006: the rules of the Astrolog reference (ACC-3): the switches of
// each run, the listing parser, the guards on the program and its environment,
// and the fixture document. Pure Dart; tool/gen_astrolog_reference.dart runs
// the program.
//
// Astrolog is GPL v2 and is never committed: only its output numbers, its
// switches and the hashes of its files.
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:ephemeris_swiss/ephemeris_swiss.dart' show julianDayUt;

const astrologVersion = '8.00';

const astrologArchiveUrl = 'https://www.astrolog.org/ftp/ast80cli.zip';

/// The site publishes no checksum, so these hashes are the pin.
const astrologArchiveSha256 =
    '0f35b75b002a20aeea71554cc096f105febba5c73a7fa495b11a6b59af38d6d8';

/// The files of the extracted archive that decide the output.
const astrologFileSha256 = <String, String>{
  'astrolog.exe':
      '80b30f757434d2884a354e2ee12c1b56802816ef1e1613291e84027581d4c811',
  'astrolog.as':
      '682399329ce42e4f0f75218b7aaedb0705a3293f9f8133cf87c0dd2226b3469d',
  'ephem/sepl_18.se1':
      '20aa1c1d68d98895493aef8a4d67d596823309d55078f6d7a9bdbe0d0c7e8d80',
  'ephem/semo_18.se1':
      '1aca59fbd7f73d3882768a847890304261051c5ed965b952b4c9d7c5951833a4',
};

/// The Swiss Ephemeris version this Astrolog release bundles.
const _bundledSwissEphemeris = '2.10.03';

/// Data files the library would read from its data path, changing the result.
const _libraryDataFiles = ['swe_deltat.txt', 'sedeltat.txt', 'seleapsec.txt'];

/// The listing's name of each row, under the app's body name.
const _listingNames = {
  'Sun ': 'sun',
  'Moon': 'moon',
  'Merc': 'mercury',
  'Venu': 'venus',
  'Mars': 'mars',
  'Jupi': 'jupiter',
  'Satu': 'saturn',
  'Uran': 'uranus',
  'Nept': 'neptune',
  'Plut': 'pluto',
  'Nort': 'node',
};

/// A longitude closer than this to the no-files run means the same ephemeris
/// answered both, in degrees.
const _sameLongitudeDegrees = 1e-9;

enum AstrologRun {
  /// At the Julian day in TT the app gives the instant, with delta T zero.
  matched,

  /// At the Julian day of the UTC instant, with Astrolog's own delta T.
  userDefault,

  /// As [matched], with nutation off: the node on the mean equinox.
  meanEquinoxNode,
}

/// The full argument list of [run] at [julianDay]: tropical (`_s`), mean node
/// (`_Yn`), apparent (`_YT`), geocentric (`_YV`), longitudes as decimal
/// degrees with eleven decimals (`-sd =b0 =b1`), the ten bodies and the node.
List<String> astrologArguments(AstrologRun run, String julianDay) => [
  '-qj',
  julianDay,
  if (run != AstrologRun.userDefault) ...['-Yz0', '0'],
  '-sd',
  '=b0',
  '=b1',
  '_s',
  '_Yn',
  '_YT',
  '_YV',
  run == AstrologRun.meanEquinoxNode ? '=Yn0' : '_Yn0',
  '-R0',
  '-R',
  'Sun',
  'Moo',
  'Mer',
  'Ven',
  'Mar',
  'Jup',
  'Sat',
  'Ura',
  'Nep',
  'Plu',
  'Nor',
  '-v',
];

/// The longitude (degrees) and speed (degrees per day) of each row of a `-v`
/// listing. Keys: the `Body` names `sun` to `pluto`, and `node`.
///
/// Throws [FormatException] unless the output is a complete listing of this
/// Astrolog version without a library warning.
Map<String, ({double degrees, double speed})> parseAstrologListing(
  String output,
) {
  Never refuse(String why) => throw FormatException('$why:\n$output');

  final lines = [for (final line in output.split('\n')) line.trimRight()];
  if (!lines.any((line) => line.startsWith('Astrolog $astrologVersion:'))) {
    refuse('not a listing of Astrolog $astrologVersion');
  }
  if (output.contains('Swiss Ephemeris')) {
    refuse('the ephemeris library warned');
  }

  final row = RegExp('^(${_listingNames.keys.join('|')}):');
  final longitude = RegExp(r'^\s*(\d+\.\d+)\s');
  final rows = <String, ({double degrees, double speed})>{};
  for (final line in lines) {
    final name = row.firstMatch(line);
    if (name == null) continue;
    final body = _listingNames[name[1]]!;
    final number = longitude.firstMatch(line.substring(name.end));
    final tokens = line.split(RegExp(r'\s+'));
    final speed = double.tryParse(tokens[tokens.length - 2]);
    if (number == null || speed == null) refuse('unreadable row of $body');
    final degrees = double.parse(number[1]!);
    if (rows.containsKey(body)) refuse('$body is listed twice');
    if (degrees >= 360) refuse('$body is outside 0 to 360 degrees');
    if (degrees == 0 && speed == 0) refuse('$body was not calculated');
    rows[body] = (degrees: degrees, speed: speed);
  }
  if (rows.length != _listingNames.length) {
    refuse('${rows.length} of ${_listingNames.length} rows');
  }
  return rows;
}

/// Runs Astrolog and returns its standard output. [withDataFiles] false runs a
/// copy of the program and settings in a folder without ephemeris files.
typedef AstrologRunner = String Function(
  List<String> arguments, {
  required bool withDataFiles,
});

/// Throws [StateError], comparing names case-insensitively, for a variable
/// starting with ASTR or named SE_EPHE_PATH (it overrides the library's path).
void checkAstrologEnvironment(Map<String, String> environment) {
  for (final name in environment.keys) {
    final upper = name.toUpperCase();
    if (upper.startsWith('ASTR') || upper == 'SE_EPHE_PATH') {
      throw StateError('unset the environment variable $name');
    }
  }
}

/// Throws [StateError] unless [archive] and the files under [directory] named
/// in [fileSha256] have those SHA-256, or if `swe_deltat.txt`, `sedeltat.txt`
/// or `seleapsec.txt` (read by the library from its data path) is anywhere
/// under [directory]. The generator passes no pins, so the constants apply.
void checkAstrologFiles(
  File archive,
  Directory directory, {
  String archiveSha256 = astrologArchiveSha256,
  Map<String, String> fileSha256 = astrologFileSha256,
}) {
  void check(File file, String expected) {
    if (!file.existsSync()) throw StateError('${file.path} is missing');
    final actual = sha256.convert(file.readAsBytesSync()).toString();
    if (actual != expected) {
      throw StateError(
        '${file.path} is not the pinned file: SHA-256 $actual, not $expected',
      );
    }
  }

  check(archive, archiveSha256);
  for (final MapEntry(key: name, value: expected) in fileSha256.entries) {
    check(File('${directory.path}/$name'), expected);
  }
  for (final entity in directory.listSync(recursive: true)) {
    final name = entity.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
    if (_libraryDataFiles.contains(name.toLowerCase())) {
      throw StateError('remove ${entity.path}: the library would read it');
    }
  }
}

/// The shortest angle between two longitudes, in degrees.
double _degreesBetween(double a, double b) => ((b - a + 180) % 360 - 180).abs();

/// The fixture document, one row per body and instant of the [horizons]
/// dataset, from three runs of Astrolog at each instant and a fourth without
/// data files.
///
/// Astrolog falls back to its built-in ephemeris, with exit code 0, when it
/// cannot read its data files. So this throws [StateError] if any of the ten
/// bodies of the matched run equals the no-files run's.
Map<String, Object?> buildAstrologReference({
  required Map<String, Object?> horizons,
  required AstrologRunner run,
  required String generatedOn,
}) {
  // One TT per instant, in the dataset's order.
  final instants = {
    for (final row
        in (horizons['entries']! as List<Object?>).cast<Map<String, Object?>>())
      row['utc']! as String: row['jdTt']! as String,
  };

  final entries = <Map<String, Object?>>[];
  final node = <Map<String, Object?>>[];
  for (final MapEntry(key: utc, value: jdTt) in instants.entries) {
    final jdUt = julianDayUt(DateTime.parse(utc)).toStringAsFixed(9);
    Map<String, ({double degrees, double speed})> listing(
      AstrologRun kind,
      String julianDay, {
      bool withDataFiles = true,
    }) => parseAstrologListing(
      run(astrologArguments(kind, julianDay), withDataFiles: withDataFiles),
    );

    final matched = listing(AstrologRun.matched, jdTt);
    final userDefault = listing(AstrologRun.userDefault, jdUt);
    final meanEquinox = listing(AstrologRun.meanEquinoxNode, jdTt);
    final noFiles = listing(AstrologRun.matched, jdTt, withDataFiles: false);

    final times = {'utc': utc, 'jdTt': jdTt, 'jdUt': jdUt};
    for (final body in _listingNames.values) {
      if (body == 'node') continue;
      final at = matched[body]!;
      if (_degreesBetween(at.degrees, noFiles[body]!.degrees) <=
          _sameLongitudeDegrees) {
        throw StateError(
          'Astrolog did not read its data files: $body at $utc equals the run '
          'without them',
        );
      }
      entries.add({
        'body': body,
        ...times,
        'matchedDegrees': at.degrees,
        'matchedSpeedDegreesPerDay': at.speed,
        'defaultDegrees': userDefault[body]!.degrees,
      });
    }
    node.add({
      ...times,
      'matchedDegrees': matched['node']!.degrees,
      'meanEquinoxDegrees': meanEquinox['node']!.degrees,
      'defaultDegrees': userDefault['node']!.degrees,
    });
  }

  return {
    'version': 1,
    'referenceDatesVersion': horizons['referenceDatesVersion'],
    'horizonsDatasetVersion': horizons['version'],
    'generatedOn': generatedOn,
    'toleranceArcseconds': 1,
    'astrolog': {
      'version': astrologVersion,
      'archiveUrl': astrologArchiveUrl,
      'archiveSha256': astrologArchiveSha256,
      'fileSha256': astrologFileSha256,
      'swissEphemeris': _bundledSwissEphemeris,
    },
    'runs': {
      'matched': astrologArguments(AstrologRun.matched, '<jdTt>'),
      'userDefault': astrologArguments(AstrologRun.userDefault, '<jdUt>'),
      'meanEquinoxNode': astrologArguments(
        AstrologRun.meanEquinoxNode,
        '<jdTt>',
      ),
    },
    'entries': entries,
    'node': node,
  };
}

/// The Dart source of the device test's constant copy of the fixture's matched
/// longitudes (tool/gen_astrolog_copy.dart).
String astrologCopySource(Map<String, Object?> reference) {
  final source = StringBuffer()
    ..writeln('// ZOD-TST-006: GENERATED by')
    ..writeln('// packages/ephemeris_swiss/tool/gen_astrolog_copy.dart from')
    ..writeln('// packages/astro_core/test/fixtures/astrolog_reference.json')
    ..writeln(
      '// (Astrolog $astrologVersion at the TT the app gives each instant).',
    )
    ..writeln(
      '// `test/astrolog_reference_match_test.dart` keeps this copy equal to',
    )
    ..writeln(
      '// the fixture. `utc` is an ISO-8601 string because DateTime is not',
    )
    ..writeln('// const.')
    ..writeln()
    ..writeln('/// The version of the fixture.')
    ..writeln('const int astrologReferenceVersion = ${reference['version']};')
    ..writeln()
    ..writeln('/// The tolerance of every body, in arcseconds.')
    ..writeln(
      'const double astrologToleranceArcseconds = '
      '${reference['toleranceArcseconds']};',
    )
    ..writeln()
    ..writeln('/// A longitude of the matched run.')
    ..writeln('typedef AstrologReference = ({')
    ..writeln('  String body,')
    ..writeln('  String utc,')
    ..writeln('  double longitudeDegrees,')
    ..writeln('});')
    ..writeln()
    ..writeln('const List<AstrologReference> astrologReference = [');
  for (final row
      in (reference['entries']! as List<Object?>)
          .cast<Map<String, Object?>>()) {
    source.writeln(
      "  (body: '${row['body']}', utc: '${row['utc']}', "
      'longitudeDegrees: ${row['matchedDegrees']}),',
    );
  }
  source.writeln('];');
  return '$source';
}
