// ZOD-TST-006 (ACC-3): the Astrolog 8.00 reference
// (fixtures/astrolog_reference.json, written by
// packages/ephemeris_swiss/tool/gen_astrolog_reference.dart) and the lunar node
// comparison. Record: docs/decisions/ZOD-TST-006-astrolog-cross-check.md.
//
// The ten bodies of the app's adapter are compared with the same fixture in
// packages/ephemeris_swiss/test/accuracy/astrolog_cross_check_test.dart (CI)
// and apps/astro_mobile/integration_test/astrolog_cross_check_test.dart (a
// device). Astrolog uses the Swiss Ephemeris library the app uses, so this is
// no independent check of the astronomy (ACC-1 is).
//
// The node: Astrolog's "mean node" includes nutation (the true equinox); the
// app's formula is on the mean equinox of date, as the specification defines
// it. So the gap above 1 arcsecond has two parts, each checked here: the
// formula against Astrolog with nutation off, and the nutation itself.
//
// Run from `packages/astro_core` (as `melos exec` / `melos run test` do): the
// fixture paths are relative to the package.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:astro_core/astro_core.dart' show meanAscendingNodeAt;
import 'package:test/test.dart';

const _bodies = [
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

/// ACC-3: a gap above this must be explained.
const _thresholdArcseconds = 1.0;

/// The node formula's tolerance (ZOD-TST-001, decision D6): 0.01 degrees.
const _formulaToleranceArcseconds = 36.0;

/// More than the largest nutation in longitude, arcseconds.
const _nutationBoundArcseconds = 20.0;

const _switches = [
  '-sd', '=b0', '=b1', '_s', '_Yn', '_YT', '_YV', //
];

const _restriction = [
  '-R0', '-R', 'Sun', 'Moo', 'Mer', 'Ven', 'Mar', 'Jup', 'Sat', 'Ura', //
  'Nep', 'Plu', 'Nor', '-v',
];

Map<String, Object?> _read(String name) =>
    jsonDecode(File('test/fixtures/$name').readAsStringSync())
        as Map<String, Object?>;

double _number(Map<String, Object?> row, String field) =>
    (row[field]! as num).toDouble();

/// The shortest signed angle from [from] to [to], in arcseconds.
double _arcseconds(double from, double to) =>
    ((to - from + 540) % 360 - 180) * 3600;

/// The Julian day of a UTC instant.
double _julianDay(DateTime utc) =>
    utc.microsecondsSinceEpoch / 86400000000 + 2440587.5;

/// Nutation in longitude at the TT Julian day [jdTt], arcseconds: Meeus,
/// Astronomical Algorithms, chapter 22, the low-accuracy form (about 0.5").
double _nutationArcseconds(double jdTt) {
  final t = (jdTt - 2451545.0) / 36525;
  double radians(double degrees) => degrees * math.pi / 180;
  final node = radians(125.04452 - 1934.136261 * t);
  final sun = radians(280.4665 + 36000.7698 * t);
  final moon = radians(218.3165 + 481267.8813 * t);
  return -17.20 * math.sin(node) -
      1.32 * math.sin(2 * sun) -
      0.23 * math.sin(2 * moon) +
      0.21 * math.sin(2 * node);
}

/// The largest of [values] by magnitude, with its instant.
(String, double) _worst(Iterable<(String, double)> values) =>
    values.reduce((a, b) => b.$2.abs() > a.$2.abs() ? b : a);

void main() {
  late Map<String, Object?> reference;
  late Map<String, Object?> dataset;
  late Map<String, Object?> dateFile;
  late List<Map<String, Object?>> entries;
  late List<Map<String, Object?>> node;
  late List<String> dates;

  List<Map<String, Object?>> rows(Map<String, Object?> file, String key) =>
      (file[key]! as List<Object?>).cast<Map<String, Object?>>();

  setUpAll(() {
    reference = _read('astrolog_reference.json');
    dataset = _read('horizons_reference.json');
    dateFile = _read('reference_dates.json');
    entries = rows(reference, 'entries');
    node = rows(reference, 'node');
    dates = (dateFile['dates']! as List<Object?>).cast<String>();
  });

  /// Requires [difference] at every node row to stay within [limit], and prints
  /// the worst.
  void nodeGate(
    String name,
    double Function(Map<String, Object?> row) difference,
    double limit,
  ) {
    final values = [
      for (final row in node) (row['utc']! as String, difference(row)),
    ];
    expect(values, hasLength(64), reason: name);
    final (at, worst) = _worst(values);
    // ignore: avoid_print
    print('$name: worst $worst arcsec at $at');
    expect(
      [
        for (final (utc, off) in values)
          if (off.abs() > limit) '$utc $off',
      ],
      isEmpty,
      reason: name,
    );
  }

  test('a signed difference wraps at 0 degrees', () {
    expect(_arcseconds(359.9999, 0.0001), closeTo(0.72, 1e-6));
    expect(_arcseconds(0.0001, 359.9999), closeTo(-0.72, 1e-6));
  });

  test('provenance', () {
    expect(reference['version'], 1);
    expect(reference['referenceDatesVersion'], dateFile['version']);
    expect(reference['horizonsDatasetVersion'], dataset['version']);
    expect(reference['toleranceArcseconds'], 1);
    expect(reference['astrolog'], {
      'version': '8.00',
      'archiveUrl': 'https://www.astrolog.org/ftp/ast80cli.zip',
      'archiveSha256':
          '0f35b75b002a20aeea71554cc096f105febba5c73a7fa495b11a6b59af38d6d8',
      'fileSha256': {
        'astrolog.exe':
            '80b30f757434d2884a354e2ee12c1b56802816ef1e1613291e84027581d4c811',
        'astrolog.as':
            '682399329ce42e4f0f75218b7aaedb0705a3293f9f8133cf87c0dd2226b3469d',
        'ephem/sepl_18.se1':
            '20aa1c1d68d98895493aef8a4d67d596823309d55078f6d7a9bdbe0d0c7e8d80',
        'ephem/semo_18.se1':
            '1aca59fbd7f73d3882768a847890304261051c5ed965b952b4c9d7c5951833a4',
      },
      'swissEphemeris': '2.10.03',
    });
    expect(reference['runs'], {
      'matched': [
        '-qj', '<jdTt>', '-Yz0', '0', ..._switches, '_Yn0', //
        ..._restriction,
      ],
      'userDefault': [
        '-qj', '<jdUt>', ..._switches, '_Yn0', ..._restriction, //
      ],
      'meanEquinoxNode': [
        '-qj', '<jdTt>', '-Yz0', '0', ..._switches, '=Yn0', //
        ..._restriction,
      ],
    });
  });

  test('every body at every shared instant, at the dataset\'s time', () {
    final ttOf = {
      for (final row in rows(dataset, 'entries'))
        '${row['body']}|${row['utc']}': row['jdTt'],
    };
    final wanted = {
      for (final body in _bodies)
        for (final utc in dates) '$body|$utc',
    };
    expect(entries, hasLength(640));
    expect({for (final e in entries) '${e['body']}|${e['utc']}'}, wanted);
    String julian(Object? utc) =>
        _julianDay(DateTime.parse(utc! as String)).toStringAsFixed(9);
    for (final e in entries) {
      final key = '${e['body']}|${e['utc']}';
      expect(e['jdTt'], ttOf[key], reason: key);
      expect(e['jdUt'], julian(e['utc']), reason: key);
    }
    expect(node, hasLength(64));
    expect({for (final row in node) row['utc']}, dates.toSet());
    for (final row in node) {
      final utc = row['utc']! as String;
      expect(row['jdTt'], ttOf['sun|$utc'], reason: utc);
      expect(row['jdUt'], julian(utc), reason: utc);
    }
  });

  test('ACC-3: the matched run is within 1 arcsecond of Horizons', () {
    final horizons = {
      for (final row in rows(dataset, 'entries'))
        '${row['body']}|${row['utc']}': _number(row, 'longitudeDegrees'),
    };
    final over = <String>[];
    var checked = 0;
    for (final body in _bodies) {
      final values = [
        for (final e in entries)
          if (e['body'] == body)
            (
              e['utc']! as String,
              _arcseconds(
                horizons['$body|${e['utc']}']!,
                _number(e, 'matchedDegrees'),
              ),
            ),
      ];
      checked += values.length;
      final (at, worst) = _worst(values);
      // ignore: avoid_print
      print('Astrolog vs Horizons $body: worst ${worst.abs()} arcsec at $at');
      over.addAll([
        for (final (utc, off) in values)
          if (off.abs() > _thresholdArcseconds) '$body $utc $off',
      ]);
    }
    expect(checked, 640);
    expect(over, isEmpty);
  });

  test('ACC-3 node: Astrolog without nutation is the Swiss mean node', () {
    final swiss = {
      for (final row in rows(_read('swiss_mean_node.json'), 'entries'))
        row['utc']: _number(row, 'meanNodeDegrees'),
    };
    nodeGate(
      'Astrolog mean-equinox node vs Swiss',
      (row) =>
          _arcseconds(swiss[row['utc']]!, _number(row, 'meanEquinoxDegrees')),
      0.001,
    );
  });

  double app(Map<String, Object?> row) =>
      meanAscendingNodeAt(DateTime.parse(row['utc']! as String)).longitude;

  test('ACC-3 node: the app formula is within 0.01 degrees of it', () {
    nodeGate(
      'app node vs Astrolog mean-equinox node',
      (row) => _arcseconds(_number(row, 'meanEquinoxDegrees'), app(row)),
      _formulaToleranceArcseconds,
    );
  });

  test('ACC-3 node: the rest of the gap is nutation', () {
    nodeGate(
      'Astrolog true minus mean equinox, less nutation',
      (row) =>
          _arcseconds(
            _number(row, 'meanEquinoxDegrees'),
            _number(row, 'matchedDegrees'),
          ) -
          _nutationArcseconds(double.parse(row['jdTt']! as String)),
      _thresholdArcseconds,
    );
  });

  test('ACC-3 node: 60 of 64 instants differ by more than 1 arcsecond', () {
    final gaps = [
      for (final row in node)
        _arcseconds(_number(row, 'matchedDegrees'), app(row)),
    ];
    final sizes = [for (final gap in gaps) gap.abs()]..sort();
    // ignore: avoid_print
    print(
      'app node vs Astrolog: ${sizes.first} to ${sizes.last} arcsec over '
      '${sizes.length} instants',
    );
    expect(sizes.where((s) => s > _thresholdArcseconds), hasLength(60));
    // Nutation has both signs.
    expect(gaps.any((g) => g > _thresholdArcseconds), isTrue);
    expect(gaps.any((g) => g < -_thresholdArcseconds), isTrue);
    expect(
      sizes.last,
      lessThan(_formulaToleranceArcseconds + _nutationBoundArcseconds),
    );
  });

  test('ACC-3 node: the default run is the matched run to 1 arcsecond', () {
    nodeGate(
      'Astrolog node, default vs matched',
      (row) => _arcseconds(
        _number(row, 'matchedDegrees'),
        _number(row, 'defaultDegrees'),
      ),
      _thresholdArcseconds,
    );
  });
}
