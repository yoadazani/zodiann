// ZOD-EPH-006: both position sources ask their library for the same time. Before
// the leap-second table that is the UTC instant, read as Universal Time; from it
// that is one Terrestrial Time, from the one conversion in astro_core. Each
// source is a recording fake in place of its native library.
import 'package:astro_core/astro_core.dart';
import 'package:astro_mobile/src/di/ephemeris_providers.dart';
import 'package:astro_mobile/src/di/ephemeris_wiring.dart';
import 'package:ephemeris_astronomy/ephemeris_astronomy.dart';
import 'package:ephemeris_swiss/ephemeris_swiss.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// What a source was asked: Universal Time with [utc], or Terrestrial Time at
/// the Julian day [julianDayTt]. Exactly one is set.
typedef _Asked = ({DateTime? utc, double? julianDayTt});

final class _Swiss implements SwissCalculationSource {
  final asked = <_Asked>[];

  static const _result = SwissCalcResult(
    longitude: 1,
    speed: 1,
    returnFlags: swissAdapterFlags,
    error: '',
  );

  @override
  SwissCalcResult? calcUt(DateTime utc, int body, {required int flags}) {
    asked.add((utc: utc, julianDayTt: null));
    return _result;
  }

  @override
  SwissCalcResult? calcTt(double tjdTt, int body, {required int flags}) {
    asked.add((utc: null, julianDayTt: tjdTt));
    return _result;
  }
}

final class _Backup implements BodyStateSource {
  final asked = <_Asked>[];

  static const _state = BodyState(
    longitude: 1,
    x: 1,
    y: 0,
    z: 0,
    vx: 0,
    vy: 0.01,
    vz: 0,
  );

  @override
  BodyState bodyState(Body body, DateTime utc) {
    asked.add((utc: utc, julianDayTt: null));
    return _state;
  }

  @override
  BodyState bodyStateTt(Body body, double ttDaysSinceJ2000) {
    // J2000 is Julian day 2451545.0.
    asked.add((utc: null, julianDayTt: ttDaysSinceJ2000 + 2451545.0));
    return _state;
  }
}

const _microsecond = Duration(microseconds: 1);

final _table = LeapSecondTable.bundled;

/// Each leap step and the table's validity end with the microsecond either side,
/// and the ends of the backup's range with an instant on each side of 1972.
final _instants = <DateTime>[
  for (final edge in [
    for (final step in _table.steps) step.from,
    _table.validUntil,
  ])
    for (final instant in [
      edge.subtract(_microsecond),
      edge,
      edge.add(_microsecond),
    ])
      instant,
  DateTime.utc(1899, 12, 31, 12),
  DateTime.utc(1950),
  DateTime.utc(2099, 12, 31, 23, 59, 59),
  DateTime.utc(2100, 1, 1, 12),
];

/// The two sources were asked for the same time, to a millisecond.
void _expectSameTime(_Asked swiss, _Asked backup, DateTime instant) {
  final reason = instant.toIso8601String();
  if (swiss.utc != null) {
    expect(backup.utc, swiss.utc, reason: reason);
    expect(swiss.utc, instant, reason: reason);
  } else {
    expect(backup.julianDayTt, isNotNull, reason: reason);
    expect(
      (backup.julianDayTt! - swiss.julianDayTt!).abs() * 86400e3,
      lessThanOrEqualTo(1),
      reason: reason,
    );
  }
}

/// What each source is asked for [instants] through its bare adapter.
(List<_Asked>, List<_Asked>) _askBoth(List<DateTime> instants) {
  final swiss = _Swiss();
  final backup = _Backup();
  final primary = SwissEphemeris(source: swiss);
  final other = AstronomyEphemeris(source: backup);
  for (final utc in instants) {
    primary.position(Body.mars, utc);
    other.position(Body.mars, utc);
  }
  expect(swiss.asked, hasLength(instants.length));
  expect(backup.asked, hasLength(instants.length));
  return (swiss.asked, backup.asked);
}

Future<EphemerisPort> _boundPort({
  required bool primary,
  required _Swiss swiss,
  required _Backup backup,
}) async {
  final container = ProviderContainer.test(
    overrides: await ephemerisOverrides(
      EphemerisDependencies(
        swissLoads: () => primary,
        prepareSwissData: () async => '/fake/ephe',
        openSwissSource: (_) => swiss,
        backupLoads: () => true,
        openBackupSource: () => backup,
      ),
    ),
  );
  return container.read(ephemerisPortProvider);
}

void main() {
  test('both sources use Universal Time for the same instants and the same TT '
      'otherwise', () {
    final (swiss, backup) = _askBoth(_instants);
    for (var i = 0; i < _instants.length; i++) {
      _expectSameTime(swiss[i], backup[i], _instants[i]);
    }
    // Both kinds are covered.
    expect(swiss.where((a) => a.utc != null), isNotEmpty);
    expect(swiss.where((a) => a.julianDayTt != null), isNotEmpty);
  });

  test('each leap step reaches both sources', () {
    for (final step in _table.steps.skip(1)) {
      final (swiss, backup) = _askBoth([
        step.from.subtract(_microsecond),
        step.from,
      ]);
      for (final (name, asked) in [('primary', swiss), ('backup', backup)]) {
        final seconds = (asked[1].julianDayTt! - asked[0].julianDayTt!) * 86400;
        expect(seconds, closeTo(1.000001, 0.001), reason: '$name ${step.from}');
      }
    }
  });

  test('either binding asks for the same time', () async {
    final swiss = _Swiss();
    final backup = _Backup();
    final primaryPort = await _boundPort(
      primary: true,
      swiss: swiss,
      backup: _Backup(),
    );
    final backupPort = await _boundPort(
      primary: false,
      swiss: _Swiss(),
      backup: backup,
    );
    // Startup's own calls, which fill the backup's Pluto cache (ZOD-WHL-021).
    backup.asked.clear();
    // Inside the supported range and the backup's own.
    final instants = [
      for (final utc in _instants)
        if (!utc.isBefore(DateTime.utc(1900)) &&
            !utc.isAfter(DateTime.utc(2100, 1, 1, 12)))
          utc,
    ];
    for (final utc in instants) {
      expect(primaryPort.position(Body.mars, utc), isA<EphemerisSuccess>());
      expect(backupPort.position(Body.mars, utc), isA<EphemerisSuccess>());
    }
    expect(swiss.asked, hasLength(instants.length));
    expect(backup.asked, hasLength(instants.length));
    for (var i = 0; i < instants.length; i++) {
      _expectSameTime(swiss.asked[i], backup.asked[i], instants[i]);
    }
  });
}
