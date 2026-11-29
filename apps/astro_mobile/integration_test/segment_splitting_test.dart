// ZOD-CRS-001: segment splitting against the production port (Swiss Ephemeris
// behind the product-range guard). Run on an Android device or emulator:
//   flutter test integration_test/segment_splitting_test.dart -d <device>
//
// Expected values (docs/spikes/ZOD-CRS-001-station-scan.md):
// * the Mercury stations of 2023 are fitted to JPL Horizons longitudes
//   (section 7), independent of the library;
// * the Neptune reversal of 1920 is the one measured in section 4;
// * the boundary counts and margins come from the host scans (sections 1 and 8):
//   the same library, found by a walk independent of the algorithm.
import 'package:astro_core/astro_core.dart';
import 'package:ephemeris_swiss/ephemeris_swiss.dart';
import 'package:ephemeris_swiss/ephemeris_swiss_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/swiss_data.dart';

/// The widest gap between the zero of the speed and the true turning point,
/// the 1972 time step's width and the ignored reversal size, in degrees.
const _turningPointLimit = 0.0011 / 3600;
const _timeStepLimit = 0.027 / 3600;
const _negligibleReversal = 0.01 / 3600;

/// Stationary points and full-revolution boundaries from 1900 through 2100.
const _supportedRangeCounts = {
  Body.sun: (0, 201),
  Body.mercury: (1266, 0),
  Body.venus: (252, 125),
  Body.mars: (188, 93),
  Body.jupiter: (368, 0),
  Body.saturn: (388, 0),
  Body.uranus: (398, 0),
  Body.neptune: (400, 0),
  Body.pluto: (400, 0),
  Body.node: (0, 10),
};

double _fromWholeDegree(double longitude) =>
    (longitude - longitude.roundToDouble()).abs();

