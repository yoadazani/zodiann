// The app's Swiss Ephemeris adapter in CI, over the vendored library compiled
// here with gcc, once (test/support/host_swiss_source.dart):
//
// * T-EPH-1 / ACC-1 (ZOD-TST-017): the ten bodies at every shared instant
//   within 1 arcsecond of JPL Horizons
//   (packages/astro_core/test/fixtures/horizons_reference.json).
// * ACC-3 (ZOD-TST-006): the same against Astrolog 8.00
//   (packages/astro_core/test/fixtures/astrolog_reference.json). Record:
//   docs/decisions/ZOD-TST-006-astrolog-cross-check.md. Astrolog uses the same
//   library version, so this checks the settings, the adapter and the times it
//   asks at, not the astronomy and not the time conversion
//   (test/horizons_reference_time_test.dart).
// * T-EPH-3 (ZOD-TST-017): retrograde marking against the published table, with
//   the judgement the phone test uses
//   (apps/astro_mobile/integration_test/support/retrograde_windows.dart).
//
// The adapter and its time conversion are the app's Dart code. The library is a
// host build: the Android build, the FFI binding and the lock are covered only
// on a device (apps/astro_mobile/integration_test/
// swiss_ephemeris_accuracy_test.dart, astrolog_cross_check_test.dart and
// retrograde_marking_test.dart).
//
// Needs gcc on the PATH. Run from `packages/ephemeris_swiss` (as `melos exec` /
// `melos run test` do): the fixture paths are relative to the package.
@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:astro_core/astro_core.dart'
    show
        Body,
        BodyMotion,
        EphemerisPort,
        EphemerisResult,
        EphemerisSuccess,
        MeanAscendingNodeFormula,
        OutOfCoveredRange,
        SupportedRangeEphemeris,
        UtcRange,
        motionOf;
import 'package:ephemeris_swiss/ephemeris_swiss.dart' show SwissEphemeris;
import 'package:test/test.dart';

import '../../../../apps/astro_mobile/integration_test/support/retrograde_windows.dart';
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

List<Map<String, Object?>> _rows(
  Map<String, Object?> file, [
  String key = 'entries',
]) => (file[key]! as List<Object?>).cast<Map<String, Object?>>();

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

/// Notes the instants the retrograde judgement asks about, and answers none.
final class _AskedPort with MeanAscendingNodeFormula implements EphemerisPort {
  final asked = <DateTime>[];

  @override
  UtcRange get coveredRange => SwissEphemeris.fileCoverage;

  @override
  EphemerisResult position(Body body, DateTime utc) {
    asked.add(utc);
    return OutOfCoveredRange(requested: utc, covered: coveredRange);
  }
}

