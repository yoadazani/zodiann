// ZOD-DAT-007: the restore seam of the square's state.
import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show OffsetDateTime, SquareMode;

import '../support/square_harness.dart';

final FakeClock _clock = FakeClock(DateTime.utc(2026, 11, 1, 10, 20, 30));

final SquareState _saved = SquareState(
  anchor: OffsetDateTime(DateTime.utc(2025, 3, 2, 4, 30), 330),
  mode: SquareMode.datetime,
  size: 21,
  stepHours: 6,
  customSize: true,
);

ProviderContainer _make({SquareState? Function()? restore}) {
  final c = ProviderContainer(
    overrides: [
      ...squareOverrides(_clock),
      if (restore != null) squareRestoreProvider.overrideWithValue(restore),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('restores the mode, size, step, Custom flag and anchor with offset', () {
    final state = _make(restore: () => _saved).read(squareStateProvider);
    expect(state, _saved);
    expect(state.anchor.offsetMinutes, 330);
  });

  test('without a restore the state comes from the defaults (unchanged)', () {
    expect(_make().read(squareStateProvider).size, 17);
    expect(
      _make(restore: () => null).read(squareStateProvider).anchor,
      isNot(_saved.anchor),
    );
  });

  test('a rebuild asks the seam again', () {
    var calls = 0;
    final c = _make(restore: () => ++calls == 1 ? _saved : null);
    expect(c.read(squareStateProvider).size, 21);
    c.invalidate(squareStateProvider);
    expect(c.read(squareStateProvider).size, 17);
    expect(calls, 2);
  });
}
