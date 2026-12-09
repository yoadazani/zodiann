// ZOD-WHL-012: WheelController.turnBy, the one-degree turn behind the arrow
// keys (WH-10): rotate mode lowers the pointer longitude, change-date mode
// moves the moment one day per degree, counter-clockwise first (D1).
import 'package:astro_core/astro_core.dart' show SupportedDateRange;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;

import '../support/fake_port.dart';
import '../support/test_moment.dart';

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

  /// Starts a test in [mode] with the pointer at [longitude] and [moment].
  void arrange(
    WheelDragMode mode, {
    double longitude = 100,
    DateTime? moment,
  }) {
    controller()
      ..setDragMode(mode)
      ..setPointerLongitude(longitude);
    if (moment != null) controller().setMoment(moment);
  }

  group('rotate mode', () {
    test('a counter-clockwise degree lowers the longitude by exactly 1', () {
      arrange(WheelDragMode.rotateWheel, longitude: 100.5);
      controller().turnBy(1);
      expect(state().pointerLongitude, 99.5);
    });

    test('a clockwise degree raises it by exactly 1', () {
      arrange(WheelDragMode.rotateWheel, longitude: 100.5);
      controller().turnBy(-1);
      expect(state().pointerLongitude, 101.5);
    });

    test('ten degrees move ten', () {
      arrange(WheelDragMode.rotateWheel, longitude: 100);
      controller().turnBy(10);
      expect(state().pointerLongitude, 90);
      controller().turnBy(-10);
      expect(state().pointerLongitude, 100);
    });

    test('wraps through 0 and 360', () {
      arrange(WheelDragMode.rotateWheel, longitude: 0.5);
      controller().turnBy(1);
      expect(state().pointerLongitude, 359.5);
      controller().turnBy(-1);
      expect(state().pointerLongitude, 0.5);
    });

    test('leaves the moment and the reset count alone', () {
      arrange(WheelDragMode.rotateWheel, moment: testMoment);
      final resets = state().momentResets;
      controller().turnBy(10);
      expect(state().moment, testMoment);
      expect(state().momentResets, resets);
    });

    test('does not pause playback', () {
      arrange(WheelDragMode.rotateWheel, moment: testMoment);
      controller().play();
      addTearDown(controller().pause);
      controller().turnBy(1);
      expect(state().playing, isTrue);
    });

    testWidgets('cancels a running snap', (tester) async {
      arrange(WheelDragMode.rotateWheel, longitude: 0);
      controller().snapTo(180, animate: true);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      controller().turnBy(1);
      final held = state().pointerLongitude;
      await tester.pump(const Duration(seconds: 1));
      expect(state().pointerLongitude, held);
    });
  });

  group('change-date mode', () {
    final base = DateTime.utc(2000, 6, 15, 12);

    test('a counter-clockwise degree advances exactly one day', () {
      arrange(WheelDragMode.changeDate, moment: base);
      controller().turnBy(1);
      expect(state().moment, base.add(const Duration(days: 1)));
    });

    test('a clockwise degree goes back exactly one day', () {
      arrange(WheelDragMode.changeDate, moment: base);
      controller().turnBy(-1);
      expect(state().moment, base.subtract(const Duration(days: 1)));
    });

    test('ten degrees move ten days', () {
      arrange(WheelDragMode.changeDate, moment: base);
      controller().turnBy(10);
      expect(state().moment, base.add(const Duration(days: 10)));
    });

    test('the pointer stays and the date field is told to reset', () {
      arrange(WheelDragMode.changeDate, longitude: 77.5, moment: base);
      final resets = state().momentResets;
      controller().turnBy(1);
      expect(state().pointerLongitude, 77.5);
      expect(state().momentResets, resets + 1);
    });

    test('pauses a playing wheel and leaves it paused', () {
      arrange(WheelDragMode.changeDate, moment: base);
      controller().play();
      addTearDown(controller().pause);
      controller().turnBy(1);
      expect(state().playing, isFalse);
    });

    test('clamps at the start of the supported range', () {
      arrange(WheelDragMode.changeDate, moment: DateTime.utc(1900, 1, 3));
      controller().turnBy(-10);
      expect(state().moment, SupportedDateRange.start);
    });

    test('clamps at the end of the supported range', () {
      arrange(WheelDragMode.changeDate, moment: DateTime.utc(2100, 12, 30));
      controller().turnBy(10);
      expect(state().moment, SupportedDateRange.end);
    });

    test('at a limit already, the moment stays and playback is paused', () {
      arrange(WheelDragMode.changeDate, moment: SupportedDateRange.end);
      controller().play();
      addTearDown(controller().pause);
      controller().turnBy(1);
      expect(state().moment, SupportedDateRange.end);
      expect(state().playing, isFalse);
    });
  });

  test('zero changes nothing and does not pause', () {
    for (final mode in WheelDragMode.values) {
      arrange(mode, longitude: 10, moment: DateTime.utc(2000, 1, 1));
      controller().play();
      final before = state();
      controller().turnBy(0);
      expect(state(), before, reason: mode.name);
      expect(state().playing, isTrue, reason: mode.name);
      controller().pause();
    }
  });
}
