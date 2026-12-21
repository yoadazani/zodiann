import 'package:feature_square/feature_square.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, LocalTimeZone, OffsetDateTime, SquareMode;

import '../support/dst_zone.dart';

void main() {
  final plus2 = FixedOffsetTimeZone(120);
  // 10 December 2026, 12:00 UTC: 14:00 on the 10th in +02:00.
  final now = DateTime.utc(2026, 12, 10, 12);

  OffsetDateTime daysBefore(int days) {
    final d = DateTime.utc(2026, 12, 10).subtract(Duration(days: days));
    return anchorAtLocalMidnight(d.year, d.month, d.day, plus2);
  }

  SquareShowTodayPlan dates(OffsetDateTime anchor, {DateTime? at}) =>
      squareShowTodayPlan(
        mode: SquareMode.dates,
        anchor: anchor,
        nowUtc: at ?? now,
        zone: plus2,
        stepHours: 4,
      );

  group('numbers mode', () {
    test('has no today', () {
      final plan = squareShowTodayPlan(
        mode: SquareMode.numbers,
        anchor: daysBefore(10),
        nowUtc: now,
        zone: plus2,
        stepHours: 4,
      );
      expect(plan, isA<SquareShowTodayNotApplicable>());
    });
  });

  group('dates mode', () {
    test('an anchor ten days back puts today in cell 11, a 5 x 5 square', () {
      final plan = dates(daysBefore(10));
      expect(plan, isA<SquareShowTodayFits>());
      final fits = plan as SquareShowTodayFits;
      expect(fits.cell, 11);
      expect(fits.side, 5);
    });

    test('an anchor of today is cell 1 in the smallest square, 3 x 3', () {
      final fits = dates(daysBefore(0)) as SquareShowTodayFits;
      expect(fits.cell, 1);
      expect(fits.side, 3);
    });

    test('an anchor after today has no today cell', () {
      expect(dates(daysBefore(-1)), isA<SquareShowTodayAnchorAfter>());
    });

    test('cell 82 needs an 11 x 11 square (81 fills 9 x 9)', () {
      final fits = dates(daysBefore(81)) as SquareShowTodayFits;
      expect(fits.cell, 82);
      expect(fits.side, 11);
    });

    test('cell 3,721 fits the largest square (SQ-6)', () {
      final fits = dates(daysBefore(3720)) as SquareShowTodayFits;
      expect(fits.cell, 3721);
      expect(fits.side, 61);
    });

    test('cell 3,722 is too far (SQ-6)', () {
      final plan = dates(daysBefore(3721));
      expect(plan, isA<SquareShowTodayTooFar>());
      expect((plan as SquareShowTodayTooFar).cell, 3722);
    });

    test('a two-hundred-year-old anchor is too far', () {
      expect(
        dates(anchorAtLocalMidnight(1826, 1, 1, plus2)),
        isA<SquareShowTodayTooFar>(),
      );
    });

    test('every cell from 1 to 3,722 plans without throwing; every fitting '
        'cell gets the smallest odd side that holds it', () {
      for (var cell = 1; cell <= 3722; cell++) {
        final plan = dates(daysBefore(cell - 1));
        if (cell <= 3721) {
          final fits = plan as SquareShowTodayFits;
          expect(fits.cell, cell);
          expect(fits.side.isOdd, isTrue, reason: 'cell $cell');
          expect(fits.side * fits.side, greaterThanOrEqualTo(cell));
          if (fits.side > 3) {
            final smaller = fits.side - 2;
            expect(smaller * smaller, lessThan(cell), reason: 'cell $cell');
          }
        } else {
          expect(plan, isA<SquareShowTodayTooFar>());
        }
      }
    });

    test('today is the date in the device zone, not in UTC', () {
      // 23:30 UTC on the 10th is already the 11th at +02:00.
      final late = DateTime.utc(2026, 12, 10, 23, 30);
      final tomorrowAnchor = anchorAtLocalMidnight(2026, 12, 11, plus2);
      final fits = dates(tomorrowAnchor, at: late) as SquareShowTodayFits;
      expect(fits.cell, 1);
      // The same anchor is after today while it is still the 10th locally.
      expect(dates(tomorrowAnchor), isA<SquareShowTodayAnchorAfter>());
    });
  });

  group('date and time mode', () {
    final anchor = nowAnchor(DateTime.utc(2026, 12, 1, 6), plus2);

    SquareShowTodayPlan at(
      DateTime t, {
      OffsetDateTime? a,
      LocalTimeZone? zone,
      int stepHours = 4,
    }) => squareShowTodayPlan(
      mode: SquareMode.datetime,
      anchor: a ?? anchor,
      nowUtc: t,
      zone: zone ?? plus2,
      stepHours: stepHours,
    );

    test('a 6 hour step puts 30 hours after the anchor in cell 6', () {
      final t = anchor.instant.add(const Duration(hours: 30));
      expect((at(t) as SquareShowTodayFits).cell, 8);
      expect((at(t, stepHours: 6) as SquareShowTodayFits).cell, 6);
    });

    test('now on the anchor is cell 1', () {
      final fits = at(anchor.instant) as SquareShowTodayFits;
      expect(fits.cell, 1);
      expect(fits.side, 3);
    });

    test(
      'a block is four hours: just before the boundary, on it, after it',
      () {
        final justBefore = anchor.instant.add(
          const Duration(hours: 8) * 1 - const Duration(minutes: 1),
        );
        expect((at(justBefore) as SquareShowTodayFits).cell, 2);
        final onBoundary = anchor.instant.add(const Duration(hours: 8));
        expect((at(onBoundary) as SquareShowTodayFits).cell, 3);
        final after = onBoundary.add(const Duration(minutes: 1));
        expect((at(after) as SquareShowTodayFits).cell, 3);
      },
    );

    test('one minute before the anchor is before the anchor', () {
      final t = anchor.instant.subtract(const Duration(minutes: 1));
      expect(at(t), isA<SquareShowTodayAnchorAfter>());
    });

    test('hours are absolute across a clock change', () {
      const dst = DstTestZone();
      final a = nowAnchor(DateTime.utc(2026, 3, 25, 12), dst);
      // 48 absolute hours later, over the spring change: 12 blocks.
      final t = DateTime.utc(2026, 3, 27, 12);
      expect((at(t, a: a, zone: dst) as SquareShowTodayFits).cell, 13);
    });

    test('the cap works in blocks: block 3,721 fits, 3,722 is too far', () {
      final fits = at(
        anchor.instant.add(const Duration(hours: 4 * 3720)),
      ) as SquareShowTodayFits;
      expect(fits.cell, 3721);
      expect(fits.side, 61);
      final far = at(anchor.instant.add(const Duration(hours: 4 * 3721)));
      expect(far, isA<SquareShowTodayTooFar>());
    });
  });
}
