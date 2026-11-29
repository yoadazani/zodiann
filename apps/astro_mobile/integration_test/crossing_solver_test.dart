// ZOD-CRS-002: the degree-crossing search against the production port (Swiss
// Ephemeris behind the product-range guard).
//
// Run only under the no-data-loss rules of
// docs/superpowers/specs/2026-11-29-zod-crs-002-crossing-solver-design.md,
// section 9: build it with the `zodiannDeviceTest` Gradle property, which gives
// the APK its own application id, and install and start that with adb. No
// Flutter tool command touches the device.
//
// Expected values:
// * the three Mercury crossings of 40 degrees in 2023 lie in the minutes found
//   by the one-minute scan of docs/spikes/ZOD-CRS-001-station-scan.md
//   (`mercury2023.txt`), which is independent of the solver and uses the same
//   library;
// * every crossing is checked against the port's own longitude (T-CRS-1);
// * no whole degree lies in a time step from 1900 to 2100 (ZOD-CRS-001).
import 'package:astro_core/astro_core.dart';
import 'package:ephemeris_swiss/ephemeris_swiss.dart';
import 'package:ephemeris_swiss/ephemeris_swiss_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/swiss_data.dart';

/// CRS-A3's 0.01 arcseconds, in degrees.
const _tolerance = 0.01 / 3600;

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

  double longitudeAt(Body body, DateTime utc) {
    final result = port.position(body, utc);
    expect(result, isA<EphemerisSuccess>(), reason: '${body.name} $utc');
    return (result as EphemerisSuccess).position.longitude;
  }

  List<CrossingEvent> search(
    Body body,
    DateTime from,
    DateTime to, {
    Set<int>? degrees,
  }) {
    final split = splitIntoSegments(port, body, UtcRange(from, to));
    expect(split, isA<SegmentSplitSuccess>(), reason: '${body.name} $split');
    final result = findDegreeCrossings(
      port,
      split as SegmentSplitSuccess,
      degrees: degrees,
    );
    expect(result, isA<CrossingSearchSuccess>(), reason: '$result');
    return (result as CrossingSearchSuccess).events;
  }

  /// Requires crossings only, each on its degree. Returns the largest deviation
  /// in arcseconds.
  double checkCrossings(Body body, List<CrossingEvent> events) {
    var largest = 0.0;
    for (final event in events) {
      if (event is! DegreeCrossing) fail('${body.name}: $event');
      final deviation = signedDegreesBetween(
        event.degree.toDouble(),
        longitudeAt(body, event.timeUtc),
      ).abs();
      if (deviation > _tolerance) {
        fail('${body.name}: $event is ${deviation * 3600}" off');
      }
      if (deviation * 3600 > largest) largest = deviation * 3600;
    }
    return largest;
  }

  List<CrossingEvent> mercuryAt40(DateTime to) =>
      search(Body.mercury, DateTime.utc(2023, 3, 25), to, degrees: {40});

  test('ZOD-CRS-001 criterion 1: Mercury crosses 40 degrees three times in '
      '2023', () {
    final events = mercuryAt40(DateTime.utc(2023, 6, 10));

    expect(events, hasLength(3));
    expect(
      [for (final event in events) event.retrograde],
      [false, true, false],
    );
    final minutes = [
      DateTime.utc(2023, 4, 10, 21, 8),
      DateTime.utc(2023, 5, 4, 0, 57),
      DateTime.utc(2023, 5, 25, 18, 7),
    ];
    for (var i = 0; i < 3; i++) {
      // ignore: avoid_print
      print('MERCURY 40: ${events[i]}');
      expect(events[i].instant.isAfter(minutes[i]), isTrue);
      expect(
        events[i].instant.isAfter(minutes[i].add(const Duration(minutes: 1))),
        isFalse,
      );
    }
    checkCrossings(Body.mercury, events);
  });

  test('T-CRS-1: every body over 2023', () {
    for (final body in Body.values) {
      final to = body == Body.moon ? DateTime.utc(2023, 2) : DateTime.utc(2024);
      final watch = Stopwatch()..start();
      final events = search(body, DateTime.utc(2023), to);
      final milliseconds = watch.elapsedMilliseconds;
      final largest = checkCrossings(body, events);
      // ignore: avoid_print
      print(
        'CROSSINGS ${body.name}: ${events.length} in $milliseconds ms, '
        'largest deviation ${largest.toStringAsFixed(4)}"',
      );
      expect(events, isNotEmpty, reason: body.name);
    }
  }, timeout: const Timeout(Duration(minutes: 10)));

  test('no failure over the supported range', () {
    // The longest range the product asks for.
    const chunk = Duration(days: 3660);
    final whole = <(DateTime, DateTime)>[
      for (
        var from = SupportedDateRange.start;
        from.isBefore(SupportedDateRange.end);
        from = from.add(chunk)
      )
        (
          from,
          from.add(chunk).isAfter(SupportedDateRange.end)
              ? SupportedDateRange.end
              : from.add(chunk),
        ),
    ];
    // The Moon over its first, a middle and its last period: the middle one
    // holds the 1972 step and the first leap seconds.
    final middle = DateTime.utc(1969);
    final moon = [whole.first, (middle, middle.add(chunk)), whole.last];

    for (final body in Body.values) {
      var found = 0;
      var largest = 0.0;
      final watch = Stopwatch()..start();
      for (final (from, to) in body == Body.moon ? moon : whole) {
        final events = search(body, from, to);
        final deviation = checkCrossings(body, events);
        if (deviation > largest) largest = deviation;
        found += events.length;
      }
      // ignore: avoid_print
      print(
        'SUPPORTED ${body.name}: $found crossings in '
        '${watch.elapsedMilliseconds} ms, largest deviation '
        '${largest.toStringAsFixed(4)}"',
      );
      expect(found, greaterThan(0), reason: body.name);
    }
  }, timeout: const Timeout(Duration(minutes: 30)));

  test('no jump and no failure at the time steps', () {
    for (final body in Body.values) {
      for (final (from, to) in [
        (DateTime.utc(1971, 12, 30), DateTime.utc(1972, 1, 3)),
        (DateTime.utc(2016, 12, 30), DateTime.utc(2017, 1, 3)),
      ]) {
        checkCrossings(body, search(body, from, to));
      }
    }
  });

  test('a range ending at a Mercury moment', () {
    final first = mercuryAt40(DateTime.utc(2023, 6, 10)).first.instant;

    final events = mercuryAt40(first);

    final reached = longitudeAt(Body.mercury, first) >= 40;
    expect(events, hasLength(reached ? 1 : 0));
    checkCrossings(Body.mercury, events);
  });
}
