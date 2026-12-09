import 'package:astro_core/astro_core.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_port.dart';

void main() {
  final moment = DateTime.utc(2026, 1, 11);

  /// The results for the bodies of [longitudes] only.
  Map<Body, EphemerisResult> only(Map<Body, double> longitudes) {
    final all = computeWheelPositions(FakePort(longitudes: longitudes), moment);
    return {for (final body in longitudes.keys) body: all[body]!};
  }

  group('computeWheelPositions', () {
    test('covers every body, asking the port once each', () {
      final port = FakePort();
      final results = computeWheelPositions(port, moment);
      expect(results.keys.toSet(), Body.values.toSet());
      expect(port.calls, Body.values.length);
    });

    test('a failure stays in the results', () {
      final results = computeWheelPositions(
        FakePort(failing: {Body.moon}),
        moment,
      );
      expect(results[Body.moon], isA<OutsideSupportedRange>());
      expect(results[Body.sun], isA<EphemerisSuccess>());
    });
  });

  group('wheelLongitudes and wheelMarkers', () {
    final results = computeWheelPositions(
      FakePort(failing: {Body.moon}),
      moment,
    );

    test('longitudes hold only the successes', () {
      final longitudes = wheelLongitudes(results);
      expect(longitudes.containsKey(Body.moon), isFalse);
      expect(longitudes[Body.sun], 10);
      expect(longitudes[Body.mercury], 30);
      expect(longitudes.length, Body.values.length - 1);
    });

    test('markers are in Body order at the true longitude, spread apart', () {
      // FakePort puts bodies 10 degrees apart, closer than 11, so they spread.
      final longitudes = wheelLongitudes(results);
      final markers = wheelMarkers(results, separation: 11);
      expect(markers.map((m) => m.body).toList(), [
        for (final b in Body.values)
          if (b != Body.moon) b,
      ]);
      for (final m in markers) {
        expect(m.longitude, longitudes[m.body]);
      }
      final shown = markers.map((m) => m.displayLongitude).toList()..sort();
      for (var i = 0; i < shown.length; i++) {
        final next = shown[(i + 1) % shown.length];
        expect((next - shown[i] + 360) % 360, greaterThanOrEqualTo(11));
      }
    });

    test('close bodies: longitude is untouched, displayLongitude moves', () {
      final markers = wheelMarkers(
        only({Body.sun: 100, Body.moon: 102}),
        separation: 11,
      );
      expect(markers.map((m) => m.longitude).toList(), [100, 102]);
      final gap = markers[1].displayLongitude - markers[0].displayLongitude;
      expect(gap.abs(), greaterThanOrEqualTo(11));
    });

    test('far-apart bodies stay identical', () {
      final markers = wheelMarkers(
        only({Body.mars: 138.45, Body.pluto: 302.87}),
        separation: 11,
      );
      for (final m in markers) {
        expect(m.displayLongitude, m.longitude);
      }
    });

    test('a marker takes its motion from the speed', () {
      final markers = wheelMarkers(
        computeWheelPositions(
          FakePort(
            failing: {Body.moon},
            speeds: {Body.mercury: -0.5, Body.venus: 0, Body.node: -0.05},
          ),
          moment,
        ),
        separation: 11,
      );
      final motions = {for (final m in markers) m.body: m.motion};
      expect(motions[Body.sun], BodyMotion.direct);
      expect(motions[Body.mercury], BodyMotion.retrograde);
      expect(motions[Body.venus], BodyMotion.direct);
      expect(motions[Body.node], BodyMotion.meanRetrograde);
      expect(motions.containsKey(Body.moon), isFalse);
    });

    test('failed bodies are listed in Body order', () {
      final failed = wheelFailedBodies(
        computeWheelPositions(
          FakePort(failing: {Body.pluto, Body.moon}),
          moment,
        ),
      );
      expect(failed, [Body.moon, Body.pluto]);
    });
  });

  group('WheelPositionsCache', () {
    test('the same port and moment give the same object, no new calls', () {
      final port = FakePort();
      final cache = WheelPositionsCache();
      final a = cache.resolve(port, moment);
      final calls = port.calls;
      final b = cache.resolve(port, DateTime.utc(2026, 1, 11));
      expect(identical(a, b), isTrue);
      expect(port.calls, calls);
    });

    test('a new moment recomputes once per body', () {
      final port = FakePort();
      final cache = WheelPositionsCache()..resolve(port, moment);
      final calls = port.calls;
      cache.resolve(port, moment.add(const Duration(days: 1)));
      expect(port.calls, calls + Body.values.length);
    });

    test('a new port recomputes', () {
      final cache = WheelPositionsCache();
      final first = FakePort();
      final second = FakePort();
      cache.resolve(first, moment);
      cache.resolve(second, moment);
      expect(second.calls, Body.values.length);
    });
  });

  test('the unbound port provider fails loudly, naming bootstrapOverrides', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(
      () => container.read(wheelEphemerisProvider),
      throwsA(
        predicate((Object e) => e.toString().contains('bootstrapOverrides')),
      ),
    );
  });

  group('sunLongitudeAt', () {
    test('is the Sun\'s longitude from the port, with one call', () {
      final port = FakePort(longitudes: {Body.sun: 123.5});
      expect(sunLongitudeAt(port, moment), 123.5);
      expect(port.calls, 1);
    });

    test('is null when the Sun has no position', () {
      expect(sunLongitudeAt(FakePort(failing: {Body.sun}), moment), isNull);
    });

    test('asks for the given instant', () {
      final port = FakePort();
      expect(
        sunLongitudeAt(port, moment.add(const Duration(days: 2))),
        isNot(sunLongitudeAt(port, moment)),
      );
    });
  });
}
