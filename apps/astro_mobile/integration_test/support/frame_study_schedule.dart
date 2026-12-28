// ZOD-XLS-009 frame-isolation study (docs/plans/ZOD-XLS-009-frame-isolation-test-plan.md):
// the window plan and the seeded, balanced block order. Pure Dart.
import 'dart:math' as math;

/// What a window holds: one export, or nothing (idle).
enum Slot { export, idle }

/// Window length, in microseconds of the engine clock (plan: W = 2.0 s).
const int windowMicros = 2000000;

/// A window keeps frames from this long before the call (plan: leadUs).
const int leadMicros = 20000;

/// Plain animation between windows (plan: 1.5 s, a pilot-checked parameter).
const int gapMillis = 1500;

/// The three orders of one export and two idle windows in time. The idle
/// windows are named by time (early, late), so there are three orders.
const List<List<Slot>> _patterns = [
  [Slot.export, Slot.idle, Slot.idle],
  [Slot.idle, Slot.export, Slot.idle],
  [Slot.idle, Slot.idle, Slot.export],
];

/// `EII`, `IEI` or `IIE`.
String orderName(List<Slot> order) =>
    order.map((s) => s == Slot.export ? 'E' : 'I').join();

/// [blocks] block orders, each pattern equally often, shuffled with [seed].
List<List<Slot>> blockOrders({required int blocks, required int seed}) {
  if (blocks <= 0 || blocks % _patterns.length != 0) {
    throw ArgumentError.value(
      blocks,
      'blocks',
      'must be a positive multiple of 3',
    );
  }
  final all = [for (var i = 0; i < blocks; i++) _patterns[i % _patterns.length]]
    ..shuffle(math.Random(seed));
  return all;
}
