import 'package:astro_core/astro_core.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_port.dart';

void main() {
  final moment = DateTime.utc(2026, 1, 11);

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

    test('markers are in Body order at the true longitude', () {
      final markers = wheelMarkers(wheelLongitudes(results));
      expect(markers.map((m) => m.body).toList(), [
        for (final b in Body.values)
          if (b != Body.moon) b,
      ]);
      for (final m in markers) {
        expect(m.displayLongitude, m.longitude);
      }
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
}