void main() {
  final packageRoot = Directory.current.uri;
  late Map<String, Object?> reference;
  late List<Map<String, Object?>> entries;
  late List<String> instants;
  late Map<String, double> ttMinusUt;
  late Map<String, double> deltaT;
  late HostAdapterRun host;
  late Map<String, Object?> horizons;
  late HostAdapterRun horizonsRun;
  HostSwissLibrary? library;
  var compiles = 0;

  Body body(Map<String, Object?> e) => Body.fromJson(e['body']! as String);
  DateTime utcOf(Map<String, Object?> e) => DateTime.parse(e['utc']! as String);
  String keyOf(Map<String, Object?> e) => '${e['body']} ${e['utc']}';

  /// The adapter's longitude in [run] for the fixture row [e].
  double longitudeIn(HostAdapterRun run, Map<String, Object?> e) {
    final result = run.results[(body(e), utcOf(e))];
    expect(result, isA<EphemerisSuccess>(), reason: keyOf(e));
    return (result! as EphemerisSuccess).position.longitude;
  }

  /// The adapter's longitude for the Astrolog fixture row [e].
  double adapter(Map<String, Object?> e) => longitudeIn(host, e);

  /// Requires [expectedRows] Horizons rows over the ten bodies, each within the
  /// dataset's one arcsecond of the adapter; prints each body's worst.
  void expectWithinHorizons(
    String label,
    List<Map<String, Object?>> rows, {
    required int expectedRows,
  }) {
    expect(horizons['toleranceArcseconds'], 1);
    expect(rows, hasLength(expectedRows));
    final over = <String>[];
    final bodies = <String>{};
    for (final bodyName in _bodyIds.keys) {
      var worst = 0.0;
      var at = '';
      for (final e in rows.where((e) => e['body'] == bodyName)) {
        final off = _arcseconds(
          _number(e, 'longitudeDegrees'),
          longitudeIn(horizonsRun, e),
        ).abs();
        bodies.add(bodyName);
        if (off >= worst) {
          worst = off;
          at = e['utc']! as String;
        }
        if (off > 1) over.add('${keyOf(e)} $off');
      }
      // ignore: avoid_print
      print('$label $bodyName: worst $worst arcsec at $at');
    }
    expect(bodies, hasLength(10));
    expect(over, isEmpty);
  }

  setUpAll(() {
    // First, so that a log shows the compiler also when the compile fails.
    // ignore: avoid_print
    print('gcc ${_compiler('-dumpmachine')}: ${_compiler('--version')}');
    reference = _read('astrolog_reference.json');
    entries = _rows(reference);
    instants = {for (final e in entries) e['utc']! as String}.toList();
    horizons = _read('horizons_reference.json');
    ttMinusUt = {
      for (final row in _rows(horizons))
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
    horizonsRun = library!.adapterPositions(
      [for (final utc in ttMinusUt.keys) DateTime.parse(utc)],
      [for (final name in _bodyIds.keys) Body.fromJson(name)],
    );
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

  test('T-EPH-1 / ACC-1: the adapter at each instant within 1 arcsecond of '
      'Horizons at the matching TT', () {
    expectWithinHorizons(
      'adapter vs Horizons',
      _rows(horizons),
      expectedRows: 640,
    );
  });

  test('T-EPH-1 / ACC-1: from 1972, within 1 arcsecond of Horizons asked at '
      'UTC', () {
    final rows = _rows(horizons, 'utcCrossCheck');
    expect(rows.where((e) => utcOf(e).isBefore(DateTime.utc(1972))), isEmpty);
    expectWithinHorizons(
      'adapter vs Horizons asked at UTC',
      rows,
      expectedRows: 420,
    );
  });

  test('T-EPH-1 / ACC-1: the dataset TT is the TT the adapter uses', () {
    // The Moon moves about 0.5 arcsec per second, so 0.0005 arcsec pins the
    // adapter's conversion to the dataset within about a millisecond, on both
    // sides of 1972.
    final moon = [
      for (final e in _rows(horizons))
        if (e['body'] == 'moon') e,
    ];
    final atDatasetTt = library!.calcTt([
      for (final e in moon)
        (julianDayTt: double.parse(e['jdTt']! as String), body: 1),
    ], flags: _adapterFlags);
    expect(moon, hasLength(64));
    expect(atDatasetTt, hasLength(64));
    var worst = 0.0;
    for (var i = 0; i < moon.length; i++) {
      final off = _arcseconds(
        atDatasetTt[i].longitude,
        longitudeIn(horizonsRun, moon[i]),
      ).abs();
      if (off > worst) worst = off;
      expect(off, lessThanOrEqualTo(0.0005), reason: keyOf(moon[i]));
    }
    // ignore: avoid_print
    print('TT pin: worst $worst arcsec over ${moon.length} Moon instants');
  });

  group('retrograde marking', () {
    /// Judged and retrograde samples of each published window.
    const counts = [(102, 42), (83, 23), (82, 22)];

    for (final (i, window) in publishedRetrogradeWindows.indexed) {
      final day = window.retrogradeDay.toIso8601String().substring(0, 10);
      test(
        'T-EPH-3: ${window.body.name} retrograde from $day over the host library',
        () {
          final asked = _AskedPort();
          judgeRetrogradeWindow(asked, window);
          final run = library!.adapterPositions(asked.asked, [window.body]);

          final judgement = judgeRetrogradeWindow(
            SupportedRangeEphemeris(run.port),
            window,
          );

          // ignore: avoid_print
          print(
            'RETRO ${window.body.name} $day: ${judgement.asserted} samples, '
            '${judgement.retrograde} retrograde, '
            '${judgement.mismatches.length} mismatches',
          );
          expect(judgement.mismatches, isEmpty);
          expect((judgement.asserted, judgement.retrograde), counts[i]);
        },
      );
    }

    test('T-EPH-3: the node is mean retrograde over the host library', () {
      final result = horizonsRun.port.position(
        Body.node,
        DateTime.utc(2023, 8, 1, 12),
      );

      expect(result, isA<EphemerisSuccess>());
      expect(
        motionOf(Body.node, (result as EphemerisSuccess).position),
        BodyMotion.meanRetrograde,
      );
    });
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
