// ZOD-WHL-023: the wheel screen's first frame and its return (WH-14).
import 'package:astro_core/astro_core.dart' show Body;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/drag_harness.dart';
import 'support/fake_port.dart';
import 'support/test_moment.dart';

void main() {
  testWidgets('the first frame already has the Sun under the pointer', (
    tester,
  ) async {
    await pumpDragWheel(
      tester,
      port: FakePort(longitudes: {Body.sun: 200.25}),
      pinPointer: false,
    );
    // What the first built frame holds, so a change after the frame would fail.
    expect(
      tester
          .widget<WheelCanvas>(find.byType(WheelCanvas))
          .state
          .pointerLongitude,
      200.25,
    );
    expect(wheelState(tester).moment, testMoment);
  });

  testWidgets('coming back keeps what was last viewed', (tester) async {
    final shown = ValueNotifier<bool>(true);
    addTearDown(shown.dispose);
    await pumpDragWheel(
      tester,
      port: FakePort(longitudes: {Body.sun: 200.25}),
      pinPointer: false,
      screen: ValueListenableBuilder<bool>(
        valueListenable: shown,
        builder: (_, on, _) => on ? const WheelDrawing() : const SizedBox(),
      ),
    );
    final container = containerOf(tester);
    final later = testMoment.add(const Duration(days: 5));
    container.read(wheelStateProvider.notifier)
      ..setPointerLongitude(10)
      ..setMoment(later);
    shown.value = false;
    await tester.pump();
    expect(find.byType(WheelDrawing), findsNothing);
    shown.value = true;
    await tester.pump();
    final state = container.read(wheelStateProvider);
    expect(state.pointerLongitude, 10);
    expect(state.moment, later);
  });
}
