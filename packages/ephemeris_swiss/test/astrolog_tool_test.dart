// ZOD-TST-006: the rules of the Astrolog reference tool
// (tool/astrolog/astrolog.dart), with a fake runner: no program is started.
// Plan: docs/plans/ZOD-TST-006-astrolog-cross-check.md.
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:test/test.dart';

import '../tool/astrolog/astrolog.dart';

/// The program's output, with its data files, for the `matched` switches at
/// 2451545.000742870 (J2000 UTC as TT).
const _lines = [
  'Astrolog 8.00: Sat Jan  1, 2000 12:01:04.183pm (ST 0:00W) '
      '122.333055557W 47.609722224N',
  'Body  Location       Ret. Latitude     Rul.      House  Rul. Velocity  '
      'Lat-Velocity',
  '',
  'Sun : 280.36892285922   +0.00022735345 (-) [ 2nd house] [-] +1.0194342 -0.0000006',
  'Moon: 223.32380084743   +5.17073980690 (f) [12th house] [-] +12.021303 -0.1780413',
  'Merc: 271.88928344163   -0.99482901962 (-) [ 2nd house] [-] +1.5562581 -0.0974916',
  'Venu: 241.56579335148   +2.06634893255 (-) [ 1st house] [d] +1.2090430 -0.0280739',
  'Mars: 327.96330571344   -1.06778539029 (-) [ 3rd house] [-] +0.7756740 +0.0124757',
  'Jupi:  25.25308734645   -1.26218782757 (-) [ 5th house] [-] +0.0407612 +0.0051735',
  'Satu:  40.39566341323 R -2.44485470998 (-) [ 6th house] [-] -0.0199451 +0.0047433',
  'Uran: 314.80918792927   -0.65833486050 (R) [ 3rd house] [-] +0.0503435 +0.0002500',
  'Nept: 303.19301337154   +0.23499184316 (-) [ 3rd house] [-] +0.0355701 -0.0002237',
  'Plut: 251.45477943973   +10.8552317111 (-) [ 1st house] [-] +0.0351529 +0.0014674',
  'Nort: 125.04064583901 R +0.00000000000 (d) [ 9th house] [f] -0.0529518 +0.0000000',
];

const _bodyKeys = [
  'sun',
  'moon',
  'mercury',
  'venus',
  'mars',
  'jupiter',
  'saturn',
  'uranus',
  'neptune',
  'pluto',
];

String _listing(List<String> lines) => '${lines.join('\r\n')}\r\n';

final _sample = _listing(_lines);

/// The sample with every longitude moved by [degrees].
String _shifted(double degrees) => _sample.replaceAllMapped(
  RegExp(r'^(\w{3,4} ?:\s*)(\d+\.\d+)', multiLine: true),
  (m) => '${m[1]}${(double.parse(m[2]!) + degrees).toStringAsFixed(11)}',
);

List<String> _replacing(String start, String? line) => [
  for (final l in _lines)
    if (!l.startsWith(start)) l else ?line,
];

const _switchTail = [
  '-sd', '=b0', '=b1', '_s', '_Yn', '_YT', '_YV', //
];

const _restriction = [
  '-R0', '-R', 'Sun', 'Moo', 'Mer', 'Ven', 'Mar', 'Jup', 'Sat', 'Ura', //
  'Nep', 'Plu', 'Nor', '-v',
];

