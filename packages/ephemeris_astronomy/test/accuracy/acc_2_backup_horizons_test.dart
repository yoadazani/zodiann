// ZOD-TST-017 (ACC-2): the app's backup adapter, in CI, over the shim and the
// vendored astronomy-engine compiled here with gcc, once
// (test/support/host_astronomy_source.dart): the ten bodies at every instant of
// the shared JPL Horizons dataset
// (packages/astro_core/test/fixtures/horizons_reference.json) inside the
// backup's covered range, within one arcminute.
//
// The library is a host build: the Android build and the FFI binding are covered
// only on a device
// (apps/astro_mobile/integration_test/astronomy_accuracy_test.dart).
//
// LIMITS. From 1972 the reference TT comes from the shared conversion, so the
// comparison cannot show an error in that conversion
// (packages/ephemeris_swiss/test/horizons_reference_time_test.dart covers it).
// Before 1972 the dataset's TT is the primary source's, and the backup applies
// its own delta T, so those rows compare instants up to 1.21 seconds apart.
//
// Needs gcc on the PATH. Run from `packages/ephemeris_astronomy` (as
// `melos exec` / `melos run test` do): the paths are relative to the package.
@Timeout(Duration(minutes: 3))
library;

import 'dart:convert';
import 'dart:io';

import 'package:astro_core/astro_core.dart' show Body, EphemerisSuccess;
import 'package:test/test.dart';

import '../support/host_astronomy_source.dart';

/// The shim's body ids, as literals.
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

/// ACC-2: one arcminute. The dataset's own tolerance is the primary's.
const _toleranceArcseconds = 60;

/// The first and last instant of the backup's covered range.
final _from = DateTime.utc(1899, 12, 31, 12);
final _to = DateTime.utc(2100, 1, 1, 12);

Body _body(Map<String, Object?> row) => Body.fromJson(row['body']! as String);

DateTime _utc(Map<String, Object?> row) =>
    DateTime.parse(row['utc']! as String);

/// The shortest distance between two longitudes, in arcseconds.
double _arcseconds(double a, double b) =>
    ((a - b + 540) % 360 - 180).abs() * 3600;

String _compiler(String argument) =>
    (Process.runSync('gcc', [argument]).stdout as String)
        .split('\n')
        .first
        .trim();

/// The folder of the executable [arguments] ask the compiler to write.
Directory _outputFolder(List<String> arguments) =>
    File(arguments[arguments.indexOf('-o') + 1]).parent;

void main() {
  final packageRoot = Directory.current.uri;
  late List<Map<String, Object?>> rows;
  late HostAstronomyRun run;
  HostAstronomyLibrary? library;

  setUpAll(() {
    // First, so that a log shows the compiler also when the compile fails.
    // ignore: avoid_print
    print('gcc ${_compiler('-dumpmachine')}: ${_compiler('--version')}');
    final dataset = jsonDecode(
      File('../astro_core/test/fixtures/horizons_reference.json')
          .readAsStringSync(),
    ) as Map<String, Object?>;
    rows = [
      for (final row
          in (dataset['entries']! as List<Object?>)
              .cast<Map<String, Object?>>())
        if (!_utc(row).isBefore(_from) && !_utc(row).isAfter(_to)) row,
    ];
    library = HostAstronomyLibrary(packageRoot);
    run = library!.adapterPositions([
      for (final row in rows) (_body(row), _utc(row)),
    ]);
  });

  tearDownAll(() => library?.delete());

  test('ACC-2: all ten bodies, 61 instants, within 60 arcseconds of Horizons '
      'over the host library', () {
    final over = <String>[];
    final bodies = <String>{};
    for (final name in _bodyIds.keys) {
      var worst = 0.0;
      var at = '';
      for (final row in rows.where((row) => row['body'] == name)) {
        final reason = '$name ${row['utc']}';
        final result = run.results[(_body(row), _utc(row))];
        expect(result, isA<EphemerisSuccess>(), reason: reason);
        final off = _arcseconds(
          (result! as EphemerisSuccess).position.longitude,
          (row['longitudeDegrees']! as num).toDouble(),
        );
        bodies.add(name);
        if (off >= worst) {
          worst = off;
          at = row['utc']! as String;
        }
        if (off > _toleranceArcseconds) over.add('$reason $off');
      }
      // ignore: avoid_print
      print('backup vs Horizons $name: worst $worst arcsec at $at');
    }
    expect(rows, hasLength(610));
    expect(bodies, hasLength(10));
    expect({for (final row in rows) row['utc']}, hasLength(61));
    expect(over, isEmpty);
  });

  test('the backup asks at the dataset TT from 1972 and in UT before it', () {
    final j2000 = DateTime.utc(2000, 1, 1, 12);
    var terrestrial = 0;
    var universal = 0;
    for (final row in rows) {
      final reason = '${row['body']} ${row['utc']}';
      final request = run.requests[(_body(row), _utc(row))]!;
      expect(request.body, _bodyIds[row['body']], reason: reason);
      if (_utc(row).isBefore(DateTime.utc(1972))) {
        universal++;
        expect(request.kind, 'ut', reason: reason);
        expect(
          request.days,
          closeTo(
            _utc(row).difference(j2000).inMicroseconds /
                Duration.microsecondsPerDay,
            1e-8,
          ),
          reason: reason,
        );
      } else {
        terrestrial++;
        expect(request.kind, 'tt', reason: reason);
        expect(
          request.days,
          closeTo(double.parse(row['jdTt']! as String) - 2451545.0, 1e-8),
          reason: reason,
        );
      }
    }
    expect(terrestrial, 390);
    expect(universal, 220);
  });

  test('a failed compile throws and leaves no build folder', () {
    Directory? folder;
    expect(
      () => HostAstronomyLibrary(
        packageRoot,
        run: (executable, arguments) {
          folder = _outputFolder(arguments);
          return ProcessResult(0, 1, '', 'no such header');
        },
      ),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('no such header'),
        ),
      ),
    );
    expect(folder!.existsSync(), isFalse);

    // No gcc at all: the runner throws.
    folder = null;
    expect(
      () => HostAstronomyLibrary(
        packageRoot,
        run: (executable, arguments) {
          folder = _outputFolder(arguments);
          throw ProcessException(executable, arguments, 'not found');
        },
      ),
      throwsA(isA<ProcessException>()),
    );
    expect(folder!.existsSync(), isFalse);
  });

  test('a short answer throws', () {
    final silent = HostAstronomyLibrary(
      packageRoot,
      run: (executable, arguments) => ProcessResult(0, 0, '', ''),
    );
    addTearDown(silent.delete);

    expect(
      () => silent.adapterPositions([(Body.sun, DateTime.utc(2000, 1, 1, 12))]),
      throwsStateError,
    );
  });
}
