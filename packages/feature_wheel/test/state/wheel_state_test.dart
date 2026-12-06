import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show DeviceTimeZone;

import '../support/test_moment.dart';

void main() {
  ProviderContainer make() {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    return container;
  }

  double read(ProviderContainer c) =>
      c.read(wheelStateProvider).pointerLongitude;

  void set(ProviderContainer c, double v) =>
      c.read(wheelStateProvider.notifier).setPointerLongitude(v);

  test('the pointer starts at 0°', () {
    expect(read(make()), 0);
  });

  test('longitudes are normalised into [0, 360)', () {
    final c = make();
    set(c, -10);
    expect(read(c), 350);
    set(c, 360);
    expect(read(c), 0);
    set(c, 725);
    expect(read(c), 5);
    set(c, -1e-15);
    expect(read(c), 0, reason: 'never 360');
  });

  test('a change notifies, the same value does not', () {
    final c = make();
    var notified = 0;
    c.listen(wheelStateProvider, (_, _) => notified++);
    set(c, 42);
    expect(notified, 1);
    set(c, 42);
    expect(notified, 1);
    set(c, 402);
    expect(notified, 1, reason: '402 normalises to 42');
  });

  test('NaN and infinity throw and leave the state unchanged', () {
    final c = make();
    set(c, 42);
    expect(() => set(c, double.nan), throwsArgumentError);
    expect(() => set(c, double.infinity), throwsArgumentError);
    expect(read(c), 42);
  });

  test('WheelState has value equality', () {
    expect(
      WheelState(moment: testMoment, pointerLongitude: 3),
      WheelState(moment: testMoment, pointerLongitude: 3),
    );
    expect(
      WheelState(moment: testMoment, pointerLongitude: 3).hashCode,
      WheelState(moment: testMoment, pointerLongitude: 3).hashCode,
    );
    expect(
      WheelState(moment: testMoment, pointerLongitude: 3),
      isNot(WheelState(moment: testMoment)),
    );
  });

  group('drag mode (ZOD-WHL-010)', () {
    WheelDragMode mode(ProviderContainer c) =>
        c.read(wheelStateProvider).dragMode;

    test('starts in rotate-wheel mode', () {
      expect(mode(make()), WheelDragMode.rotateWheel);
    });

    test('setDragMode changes the mode and leaves the pointer alone', () {
      final c = make();
      set(c, 77);
      c.read(wheelStateProvider.notifier).setDragMode(WheelDragMode.changeDate);
      expect(mode(c), WheelDragMode.changeDate);
      expect(read(c), 77);
    });

    test('setPointerLongitude leaves the mode alone', () {
      final c = make();
      c.read(wheelStateProvider.notifier).setDragMode(WheelDragMode.changeDate);
      set(c, 10);
      expect(mode(c), WheelDragMode.changeDate);
    });

    test('setting the same mode does not notify', () {
      final c = make();
      var calls = 0;
      c.listen(wheelStateProvider, (_, _) => calls++);
      c
          .read(wheelStateProvider.notifier)
          .setDragMode(WheelDragMode.rotateWheel);
      expect(calls, 0);
      c.read(wheelStateProvider.notifier).setDragMode(WheelDragMode.changeDate);
      expect(calls, 1);
    });

    test('equal fields give equal states and hash codes', () {
      final a = WheelState(
        moment: testMoment,
        dragMode: WheelDragMode.changeDate,
      );
      final b = WheelState(
        moment: testMoment,
        dragMode: WheelDragMode.changeDate,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(WheelState(moment: testMoment)));
    });
  });
  group('the moment (ZOD-WHL-014)', () {
    final fixed = DateTime.utc(2026, 11, 9, 10);
    ProviderContainer withClock(DateTime Function() clock) {
      final c = ProviderContainer(
        overrides: [wheelClockProvider.overrideWithValue(clock)],
      );
      addTearDown(c.dispose);
      return c;
    }

    DateTime moment(ProviderContainer c) => c.read(wheelStateProvider).moment;

    test('the first moment is the clock, read once', () {
      var reads = 0;
      final c = withClock(() {
        reads++;
        return fixed;
      });
      expect(moment(c), fixed);
      set(c, 5);
      c.read(wheelStateProvider.notifier).setDragMode(WheelDragMode.changeDate);
      expect(reads, 1);
    });

    test('setMoment changes it and leaves the pointer and mode alone', () {
      final c = withClock(() => fixed);
      set(c, 77);
      c.read(wheelStateProvider.notifier).setDragMode(WheelDragMode.changeDate);
      final next = DateTime.utc(2030, 1, 2, 3, 4);
      c.read(wheelStateProvider.notifier).setMoment(next);
      expect(moment(c), next);
      expect(read(c), 77);
      expect(c.read(wheelStateProvider).dragMode, WheelDragMode.changeDate);
    });

    test('the pointer and the mode leave the moment alone', () {
      final c = withClock(() => fixed);
      set(c, 10);
      c.read(wheelStateProvider.notifier).setDragMode(WheelDragMode.changeDate);
      expect(moment(c), fixed);
    });

    test('a non-UTC moment throws and the state stays', () {
      final c = withClock(() => fixed);
      expect(
        () => c
            .read(wheelStateProvider.notifier)
            .setMoment(DateTime(2030, 1, 2, 3, 4)),
        throwsArgumentError,
      );
      expect(moment(c), fixed);
    });

    test('the same moment does not notify', () {
      final c = withClock(() => fixed);
      var calls = 0;
      c.listen(wheelStateProvider, (_, _) => calls++);
      c.read(wheelStateProvider.notifier).setMoment(fixed);
      expect(calls, 0);
      c
          .read(wheelStateProvider.notifier)
          .setMoment(fixed.add(const Duration(minutes: 1)));
      expect(calls, 1);
    });

    test('setNow reads the clock again', () {
      var now = fixed;
      final c = withClock(() => now);
      now = DateTime.utc(2031, 5, 6, 7, 8);
      c.read(wheelStateProvider.notifier).setNow();
      expect(moment(c), DateTime.utc(2031, 5, 6, 7, 8));
    });

    test('equal fields give equal states and hash codes', () {
      final a = WheelState(moment: testMoment);
      final b = WheelState(moment: DateTime.utc(2026, 11, 9, 10));
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(WheelState(moment: DateTime.utc(2026, 11, 9, 11))));
    });

    test('the zone name defaults to none and the zone to the device', () {
      final c = make();
      expect(c.read(deviceZoneNameProvider), isNull);
      expect(c.read(wheelTimeZoneProvider), isA<DeviceTimeZone>());
    });
  });
}
