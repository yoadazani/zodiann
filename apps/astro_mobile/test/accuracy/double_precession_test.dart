// PERMANENT (ACC-5): do not remove, skip or loosen this test.
// ZOD-TST-004, NFR-A1, T-EPH-1: a position source's longitudes are already
// apparent, on the ecliptic of date. A further precession correction shifts
// every position by a few tenths of a degree (0.38 degrees in 2026). This test
// fails if ephemerisOverrides, the range guard, an adapter or the node formula
// adds one, with the primary source or the backup bound.
// test/architecture/double_precession_guard_test.dart pins this file.
//
// Limit: the JPL Horizons dataset is replayed in place of the native
// calculation sources. Those classes, the FFI bindings and the Android
// libraries are checked only by the device gates
// integration_test/swiss_ephemeris_accuracy_test.dart (T-EPH-1 / ACC-1) and
// integration_test/astronomy_accuracy_test.dart (ACC-2). The libraries' frame
// is also compared in CI over host builds, by
// packages/ephemeris_swiss/test/accuracy/swiss_host_accuracy_test.dart and
// packages/ephemeris_astronomy/test/accuracy/acc_2_backup_horizons_test.dart.
//
// Every expected value is a literal or comes from the reference data: no
// production constant or angle helper takes part in a judgement.
import 'dart:convert';
import 'dart:io';

import 'package:astro_core/astro_core.dart'
    show
        Body,
        EclipticPosition,
        EphemerisPort,
        EphemerisResult,
        EphemerisSuccess,
        SupportedRangeEphemeris,
        UtcRange;
import 'package:astro_mobile/src/di/ephemeris_providers.dart'
    show ephemerisPortProvider, ephemerisStatusProvider;
import 'package:astro_mobile/src/di/ephemeris_wiring.dart'
    show EphemerisDependencies, ephemerisOverrides;
import 'package:astro_mobile/src/ephemeris/ephemeris_status.dart'
    show ActiveEphemerisSource;
import 'package:ephemeris_astronomy/ephemeris_astronomy.dart'
    show BodyState, BodyStateSource;
import 'package:ephemeris_swiss/ephemeris_swiss.dart'
    show SwissCalcResult, SwissCalculationSource;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/horizons_reference.dart';

enum _Source { primary, backup }

/// `SEFLG_SWIEPH | SEFLG_SPEED`: no J2000, sidereal or no-nutation flag.
const _flags = 258;

