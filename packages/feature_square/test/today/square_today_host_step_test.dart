// ZOD-SET-004: today's cell follows the state's step, even when nothing else in
// the state changed.
import 'package:feature_square/feature_square.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone, SquareMode;

import '../support/square_harness.dart';

final NotifierProvider<_Step, int> _stepSource = NotifierProvider<_Step, int>(
  _Step.new,
);

final class _Step extends Notifier<int> {
  @override
  int build() => 4;

  void set(int hours) => state = hours;
}

void main() {
  testWidgets('a new step alone moves today\'s cell', (tester) async {
    // 14:00 local on 9 Nov 2026; the fresh anchor is that day's midnight, so
    // now is 14 hours after it.
    final clock = FakeClock(DateTime.utc(2026, 11, 9, 12));
    late ValueListenable<int?> today;
    await pumpSquare(
      tester,
      SquareTodayHost(
        child: Builder(
          builder: (context) {
            today = SquareTodayHost.of(context);
            return const SizedBox();
          },
        ),
      ),
      overrides: [
        ...squareOverrides(clock, zone: FixedOffsetTimeZone(120)),
        squareDefaultsProvider.overrideWith(
          (ref) => SquareDefaults(
            mode: SquareMode.datetime,
            size: 17,
            stepHours: ref.watch(_stepSource),
          ),
        ),
      ],
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SquareTodayHost)),
    );
    expect(container.read(squareStateProvider).stepHours, 4);
    expect(today.value, 4); // floor(14 / 4) + 1

    container.read(_stepSource.notifier).set(6);
    container.invalidate(squareStateProvider);
    await tester.pump();
    final after = container.read(squareStateProvider);
    expect(after.stepHours, 6);
    expect(after.mode, SquareMode.datetime);
    expect(today.value, 3); // floor(14 / 6) + 1
  });
}
