// ZOD-WHL-020: the crossing filter, its defaults and its date rules.
import 'package:astro_core/astro_core.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, LocalTimeZone;

import '../support/fake_zone.dart';

final _utc = FixedOffsetTimeZone(0);
final _plus2 = FixedOffsetTimeZone(120);
final _minus5 = FixedOffsetTimeZone(-300);

DateTime _day(int y, [int m = 1, int d = 1]) => DateTime.utc(y, m, d);

CrossingFilter _filter(DateTime from, [DateTime? to]) =>
    CrossingFilter(from: from, to: to ?? from);

/// Thrown by every port member: the core accepted the range and asked.
final class _Reached implements Exception {}

final class _Port implements EphemerisPort {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw _Reached();
}

void _accepted(CrossingFilter f, LocalTimeZone zone) => expect(
  () => queryCrossings(_Port(), crossingQueryFor(f, zone)),
  throwsA(isA<_Reached>()),
  reason: '${f.from} to ${f.to}',
);

void main() {
  test('wholeDegree', () {
    expect(wholeDegree(0), '0°');
    expect(wholeDegree(29), '29°');
  });

  group('CrossingFilter', () {
    test('defaults: all except the Moon, any sign, 0 degrees', () {
      final f = _filter(_day(2026));
      expect(f.body, isNull);
      expect(f.sign, isNull);
      expect(f.degree, 0);
    });

    test('rejects a date that is not a UTC midnight, and a bad degree', () {
      expect(() => _filter(DateTime(2026)), throwsArgumentError);
      expect(() => _filter(DateTime.utc(2026, 1, 1, 1)), throwsArgumentError);
      expect(
        () => _filter(_day(2026), DateTime.utc(2026, 1, 1, 0, 1)),
        throwsArgumentError,
      );
      for (final degree in [-1, 30]) {
        expect(
          () =>
              CrossingFilter(from: _day(2026), to: _day(2026), degree: degree),
          throwsArgumentError,
        );
      }
    });

    test(
      'withBody, withSign and copyWith replace one thing, null included',
      () {
        final f = CrossingFilter(
          body: Body.mars,
          sign: ZodiacSign.leo,
          from: _day(2026),
          to: _day(2027),
          degree: 5,
        );
        expect(f.withBody(null).body, isNull);
        expect(f.withBody(null).sign, ZodiacSign.leo);
        expect(f.withSign(null).sign, isNull);
        expect(f.withSign(null).body, Body.mars);
        expect(f.copyWith(degree: 7).degree, 7);
        expect(f.copyWith(to: _day(2028)).from, _day(2026));
        expect(f.copyWith(), f);
        expect(f.copyWith().hashCode, f.hashCode);
        for (final other in [
          f.withBody(Body.venus),
          f.withSign(ZodiacSign.virgo),
          f.copyWith(from: _day(2025)),
          f.copyWith(to: _day(2028)),
          f.copyWith(degree: 6),
        ]) {
          expect(other, isNot(f));
        }
      },
    );
  });

  group('defaultCrossingFilter', () {
    test('today to the same date next year', () {
      expect(
        defaultCrossingFilter(DateTime.utc(2026, 11, 9, 10), _plus2),
        _filter(_day(2026, 11, 9), _day(2027, 11, 9)),
      );
    });

    test('today is the local date, not the UTC date', () {
      expect(
        defaultCrossingFilter(DateTime.utc(2026, 11, 9, 23), _plus2).from,
        _day(2026, 11, 10),
      );
    });

    test('a leap day gives 28 February', () {
      expect(
        defaultCrossingFilter(DateTime.utc(2028, 2, 29, 12), _utc).to,
        _day(2029, 2, 28),
      );
    });

    test('near and past the ends of the supported range', () {
      final cases = {
        _day(2100, 6, 1): (_day(2100, 6, 1), _day(2100, 12, 31)),
        _day(2100, 12, 31): (_day(2100, 12, 31), _day(2100, 12, 31)),
        _day(2150): (_day(2100, 12, 31), _day(2100, 12, 31)),
        _day(1850): (_day(1900), _day(1901)),
      };
      cases.forEach((now, want) {
        final f = defaultCrossingFilter(now, _utc);
        expect((f.from, f.to), want, reason: '$now');
        _accepted(f, _utc);
      });
    });
  });

  group('checkCrossingDates', () {
    final from = _day(2026);

    test('both days count toward 3,660', () {
      expect(latestCrossingTo(from), from.add(const Duration(days: 3659)));
      expect(checkCrossingDates(from, latestCrossingTo(from), _utc), isNull);
      expect(
        checkCrossingDates(
          from,
          latestCrossingTo(from).add(const Duration(days: 1)),
          _utc,
        ),
        CrossingQueryRejectionReason.rangeTooLong,
      );
    });

    test('one day is a range; To before From is not', () {
      expect(checkCrossingDates(from, from, _utc), isNull);
      expect(
        checkCrossingDates(from, _day(2025, 12, 31), _utc),
        CrossingQueryRejectionReason.endBeforeStart,
      );
    });

    test('an unsupported date is reported before a reversed range', () {
      expect(
        checkCrossingDates(_day(2200), _day(2027), _utc),
        CrossingQueryRejectionReason.outsideSupportedRange,
      );
    });

    test('the supported dates are the local dates of the range ends', () {
      expect(crossingDateBounds(_plus2).last, _day(2101));
      expect(crossingDateBounds(_minus5).first, _day(1899, 12, 31));
      expect(checkCrossingDates(_day(2101), _day(2101), _plus2), isNull);
      expect(
        checkCrossingDates(_day(2101), _day(2101, 1, 2), _plus2),
        CrossingQueryRejectionReason.outsideSupportedRange,
      );
      expect(
        checkCrossingDates(_day(1899, 12, 31), _day(1900), _utc),
        CrossingQueryRejectionReason.outsideSupportedRange,
      );
    });
  });

  group('crossingQueryFor', () {
    test('From is the start and To the end of its local day', () {
      final q = crossingQueryFor(_filter(_day(2026, 11, 9)), _plus2);
      expect(q.start, DateTime.utc(2026, 11, 8, 22));
      expect(q.end, DateTime.utc(2026, 11, 9, 21, 59, 59, 999, 999));
    });

    test('the longest range over a clock change is trimmed to maxSpan', () {
      final israel = RuleZone.israel2026();
      final from = _day(2026, 6, 1);
      final f = _filter(from, latestCrossingTo(from));
      final q = crossingQueryFor(f, israel);
      expect(q.end.difference(q.start), CrossingQuery.maxSpan);
      _accepted(f, israel);
    });

    test('instants are trimmed to the supported range', () {
      final early = _filter(_day(1899, 12, 31), _day(1900, 1, 5));
      expect(crossingQueryFor(early, _minus5).start, SupportedDateRange.start);
      _accepted(early, _minus5);
      final late = _filter(_day(2100, 12, 1), _day(2101));
      expect(crossingQueryFor(late, _plus2).end, SupportedDateRange.end);
      _accepted(late, _plus2);
    });

    test('a skipped midnight starts the day at its first existing instant', () {
      final zone = RuleZone(
        standardOffsetMinutes: -180,
        dstOffsetMinutes: -120,
        dstStartUtc: DateTime.utc(2026, 9, 6, 3),
        dstEndUtc: DateTime.utc(2027),
      );
      final q = crossingQueryFor(_filter(_day(2026, 9, 6)), zone);
      expect(q.start, DateTime.utc(2026, 9, 6, 3));
      expect(
        crossingQueryFor(_filter(_day(2026, 9, 5)), zone).end,
        DateTime.utc(2026, 9, 6, 2, 59, 59, 999, 999),
      );
    });

    test('a filter left outside by a zone change is rejected, not thrown', () {
      final result = queryCrossings(
        _Port(),
        crossingQueryFor(_filter(_day(2101)), _minus5),
      );
      expect(
        (result as CrossingQueryRejected).reason,
        CrossingQueryRejectionReason.endBeforeStart,
      );
    });

    test('body, sign, degree and allRows pass through', () {
      final all = crossingQueryFor(_filter(_day(2026)), _utc);
      expect(all.bodies, isA<AllExceptMoon>());
      expect(all.sign, isNull);
      expect(all.degreeInSign, 0);
      expect(all.allRows, isFalse);
      final one = crossingQueryFor(
        CrossingFilter(
          body: Body.moon,
          sign: ZodiacSign.leo,
          from: _day(2026),
          to: _day(2026),
          degree: 29,
        ),
        _utc,
        allRows: true,
      );
      expect((one.bodies as SingleBody).body, Body.moon);
      expect(one.sign, ZodiacSign.leo);
      expect(one.degreeInSign, 29);
      expect(one.allRows, isTrue);
    });
  });
}
