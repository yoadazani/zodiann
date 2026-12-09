// ZOD-WHL-019: the snap in the wheel's state: 450 ms, easeInOutCubic, the
// shortest arc, and what stops it.
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/animation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_port.dart';

import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;

import '../support/test_moment.dart';

// `Curves.easeInOutCubic.transform(0.5)` is 0.516875 in Flutter 3.50.0, not
// 0.5: the midpoint expectations below are literals worked from that.
const _half = Duration(milliseconds: 225);
const _full = Duration(milliseconds: 450);

ProviderContainer _newContainer() => ProviderContainer(
  overrides: [
    wheelClockProvider.overrideWithValue(() => testMoment),
    wheelEphemerisProvider.overrideWithValue(sunAtZeroPort()),
    wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
  ],
);

void main() {
  late ProviderContainer container;
  WheelController controller() => container.read(wheelStateProvider.notifier);
  double p() => container.read(wheelStateProvider).pointerLongitude;

  setUp(() => container = _newContainer());
  tearDown(() => container.dispose());

  /// Runs [body], then cancels before the framework's check for callbacks
  /// still scheduled (which runs before any tear-down).
  void snapTest(String name, Future<void> Function(WidgetTester tester) body) =>
      testWidgets(name, (tester) async {
        try {
          await body(tester);
        } finally {
          controller().cancelSnap();
        }
      });

  /// Starts an animated snap from [from] to [to] and runs its first frame.
  Future<void> start(WidgetTester tester, double from, double to) async {
    controller()
      ..setPointerLongitude(from)
      ..snapTo(to, animate: true);
    await tester.pump();
  }

  test('the duration is 450 ms', () {
    expect(WheelController.snapDuration, _full);
  });

  snapTest('crosses 0° on the short arc and lands at 450 ms', (tester) async {
    await start(tester, 350, 10);
    await tester.pump(_half);
    expect(p(), closeTo(0.3375, 1e-6));
    await tester.pump(const Duration(milliseconds: 224));
    expect(p(), isNot(10));
    await tester.pump(const Duration(milliseconds: 1));
    expect(p(), 10);
    expect(tester.binding.transientCallbackCount, 0);
  });

  snapTest('goes the short way downwards', (tester) async {
    await start(tester, 10, 350);
    await tester.pump(_half);
    expect(p(), closeTo(359.6625, 1e-6));
  });

  snapTest('eases in and out', (tester) async {
    await start(tester, 0, 100);
    await tester.pump(const Duration(microseconds: 112500));
    expect(p(), closeTo(100 * Curves.easeInOutCubic.transform(0.25), 1e-6));
    expect(p(), lessThan(25));
  });

  snapTest('at 180° the longitude decreases', (tester) async {
    await start(tester, 0, 180);
    await tester.pump(_half);
    // The other way round would be 93.0375.
    expect(p(), closeTo(266.9625, 1e-6));
  });

  snapTest('without animation it jumps in one change', (tester) async {
    var changes = 0;
    container.listen(wheelStateProvider, (_, _) => changes++);
    controller().snapTo(200, animate: false);
    expect(p(), 200);
    expect(changes, 1);
    expect(tester.binding.transientCallbackCount, 0);
  });

  snapTest('no turn when the target is already there', (tester) async {
    controller().setPointerLongitude(40);
    var changes = 0;
    container.listen(wheelStateProvider, (_, _) => changes++);
    controller().snapTo(40, animate: true);
    expect(changes, 0);
    expect(tester.binding.transientCallbackCount, 0);
  });

  snapTest('normalises the target and refuses NaN', (tester) async {
    controller().snapTo(370, animate: false);
    expect(p(), 10);
    expect(
      () => controller().snapTo(double.nan, animate: true),
      throwsArgumentError,
    );
    expect(p(), 10);
  });

  snapTest('a second snap starts from where the wheel is', (tester) async {
    await start(tester, 0, 100);
    await tester.pump(_half);
    final mid = p();
    controller().snapTo(20, animate: true);
    await tester.pump();
    expect(p(), mid);
    await tester.pump(_full);
    expect(p(), 20);
  });

  snapTest('a direct turn cancels it', (tester) async {
    await start(tester, 0, 100);
    await tester.pump(const Duration(milliseconds: 100));
    controller().setPointerLongitude(300);
    await tester.pump(const Duration(milliseconds: 500));
    expect(p(), 300);
    expect(tester.binding.transientCallbackCount, 0);
  });

  snapTest('cancelSnap leaves the wheel where it is', (tester) async {
    await start(tester, 0, 100);
    await tester.pump(_half);
    final mid = p();
    controller().cancelSnap();
    await tester.pump(const Duration(milliseconds: 500));
    expect(p(), mid);
  });

  snapTest('a late frame lands on the target', (tester) async {
    await start(tester, 0, 100);
    await tester.pump(const Duration(seconds: 5));
    expect(p(), 100);
    expect(tester.binding.transientCallbackCount, 0);
  });

  snapTest('a step during the snap does not stop it', (tester) async {
    await start(tester, 0, 100);
    controller().stepBy(1);
    await tester.pump(_full);
    expect(p(), 100);
    expect(
      container.read(wheelStateProvider).moment,
      testMoment.add(const Duration(hours: 24)),
    );
  });

  snapTest('a rejected longitude leaves a snap running', (tester) async {
    await start(tester, 0, 100);
    expect(
      () => controller().setPointerLongitude(double.nan),
      throwsArgumentError,
    );
    expect(
      () => controller().snapTo(double.nan, animate: true),
      throwsArgumentError,
    );
    await tester.pump(_full);
    expect(p(), 100);
  });

  testWidgets('disposing the scope stops it', (tester) async {
    final own = _newContainer();
    own.read(wheelStateProvider.notifier).snapTo(100, animate: true);
    await tester.pump();
    own.dispose();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.binding.transientCallbackCount, 0);
  });
}
