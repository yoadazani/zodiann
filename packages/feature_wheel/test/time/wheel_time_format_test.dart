import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;

import '../support/fake_zone.dart';

DateTime? _utc(RuleZone z, int y, int mo, int d, int h, int mi) =>
    utcFromLocalWallClock(y, mo, d, h, mi, z);

void main() {
  final plus2 = FixedOffsetTimeZone(120);
  final israel = RuleZone.israel2026();

  group('formatWheelMoment', () {
    final moment = DateTime.utc(2026, 11, 9, 10);

    test('English is dd/MM/yyyy with one space and 24-hour time', () {
      expect(
        formatWheelMoment(moment, plus2, hebrew: false),
        '09/11/2026 12:00',
      );
    });

    test('Hebrew is d.M.yyyy with one space', () {
      expect(formatWheelMoment(moment, plus2, hebrew: true), '9.11.2026 12:00');
    });

    test('shows the zone wall clock, DST included', () {
      // 2026-07-01 10:00Z is 13:00 in Israel (UTC+3).
      expect(
        formatWheelMoment(DateTime.utc(2026, 7, 1, 10), israel, hebrew: false),
        '01/07/2026 13:00',
      );
    });
  });

  group('parseWallDate', () {
    test('reads the locale format', () {
      final day = DateTime.utc(2026, 11, 9);
      expect(parseWallDate('09/11/2026', hebrew: false), day);
      expect(parseWallDate(' 9/11/2026 ', hebrew: false), day);
      expect(parseWallDate('9.11.2026', hebrew: true), day);
    });

    test('is null for anything else', () {
      for (final text in [
        '31/02/2026',
        '09/13/2026',
        '09/11/26',
        '',
        '9.11.2026',
        '09/11/2026 12:00',
      ]) {
        expect(parseWallDate(text, hebrew: false), isNull, reason: text);
      }
      expect(parseWallDate('09/11/2026', hebrew: true), isNull);
    });
  });

  group('formatWallClock', () {
    final wall = DateTime.utc(2026, 11, 9, 7, 5);
    test('formats the fields of a wall-clock carrier', () {
      expect(formatWallClock(wall, hebrew: false), '09/11/2026 07:05');
      expect(formatWallClock(wall, hebrew: true), '9.11.2026 07:05');
    });
    test('the date part alone', () {
      expect(formatWallDate(DateTime.utc(1900), hebrew: false), '01/01/1900');
      expect(
        formatWallDate(DateTime.utc(2100, 12, 31), hebrew: true),
        '31.12.2100',
      );
    });
  });

  group('parseWheelMoment', () {
    test('round-trips both formats', () {
      final en = parseWheelMoment('09/11/2026 12:00', plus2, hebrew: false);
      final he = parseWheelMoment('9.11.2026 12:00', plus2, hebrew: true);
      expect(en, isA<ParsedMoment>());
      expect((en as ParsedMoment).utc, DateTime.utc(2026, 11, 9, 10));
      expect((he as ParsedMoment).utc, DateTime.utc(2026, 11, 9, 10));
    });

    test('accepts one space and a one-digit day and month (English)', () {
      final r = parseWheelMoment('9/11/2026 12:00', plus2, hebrew: false);
      expect((r as ParsedMoment).utc, DateTime.utc(2026, 11, 9, 10));
    });

    for (final text in [
      '31/02/2026 12:00',
      '09/13/2026 12:00',
      '09/11/2026 24:00',
      '09/11/2026 12:60',
      '09/11/2026',
      '',
      'abc',
      '٠٩/١١/٢٠٢٦ ١٢:٠٠',
      '9.11.2026 12:00',
    ]) {
      test('rejects "$text" as malformed (English)', () {
        expect(
          parseWheelMoment(text, plus2, hebrew: false),
          isA<MalformedMoment>(),
        );
      });
    }

    test('Hebrew rejects the English separators', () {
      expect(
        parseWheelMoment('09/11/2026 12:00', plus2, hebrew: true),
        isA<MalformedMoment>(),
      );
    });

    test('a skipped local time is nonexistent', () {
      expect(
        parseWheelMoment('27/03/2026 02:30', israel, hebrew: false),
        isA<NonexistentLocalTime>(),
      );
    });

    test('a repeated local time takes the first occurrence (+3)', () {
      final r = parseWheelMoment('25/10/2026 01:30', israel, hebrew: false);
      expect((r as ParsedMoment).utc, DateTime.utc(2026, 10, 24, 22, 30));
    });

    test('the range is judged on the UTC instant', () {
      final at14 = FixedOffsetTimeZone(14 * 60);
      final atMinus10 = FixedOffsetTimeZone(-10 * 60);
      final utc0 = FixedOffsetTimeZone(0);
      expect(
        parseWheelMoment('01/01/1900 00:00', at14, hebrew: false),
        isA<MomentOutsideSupportedRange>(),
      );
      expect(
        parseWheelMoment('31/12/2100 23:00', atMinus10, hebrew: false),
        isA<MomentOutsideSupportedRange>(),
      );
      expect(
        parseWheelMoment('31/12/2100 23:00', plus2, hebrew: false),
        isA<ParsedMoment>(),
      );
      expect(
        parseWheelMoment('01/01/1900 00:00', utc0, hebrew: false),
        isA<ParsedMoment>(),
      );
    });
  });

  group('utcFromLocalWallClock at the Israel 2026 transitions', () {
    test(
      '27 March: 01:59 exists, 02:00 to 02:59 are skipped, 03:00 exists',
      () {
        expect(
          _utc(israel, 2026, 3, 27, 1, 59),
          DateTime.utc(2026, 3, 26, 23, 59),
        );
        expect(_utc(israel, 2026, 3, 27, 2, 0), isNull);
        expect(_utc(israel, 2026, 3, 27, 2, 59), isNull);
        expect(
          _utc(israel, 2026, 3, 27, 3, 0),
          DateTime.utc(2026, 3, 27, 0, 0),
        );
      },
    );

    test('25 October: 00:59 once, 01:00 to 01:59 first occurrence, 02:00', () {
      expect(
        _utc(israel, 2026, 10, 25, 0, 59),
        DateTime.utc(2026, 10, 24, 21, 59),
      );
      expect(
        _utc(israel, 2026, 10, 25, 1, 0),
        DateTime.utc(2026, 10, 24, 22, 0),
      );
      expect(
        _utc(israel, 2026, 10, 25, 1, 59),
        DateTime.utc(2026, 10, 24, 22, 59),
      );
      expect(
        _utc(israel, 2026, 10, 25, 2, 0),
        DateTime.utc(2026, 10, 25, 0, 0),
      );
    });
  });

  group('formatUtcOffset', () {
    test('formats whole, half and quarter hours and zero', () {
      expect(formatUtcOffset(120), 'UTC+2');
      expect(formatUtcOffset(330), 'UTC+5:30');
      expect(formatUtcOffset(345), 'UTC+5:45');
      expect(formatUtcOffset(-180), 'UTC-3');
      expect(formatUtcOffset(-210), 'UTC-3:30');
      expect(formatUtcOffset(0), 'UTC+0');
    });
  });
}
