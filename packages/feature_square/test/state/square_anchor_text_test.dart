import 'package:feature_square/feature_square.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;

import '../support/dst_zone.dart';

AnchorParsed _ok(ParsedAnchor p) {
  expect(p, isA<AnchorParsed>());
  return p as AnchorParsed;
}

void main() {
  final plus2 = FixedOffsetTimeZone(120);
  const dst = DstTestZone();

  group('format', () {
    test('dates', () {
      final w = DateTime.utc(2026, 4, 15);
      expect(formatAnchorDate(w, hebrew: false), '15/04/2026');
      expect(formatAnchorDate(w, hebrew: true), '15.4.2026');
    });

    test('date and time', () {
      final w = DateTime.utc(2026, 11, 1);
      expect(formatAnchorDateTime(w, hebrew: false), '01/11/2026 00:00');
      expect(formatAnchorDateTime(w, hebrew: true), '1.11.2026 00:00');
    });
  });

  group('parseAnchorDate', () {
    test('round trips both languages and stores the zone offset', () {
      final en = _ok(parseAnchorDate('15/04/2026', plus2, hebrew: false));
      expect(en.anchor.wallClock, DateTime.utc(2026, 4, 15));
      expect(en.anchor.offsetMinutes, 120);
      final he = _ok(parseAnchorDate('15.4.2026', plus2, hebrew: true));
      expect(he.anchor, en.anchor);
    });

    test('digit rules: one or two digit day and month, four digit year', () {
      _ok(parseAnchorDate('1/1/2026', plus2, hebrew: false));
      _ok(parseAnchorDate('01.11.2026', plus2, hebrew: true));
      _ok(parseAnchorDate('  15/04/2026  ', plus2, hebrew: false));
      _ok(parseAnchorDate('29/02/2028', plus2, hebrew: false));
    });

    test('years 0001 and 9999 are accepted, 0000 is not', () {
      _ok(parseAnchorDate('01/01/0001', plus2, hebrew: false));
      _ok(parseAnchorDate('31/12/9999', plus2, hebrew: false));
      expect(
        parseAnchorDate('01/01/0000', plus2, hebrew: false),
        isA<AnchorMalformed>(),
      );
    });

    test('a skipped midnight is not an error in dates mode', () {
      final p = _ok(parseAnchorDate('27/03/2026', dst, hebrew: false));
      final w = p.anchor.wallClock;
      expect((w.year, w.month, w.day), (2026, 3, 27));
    });

    test('malformed text is rejected and never throws', () {
      final bad = <String>[
        '',
        '31/02/2026',
        '29/02/2027',
        '01/13/2026',
        '1/1/26',
        '01.11.2026',
        'abc',
        '٠١/١١/٢٠٢٦',
        '${String.fromCharCode(0x200E)}01/11/2026',
        '01/11/2026${String.fromCharCode(0x200F)}',
        '${String.fromCharCode(0x202A)}01/11/2026${String.fromCharCode(0x202C)}',
        '01/1\n1/2026',
        '1' * 10000,
        '01/11/2026 12:30',
      ];
      for (final t in bad) {
        expect(
          parseAnchorDate(t, plus2, hebrew: false),
          isA<AnchorMalformed>(),
          reason: 'text: ${t.length > 30 ? t.substring(0, 30) : t}',
        );
      }
      expect(
        parseAnchorDate('01/11/2026', plus2, hebrew: true),
        isA<AnchorMalformed>(),
      );
    });
  });

  group('parseAnchorDateTime', () {
    test('round trips and stores the instant and offset', () {
      final p = _ok(
        parseAnchorDateTime('01/11/2026 00:00', plus2, hebrew: false),
      );
      expect(p.anchor.instant, DateTime.utc(2026, 10, 31, 22));
      expect(p.anchor.offsetMinutes, 120);
      final he = _ok(
        parseAnchorDateTime('1.11.2026 00:00', plus2, hebrew: true),
      );
      expect(he.anchor, p.anchor);
    });

    test('digit rules: hour one or two digits, minute exactly two', () {
      _ok(parseAnchorDateTime('1/1/2026 9:05', plus2, hebrew: false));
      expect(
        parseAnchorDateTime('01/11/2026 12:5', plus2, hebrew: false),
        isA<AnchorMalformed>(),
      );
    });

    test('malformed text is rejected and never throws', () {
      final bad = <String>[
        '',
        '01/11/2026',
        '01/11/2026 24:00',
        '01/11/2026 12:60',
        '01/11/2026 12:30:45',
        '01/11/2026\n12:30',
        '٠١/١١/٢٠٢٦ 12:30',
        '${String.fromCharCode(0x200E)}01/11/2026 12:30',
        '1' * 10000,
      ];
      for (final t in bad) {
        expect(
          parseAnchorDateTime(t, plus2, hebrew: false),
          isA<AnchorMalformed>(),
          reason: 'text: ${t.length > 30 ? t.substring(0, 30) : t}',
        );
      }
    });

    test('a skipped wall-clock time is reported', () {
      expect(
        parseAnchorDateTime('27/03/2026 00:30', dst, hebrew: false),
        isA<AnchorTimeSkipped>(),
      );
    });

    test('a repeated wall-clock time takes the first occurrence', () {
      final p = _ok(
        parseAnchorDateTime('24/10/2026 23:30', dst, hebrew: false),
      );
      expect(p.anchor.instant, DateTime.utc(2026, 10, 24, 20, 30));
      expect(p.anchor.offsetMinutes, 180);
    });

    test('the largest year does not throw', () {
      final p = _ok(
        parseAnchorDateTime(
          '31/12/9999 23:59',
          FixedOffsetTimeZone(-300),
          hebrew: false,
        ),
      );
      expect(p.anchor.instant.year, 10000);
    });
  });
}