/// The invariants of a split, checked without the app's test support. Returns the
/// number of samples.
int _checkSplit(SegmentSplitSuccess result, String name) {
  var count = 0;
  final segments = result.segments;
  for (var i = 0; i < segments.length; i++) {
    final segment = segments[i];
    final samples = segment.samples;
    final boundary = segment.closingBoundary;
    var travel = 0.0;
    count += samples.length;
    for (var j = 0; j < samples.length; j++) {
      final sample = samples[j];
      final where = '$name segment $i at ${sample.timeUtc}';
      if (j > 0) {
        if (!sample.timeUtc.isAfter(samples[j - 1].timeUtc)) {
          fail('$where: instants do not increase');
        }
        final motion = signedDegreesBetween(
          samples[j - 1].longitude,
          sample.longitude,
        );
        if (motion.abs() > 0.7 + _negligibleReversal) {
          fail('$where: moved $motion degrees');
        }
        travel += segment.retrograde ? -motion : motion;
      }
      final closingStation =
          boundary is StationaryBoundary && j == samples.length - 1;
      if (!closingStation && sample.isRetrograde != segment.retrograde) {
        fail('$where: direction differs from the segment');
      }
    }
    if (travel >= 360) fail('$name segment $i: travelled $travel degrees');
    if (boundary == null) continue;
    final next = segments[i + 1];
    if (next.start.timeUtc != boundary.timeUtc) {
      fail('$name segment $i: the next one does not start at the boundary');
    }
    final turns = boundary is StationaryBoundary;
    if ((next.retrograde != segment.retrograde) != turns) {
      fail('$name segment $i: wrong direction after $boundary');
    }
  }
  return count;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final binding = SwissEphemerisBinding();
  final EphemerisPort port = SupportedRangeEphemeris(
    SwissEphemeris(source: NativeSwissCalculationSource(binding)),
  );

  setUpAll(() async {
    final data = await installTestSwissData();
    binding.setEphePath(data.path);
  });

  SegmentSplitSuccess split(Body body, DateTime from, DateTime to) {
    final result = splitIntoSegments(port, body, UtcRange(from, to));
    expect(result, isA<SegmentSplitSuccess>(), reason: '${body.name} $result');
    return result as SegmentSplitSuccess;
  }

  EclipticPosition position(Body body, DateTime utc) {
    final result = port.position(body, utc);
    expect(result, isA<EphemerisSuccess>(), reason: '${body.name} $utc');
    return (result as EphemerisSuccess).position;
  }

  SegmentSplitSuccess mercury2023() =>
      split(Body.mercury, DateTime.utc(2023, 3, 25), DateTime.utc(2023, 6, 10));

  test('Mercury 2023: three segments around a degree passed three times', () {
    final result = mercury2023();
    _checkSplit(result, 'mercury 2023');

    expect(
      [for (final segment in result.segments) segment.retrograde],
      [false, true, false],
    );
    final expected = [
      (DateTime.utc(2023, 4, 21, 8, 34, 56), 45.621300),
      (DateTime.utc(2023, 5, 15, 3, 16, 43), 35.849769),
    ];
    final stations = result.stationaryPoints;
    expect(stations, hasLength(2));
    for (var i = 0; i < 2; i++) {
      final (instant, longitude) = expected[i];
      final offset = stations[i].timeUtc.difference(instant);
      // ignore: avoid_print
      print(
        'station ${stations[i].timeUtc.toIso8601String()} '
        '${stations[i].longitude.toStringAsFixed(6)}: '
        '${offset.inSeconds} s from Horizons',
      );
      expect(offset.abs(), lessThanOrEqualTo(const Duration(seconds: 60)));
      expect(stations[i].longitude, closeTo(longitude, 0.0003));
    }
    for (final segment in result.segments) {
      var straddles = 0;
      for (var i = 1; i < segment.samples.length; i++) {
        if ((segment.samples[i - 1].longitude < 40) !=
            (segment.samples[i].longitude < 40)) {
          straddles++;
        }
      }
      expect(straddles, 1);
    }
  });

  test('Mercury 2023: no segment turns inside', () {
    final result = mercury2023();
    const step = Duration(minutes: 10);
    bool nearStation(DateTime t) => result.stationaryPoints.any(
      (station) => station.timeUtc.difference(t).abs() <= step,
    );

    var checked = 0;
    for (final segment in result.segments) {
      for (
        var t = segment.start.timeUtc;
        !t.add(step).isAfter(segment.end.timeUtc);
        t = t.add(step)
      ) {
        final later = t.add(step);
        if (nearStation(t) || nearStation(later)) continue;
        final here = position(Body.mercury, t);
        final motion = signedDegreesBetween(
          here.longitude,
          position(Body.mercury, later).longitude,
        );
        checked++;
        expect(here.speed < 0, segment.retrograde, reason: 'speed at $t');
        expect(motion < 0, segment.retrograde, reason: 'motion from $t');
      }
    }
    expect(checked, greaterThan(10000));
  });

  test('Neptune behind the Sun, 1920: the reversal is ignored', () {
    final inside = position(Body.neptune, DateTime.utc(1920, 8, 3, 23, 31, 18));
    expect(inside.speed, lessThan(0), reason: 'the reversal must exist');
    expect(
      _fromWholeDegree(inside.longitude),
      greaterThan(_negligibleReversal),
      reason: 'why the reversal is ignored',
    );

    // The first range's daily grid lands inside the reversal; the second's
    // misses it.
    for (final (from, to) in [
      (DateTime.utc(1920, 7, 2, 23, 31), DateTime.utc(1920, 9, 1, 23, 31)),
      (DateTime.utc(1920, 7, 1), DateTime.utc(1920, 9, 1)),
    ]) {
      final result = split(Body.neptune, from, to);

      _checkSplit(result, 'neptune from $from');
      expect(result.boundaries, isEmpty, reason: 'from $from');
      expect(result.segments.single.retrograde, isFalse, reason: 'from $from');
    }
  });

  test('boundary counts over the supported range equal the host scan', () {
    final moonStart = DateTime.utc(2000);
    final cases = [
      for (final MapEntry(key: body, value: counts)
          in _supportedRangeCounts.entries)
        (body, SupportedDateRange.start, SupportedDateRange.end, counts),
      (
        Body.moon,
        moonStart,
        moonStart.add(const Duration(days: 3660)),
        (0, 133),
      ),
    ];
    final failures = <String>[];
    for (final (body, from, to, (stations, revolutions)) in cases) {
      final watch = Stopwatch()..start();
      final result = split(body, from, to);
      final milliseconds = watch.elapsedMilliseconds;
      final samples = _checkSplit(result, body.name);
      final points = result.stationaryPoints;
      final cuts = result.boundaries.whereType<FullRevolutionBoundary>();
      var closest = double.infinity;
      for (final point in points) {
        final distance = _fromWholeDegree(point.longitude);
        if (distance < closest) closest = distance;
      }
      final years = to.difference(from).inDays / 365.25;
      // ignore: avoid_print
      print(
        'SPLIT ${body.name}: $samples samples, ${points.length} stationary, '
        '${cuts.length} revolutions, '
        '${(milliseconds / years).toStringAsFixed(1)} ms per year, '
        'closest station to a whole degree '
        '${(closest * 3600).toStringAsFixed(4)}"',
      );
      if (points.length != stations || cuts.length != revolutions) {
        failures.add(
          '${body.name}: ${points.length} stationary and ${cuts.length} '
          'revolutions, expected $stations and $revolutions',
        );
      }
      if (closest <= _turningPointLimit) {
        failures.add(
          '${body.name}: a station within the turning-point limit of a degree',
        );
      }
    }
    expect(failures, isEmpty, reason: failures.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 20)));

  test('no whole degree lies in the 1972 time step', () {
    for (final body in Body.values) {
      if (body == Body.node) continue;
      final longitude = position(body, DateTime.utc(1972)).longitude;

      expect(
        _fromWholeDegree(longitude),
        greaterThan(_timeStepLimit),
        reason: body.name,
      );
    }
  });
}
