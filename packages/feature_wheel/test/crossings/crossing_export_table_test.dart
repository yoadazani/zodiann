// ZOD-XLS-013: the degree-crossings table as text for the export.
import 'package:astro_core/astro_core.dart' show Body, Crossing, ZodiacSign;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/fake_zone.dart';

const _rx = '\u211E';

final _zone = RuleZone.israel2026();

// Sun at 0° Sagittarius, 07:36 on 22 November 2026 (UTC+2).
final _sun = Crossing(
  timeUtc: DateTime.utc(2026, 11, 22, 5, 36),
  body: Body.sun,
  degree: 240,
  retrograde: false,
);
final _mercury = Crossing(
  timeUtc: DateTime.utc(2026, 12, 4, 17, 5),
  body: Body.mercury,
  degree: 245,
  retrograde: true,
);
final _node = Crossing(
  timeUtc: DateTime.utc(2027, 1, 3, 14, 18),
  body: Body.node,
  degree: 330,
  retrograde: true,
);

ZodiannLocalizations _en() => lookupZodiannLocalizations(const Locale('en'));
ZodiannLocalizations _he() => lookupZodiannLocalizations(const Locale('he'));

void main() {
  exportOrderTests();
  test('the headers are the table headers', () {
    final l = _en();
    final t = crossingExportTable(
      [_sun],
      l,
      _zone,
      rule: const DateFormatRule(hebrew: false),
    );
    expect(t.headers, [
      l.crossingsColumnDateTime,
      l.tableColumnBody,
      l.tableColumnSign,
      l.crossingsFilterDegree,
      l.tableColumnMotion,
    ]);
  });

  test('a row reads as the on-screen row does', () {
    final l = _en();
    final t = crossingExportTable(
      [_sun, _mercury, _node],
      l,
      _zone,
      rule: const DateFormatRule(hebrew: false),
    );
    expect(t.rows[0], [
      '22/11/2026  07:36',
      l.bodyName(Body.sun),
      l.signName(ZodiacSign.sagittarius),
      '0°',
      l.motionDirect,
    ]);
    expect(t.rows[1][3], '5°');
    expect(t.rows[1][4], '$_rx ${l.motionRetrograde}');
    expect(t.rows[2][4], '$_rx ${l.motionMean}');
  });

  test('Hebrew uses the Hebrew words and date order', () {
    final l = _he();
    final t = crossingExportTable(
      [_mercury],
      l,
      _zone,
      rule: const DateFormatRule(hebrew: true),
    );
    expect(t.headers.first, l.crossingsColumnDateTime);
    expect(t.rows[0][0], '4.12.2026  19:05');
    expect(t.rows[0][1], l.bodyName(Body.mercury));
    expect(t.rows[0][4], '$_rx ${l.motionRetrograde}');
  });

  test('a crossing just before a minute shows that minute', () {
    final near = Crossing(
      timeUtc: DateTime.utc(2026, 11, 22, 5, 35, 59, 600),
      body: Body.sun,
      degree: 240,
      retrograde: false,
    );
    final t = crossingExportTable(
      [near],
      _en(),
      _zone,
      rule: const DateFormatRule(hebrew: false),
    );
    expect(t.rows[0][0], '22/11/2026  07:36');
  });

  test('2,600 crossings give 2,600 rows in order', () {
    final many = [
      for (var i = 0; i < 2600; i++)
        Crossing(
          timeUtc: DateTime.utc(2026, 1, 1).add(Duration(hours: i)),
          body: Body.sun,
          degree: 240,
          retrograde: false,
        ),
    ];
    final t = crossingExportTable(
      many,
      _en(),
      _zone,
      rule: const DateFormatRule(hebrew: false),
    );
    expect(t.rows, hasLength(2600));
    expect(t.rows.first[0], '01/01/2026  02:00');
    expect(t.rows.last[0], '19/04/2026  10:00');
  });

  test('both sheet-name strings are legal worksheet names', () {
    final legal = RegExp(r'^[^\[\]:*?/\\]{1,31}$');
    expect(_en().crossingsExportSheetName, matches(legal));
    expect(_he().crossingsExportSheetName, matches(legal));
  });
}

void exportOrderTests() {
  group('the export text follows the date order (ZOD-L10-010)', () {
    const mdy = DateFormatRule(hebrew: false, order: DateOrder.monthDayYear);
    test('English month-first reads month before day', () {
      final t = crossingExportTable([_sun], _en(), _zone, rule: mdy);
      expect(t.rows[0][0], '11/22/2026  07:36');
    });
    test('Hebrew is the same under month/day/year', () {
      const heMdy = DateFormatRule(hebrew: true, order: DateOrder.monthDayYear);
      final a = crossingExportTable([_sun], _he(), _zone, rule: heMdy);
      final b = crossingExportTable(
        [_sun],
        _he(),
        _zone,
        rule: const DateFormatRule(hebrew: true),
      );
      expect(a.rows[0][0], b.rows[0][0]);
      expect(a.rows[0][0], '22.11.2026  07:36');
    });
  });
}