/// The library body numbers, `SE_SUN` to `SE_PLUTO`.
const _bodyNumbers = {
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

/// The Horizons dataset in place of the Swiss library: before 1972 it is asked
/// in UT, from 1972 at the Terrestrial Time of the row. Anything else is
/// unavailable.
final class _ReplaySwiss implements SwissCalculationSource {
  _ReplaySwiss() {
    for (final row in horizonsReference) {
      final utc = DateTime.parse(row.utc);
      final number = _bodyNumbers[row.body]!;
      if (utc.isBefore(DateTime.utc(1972))) {
        _ut[(utc, number)] = row.longitudeDegrees;
      } else {
        _tt[(row.jdTt, number)] = row.longitudeDegrees;
      }
    }
  }

  final _ut = <(DateTime, int), double>{};
  final _tt = <(String, int), double>{};

  SwissCalcResult? _answer(double? longitude, int flags) =>
      flags != _flags || longitude == null
      ? null
      : SwissCalcResult(
          longitude: longitude,
          speed: 0.5,
          returnFlags: _flags,
          error: '',
        );

  @override
  SwissCalcResult? calcUt(DateTime utc, int body, {required int flags}) =>
      _answer(_ut[(utc, body)], flags);

  @override
  SwissCalcResult? calcTt(double tjdTt, int body, {required int flags}) =>
      _answer(_tt[(tjdTt.toStringAsFixed(9), body)], flags);
}

/// Days since J2000 (2000-01-01T12:00, 946728000000000 microseconds after the
/// Unix epoch) of [instant].
double _daysSinceJ2000(DateTime instant) =>
    (instant.microsecondsSinceEpoch - 946728000000000) / 86400000000;

/// The Horizons dataset in place of the astronomy-engine shim: before 1972 it is
/// asked in UT, from 1972 at the Terrestrial Time of the row, as days since
/// J2000. Anything else is an error, except startup's filling of the library's
/// Pluto cache (ZOD-WHL-021), whose answer nothing reads.
final class _ReplayBackup implements BodyStateSource {
  _ReplayBackup() {
    for (final row in horizonsReference) {
      final utc = DateTime.parse(row.utc);
      final body = Body.fromJson(row.body);
      if (utc.isBefore(DateTime.utc(1972))) {
        _ut[(body, utc)] = row.longitudeDegrees;
      } else {
        final tt = utc.add(
          Duration(microseconds: (row.ttMinusUtSeconds * 1e6).round()),
        );
        _tt[(body, _daysSinceJ2000(tt))] = row.longitudeDegrees;
      }
    }
  }

  final _ut = <(Body, DateTime), double>{};
  final _tt = <(Body, double), double>{};

  BodyState _answer(double? longitude, Body body, Object instant) {
    if (longitude == null) {
      throw StateError('no reference row for ${body.name} at $instant');
    }
    // The vectors only feed the speed, which is not judged here.
    return BodyState(
      longitude: longitude,
      x: 1,
      y: 0,
      z: 0,
      vx: 0,
      vy: 0.01,
      vz: 0,
    );
  }

  static final _cacheFill = {
    DateTime.utc(1900, 1, 2),
    DateTime.utc(1960),
    DateTime.utc(2040),
    DateTime.utc(2090),
  };

  @override
  BodyState bodyState(Body body, DateTime utc) {
    final row = _ut[(body, utc)];
    if (row == null && body == Body.pluto && _cacheFill.contains(utc)) {
      return _answer(0, body, utc);
    }
    return _answer(row, body, utc);
  }

  @override
  BodyState bodyStateTt(Body body, double ttDaysSinceJ2000) =>
      _answer(_tt[(body, ttDaysSinceJ2000)], body, ttDaysSinceJ2000);
}

/// The port the app binds when startup selects [source].
Future<EphemerisPort> _appPort(_Source source) async {
  final primary = source == _Source.primary;
  Never unused() => fail('not used with the ${source.name} source');
  final container = ProviderContainer.test(
    overrides: await ephemerisOverrides(
      EphemerisDependencies(
        swissLoads: () => primary,
        prepareSwissData: () async => primary ? '/replay' : unused(),
        openSwissSource: (_) => primary ? _ReplaySwiss() : unused(),
        backupLoads: () => primary ? unused() : true,
        openBackupSource: () => primary ? unused() : _ReplayBackup(),
      ),
    ),
  );
  // Startup catches everything, a test failure included, so the binding is
  // checked here.
  expect(
    container.read(ephemerisStatusProvider).source,
    primary ? ActiveEphemerisSource.primary : ActiveEphemerisSource.backup,
  );
  final port = container.read(ephemerisPortProvider);
  expect(port, isA<SupportedRangeEphemeris>());
  return port;
}

typedef _Row = ({Body body, DateTime utc, double expected, double tolerance});

/// Tolerances in degrees: the replay must come back unchanged; the node is
/// formula-based and compared with the Swiss mean node (T-EPH-2's 0.01).
const _replayTolerance = 1e-9;
const _nodeTolerance = 0.01;

/// The signed difference `actual - expected`, the short way round.
double _signed(double actual, double expected) =>
    (actual - expected + 540) % 360 - 180;

/// Every reference row inside the supported range for [source]. The backup
/// covers its physical bodies only up to 2100-01-01T12:00Z.
List<_Row> _rowsFor(_Source source) {
  final first = DateTime.utc(1900);
  final last = DateTime.utc(2100, 12, 31, 23, 59, 59);
  final lastBackup = DateTime.utc(2100, 1, 1, 12);
  bool inRange(DateTime utc) => !utc.isBefore(first) && !utc.isAfter(last);

  final physical = <_Row>[
    for (final row in horizonsReference)
      (
        body: Body.fromJson(row.body),
        utc: DateTime.parse(row.utc),
        expected: row.longitudeDegrees,
        tolerance: _replayTolerance,
      ),
  ];
  final node = jsonDecode(
    File('../../packages/astro_core/test/fixtures/swiss_mean_node.json')
        .readAsStringSync(),
  ) as Map<String, Object?>;
  return [
    for (final row in physical)
      if (inRange(row.utc) &&
          (source == _Source.primary || !row.utc.isAfter(lastBackup)))
        row,
    for (final entry
        in (node['entries']! as List<Object?>).cast<Map<String, Object?>>())
      if (inRange(DateTime.parse(entry['utc']! as String)))
        (
          body: Body.node,
          utc: DateTime.parse(entry['utc']! as String),
          expected: (entry['meanNodeDegrees']! as num).toDouble(),
          tolerance: _nodeTolerance,
        ),
  ];
}

/// Each row with the signed error of [port] there, in degrees.
List<(_Row, double)> _errors(EphemerisPort port, List<_Row> rows) => [
  for (final row in rows) (row, _errorAt(port, row)),
];

double _errorAt(EphemerisPort port, _Row row) {
  final result = port.position(row.body, row.utc);
  expect(
    result,
    isA<EphemerisSuccess>(),
    reason: '${row.body.name} ${row.utc}',
  );
  return _signed((result as EphemerisSuccess).position.longitude, row.expected);
}

/// The rows the judgement rejects, with their errors.
List<(_Row, double)> _offRows(EphemerisPort port, List<_Row> rows) => [
  for (final (row, error) in _errors(port, rows))
    if (error.abs() > row.tolerance) (row, error),
];

void _expectNoAddedCorrection(EphemerisPort port, List<_Row> rows) {
  final off = [
    for (final (row, error) in _offRows(port, rows))
      '${row.body.name} ${row.utc.toIso8601String()}: $error degrees',
  ];
  expect(
    off,
    isEmpty,
    reason:
        '${off.length} rows: a correction was added on top of the source '
        'longitude (ACC-5, NFR-A1)',
  );
}

/// IAU 1976 general precession in longitude since J2000, in degrees
/// (Lieske et al. 1977), with T in Julian centuries.
double _precession(DateTime utc) {
  final t =
      utc.difference(DateTime.utc(2000, 1, 1, 12)).inMicroseconds /
      (86400e6 * 36525);
  return (5029.0966 * t + 1.11113 * t * t) / 3600;
}

/// The test double with the mistake: precession from [epoch] to the instant,
/// added ([sign] 1) or subtracted (-1) on top of the port under test.
final class _Precessed implements EphemerisPort {
  _Precessed(this._inner, {required this.epoch, required this.sign});

  final EphemerisPort _inner;
  final DateTime epoch;
  final int sign;

  EclipticPosition _shift(EclipticPosition position, DateTime utc) =>
      EclipticPosition(
        longitude:
            (position.longitude +
                sign * (_precession(utc) - _precession(epoch)) +
                360) %
            360,
        speed: position.speed,
      );

  @override
  UtcRange get coveredRange => _inner.coveredRange;

  @override
  EphemerisResult position(Body body, DateTime utc) =>
      switch (_inner.position(body, utc)) {
        EphemerisSuccess(:final position) => EphemerisSuccess(
          _shift(position, utc),
        ),
        final other => other,
      };

  @override
  EclipticPosition meanAscendingNode(DateTime utc) =>
      _shift(_inner.meanAscendingNode(utc), utc);
}

/// Ten Julian years: from this far off its epoch a precession is unmistakable.
const _tenJulianYears = Duration(days: 3652, hours: 12);

/// The mistake's epochs, J2000 being the realistic one, with the number of
/// rows ten Julian years or more away, for each source.
final _epochs = [
  (
    name: 'J2000',
    epoch: DateTime.utc(2000, 1, 1, 12),
    farRows: {_Source.primary: 627, _Source.backup: 597},
  ),
  (
    name: 'B1950',
    epoch: DateTime.utc(1949, 12, 31, 22, 9),
    farRows: {_Source.primary: 616, _Source.backup: 586},
  ),
  (
    name: 'J1900',
    epoch: DateTime.utc(1899, 12, 31, 12),
    farRows: {_Source.primary: 671, _Source.backup: 641},
  ),
];

void main() {
  group('ACC-5: no double precession correction', () {
    test('the rows span the range for all eleven bodies', () {
      for (final (source, total, physicalRows, lastInstant) in [
        (_Source.primary, 693, 630, DateTime.utc(2100, 12, 31, 23, 59, 59)),
        (_Source.backup, 663, 600, DateTime.utc(2100, 1, 1, 12)),
      ]) {
        final rows = _rowsFor(source);
        final physical = rows.where((row) => row.body != Body.node).toList();
        final instants = {for (final row in physical) row.utc}.toList()..sort();
        final reason = source.name;

        expect(rows, hasLength(total), reason: reason);
        expect(physical, hasLength(physicalRows), reason: reason);
        expect(rows.length - physical.length, 63, reason: reason);
        expect(instants, hasLength(physicalRows ~/ 10), reason: reason);
        expect(instants.first, DateTime.utc(1900), reason: reason);
        expect(instants.last, lastInstant, reason: reason);
        expect(
          {for (final row in rows) row.body},
          Body.values.toSet(),
          reason: reason,
        );
      }
    });

    for (final source in _Source.values) {
      test("the app's position chain adds nothing to the library longitude, "
          '${source.name}', () async {
        final port = await _appPort(source);
        final rows = _rowsFor(source);

        _expectNoAddedCorrection(port, rows);
        if (source == _Source.primary) {
          for (final row in rows.where((row) => row.body != Body.node)) {
            final result = port.position(row.body, row.utc);
            expect((result as EphemerisSuccess).position.speed, 0.5);
          }
        }
      });

      for (final (:name, :epoch, :farRows) in _epochs) {
        for (final (sign, verb) in [(1, 'added'), (-1, 'subtracted')]) {
          test('a precession from $name, $verb, fails clearly, '
              '${source.name}', () async {
            final port = await _appPort(source);
            final rows = _rowsFor(source);
            final bad = _Precessed(port, epoch: epoch, sign: sign);

            expect(
              () => _expectNoAddedCorrection(bad, rows),
              throwsA(
                isA<TestFailure>().having(
                  (e) => e.message,
                  'message',
                  contains('a correction was added'),
                ),
              ),
            );

            bool isFar(_Row row) =>
                row.utc.difference(epoch).abs() >= _tenJulianYears;

            // The judgement itself rejects every row far from the epoch, so a
            // loosened tolerance fails here.
            expect(
              _offRows(bad, rows).where((entry) => isFar(entry.$1)),
              hasLength(farRows[source]),
            );

            // Clearly, not marginally: every row far from the epoch is off by
            // hundreds of times the 1 arcsecond tolerance.
            final errors = _errors(bad, rows);
            final far = [
              for (final (row, error) in errors)
                if (isFar(row)) error.abs(),
            ];
            expect(far, hasLength(farRows[source]));
            expect(far, everyElement(greaterThanOrEqualTo(0.13)));
            expect(
              errors.any((entry) => entry.$2.abs() >= 1.39),
              isTrue,
              reason: 'the worst row',
            );
          });
        }
      }
    }

    test('from J2000 the shift is a few tenths of a degree in 2026, and '
        'nothing at J2000', () async {
      final port = await _appPort(_Source.primary);
      final rows = _rowsFor(_Source.primary);
      final j2000 = DateTime.utc(2000, 1, 1, 12);
      final errors = _errors(_Precessed(port, epoch: j2000, sign: 1), rows);

      final in2026 = [
        for (final (row, error) in errors)
          if (row.utc == DateTime.utc(2026, 11, 12)) error,
      ];
      expect(in2026, hasLength(11));
      expect(in2026, everyElement(inInclusiveRange(0.37, 0.38)));

      // At its own epoch the mistake is invisible, which is why the rows must
      // span both ends of the range.
      final atEpoch = [
        for (final (row, error) in errors)
          if (row.utc == j2000 && row.body != Body.node) error.abs(),
      ];
      expect(atEpoch, hasLength(10));
      expect(atEpoch, everyElement(lessThanOrEqualTo(_replayTolerance)));
    });
  });
}
