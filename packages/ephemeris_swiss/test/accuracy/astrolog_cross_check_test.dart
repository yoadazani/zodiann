// ZOD-TST-006 (ACC-3): the app's Swiss Ephemeris adapter against Astrolog 8.00
// (packages/astro_core/test/fixtures/astrolog_reference.json) for the ten
// bodies at every shared instant, in CI. Record:
// docs/decisions/ZOD-TST-006-astrolog-cross-check.md.
//
// The adapter and its time conversion are the app's Dart code; the library
// under them is the vendored source compiled here with gcc, once
// (test/support/host_swiss_source.dart). The Android build, the FFI binding and
// the lock are covered only on a device
// (apps/astro_mobile/integration_test/astrolog_cross_check_test.dart).
//
// Astrolog uses the same library version, so this checks the settings, the
// adapter and the times it asks at, not the astronomy (ACC-1) and not the time
// conversion (test/horizons_reference_time_test.dart).
//
// Needs gcc on the PATH. Run from `packages/ephemeris_swiss` (as `melos exec` /
// `melos run test` do): the fixture paths are relative to the package.
@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:astro_core/astro_core.dart'
    show Body, EphemerisSuccess, OutOfCoveredRange;
import 'package:test/test.dart';

import '../support/host_swiss_source.dart';

/// The library's body numbers, as literals.
const _bodyIds = {
  'sun': 0,
  'moon': 1,
  'mercury': 2,
  'venus': 3,
  'mars': 4,
  'jupiter': 5,
  'saturn': 6,
  'uranus': 7,
  'neptune': 8,
  'pluto': 9,
};

/// `SEFLG_SWIEPH | SEFLG_SPEED`.
const _adapterFlags = 258;

/// Where Astrolog's default time is more than 1 arcsecond from the app's. It
/// reads civil time as Universal Time and adds the library's delta T; from 1972
/// the app uses the published leap seconds (record, explained gap (a)).
const _explainedDefaultRows = {
  'moon': [
    '2040-01-01T00:00:00Z',
    '2045-01-01T00:00:00Z',
    '2049-05-11T00:00:00Z',
    '2050-01-01T00:00:00Z',
    '2055-01-01T00:00:00Z',
    '2060-01-01T00:00:00Z',
    '2061-07-28T18:30:00Z',
    '2065-01-01T00:00:00Z',
    '2070-01-01T00:00:00Z',
    '2075-01-01T00:00:00Z',
    '2080-01-01T00:00:00Z',
    '2085-01-01T00:00:00Z',
    '2090-01-01T00:00:00Z',
    '2095-01-01T00:00:00Z',
    '2099-12-31T23:59:59Z',
    '2100-01-01T00:00:00Z',
    '2100-01-01T12:00:00Z',
    '2100-07-01T00:00:00Z',
    '2100-12-31T00:00:00Z',
    '2100-12-31T23:59:59Z',
  ],
  'mercury': [
    '2080-01-01T00:00:00Z',
    '2085-01-01T00:00:00Z',
    '2099-12-31T23:59:59Z',
    '2100-01-01T00:00:00Z',
    '2100-01-01T12:00:00Z',
    '2100-12-31T00:00:00Z',
    '2100-12-31T23:59:59Z',
  ],
  'venus': [
    '2090-01-01T00:00:00Z',
    '2095-01-01T00:00:00Z',
    '2099-12-31T23:59:59Z',
    '2100-01-01T00:00:00Z',
    '2100-01-01T12:00:00Z',
    '2100-12-31T00:00:00Z',
    '2100-12-31T23:59:59Z',
  ],
  'sun': [
    '2099-12-31T23:59:59Z',
    '2100-01-01T00:00:00Z',
    '2100-01-01T12:00:00Z',
    '2100-12-31T00:00:00Z',
    '2100-12-31T23:59:59Z',
  ],
};

Map<String, Object?> _read(String name) =>
    jsonDecode(File('../astro_core/test/fixtures/$name').readAsStringSync())
        as Map<String, Object?>;

List<Map<String, Object?>> _rows(Map<String, Object?> file) =>
    (file['entries']! as List<Object?>).cast<Map<String, Object?>>();

double _number(Map<String, Object?> row, String field) =>
    (row[field]! as num).toDouble();

/// The shortest signed angle from [from] to [to], in arcseconds.
double _arcseconds(double from, double to) =>
    ((to - from + 540) % 360 - 180) * 3600;

String _compiler(String argument) =>
    (Process.runSync('gcc', [argument]).stdout as String)
        .split('\n')
        .first
        .trim();

