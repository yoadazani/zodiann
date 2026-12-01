// ZOD-EPH-006: the astronomy-engine backup's two time paths on the real shim.
// Run on an Android phone as part of backup_suite_test.dart.
//
// * Universal Time (before 1972): the library's own delta T, pinned to the
//   host-generated table astronomy_ut_path_time.dart.
// * Terrestrial Time (from 1972): the app's conversion, which the shim keeps
//   exactly while it solves the library time that its light-time back-dating
//   uses.
import 'dart:math' as math;

import 'package:astro_core/astro_core.dart';
import 'package:ephemeris_astronomy/ephemeris_astronomy.dart';
import 'package:ephemeris_astronomy/ephemeris_astronomy_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'astronomy_ut_path_time.dart';

/// The value every double of a hook's buffer holds before the shim runs.
const double _sentinel = 1234.5;

const _native = NativeBodyStateSource();

/// The ten bodies the shim computes.
final _bodies = shimBodyIds.keys.toList();

const _microsecond = Duration(microseconds: 1);

/// The years at which the library's delta T polynomials join, as days since
/// J2000 UT.
final _joinDays = [
  for (final year in [1900, 1920, 1941, 1961, 1986, 2005, 2050])
    (year - 2000) * 365.24217 + 14,
];

bool _nearJoin(DateTime utc) {
  final days = daysSinceJ2000(utc);
  return _joinDays.any((join) => (days - join).abs() < 1);
}

/// Every 97 days from 1900 to 2099, and one microsecond before, at and after
/// every leap step (1972 the first) and the table's validity end; none within a
/// day of a delta T join.
List<DateTime> _instants() {
  final table = LeapSecondTable.bundled;
  final last = DateTime.utc(2099, 12, 31);
  return [
    for (
      var t = DateTime.utc(1900);
      !t.isAfter(last);
      t = t.add(const Duration(days: 97))
    )
      t,
    for (final edge in [
      for (final step in table.steps) step.from,
      table.validUntil,
    ])
      for (final t in [
        edge.subtract(_microsecond),
        edge,
        edge.add(_microsecond),
      ])
        t,
  ].where((t) => !_nearJoin(t)).toList();
}

/// The TT, in days since J2000, of the app's conversion at [utc], which must be
/// one the conversion gives in Terrestrial Time.
double _conversionTt(DateTime utc) {
  final time = ephemerisTimeFor(utc) as TerrestrialTime;
  return daysSinceJ2000(utc.add(time.ttMinusUtc));
}

