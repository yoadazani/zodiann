// ZOD-WHL-017: playback in the wheel's state: the 110 ms cadence, pausing,
// the supported-range edge and what other changes do while playing.
import 'package:astro_core/astro_core.dart' show SupportedDateRange;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_port.dart';

import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;

import '../support/test_moment.dart';

const _tick = WheelController.playbackInterval;
const _hour = Duration(hours: 1);
const _day = Duration(hours: 24);

void main() {
  late ProviderContainer container;
  WheelController controller() => container.read(wheelStateProvider.notifier);
  WheelState state() => container.read(wheelStateProvider);

  setUp(() {
    container = ProviderContainer(
      overrides: [
        wheelClockProvider.overrideWithValue(() => testMoment),
        wheelEphemerisProvider.overrideWithValue(sunAtZeroPort()),
        wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
      ],
    );
  });
  tearDown(() => container.dispose());

  /// Runs [body], then pauses before the framework's pending-timer check
  /// (which runs before any tear-down).
  void playbackTest(
    String name,
    Future<void> Function(WidgetTester tester) body,
  ) => testWidgets(name, (tester) async {
    try {
      await body(tester);
    } finally {
      controller().pause();
    }
  });

  test('the interval is 110 ms', () {
    expect(_tick, const Duration(milliseconds: 110));
  });

  test('states that differ only in playing are unequal', () {
    final idle = WheelState(moment: testMoment);
    expect(idle.playing, isFalse);
    expect(idle.copyWith(playing: true).playing, isTrue);
    expect(idle.copyWith(playing: true), isNot(idle));
    expect(idle.copyWith(playing: true).copyWith().playing, isTrue);
  });

  playbackTest('one step every 110 ms, the first after 110 ms', (tester) async {
    controller().play();
    expect(state().playing, isTrue);
    expect(state().moment, testMoment);
    await tester.pump(const Duration(milliseconds: 109));
    expect(state().moment, testMoment);
    await tester.pump(const Duration(milliseconds: 1));
    expect(state().moment, testMoment.add(_day));
    for (var i = 0; i < 3; i++) {
      await tester.pump(_tick);
    }
    expect(state().moment, testMoment.add(const Duration(hours: 96)));
  });

  playbackTest('pause stops the ticks', (tester) async {
    controller().play();
    await tester.pump(_tick);
    controller().pause();
    expect(state().playing, isFalse);
    for (var i = 0; i < 5; i++) {
      await tester.pump(_tick);
    }
    expect(state().moment, testMoment.add(_day));
  });

  playbackTest('play twice is one timer', (tester) async {
    controller().play();
    controller().play();
    await tester.pump(_tick);
    expect(state().moment, testMoment.add(_day));
  });

  playbackTest('play after pause resumes', (tester) async {
    controller().play();
    await tester.pump(_tick);
    controller().pause();
    controller().play();
    expect(state().moment, testMoment.add(_day));
    await tester.pump(_tick);
    expect(state().moment, testMoment.add(_day * 2));
  });

  playbackTest('it stops on the last full step, and can start again', (
    tester,
  ) async {
    const half = Duration(minutes: 30);
    controller().setStep(WheelStep.hour);
    controller().setMoment(SupportedDateRange.end.subtract(_hour * 2 + half));
    controller().play();
    await tester.pump(_tick);
    expect(state().playing, isTrue);
    await tester.pump(_tick);
    expect(state().moment, SupportedDateRange.end.subtract(half));
    expect(state().playing, isFalse);

    controller().setMoment(testMoment);
    controller().play();
    await tester.pump(_tick);
    expect(state().moment, testMoment.add(_hour));
  });

  playbackTest('play does nothing when no step fits', (tester) async {
    controller().setMoment(SupportedDateRange.end);
    controller().play();
    expect(state().playing, isFalse);
  });

  playbackTest('a step that stops fitting ends playback without moving', (
    tester,
  ) async {
    final start = SupportedDateRange.end.subtract(_hour * 2);
    controller().setStep(WheelStep.hour);
    controller().setMoment(start);
    controller().play();
    controller().setStep(WheelStep.day);
    await tester.pump(_tick);
    expect(state().moment, start);
    expect(state().playing, isFalse);
  });

  // Each change is made 50 ms into an interval: the next step still arrives at
  // the original boundary, 60 ms later, from the new state.
  for (final (name, change, next)
      in <(String, void Function(WheelController), DateTime)>[
        (
          'setMoment',
          (c) => c.setMoment(DateTime.utc(2030)),
          DateTime.utc(2030, 1, 2),
        ),
        ('setNow', (c) => c.setNow(), testMoment.add(_day)),
        ('stepBy', (c) => c.stepBy(-1), testMoment.add(_day)),
        (
          'setStep',
          (c) => c.setStep(WheelStep.hour),
          testMoment.add(_day + _hour),
        ),
        (
          'setPointerLongitude',
          (c) => c.setPointerLongitude(90),
          testMoment.add(_day * 2),
        ),
      ]) {
    playbackTest('$name keeps playing without restarting the timer', (
      tester,
    ) async {
      controller().play();
      await tester.pump(_tick);
      await tester.pump(const Duration(milliseconds: 50));
      change(controller());
      expect(state().playing, isTrue);
      final changed = state().moment;
      await tester.pump(const Duration(milliseconds: 59));
      expect(state().moment, changed);
      await tester.pump(const Duration(milliseconds: 1));
      expect(state().moment, next);
    });
  }

  testWidgets('disposing the container cancels the timer', (tester) async {
    final own = ProviderContainer(
      overrides: [
        wheelClockProvider.overrideWithValue(() => testMoment),
        wheelEphemerisProvider.overrideWithValue(sunAtZeroPort()),
        wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
      ],
    );
    own.read(wheelStateProvider.notifier).play();
    own.dispose();
    // The framework fails the test if a timer is still pending here.
  });
}