void main() {
  final packageRoot = Directory.current.uri;
  late Map<String, Object?> reference;
  late List<Map<String, Object?>> entries;
  late List<String> instants;
  late Map<String, double> ttMinusUt;
  late Map<String, double> deltaT;
  late HostAdapterRun host;
  HostSwissLibrary? library;
  var compiles = 0;

  Body body(Map<String, Object?> e) => Body.fromJson(e['body']! as String);
  DateTime utcOf(Map<String, Object?> e) => DateTime.parse(e['utc']! as String);
  String keyOf(Map<String, Object?> e) => '${e['body']} ${e['utc']}';

  /// The adapter's longitude for the fixture row [e].
  double adapter(Map<String, Object?> e) {
    final result = host.results[(body(e), utcOf(e))];
    expect(result, isA<EphemerisSuccess>(), reason: keyOf(e));
    return (result! as EphemerisSuccess).position.longitude;
  }

  setUpAll(() {
    // First, so that a log shows the compiler also when the compile fails.
    // ignore: avoid_print
    print('gcc ${_compiler('-dumpmachine')}: ${_compiler('--version')}');
    reference = _read('astrolog_reference.json');
    entries = _rows(reference);
    instants = {for (final e in entries) e['utc']! as String}.toList();
    ttMinusUt = {
      for (final row in _rows(_read('horizons_reference.json')))
        row['utc']! as String: _number(row, 'ttMinusUtSeconds'),
    };
    final times = [for (final utc in instants) DateTime.parse(utc)];
    library = HostSwissLibrary(
      packageRoot,
      run: (executable, arguments) {
        if (executable == 'gcc') compiles++;
        return Process.runSync(executable, arguments);
      },
    );
    host = library!.adapterPositions(times, [
      for (final name in _bodyIds.keys) Body.fromJson(name),
    ]);
    deltaT = Map.fromIterables(instants, library!.deltaTSeconds(times));
  });

  tearDownAll(() => library?.delete());

  test('a signed difference wraps at 0 degrees', () {
    expect(_arcseconds(359.9999, 0.0001), closeTo(0.72, 1e-6));
    expect(_arcseconds(0.0001, 359.9999), closeTo(-0.72, 1e-6));
  });

  test('the adapter asks the library at the fixture\'s times', () {
    expect(host.requests, hasLength(640));
    final leapSecondsStart = DateTime.utc(1972);
    var terrestrial = 0;
    for (final e in entries) {
      final reason = keyOf(e);
      final request = host.requests[(body(e), utcOf(e))]!;
      final jdTt = double.parse(e['jdTt']! as String);
      expect(request.flags, _adapterFlags, reason: reason);
      expect(request.body, _bodyIds[e['body']], reason: reason);
      if (utcOf(e).isBefore(leapSecondsStart)) {
        expect(request.kind, 'ut', reason: reason);
        expect(request.julianDay.toStringAsFixed(9), e['jdUt'], reason: reason);
        expect(
          request.julianDay + deltaT[e['utc']]! / 86400,
          closeTo(jdTt, 1e-8),
          reason: reason,
        );
      } else {
        terrestrial++;
        expect(request.kind, 'tt', reason: reason);
        expect(request.julianDay, closeTo(jdTt, 1e-8), reason: reason);
      }
    }
    expect(terrestrial, 420);
  });

  test('ACC-3: the adapter within 1 arcsecond of Astrolog at the same TT', () {
    final tolerance = _number(reference, 'toleranceArcseconds');
    expect(tolerance, 1);
    final over = <String>[];
    var checked = 0;
    for (final name in _bodyIds.keys) {
      var worst = 0.0;
      var at = '';
      for (final e in entries.where((e) => e['body'] == name)) {
        final off = _arcseconds(_number(e, 'matchedDegrees'), adapter(e)).abs();
        checked++;
        if (off >= worst) {
          worst = off;
          at = e['utc']! as String;
        }
        if (off > tolerance) over.add('${keyOf(e)} $off');
      }
      // ignore: avoid_print
      print('adapter vs Astrolog $name: worst $worst arcsec at $at');
    }
    expect(checked, 640);
    expect(over, isEmpty);
  });

  test(
    'ACC-3: Astrolog\'s default run differs only by its time convention',
    () {
      var worst = 0.0;
      var at = '';
      final unexplained = <String>[];
      for (final e in entries) {
        final gap = _arcseconds(
          _number(e, 'matchedDegrees'),
          _number(e, 'defaultDegrees'),
        );
        // The body's own motion over the difference between the two times.
        final seconds = deltaT[e['utc']]! - ttMinusUt[e['utc']]!;
        final motion =
            _number(e, 'matchedSpeedDegreesPerDay') * seconds / 86400 * 3600;
        final residual = (gap - motion).abs();
        if (residual >= worst) {
          worst = residual;
          at = keyOf(e);
        }
        if (residual > 0.01) unexplained.add('${keyOf(e)} $residual');
      }
      // ignore: avoid_print
      print('default run, unexplained residual: worst $worst arcsec at $at');
      expect(entries, hasLength(640));
      expect(unexplained, isEmpty);
    },
  );

  test('ACC-3: the default rows over 1 arcsecond are exactly the explained '
      'ones', () {
    final over = <String>{};
    for (final e in entries) {
      final gap = _arcseconds(adapter(e), _number(e, 'defaultDegrees'));
      if (gap.abs() > 0.9) {
        // ignore: avoid_print
        print(
          '${gap.abs() > 1 ? 'over ' : 'under'} 1 arcsec: ${keyOf(e)} '
          '${gap.toStringAsFixed(4)}',
        );
      }
      if (gap.abs() > 1) over.add(keyOf(e));
    }
    final explained = {
      for (final MapEntry(key: name, value: list)
          in _explainedDefaultRows.entries)
        for (final utc in list) '$name $utc',
    };
    expect(explained, hasLength(39));
    expect(over, explained);
  });

  test('without data files the adapter refuses every row', () {
    final empty = Directory.systemTemp.createTempSync('swiss_no_files');
    addTearDown(() => empty.deleteSync(recursive: true));
    final run = library!.adapterPositions(
      [DateTime.utc(2000, 1, 1, 12)],
      [for (final name in _bodyIds.keys) Body.fromJson(name)],
      dataDirectory: empty.path,
    );
    expect(run.results, hasLength(10));
    expect(run.results.values, everyElement(isA<OutOfCoveredRange>()));
    // One build served every run: the CI time depends on it.
    expect(compiles, 1);
  });
}
