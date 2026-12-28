// ZOD-XLS-009 frame-isolation study, pilot: the seeded, balanced block order.
import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/support/frame_study_schedule.dart';

void main() {
  test('every order occurs equally often over a multiple of three blocks', () {
    final orders = blockOrders(blocks: 18, seed: 90009);
    expect(orders, hasLength(18));
    final counts = <String, int>{};
    for (final o in orders) {
      counts.update(orderName(o), (c) => c + 1, ifAbsent: () => 1);
    }
    expect(counts, {'EII': 6, 'IEI': 6, 'IIE': 6});
  });

  test('each block holds one export and two idle windows', () {
    for (final o in blockOrders(blocks: 18, seed: 1)) {
      expect(o, hasLength(3));
      expect(o.where((s) => s == Slot.export), hasLength(1));
      expect(o.where((s) => s == Slot.idle), hasLength(2));
    }
  });

  test('the same seed gives the same schedule and another seed another', () {
    List<String> names(int seed) =>
        blockOrders(blocks: 18, seed: seed).map(orderName).toList();
    expect(names(90009), names(90009));
    expect(names(90009), isNot(names(90010)));
  });

  test('a block count that is not a multiple of three is refused', () {
    expect(() => blockOrders(blocks: 19, seed: 1), throwsArgumentError);
    expect(() => blockOrders(blocks: 0, seed: 1), throwsArgumentError);
  });

  test('the window plan is the one in the plan document', () {
    expect(windowMicros, 2000000);
    expect(leadMicros, 20000);
    expect(gapMillis, 1500);
  });
}