void main() {
  test('reads the eleven rows of a listing', () {
    final rows = parseAstrologListing(_sample);

    expect(rows.keys.toSet(), {..._bodyKeys, 'node'});
    expect(rows['sun'], (degrees: 280.36892285922, speed: 1.0194342));
    expect(rows['jupiter'], (degrees: 25.25308734645, speed: 0.0407612));
    expect(rows['saturn']!.speed, -0.0199451);
    expect(rows['node'], (degrees: 125.04064583901, speed: -0.0529518));
  });

  test('refuses a listing with a missing, repeated or zero row, another '
      'version, or a warning', () {
    final sun = _lines.firstWhere((l) => l.startsWith('Sun'));
    final damaged = {
      'missing': _replacing('Plut', null),
      'repeated': [..._lines, sun],
      'zero': _replacing(
        'Moon',
        'Moon:   0.00000000000   +0.00000000000 (-) [ 4th house] [R] '
            '+0.0000000 +0.0000000',
      ),
      'version': _replacing(
        'Astrolog',
        _lines.first.replaceFirst('8.00', '7.80'),
      ),
      'warning': [
        'Swiss Ephemeris file path longer than 255 characters, so truncated.',
        ..._lines,
      ],
    };

    for (final MapEntry(key: name, value: lines) in damaged.entries) {
      expect(
        () => parseAstrologListing(_listing(lines)),
        throwsFormatException,
        reason: name,
      );
    }
  });

  test('the switches of each run', () {
    expect(astrologArguments(AstrologRun.matched, '2451545.0'), [
      '-qj', '2451545.0', '-Yz0', '0', ..._switchTail, '_Yn0', //
      ..._restriction,
    ]);
    expect(astrologArguments(AstrologRun.userDefault, '2451545.0'), [
      '-qj', '2451545.0', ..._switchTail, '_Yn0', ..._restriction, //
    ]);
    expect(astrologArguments(AstrologRun.meanEquinoxNode, '2451545.0'), [
      '-qj', '2451545.0', '-Yz0', '0', ..._switchTail, '=Yn0', //
      ..._restriction,
    ]);
  });

  test('refuses an environment that changes Astrolog', () {
    for (final name in ['ASTROLOG', 'Astr800', 'SE_EPHE_PATH']) {
      expect(
        () => checkAstrologEnvironment({name: 'x'}),
        throwsStateError,
        reason: name,
      );
    }
    checkAstrologEnvironment({'PATH': 'x'});
  });

  test('refuses a file that is not the pinned one', () {
    final root = Directory.systemTemp.createTempSync('astrolog_files');
    addTearDown(() => root.deleteSync(recursive: true));
    final archive = File('${root.path}/ast80cli.zip')
      ..writeAsStringSync('archive');
    final directory = Directory('${root.path}/program')..createSync();
    const names = [
      'astrolog.exe',
      'astrolog.as',
      'ephem/sepl_18.se1',
      'ephem/semo_18.se1',
    ];
    File file(String name) => File('${directory.path}/$name');
    for (final name in names) {
      file(name)
        ..createSync(recursive: true)
        ..writeAsStringSync(name);
    }
    String hash(File f) => sha256.convert(f.readAsBytesSync()).toString();
    final archivePin = hash(archive);
    final pins = {for (final name in names) name: hash(file(name))};

    void check() => checkAstrologFiles(
      archive,
      directory,
      archiveSha256: archivePin,
      fileSha256: pins,
    );
    Matcher naming(String name) => throwsA(
      isA<StateError>().having((e) => e.message, 'message', contains(name)),
    );

    check();

    archive.writeAsStringSync('other');
    expect(check, naming('ast80cli.zip'));
    archive.writeAsStringSync('archive');

    for (final name in names) {
      file(name).writeAsStringSync('altered');
      expect(check, naming(name), reason: name);
      file(name).writeAsStringSync(name);
    }

    file('astrolog.as').deleteSync();
    expect(check, naming('astrolog.as'));
    file('astrolog.as').writeAsStringSync('astrolog.as');

    final extra = file('ephem/sedeltat.txt')..writeAsStringSync('x');
    expect(check, naming('sedeltat.txt'));
    extra.deleteSync();
    check();

    expect(() => checkAstrologFiles(archive, directory), throwsStateError);
  });

  Map<String, Object?> dataset() => {
    'version': 1,
    'referenceDatesVersion': 2,
    'entries': [
      for (final (utc, jdTt) in [
        ('2000-01-01T12:00:00Z', '2451545.000742870'),
        ('2000-01-02T12:00:00Z', '2451546.000742870'),
      ])
        for (final body in _bodyKeys) {'body': body, 'utc': utc, 'jdTt': jdTt},
    ],
  };

  test('builds one row per body and instant from the four runs', () {
    const shifts = {
      'matched': 0.0,
      'userDefault': 0.001,
      'meanEquinoxNode': 0.002,
      'noFiles': 0.0001,
    };
    final calls = <(String, String)>[];
    final withoutFiles = <List<String>>[];
    String run(List<String> arguments, {required bool withDataFiles}) {
      final kind = !withDataFiles
          ? 'noFiles'
          : arguments.contains('=Yn0')
          ? 'meanEquinoxNode'
          : arguments.contains('-Yz0')
          ? 'matched'
          : 'userDefault';
      calls.add((kind, arguments[1]));
      if (!withDataFiles) withoutFiles.add(arguments);
      return _shifted(shifts[kind]!);
    }

    final reference = buildAstrologReference(
      horizons: dataset(),
      run: run,
      generatedOn: '2026-12-01',
    );

    expect(calls, [
      ('matched', '2451545.000742870'),
      ('userDefault', '2451545.000000000'),
      ('meanEquinoxNode', '2451545.000742870'),
      ('noFiles', '2451545.000742870'),
      ('matched', '2451546.000742870'),
      ('userDefault', '2451546.000000000'),
      ('meanEquinoxNode', '2451546.000742870'),
      ('noFiles', '2451546.000742870'),
    ]);
    // The no-files run is a control only if it is the matched run in every
    // switch: at another time it would differ even with the same ephemeris.
    expect(withoutFiles, [
      astrologArguments(AstrologRun.matched, '2451545.000742870'),
      astrologArguments(AstrologRun.matched, '2451546.000742870'),
    ]);
    expect(reference['version'], 1);
    expect(reference['referenceDatesVersion'], 2);
    expect(reference['horizonsDatasetVersion'], 1);
    expect(reference['generatedOn'], '2026-12-01');
    expect(reference['toleranceArcseconds'], 1);
    expect(reference['astrolog'], {
      'version': '8.00',
      'archiveUrl': astrologArchiveUrl,
      'archiveSha256': astrologArchiveSha256,
      'fileSha256': astrologFileSha256,
      'swissEphemeris': '2.10.03',
    });
    expect(reference['runs'], {
      'matched': astrologArguments(AstrologRun.matched, '<jdTt>'),
      'userDefault': astrologArguments(AstrologRun.userDefault, '<jdUt>'),
      'meanEquinoxNode': astrologArguments(
        AstrologRun.meanEquinoxNode,
        '<jdTt>',
      ),
    });

    final entries = reference['entries']! as List<Map<String, Object?>>;
    expect(entries, hasLength(20));
    expect(entries.first, {
      'body': 'sun',
      'utc': '2000-01-01T12:00:00Z',
      'jdTt': '2451545.000742870',
      'jdUt': '2451545.000000000',
      'matchedDegrees': 280.36892285922,
      'matchedSpeedDegreesPerDay': 1.0194342,
      'defaultDegrees': closeTo(280.36992285922, 1e-10),
    });
    final node = reference['node']! as List<Map<String, Object?>>;
    expect(node, hasLength(2));
    expect(node.first, {
      'utc': '2000-01-01T12:00:00Z',
      'jdTt': '2451545.000742870',
      'jdUt': '2451545.000000000',
      'matchedDegrees': 125.04064583901,
      'meanEquinoxDegrees': closeTo(125.04264583901, 1e-10),
      'defaultDegrees': closeTo(125.04164583901, 1e-10),
    });
  });

  test('refuses a run that did not read its data files', () {
    expect(
      () => buildAstrologReference(
        horizons: dataset(),
        run: (arguments, {required withDataFiles}) => _sample,
        generatedOn: '2026-12-01',
      ),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          allOf(
            contains('data files'),
            contains('sun'),
            contains('2000-01-01'),
          ),
        ),
      ),
    );
  });
}
