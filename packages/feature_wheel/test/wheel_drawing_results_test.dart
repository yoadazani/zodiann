// ZOD-WHL-025: the drawing takes the screen's one positions map instead of
// asking the port for all eleven bodies itself. (The state still asks for the
// Sun once when it opens, ZOD-WHL-023.)
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/drag_harness.dart';
import 'support/fake_port.dart';
import 'support/test_moment.dart';

void main() {
  testWidgets('a drawing given results does not compute the positions', (
    tester,
  ) async {
    final own = FakePort();
    await pumpDragWheel(tester, port: own);
    final ownCalls = own.calls;

    final results = computeWheelPositions(FakePort(), testMoment);
    final given = FakePort();
    await pumpDragWheel(
      tester,
      port: given,
      screen: WheelDrawing(results: results),
    );
    expect(ownCalls, greaterThan(1));
    expect(given.calls, lessThan(ownCalls));
    expect(given.calls, lessThanOrEqualTo(1), reason: 'only the Sun, at open');
  });
}