double _length(double x, double y, double z) =>
    math.sqrt(x * x + y * y + z * z);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final port = AstronomyEphemeris(source: _native);

  test('the TT entry equals the UT entry at the same library time, for every '
      'body: the planets\' back-dating follows the TT', () {
    final instants = _instants();
    expect(instants.length, greaterThan(700));
    var worstDegrees = 0.0, worstPosition = 0.0, worstVelocity = 0.0;
    for (final utc in instants) {
      final tt = _native.timeForTesting(utc)[1];
      for (final body in _bodies) {
        final a = _native.bodyState(body, utc);
        final b = _native.bodyStateTt(body, tt);
        var degrees = (a.longitude - b.longitude).abs();
        if (degrees > 180) degrees = 360 - degrees;
        worstDegrees = math.max(worstDegrees, degrees);
        final position =
            _length(a.x - b.x, a.y - b.y, a.z - b.z) / _length(a.x, a.y, a.z);
        worstPosition = math.max(worstPosition, position);
        final velocity =
            _length(a.vx - b.vx, a.vy - b.vy, a.vz - b.vz) /
            _length(a.vx, a.vy, a.vz);
        worstVelocity = math.max(worstVelocity, velocity);
      }
    }
    // ignore: avoid_print
    print(
      'TIMEPATH ${instants.length} instants: longitude $worstDegrees deg, '
      'position $worstPosition, velocity $worstVelocity (relative)',
    );
    expect(worstDegrees, lessThanOrEqualTo(1e-8));
    expect(worstPosition, lessThanOrEqualTo(1e-9));
    expect(worstVelocity, lessThanOrEqualTo(1e-9));
  });

  test('the TT path keeps exactly the TT it is given, across the delta T gap '
      'of January 1986 too', () {
    // The middle of the 9.9 ms of TT that no library UT reaches.
    const gap = -5099.39038 + 54.8728 / 86400;
    final values = [
      for (final utc in _instants())
        if (ephemerisTimeFor(utc) is TerrestrialTime) _conversionTt(utc),
      for (var k = -100; k <= 100; k++) gap + k * 5e-9,
    ];
    expect(values.length, greaterThan(500));
    for (final tt in values) {
      final out = _native.timeTtForTesting(tt);
      expect(out[1], closeTo(tt, 1e-9), reason: 'TT days $tt');
      expect(
        (tt - out[0]) * 86400,
        inInclusiveRange(30, 210),
        reason: 'delta T at TT days $tt',
      );
    }
  });

  test('before 1972 the UT path is the recorded one', () {
    expect(astronomyUtPathTimes, hasLength(22));
    for (final entry in astronomyUtPathTimes) {
      final time = _native.timeForTesting(DateTime.parse(entry.utc));
      expect(time[0], closeTo(entry.utDays, 1e-9), reason: entry.utc);
      // 1 millisecond in days.
      expect(time[1], closeTo(entry.ttDays, 1 / 86400000), reason: entry.utc);
    }
  });

  test('from 1972 the adapter calculates at the shared conversion', () {
    final instants = [
      DateTime.utc(1972),
      DateTime.utc(2027, 6, 28),
      DateTime.utc(2099, 12, 31, 23, 59, 59),
    ];
    for (final utc in instants) {
      for (final body in _bodies) {
        final result = port.position(body, utc);
        expect(result, isA<EphemerisSuccess>(), reason: '${body.name} $utc');
        expect(
          (result as EphemerisSuccess).position.longitude,
          _native.bodyStateTt(body, _conversionTt(utc)).longitude,
          reason: '${body.name} $utc',
        );
      }
    }
    // Not the old path: by 2099 the library's delta T is more than two minutes
    // from the conversion.
    final far = instants.last;
    final shared =
        (port.position(Body.moon, far) as EphemerisSuccess).position.longitude;
    var degrees = (shared - _native.bodyState(Body.moon, far).longitude).abs();
    if (degrees > 180) degrees = 360 - degrees;
    expect(degrees * 3600, greaterThan(60));
  });

  test('the ends of the range succeed, one on each path, and the node with '
      'them', () {
    for (final utc in [
      DateTime.utc(1899, 12, 31, 12),
      DateTime.utc(2100, 1, 1, 12),
    ]) {
      expect(port.position(Body.sun, utc), isA<EphemerisSuccess>());
      expect(
        port.position(Body.node, utc),
        EphemerisSuccess(port.meanAscendingNode(utc)),
      );
    }
  });

  group('the TT entry refuses what it cannot compute', () {
    void expectRefused(({int status, List<double> buffer}) result) {
      expect(result.status, isNot(0));
      expect(
        result.buffer.every((v) => v == _sentinel),
        isTrue,
        reason: 'wrote into the buffer: ${result.buffer}',
      );
    }

    test('an invalid shim id returns non-zero and writes nothing', () {
      for (final id in [-1, 10]) {
        expectRefused(
          _native.rawBufferTtForTesting(
            Body.sun,
            0,
            guardDoubles: 4,
            shimIdOverride: id,
          ),
        );
      }
    });

    test('a TT that is not finite writes nothing and throws StateError', () {
      expectRefused(
        _native.rawBufferTtForTesting(Body.sun, double.nan, guardDoubles: 4),
      );
      expect(() => _native.bodyStateTt(Body.sun, double.nan), throwsStateError);
    });

    test('Body.node throws ArgumentError', () {
      expect(() => _native.bodyStateTt(Body.node, 0), throwsArgumentError);
    });

    test('a good call writes its doubles and no guard double', () {
      final state = _native.rawBufferTtForTesting(Body.sun, 0, guardDoubles: 4);
      expect(state.status, 0);
      for (var i = 0; i < bodyStateLength; i++) {
        expect(state.buffer[i], isNot(_sentinel), reason: 'element $i');
      }
      for (var i = bodyStateLength; i < state.buffer.length; i++) {
        expect(state.buffer[i], _sentinel, reason: 'guard element $i');
      }
      final time = _native.timeTtForTesting(0, guardDoubles: 4);
      expect(time, hasLength(timeStateLength + 4));
      for (var i = 0; i < timeStateLength; i++) {
        expect(time[i], isNot(_sentinel), reason: 'element $i');
      }
      for (var i = timeStateLength; i < time.length; i++) {
        expect(time[i], _sentinel, reason: 'guard element $i');
      }
    });
  });
}
