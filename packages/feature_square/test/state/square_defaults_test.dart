import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show OffsetDateTime, SquareMode;

import '../support/square_harness.dart';

final FakeClock _clock = FakeClock(DateTime.utc(2026, 11, 1, 10, 20, 30));

/// A changeable source for the defaults, so a test can move it after the
/// square state exists.
final NotifierProvider<_Source, SquareDefaults> _sourceProvider =
    NotifierProvider<_Source, SquareDefaults>(_Source.new);

final class _Source extends Notifier<SquareDefaults> {
  @override
  SquareDefaults build() => squareFactoryDefaults;

  void set(SquareDefaults d) => state = d;
}

void main() {
  group('SquareDefaults', () {
    test('the factory defaults are Dates, 17 x 17, 4 hours', () {
      expect(squareFactoryDefaults.mode, SquareMode.dates);
      expect(squareFactoryDefaults.size, 17);
      expect(squareFactoryDefaults.stepHours, 4);
      expect(defaultSquareStepHours, 4);
      expect(minSquareStepHours, 1);
      expect(maxSquareStepHours, 24);
    });

    test('equality and hash cover all three fields', () {
      const a = SquareDefaults(mode: SquareMode.numbers, size: 9, stepHours: 6);
      const same = SquareDefaults(
        mode: SquareMode.numbers,
        size: 9,
        stepHours: 6,
      );
      expect(a, same);
      expect(a.hashCode, same.hashCode);
      expect(
        a,
        isNot(
          const SquareDefaults(mode: SquareMode.dates, size: 9, stepHours: 6),
        ),
      );
      expect(
        a,
        isNot(
          const SquareDefaults(
            mode: SquareMode.numbers,
            size: 13,
            stepHours: 6,
          ),
        ),
      );
      expect(
        a,
        isNot(
          const SquareDefaults(mode: SquareMode.numbers, size: 9, stepHours: 7),
        ),
      );
      expect(a.toString(), contains('stepHours: 6'));
    });

    test('rejects a non-preset size and a step outside 1 to 24', () {
      for (final size in [3, 10, 25, 61]) {
        expect(
          () =>
              SquareDefaults(mode: SquareMode.dates, size: size, stepHours: 4),
          throwsA(isA<AssertionError>()),
          reason: 'size $size',
        );
      }
      for (final step in [0, -1, 25]) {
        expect(
          () =>
              SquareDefaults(mode: SquareMode.dates, size: 17, stepHours: step),
          throwsA(isA<AssertionError>()),
          reason: 'step $step',
        );
      }
      expect(
        () => const SquareDefaults(
          mode: SquareMode.dates,
          size: 17,
          stepHours: 1,
        ),
        returnsNormally,
      );
      expect(
        () => const SquareDefaults(
          mode: SquareMode.dates,
          size: 17,
          stepHours: 24,
        ),
        returnsNormally,
      );
    });
  });

  group('a fresh square state', () {
    ProviderContainer container(List<Override> extra) {
      final c = ProviderContainer(
        overrides: [...squareOverrides(_clock), ...extra],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('with no defaults bound is the factory state', () {
      final s = container([]).read(squareStateProvider);
      expect(s.mode, SquareMode.dates);
      expect(s.size, 17);
      expect(s.stepHours, 4);
      expect(s.pickedCell, isNull);
    });

    test('is seeded from the bound defaults', () {
      final c = container([
        squareDefaultsProvider.overrideWithValue(
          const SquareDefaults(mode: SquareMode.numbers, size: 9, stepHours: 6),
        ),
      ]);
      final s = c.read(squareStateProvider);
      expect(s.mode, SquareMode.numbers);
      expect(s.size, 9);
      expect(s.stepHours, 6);
      expect(s.customSize, isFalse);
      expect(s.anchor, isA<OffsetDateTime>());
    });

    test('reads the defaults once: a later change never resets it', () {
      final c = container([
        squareDefaultsProvider.overrideWith(
          (ref) => ref.watch(_sourceProvider),
        ),
      ]);
      final before = c.read(squareStateProvider);
      expect(before.size, 17);
      c
          .read(_sourceProvider.notifier)
          .set(
            const SquareDefaults(
              mode: SquareMode.numbers,
              size: 21,
              stepHours: 12,
            ),
          );
      expect(c.read(squareDefaultsProvider).size, 21);
      expect(c.read(squareStateProvider), same(before));
      // The user's own changes still work and are kept.
      c.read(squareStateProvider.notifier).setSize(13);
      expect(c.read(squareStateProvider).size, 13);
      expect(c.read(squareStateProvider).stepHours, 4);
    });
  });

  group('SquareState.stepHours', () {
    final anchor = OffsetDateTime(DateTime.utc(2026, 4, 14, 21), 180);

    test('defaults to 4 and takes part in equality, hash and copyWith', () {
      final s = SquareState(anchor: anchor);
      expect(s.stepHours, 4);
      final six = s.copyWith(stepHours: 6);
      expect(six.stepHours, 6);
      expect(six, isNot(s));
      expect(six.hashCode, isNot(s.hashCode));
      expect(SquareState(anchor: anchor, stepHours: 6), six);
      expect(six.toString(), contains('stepHours: 6'));
    });

    test('must be at least 1', () {
      expect(
        () => SquareState(anchor: anchor, stepHours: 0),
        throwsA(isA<AssertionError>()),
      );
    });
  });
}
