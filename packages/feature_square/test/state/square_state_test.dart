import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, OffsetDateTime, SquareMode;

import '../support/square_harness.dart';

final OffsetDateTime _anchor = OffsetDateTime(
  DateTime.utc(2026, 4, 14, 21),
  180,
);

/// Clock 2026-11-01T10:20:30Z in a +02:00 zone.
final FakeClock _clock = FakeClock(DateTime.utc(2026, 11, 1, 10, 20, 30));

ProviderContainer _container() {
  _clock.now = DateTime.utc(2026, 11, 1, 10, 20, 30);
  final c = ProviderContainer(overrides: squareOverrides(_clock));
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('SquareState', () {
    test('defaults to Dates, 17 x 17, nothing selected', () {
      final s = SquareState(anchor: _anchor);
      expect(s.mode, SquareMode.dates);
      expect(s.size, 17);
      expect(s.selectedCell, isNull);
    });

    test('rejects an even or out-of-range size, and a cell outside it', () {
      expect(
        () => SquareState(anchor: _anchor, size: 4),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => SquareState(anchor: _anchor, size: 1),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => SquareState(anchor: _anchor, size: 63),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => SquareState(anchor: _anchor, size: 9, selectedCell: 82),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => SquareState(anchor: _anchor, size: 9, selectedCell: 0),
        throwsA(isA<AssertionError>()),
      );
      expect(SquareState(anchor: _anchor, size: 3), isA<SquareState>());
      expect(
        SquareState(anchor: _anchor, size: 61, selectedCell: 3721),
        isA<SquareState>(),
      );
    });

    test('has value equality and copyWith', () {
      final a = SquareState(anchor: _anchor, size: 9, selectedCell: 5);
      expect(a, SquareState(anchor: _anchor, size: 9, selectedCell: 5));
      expect(
        a.hashCode,
        SquareState(anchor: _anchor, size: 9, selectedCell: 5).hashCode,
      );
      expect(a == a.copyWith(selectedCell: 6), isFalse);
      expect(a.copyWith(mode: SquareMode.numbers).mode, SquareMode.numbers);
      expect(a.copyWith(clearSelection: true).selectedCell, isNull);
      expect(a.copyWith().selectedCell, 5);
    });
  });

  group('SquareController.setMode', () {
    for (final from in SquareMode.values) {
      for (final to in SquareMode.values.where((m) => m != from)) {
        test('${from.name} to ${to.name} keeps the size and the cell', () {
          final c = _container();
          final n = c.read(squareStateProvider.notifier);
          n.setMode(from);
          n.setSize(21);
          n.select(300);
          n.setMode(to);
          final s = c.read(squareStateProvider);
          expect((s.mode, s.size, s.selectedCell), (to, 21, 300));
        });
      }
    }

    test('the same mode does not notify', () {
      final c = _container();
      var calls = 0;
      c.listen(squareStateProvider, (_, _) => calls++);
      c.read(squareStateProvider.notifier).setMode(SquareMode.dates);
      expect(calls, 0);
    });
  });

  group('SquareController.setSize', () {
    test('shrinking past the selected cell clears it, growing does not '
        'restore it', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier);
      n.setSize(21);
      n.select(300);
      n.setMode(SquareMode.datetime);
      n.setSize(9);
      expect(c.read(squareStateProvider).selectedCell, isNull);
      expect(c.read(squareStateProvider).mode, SquareMode.datetime);
      n.setSize(21);
      expect(c.read(squareStateProvider).selectedCell, isNull);
      expect(c.read(squareStateProvider).size, 21);
    });

    test('a cell still inside is kept', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier);
      n.setSize(21);
      n.select(50);
      n.setSize(9);
      expect(c.read(squareStateProvider).selectedCell, 50);
    });

    test('the boundary: 81 survives size 9, 82 does not', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier);
      n.setSize(11);
      n.select(81);
      n.setSize(9);
      expect(c.read(squareStateProvider).selectedCell, 81);
      n.setSize(11);
      n.select(82);
      n.setSize(9);
      expect(c.read(squareStateProvider).selectedCell, isNull);
    });

    test('accepts 3 and 61', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier);
      n.setSize(3);
      expect(c.read(squareStateProvider).size, 3);
      n.setSize(61);
      expect(c.read(squareStateProvider).size, 61);
    });

    test('rejects an invalid size and leaves the state unchanged', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier);
      n.select(5);
      final before = c.read(squareStateProvider);
      for (final bad in [-1, 0, 1, 2, 4, 62, 63, 65]) {
        expect(() => n.setSize(bad), throwsArgumentError, reason: '$bad');
        expect(c.read(squareStateProvider), before);
      }
    });
  });

  group('SquareController.select', () {
    test('sets and clears', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier);
      n.select(289);
      expect(c.read(squareStateProvider).selectedCell, 289);
      n.select(null);
      expect(c.read(squareStateProvider).selectedCell, isNull);
    });

    test('rejects a cell outside the square and leaves the state alone', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier);
      n.select(5);
      final before = c.read(squareStateProvider);
      expect(() => n.select(0), throwsArgumentError);
      expect(() => n.select(290), throwsArgumentError);
      expect(c.read(squareStateProvider), before);
    });
  });

  group('derived values', () {
    test('squareCellCount', () {
      expect(squareCellCount(17), 289);
      expect(squareCellCount(3), 9);
      expect(squareCellCount(61), 3721);
    });

    test('squareSelectionIsValid', () {
      expect(squareSelectionIsValid(size: 9, selectedCell: null), isTrue);
      expect(squareSelectionIsValid(size: 9, selectedCell: 1), isTrue);
      expect(squareSelectionIsValid(size: 9, selectedCell: 81), isTrue);
      expect(squareSelectionIsValid(size: 9, selectedCell: 82), isFalse);
      expect(squareSelectionIsValid(size: 9, selectedCell: 0), isFalse);
    });
  });

  group('the anchor (ZOD-SQR-002)', () {
    final todayMidnight = OffsetDateTime(DateTime.utc(2026, 10, 31, 22), 120);

    test('starts as today at 00:00 in the zone', () {
      final c = _container();
      final s = c.read(squareStateProvider);
      expect(s.anchor, todayMidnight);
      expect((s.mode, s.size, s.selectedCell), (SquareMode.dates, 17, null));
    });

    for (final from in SquareMode.values) {
      for (final to in SquareMode.values.where((m) => m != from)) {
        test('${from.name} to ${to.name} keeps the anchor', () {
          final c = _container();
          final n = c.read(squareStateProvider.notifier);
          n.setMode(from);
          n.setAnchor(_anchor);
          n.setMode(to);
          expect(c.read(squareStateProvider).anchor, _anchor);
        });
      }
    }

    test('numbers and back restores the typed anchor', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier);
      n.setAnchor(_anchor);
      n.setMode(SquareMode.numbers);
      n.setMode(SquareMode.dates);
      expect(c.read(squareStateProvider).anchor, _anchor);
    });

    test('setAnchor keeps the mode, size and selected cell, in any mode', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier);
      n.setMode(SquareMode.numbers);
      n.setSize(21);
      n.select(300);
      n.setAnchor(_anchor);
      final s = c.read(squareStateProvider);
      expect((s.mode, s.size, s.selectedCell), (SquareMode.numbers, 21, 300));
      expect(s.anchor, _anchor);
    });

    test('anchorToCurrent in dates mode is today at 00:00', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier);
      n.setAnchor(_anchor);
      n.anchorToCurrent();
      expect(c.read(squareStateProvider).anchor, todayMidnight);
    });

    test('anchorToCurrent in date and time mode is now to the minute', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier);
      n.setMode(SquareMode.datetime);
      n.anchorToCurrent();
      expect(
        c.read(squareStateProvider).anchor,
        OffsetDateTime(DateTime.utc(2026, 11, 1, 10, 20), 120),
      );
    });

    test('anchorToCurrent in numbers mode changes nothing', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier);
      n.setMode(SquareMode.numbers);
      n.setAnchor(_anchor);
      var calls = 0;
      c.listen(squareStateProvider, (_, _) => calls++);
      n.anchorToCurrent();
      expect(calls, 0);
      expect(c.read(squareStateProvider).anchor, _anchor);
    });

    test('anchorToCurrent reads the clock each time', () {
      final c = _container();
      final n = c.read(squareStateProvider.notifier);
      n.setMode(SquareMode.datetime);
      n.anchorToCurrent();
      _clock.now = DateTime.utc(2026, 11, 1, 11, 45, 5);
      n.anchorToCurrent();
      expect(
        c.read(squareStateProvider).anchor.instant,
        DateTime.utc(2026, 11, 1, 11, 45),
      );
    });

    test('state equality and copyWith include the anchor', () {
      final a = SquareState(anchor: _anchor);
      final other = OffsetDateTime(DateTime.utc(2027), 0);
      expect(a == SquareState(anchor: _anchor), isTrue);
      expect(a.hashCode, SquareState(anchor: _anchor).hashCode);
      expect(a == SquareState(anchor: other), isFalse);
      expect(a.copyWith().anchor, _anchor);
      expect(a.copyWith(anchor: other).anchor, other);
    });

    test('the zone, not the machine, decides today', () {
      _clock.now = DateTime.utc(2026, 11, 1, 22, 30);
      final c = ProviderContainer(
        overrides: squareOverrides(_clock, zone: FixedOffsetTimeZone(0)),
      );
      addTearDown(c.dispose);
      expect(
        c.read(squareStateProvider).anchor.wallClock,
        DateTime.utc(2026, 11, 1),
      );
    });
  });
}
