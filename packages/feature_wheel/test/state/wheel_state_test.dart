import 'package:astro_core/astro_core.dart' show SupportedDateRange;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_port.dart';

import 'package:gann_core/gann_core.dart'
    show DeviceTimeZone, FixedOffsetTimeZone;

import 'package:shared_ui/shared_ui.dart' show DateFormatRule;

import '../support/fake_zone.dart';
import '../support/test_moment.dart';

void main() {
  ProviderContainer make() {
    final container = ProviderContainer(
      overrides: [
        wheelEphemerisProvider.overrideWithValue(sunAtZeroPort()),
        wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
      ],
    );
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
        overrides: [
          wheelClockProvider.overrideWithValue(clock),
          wheelEphemerisProvider.overrideWithValue(sunAtZeroPort()),
          wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
        ],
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
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(deviceZoneNameProvider), isNull);
      expect(c.read(wheelTimeZoneProvider), isA<DeviceTimeZone>());
    });
  });

  group('the step (ZOD-WHL-015)', () {
    ProviderContainer fixedClock() {
      final c = ProviderContainer(
        overrides: [
          wheelClockProvider.overrideWithValue(() => testMoment),
          wheelEphemerisProvider.overrideWithValue(sunAtZeroPort()),
          wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    WheelController controller(ProviderContainer c) =>
        c.read(wheelStateProvider.notifier);
    WheelState state(ProviderContainer c) => c.read(wheelStateProvider);

    test('it starts at Day, and the steps are fixed lengths', () {
      expect(state(fixedClock()).step, WheelStep.day);
      expect(WheelStep.values.map((s) => s.length).toList(), const [
        Duration(hours: 1),
        Duration(hours: 24),
        Duration(hours: 168),
        Duration(hours: 720),
      ]);
    });

    test('setStep changes the step only, and notifies once', () {
      final c = fixedClock();
      set(c, 77);
      controller(c).setDragMode(WheelDragMode.changeDate);
      var calls = 0;
      c.listen(wheelStateProvider, (_, _) => calls++);
      controller(c).setStep(WheelStep.week);
      expect(state(c).step, WheelStep.week);
      expect(state(c).pointerLongitude, 77);
      expect(state(c).dragMode, WheelDragMode.changeDate);
      expect(state(c).moment, testMoment);
      expect(calls, 1);
      controller(c).setStep(WheelStep.week);
      expect(calls, 1);
    });

    test('every other setter keeps the chosen step', () {
      final c = fixedClock();
      controller(c).setStep(WheelStep.week);
      set(c, 42);
      expect(state(c).step, WheelStep.week);
      controller(c).setDragMode(WheelDragMode.changeDate);
      expect(state(c).step, WheelStep.week);
      controller(c).setMoment(DateTime.utc(2027));
      expect(state(c).step, WheelStep.week);
      controller(c).setNow();
      expect(state(c).moment, testMoment);
      expect(state(c).step, WheelStep.week);
    });

    for (final step in WheelStep.values) {
      test('stepBy moves by whole ${step.name} steps', () {
        for (final units in const [1, -1, 3, -3]) {
          final c = fixedClock();
          controller(c).setStep(step);
          controller(c).stepBy(units);
          expect(
            state(c).moment,
            testMoment.add(step.length * units),
            reason: '$units',
          );
        }
      });
    }

    test('changing the step changes the next stepBy', () {
      final c = fixedClock();
      controller(c).stepBy(1);
      expect(state(c).moment, testMoment.add(const Duration(hours: 24)));
      controller(c).setStep(WheelStep.hour);
      controller(c).stepBy(1);
      expect(state(c).moment, testMoment.add(const Duration(hours: 25)));
    });

    test('stepBy(0) changes nothing and does not notify', () {
      final c = fixedClock();
      var calls = 0;
      c.listen(wheelStateProvider, (_, _) => calls++);
      controller(c).stepBy(0);
      expect(state(c).moment, testMoment);
      expect(calls, 0);
    });

    test('stepBy leaves the pointer, mode and step alone', () {
      final c = fixedClock();
      set(c, 12);
      controller(c).setDragMode(WheelDragMode.changeDate);
      controller(c).setStep(WheelStep.thirtyDays);
      controller(c).stepBy(1);
      expect(state(c).pointerLongitude, 12);
      expect(state(c).dragMode, WheelDragMode.changeDate);
      expect(state(c).step, WheelStep.thirtyDays);
    });

    test('a day step across a clock change is 24 hours: the clock shown '
        'moves by one', () {
      final c = fixedClock();
      final zone = RuleZone.israel2026();
      String shown() => formatWheelMoment(
        state(c).moment,
        zone,
        rule: const DateFormatRule(hebrew: false),
      );
      controller(c).setMoment(DateTime.utc(2026, 3, 26, 10));
      expect(shown(), '26/03/2026 12:00');
      controller(c).stepBy(1);
      expect(state(c).moment, DateTime.utc(2026, 3, 27, 10));
      expect(shown(), '27/03/2026 13:00');
    });

    const hour = Duration(hours: 1);

    test('a step may land on either end of the supported range', () {
      final c = fixedClock();
      controller(c).setStep(WheelStep.hour);
      controller(c).setMoment(SupportedDateRange.start.add(hour));
      expect(state(c).canStepBy(-1), isTrue);
      controller(c).stepBy(-1);
      expect(state(c).moment, SupportedDateRange.start);
      expect(state(c).canStepBy(-1), isFalse);
      expect(state(c).canStepBy(1), isTrue);
      controller(c).setMoment(SupportedDateRange.end.subtract(hour));
      controller(c).stepBy(1);
      expect(state(c).moment, SupportedDateRange.end);
      expect(state(c).canStepBy(1), isFalse);
    });

    test('a step that would leave the range does nothing', () {
      for (final (moment, units) in [
        (SupportedDateRange.start.add(hour), -1),
        (SupportedDateRange.end.subtract(hour), 1),
      ]) {
        final c = fixedClock();
        controller(c).setMoment(moment);
        var calls = 0;
        c.listen(wheelStateProvider, (_, _) => calls++);
        expect(state(c).canStepBy(units), isFalse, reason: '$units');
        controller(c).stepBy(units);
        expect(state(c).moment, moment, reason: '$units');
        expect(calls, 0, reason: '$units');
      }
    });

    test('the step size decides what is allowed', () {
      final c = fixedClock();
      controller(c).setMoment(SupportedDateRange.start.add(hour));
      expect(state(c).canStepBy(-1), isFalse);
      controller(c).setStep(WheelStep.hour);
      expect(state(c).canStepBy(-1), isTrue);
    });

    test('repeated steps stop at the edge', () {
      final c = fixedClock();
      controller(c).setStep(WheelStep.hour);
      controller(c).setMoment(SupportedDateRange.start.add(hour * 2));
      for (var i = 0; i < 5; i++) {
        controller(c).stepBy(-1);
      }
      expect(state(c).moment, SupportedDateRange.start);
    });

    test('from outside the range only a step that lands inside is taken', () {
      final c = fixedClock();
      controller(c).setStep(WheelStep.hour);
      controller(c).setMoment(SupportedDateRange.start.subtract(hour));
      expect(state(c).canStepBy(1), isTrue);
      expect(state(c).canStepBy(-1), isFalse);
      controller(c).setMoment(SupportedDateRange.start.subtract(hour * 2));
      expect(state(c).canStepBy(1), isFalse);
    });

    test('states differing only in the step are unequal', () {
      final a = WheelState(moment: testMoment, step: WheelStep.week);
      final b = WheelState(moment: testMoment, step: WheelStep.week);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(WheelState(moment: testMoment)));
    });
  });
}
