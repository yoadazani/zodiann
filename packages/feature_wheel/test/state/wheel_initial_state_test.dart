// ZOD-WHL-023: the state the wheel has when it is first created (WH-14).
import 'package:astro_core/astro_core.dart' show Body, normalizeDegrees;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;

import '../support/fake_port.dart';
import '../support/test_moment.dart';

void main() {
  late DateTime clock;

  ProviderContainer containerWith(FakePort? port) {
    final c = ProviderContainer(
      overrides: [
        wheelClockProvider.overrideWithValue(() => clock),
        wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
        if (port != null) wheelEphemerisProvider.overrideWithValue(port),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() => clock = testMoment);

  test('a fresh state shows now with the Sun under the pointer', () {
    final c = containerWith(FakePort(longitudes: {Body.sun: 200.25}));
    final state = c.read(wheelStateProvider);
    expect(state.moment, testMoment);
    expect(state.pointerLongitude, 200.25);
    expect(state.playing, isFalse);
    expect(state.dragMode, WheelDragMode.rotateWheel);
  });

  test('the Sun is read at the clock\'s moment', () {
    final c = containerWith(FakePort());
    final day = testMoment.difference(DateTime.utc(2026)).inHours / 24;
    expect(
      c.read(wheelStateProvider).pointerLongitude,
      normalizeDegrees(Body.sun.index * 10 + day),
    );
  });

  testWidgets('opening starts no animation and no timer', (tester) async {
    final c = containerWith(FakePort(longitudes: {Body.sun: 200.25}));
    c.read(wheelStateProvider);
    expect(tester.binding.transientCallbackCount, 0);
  });

  test(
    'a Sun with no position leaves the pointer at 0 and the moment at now',
    () {
      final c = containerWith(FakePort(failing: {Body.sun}));
      final state = c.read(wheelStateProvider);
      expect(state.pointerLongitude, 0);
      expect(state.moment, testMoment);
    },
  );

  test('a later clock does not change an existing state', () {
    final c = containerWith(FakePort(longitudes: {Body.sun: 200.25}));
    final first = c.read(wheelStateProvider);
    clock = testMoment.add(const Duration(days: 3));
    expect(c.read(wheelStateProvider), first);
  });

  test('an unbound source still throws', () {
    final c = containerWith(null);
    expect(() => c.read(wheelStateProvider), throwsA(anything));
  });
}
