// ZOD-EPH-004, ZOD-EPH-006: ACC-2 on a device. The astronomy-engine adapter,
// running the real C library through FFI, against JPL Horizons for all ten
// physical bodies at every instant of the shared reference dataset
// (ZOD-TST-001, horizons_reference.dart) within the Backup's covered range,
// 1899-12-31T12:00Z to 2100-01-01T12:00Z (61 instants), within one arcminute.
// Run on an Android device or emulator:
//   flutter test integration_test/astronomy_accuracy_test.dart -d <device>
//
// The adapter is always called with the reference UTC instant, through the
// production path. Horizons was asked at the Terrestrial Time of the app's one
// conversion, which from 1972 is the Backup's own too.
//
// LIMITS. From 1972 the reference TT comes from the shared conversion, so this
// gate cannot show an error in that conversion
// (packages/ephemeris_swiss/test/horizons_reference_time_test.dart covers it).
// Before 1972 the dataset's TT is the primary source's, and the Backup applies
// its own delta T, so those rows compare instants up to 1.21 seconds apart
// (about 0.7 arcseconds of Moon motion).
//
// The difference against Horizons asked at the same UTC instants as UT (the
// older fixture, astronomy_reference_longitudes.dart) is printed beside every
// body's result as information, with no threshold.
//
// The maximum error of every body is printed on its own line, so Moon and
// Pluto are never folded into one figure.
import 'dart:math' as math;

import 'package:astro_core/astro_core.dart';
import 'package:ephemeris_astronomy/ephemeris_astronomy.dart';
import 'package:ephemeris_astronomy/ephemeris_astronomy_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'astronomy_reference_longitudes.dart';
import 'support/backup_reference.dart';

/// The value every double of a hook's buffer holds before the shim runs.
const double _sentinel = 1234.5;

const _native = NativeBodyStateSource();

/// Smallest angle between two longitudes, in arcseconds.
double arcsecondsBetween(double a, double b) {
  var difference = (a - b).abs() % 360;
  if (difference > 180) difference = 360 - difference;
  return difference * 3600;
}

/// A source that counts the calls it forwards to the native source.
final class _CountingSource implements BodyStateSource {
  int calls = 0;

  @override
  BodyState bodyState(Body body, DateTime utc) {
    calls++;
    return _native.bodyState(body, utc);
  }

