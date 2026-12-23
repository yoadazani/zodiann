// ZOD-DAT-007: the restore seam of the wheel's state.
import 'package:astro_core/astro_core.dart' show Body, normalizeDegrees;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;

import '../support/fake_port.dart';
import '../support/test_moment.dart';

void main() {
  final saved = DateTime.utc(2024, 3, 9, 14, 30);

  ProviderContainer make({WheelRestore? Function()? restore}) {
    final c = ProviderContainer(
      overrides: [
        wheelClockProvider.overrideWithValue(() => testMoment),
        wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
        wheelEphemerisProvider.overrideWithValue(FakePort()),
        if (restore != null) wheelRestoreProvider.overrideWithValue(restore),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('a restored record sets the moment, drag mode and step', () {
    final c = make(
      restore: () => WheelRestore(
        moment: saved,
        dragMode: WheelDragMode.changeDate,
        step: WheelStep.week,
      ),
    );
    final state = c.read(wheelStateProvider);
    expect(state.moment, saved);
    expect(state.dragMode, WheelDragMode.changeDate);
    expect(state.step, WheelStep.week);
    expect(state.playing, isFalse);
    final day = saved.difference(DateTime.utc(2026)).inHours / 24;
    expect(
      state.pointerLongitude,
      normalizeDegrees(Body.sun.index * 10 + day),
      reason: 'the Sun at the restored moment is under the pointer (WH-14)',
    );
    expect(
      state.crossingFilter,
      defaultCrossingFilter(saved, FixedOffsetTimeZone(0)),
    );
  });

  test('without a restore the wheel opens at now (unchanged)', () {
    final c = make();
    expect(c.read(wheelStateProvider).moment, testMoment);
    final none = make(restore: () => null);
    expect(none.read(wheelStateProvider).moment, testMoment);
  });

  test('the seam is asked again on every build', () {
    var calls = 0;
    final c = make(
      restore: () {
        calls++;
        return calls == 1
            ? WheelRestore(
                moment: saved,
                dragMode: WheelDragMode.rotateWheel,
                step: WheelStep.day,
              )
            : null;
      },
    );
    expect(c.read(wheelStateProvider).moment, saved);
    c.invalidate(wheelStateProvider);
    expect(c.read(wheelStateProvider).moment, testMoment);
    expect(calls, 2);
  });
}
