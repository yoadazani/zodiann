import 'package:feature_square/feature_square.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, OffsetDateTime, SquareMode;

import '../support/dst_zone.dart';

void main() {
  final plus2 = FixedOffsetTimeZone(120);

  group('anchorAtLocalMidnight', () {
    test('is the exact local 00:00 with the zone offset', () {
      final a = anchorAtLocalMidnight(2026, 11, 1, plus2);
      expect(a.instant, DateTime.utc(2026, 10, 31, 22));
      expect(a.offsetMinutes, 120);
      expect(a.wallClock, DateTime.utc(2026, 11, 1));
    });

    test('a skipped midnight gives the instant the clock changes, which '
        'reads that date in both modes', () {
      const zone = DstTestZone();
      final a = anchorAtLocalMidnight(2026, 3, 27, zone);
      expect(a.instant, DateTime.utc(2026, 3, 26, 22));
      expect(a.offsetMinutes, zone.offsetMinutesAt(a.instant));
      expect(a.wallClock, DateTime.utc(2026, 3, 27, 1));
      expect(
        anchorShownWallClock(a, SquareMode.datetime, zone),
        DateTime.utc(2026, 3, 27, 1),
      );
    });

    test('year 1 does not throw', () {
      final a = anchorAtLocalMidnight(1, 1, 1, plus2);
      expect(a.wallClock, DateTime.utc(1));
      expect(a.instant.year, 0);
    });
  });

  group('todayAnchor and nowAnchor', () {
    test('today is the zone\'s date, not the UTC date', () {
      final a = todayAnchor(DateTime.utc(2026, 11, 1, 22, 30), plus2);
      expect(a.wallClock, DateTime.utc(2026, 11, 2));
      expect(a.offsetMinutes, 120);
    });

    test('now drops seconds and milliseconds', () {
      final a = nowAnchor(DateTime.utc(2026, 11, 1, 10, 15, 59, 999), plus2);
      expect(a.instant, DateTime.utc(2026, 11, 1, 10, 15));
      expect(a.offsetMinutes, 120);
    });
  });

  group('anchorAtInstant', () {
    test('keeps the instant and stores the zone offset', () {
      final t = DateTime.utc(2026, 7, 1, 10, 15, 30);
      final a = anchorAtInstant(t, const DstTestZone());
      expect(a.instant, t);
      expect(a.offsetMinutes, 180);
    });
  });

  group('anchorShownWallClock', () {
    final saved = OffsetDateTime(DateTime.utc(2026, 10, 31, 22), 120);

    test('date and time shows the instant in the device zone', () {
      expect(
        anchorShownWallClock(
          saved,
          SquareMode.datetime,
          FixedOffsetTimeZone(0),
        ),
        DateTime.utc(2026, 10, 31, 22),
      );
      expect(
        anchorShownWallClock(saved, SquareMode.datetime, plus2),
        DateTime.utc(2026, 11, 1),
      );
    });

    test('dates shows the anchor\'s own date whatever the zone', () {
      expect(
        anchorShownWallClock(saved, SquareMode.dates, FixedOffsetTimeZone(0)),
        DateTime.utc(2026, 11, 1),
      );
    });
  });
}