  @override
  BodyState bodyStateTt(Body body, double ttDaysSinceJ2000) {
    calls++;
    return _native.bodyStateTt(body, ttDaysSinceJ2000);
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final port = AstronomyEphemeris(source: _native);

  group('the comparison itself', () {
    test('rejects an error just above the tolerance', () {
      expect(
        arcsecondsBetween(10.0, 10.0 + 61 / 3600),
        greaterThan(backupToleranceArcseconds),
      );
    });

    test('accepts an error just below it, and wraps around 360', () {
      expect(
        arcsecondsBetween(10.0, 10.0 + 59 / 3600),
        lessThan(backupToleranceArcseconds),
      );
      expect(arcsecondsBetween(359.99, 0.01), closeTo(72, 1e-6));
    });
  });

  test('ACC-2 gate: all ten bodies, 61 instants, within 60 arcseconds of '
      'Horizons', () {
    // What this comparison is: the adapter is called with each reference UTC
    // instant through the production path; Horizons was asked at the TT of the
    // app's conversion (the primary source's own delta T before 1972).
    final rows = backupReference();
    expect(rows, hasLength(610));
    final worst = <String, ({double arcseconds, String utc})>{};
    for (final reference in rows) {
      final utc = DateTime.parse(reference.utc);
      final result = port.position(Body.fromJson(reference.body), utc);
      expect(result, isA<EphemerisSuccess>(), reason: reference.body);
      final difference = arcsecondsBetween(
        (result as EphemerisSuccess).position.longitude,
        reference.longitudeDegrees,
      );
      final previous = worst[reference.body];
      if (previous == null || difference > previous.arcseconds) {
        worst[reference.body] = (arcseconds: difference, utc: reference.utc);
      }
    }
    // Informational, not asserted, no threshold: the same adapter calls against
    // Horizons asked at the same UTC instants as UT.
    final worstUt = <String, ({double arcseconds, String utc})>{};
    for (final reference in astronomyReferenceLongitudes) {
      final utc = DateTime.parse(reference.utc);
      final result = port.position(Body.fromJson(reference.body), utc);
      expect(result, isA<EphemerisSuccess>(), reason: reference.body);
      final difference = arcsecondsBetween(
        (result as EphemerisSuccess).position.longitude,
        reference.longitudeDegrees,
      );
      final previous = worstUt[reference.body];
      if (previous == null || difference > previous.arcseconds) {
        worstUt[reference.body] = (arcseconds: difference, utc: reference.utc);
      }
    }
    for (final entry in worst.entries) {
      final ut = worstUt[entry.key]!;
      // ignore: avoid_print
      print(
        'ACC-2 ${entry.key.padRight(8)} max '
        '${entry.value.arcseconds.toStringAsFixed(3)} arcsec at '
        '${entry.value.utc}; UT-asked (informational) max '
        '${ut.arcseconds.toStringAsFixed(3)} arcsec at ${ut.utc}',
      );
    }
    expect(worst.keys.toSet(), hasLength(10));
    for (final entry in worst.entries) {
      expect(
        entry.value.arcseconds,
        lessThanOrEqualTo(backupToleranceArcseconds),
        reason: '${entry.key} at ${entry.value.utc}',
      );
    }
  });

  group('frame checks at the reference instants', () {
    final instants = {
      for (final r in astronomyReferenceLongitudes) DateTime.parse(r.utc),
    }.toList();

    test('Sun: the shim longitude agrees with Astronomy_SunPosition '
        'within 1 arcsecond', () {
      var worst = 0.0;
      for (final utc in instants) {
        final state = _native.bodyState(Body.sun, utc);
        expect(state.independentLongitude, isNotNull);
        worst = math.max(
          worst,
          arcsecondsBetween(state.longitude, state.independentLongitude!),
        );
      }
      // ignore: avoid_print
      print(
        'Sun frame check (SunPosition vs rotated GeoVector) worst: $worst arcsec',
      );
      expect(worst, lessThanOrEqualTo(1.0));
    });

    test(
      'Moon: the longitude and atan2 of the Moon position agree within '
      '1e-9 degrees (a regression check, not an independent frame check)',
      () {
        var worst = 0.0;
        for (final utc in instants) {
          final state = _native.bodyState(Body.moon, utc);
          final fromVector = math.atan2(state.y, state.x) * 180 / math.pi;
          worst = math.max(
            worst,
            arcsecondsBetween(state.longitude, fromVector) / 3600,
          );
        }
        // ignore: avoid_print
        print('Moon position/longitude consistency worst: $worst deg');
        expect(worst, lessThanOrEqualTo(1e-9));
      },
    );
  });

  group('the production call path and its buffer', () {
    final utc = DateTime.utc(2026, 11, 21, 6);

    test('every body: status 0, out[0..7] written, the guard untouched', () {
      for (final body in shimBodyIds.keys) {
        final result = _native.rawBufferForTesting(body, utc, guardDoubles: 4);
        expect(result.status, 0, reason: '$body');
        expect(result.buffer, hasLength(bodyStateLength + 4), reason: '$body');
        for (var i = 0; i < bodyStateLength; i++) {
          expect(
            result.buffer[i],
            isNot(_sentinel),
            reason: '$body element $i was not written',
          );
        }
        // out[7]: finite for the Sun only, NaN for every other body.
        expect(
          result.buffer[7].isNaN,
          body != Body.sun,
          reason: '$body out[7] is ${result.buffer[7]}',
        );
        for (var i = bodyStateLength; i < result.buffer.length; i++) {
          // A guard of four doubles detects only an overrun of four or fewer.
          expect(
            result.buffer[i],
            _sentinel,
            reason: '$body guard element $i was overwritten',
          );
        }
      }
    });

    test('an invalid shim id returns non-zero and writes nothing', () {
      for (final id in [-1, 10]) {
        final result = _native.rawBufferForTesting(
          Body.sun,
          utc,
          guardDoubles: 4,
          shimIdOverride: id,
        );
        expect(result.status, isNot(0), reason: 'id $id');
        expect(
          result.buffer.every((v) => v == _sentinel),
          isTrue,
          reason: 'id $id wrote into the buffer: ${result.buffer}',
        );
      }
    });

    test('a non-UTC DateTime and Body.node throw ArgumentError', () {
      expect(
        () => _native.bodyState(Body.sun, DateTime(2000)),
        throwsArgumentError,
      );
      expect(() => _native.bodyState(Body.node, utc), throwsArgumentError);
    });
  });

  test(
    'out of range: OutOfCoveredRange and the native source is not called',
    () {
      final counting = _CountingSource();
      final guarded = AstronomyEphemeris(source: counting);
      final result = guarded.position(Body.sun, DateTime.utc(1899, 12, 30));
      expect(result, isA<OutOfCoveredRange>());
      expect(counting.calls, 0);
    },
  );
}
