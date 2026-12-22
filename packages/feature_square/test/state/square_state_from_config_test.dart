import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show OffsetDateTime, SquareConfig, SquareMode;

// 2026-04-15 03:30 at +05:30 (not a whole-hour or zero offset).
final OffsetDateTime _anchor = OffsetDateTime(
  DateTime.utc(2026, 4, 14, 22),
  330,
);
final OffsetDateTime _current = OffsetDateTime(
  DateTime.utc(2030, 1, 1, 12),
  -120,
);
final DateTime _now = DateTime.utc(2026, 12, 22, 8, 30);

SquareConfig _config({
  SquareMode mode = SquareMode.dates,
  OffsetDateTime? anchor,
  int size = 15,
  int stepHours = 6,
}) => SquareConfig(
  id: 'abc',
  name: 'Spring',
  mode: mode,
  anchor: mode == SquareMode.numbers ? null : (anchor ?? _anchor),
  size: size,
  stepHours: stepHours,
  createdAt: _now,
  updatedAt: _now,
);

SquareState _currentState() => SquareState(
  anchor: _current,
  mode: SquareMode.numbers,
  size: 9,
  stepHours: 2,
  customSize: true,
  pickedCell: 7,
);

void main() {
  group('squareStateFromConfig (ZOD-DAT-005)', () {
    test('restores mode, anchor with its offset, size and step', () {
      final state = squareStateFromConfig(
        _config(mode: SquareMode.datetime),
        current: _currentState(),
      );
      expect(state.mode, SquareMode.datetime);
      expect(state.anchor, _anchor);
      expect(state.anchor.offsetMinutes, 330);
      expect(state.size, 15);
      expect(state.stepHours, 6);
    });

    test('clears the tapped cell and the Custom flag', () {
      final state = squareStateFromConfig(_config(), current: _currentState());
      expect(state.pickedCell, isNull);
      expect(state.customSize, isFalse);
      expect(squareSizeIsCustom(size: state.size, customSize: false), isTrue);
    });

    test('numbers mode keeps the current anchor', () {
      final state = squareStateFromConfig(
        _config(mode: SquareMode.numbers),
        current: _currentState(),
      );
      expect(state.mode, SquareMode.numbers);
      expect(state.anchor, _current);
    });

    test('accepts the smallest and largest sides', () {
      for (final size in [3, 61]) {
        expect(
          squareStateFromConfig(
            _config(size: size),
            current: _currentState(),
          ).size,
          size,
        );
      }
    });

    test('round trips through squareConfigFromState for every mode', () {
      for (final mode in SquareMode.values) {
        final saved = SquareState(
          anchor: _anchor,
          mode: mode,
          size: 21,
          stepHours: 6,
        );
        final config = squareConfigFromState(
          saved,
          id: 'abc',
          name: 'Spring',
          nowUtc: _now,
        );
        final loaded = squareStateFromConfig(config, current: saved);
        expect(loaded, saved, reason: mode.name);
      }
    });
  });

  group('SquareController.load (ZOD-DAT-005)', () {
    ProviderContainer container() {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      return c;
    }

    test('replaces the whole state and drops a tapped cell', () {
      final c = container();
      final controller = c.read(squareStateProvider.notifier)
        ..setSize(9)
        ..select(7);
      controller.load(_config(mode: SquareMode.datetime));
      final state = c.read(squareStateProvider);
      expect(state.mode, SquareMode.datetime);
      expect(state.anchor, _anchor);
      expect(state.size, 15);
      expect(state.stepHours, 6);
      expect(state.pickedCell, isNull);
    });

    test('notifies once per load, and not for an unchanged state', () {
      final c = container();
      c.read(squareStateProvider);
      var count = 0;
      c.listen(squareStateProvider, (_, _) => count++);
      final controller = c.read(squareStateProvider.notifier);
      controller.load(_config());
      expect(count, 1);
      controller.load(_config());
      expect(count, 1);
    });

    test('the mode and size controls still work after a load', () {
      final c = container();
      final controller = c.read(squareStateProvider.notifier)..load(_config());
      controller
        ..setMode(SquareMode.numbers)
        ..setSize(9);
      final state = c.read(squareStateProvider);
      expect(state.mode, SquareMode.numbers);
      expect(state.size, 9);
      expect(state.anchor, _anchor);
    });
  });
}
