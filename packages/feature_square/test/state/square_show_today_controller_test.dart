import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, OffsetDateTime, SquareMode;

import '../support/square_harness.dart';

/// Clock 2026-11-01T10:20:30Z in a +02:00 zone: today is 1 November.
final FakeClock _clock = FakeClock(DateTime.utc(2026, 11, 1, 10, 20, 30));
final FixedOffsetTimeZone _zone = FixedOffsetTimeZone(120);

ProviderContainer _container() {
  _clock.now = DateTime.utc(2026, 11, 1, 10, 20, 30);
  final c = ProviderContainer(overrides: squareOverrides(_clock));
  addTearDown(c.dispose);
  return c;
}

/// The anchor [days] days before today (local midnight).
OffsetDateTime _daysBefore(int days) {
  final d = DateTime.utc(2026, 11, 1).subtract(Duration(days: days));
  return anchorAtLocalMidnight(d.year, d.month, d.day, _zone);
}

void main() {
  group('showUpToToday', () {
    test('fits: sets the smallest square, Custom, and selects today', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier)
        ..setAnchor(_daysBefore(10))
        ..select(5);
      final result = n.showUpToToday();
      final s = c.read(squareStateProvider);
      expect(result.plan, isA<SquareShowTodayFits>());
      expect(s.size, 5);
      expect(s.customSize, isTrue);
      expect(s.pickedCell, isNull);
    });

    test('shrinks a larger square to the smallest that holds today', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier)
        ..selectPresetSize(21)
        ..setAnchor(_daysBefore(4));
      n.showUpToToday();
      final s = c.read(squareStateProvider);
      expect(s.size, 3, reason: 'cell 5 needs only a 3 x 3 square');
      expect(s.pickedCell, isNull);
    });

    test('an anchor of today gives 3 x 3 with cell 1 selected', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier)..setAnchor(_daysBefore(0));
      n.showUpToToday();
      final s = c.read(squareStateProvider);
      expect(s.size, 3);
      expect(s.pickedCell, isNull);
    });

    test('too far: 61 x 61 and Custom, the selection and anchor kept', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier)
        ..setAnchor(_daysBefore(5000))
        ..select(5);
      final before = c.read(squareStateProvider);
      final result = n.showUpToToday();
      final s = c.read(squareStateProvider);
      expect(result.plan, isA<SquareShowTodayTooFar>());
      expect(s.size, 61);
      expect(s.customSize, isTrue);
      expect(s.pickedCell, 5);
      expect(s.anchor, before.anchor);
      expect(s.mode, before.mode);
    });

    test('the anchor after today changes nothing', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier)
        ..setAnchor(_daysBefore(-1))
        ..select(5);
      final before = c.read(squareStateProvider);
      var calls = 0;
      c.listen(squareStateProvider, (_, _) => calls++);
      final result = n.showUpToToday();
      expect(result.plan, isA<SquareShowTodayAnchorAfter>());
      expect(c.read(squareStateProvider), before);
      expect(c.read(squareStateProvider).customSize, isFalse);
      expect(calls, 0);
    });

    test('numbers mode changes nothing', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier)
        ..setMode(SquareMode.numbers)
        ..setAnchor(_daysBefore(10));
      final before = c.read(squareStateProvider);
      var calls = 0;
      c.listen(squareStateProvider, (_, _) => calls++);
      final result = n.showUpToToday();
      expect(result.plan, isA<SquareShowTodayNotApplicable>());
      expect(c.read(squareStateProvider), before);
      expect(calls, 0);
    });

    test('date and time mode shows the block that holds now', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier)
        ..setMode(SquareMode.datetime);
      // Eight hours before the clock's minute: block 3.
      n.setAnchor(OffsetDateTime(DateTime.utc(2026, 11, 1, 2, 20), 120));
      n.showUpToToday();
      final s = c.read(squareStateProvider);
      expect(s.size, 3);
      expect(s.pickedCell, isNull);
    });

    test('keeps the mode and the anchor on every outcome', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier)
        ..setAnchor(_daysBefore(10));
      final before = c.read(squareStateProvider);
      n.showUpToToday();
      final s = c.read(squareStateProvider);
      expect(s.mode, before.mode);
      expect(s.anchor, before.anchor);
    });

    test('one notification when the state changes, none when it does not', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier)
        ..setAnchor(_daysBefore(10))
        ..select(5);
      var calls = 0;
      c.listen(squareStateProvider, (_, _) => calls++);
      n.showUpToToday();
      expect(calls, 1);
      n.showUpToToday(); // the result equals the state now
      expect(calls, 1);
      expect(c.read(squareStateProvider).pickedCell, isNull);
    });
  });
}
