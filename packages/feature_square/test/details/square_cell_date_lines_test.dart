// ZOD-SQR-013: the date block's two lines. Each case loads the app's Material
// delegates, which also load the date symbols a long date needs.
import 'package:feature_square/feature_square.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show
        FixedOffsetTimeZone,
        LocalTimeZone,
        OffsetDateTime,
        SquareMode,
        daysAfterAnchor,
        hoursAfterAnchor;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/dst_zone.dart';
import '../support/square_harness.dart';

final _zone = FixedOffsetTimeZone(120);

Future<ZodiannLocalizations> _english(WidgetTester tester) async {
  await pumpSquare(tester, const SizedBox.shrink(key: Key('probe')));
  await tester.pumpAndSettle();
  return ZodiannLocalizations.of(
    tester.element(find.byKey(const Key('probe'))),
  );
}

(String, String)? _lines(
  ZodiannLocalizations l,
  SquareMode mode,
  OffsetDateTime anchor,
  int n, [
  LocalTimeZone? zone,
  int stepHours = 4,
  DateFormatRule rule = const DateFormatRule(hebrew: false),
]) {
  final lines = squareCellDateLines(
    l,
    mode: mode,
    anchor: anchor,
    n: n,
    stepHours: stepHours,
    zone: zone ?? _zone,
    rule: rule,
  );
  return lines == null ? null : (lines.date, lines.distance);
}

OffsetDateTime _day(int year, int month, int day) =>
    anchorAtLocalMidnight(year, month, day, _zone);

void main() {
  testWidgets('dates mode: the reference cell', (tester) async {
    final l = await _english(tester);
    expect(_lines(l, SquareMode.dates, _day(2026, 4, 15), 139), (
      'Monday, 31 August 2026',
      '138 days after the anchor',
    ));
  });

  testWidgets('date and time mode adds the time', (tester) async {
    final l = await _english(tester);
    expect(_lines(l, SquareMode.datetime, _day(2026, 11, 1), 52), (
      'Monday, 9 November 2026, 12:00',
      '204 hours after the anchor',
    ));
  });

  testWidgets('a step of 6 hours moves the moment and the distance', (
    tester,
  ) async {
    final l = await _english(tester);
    expect(_lines(l, SquareMode.datetime, _day(2026, 11, 1), 52, null, 6), (
      'Friday, 13 November 2026, 18:00',
      '306 hours after the anchor',
    ));
  });

  testWidgets('numbers mode has no lines', (tester) async {
    final l = await _english(tester);
    expect(_lines(l, SquareMode.numbers, _day(2026, 4, 15), 139), isNull);
  });

  testWidgets('dates mode does not move with the zone', (tester) async {
    final l = await _english(tester);
    expect(
      _lines(
        l,
        SquareMode.dates,
        _day(2026, 4, 15),
        139,
        FixedOffsetTimeZone(-720),
      )!.$1,
      'Monday, 31 August 2026',
    );
  });

  testWidgets('across a clock change the time jumps, the distance does not', (
    tester,
  ) async {
    final l = await _english(tester);
    const dst = DstTestZone();
    final anchor = anchorAtInstant(DateTime.utc(2026, 3, 26, 18), dst);
    expect(_lines(l, SquareMode.datetime, anchor, 1, dst), (
      'Thursday, 26 March 2026, 20:00',
      '0 hours after the anchor',
    ));
    expect(_lines(l, SquareMode.datetime, anchor, 2, dst), (
      'Friday, 27 March 2026, 01:00',
      '4 hours after the anchor',
    ));
  });

  testWidgets("every distance is the engine's", (tester) async {
    final l = await _english(tester);
    final anchor = _day(2026, 4, 15);
    for (var n = 1; n <= maxCustomCells; n++) {
      expect(
        _lines(l, SquareMode.dates, anchor, n)!.$2,
        l.squareDaysAfter(daysAfterAnchor(n)),
        reason: '$n',
      );
      expect(
        _lines(l, SquareMode.datetime, anchor, n)!.$2,
        l.squareHoursAfter(hoursAfterAnchor(n, stepHours: 4)),
        reason: '$n',
      );
    }
  });

  testWidgets('a year past 9999 formats', (tester) async {
    final l = await _english(tester);
    final anchor = _day(9999, 12, 31);
    expect(
      _lines(l, SquareMode.dates, anchor, 3721)!.$1,
      'Monday, 8 March 10010',
    );
    expect(
      _lines(l, SquareMode.datetime, anchor, 3721)!.$1,
      'Tuesday, 11 September 10001, 00:00',
    );
  });
}
