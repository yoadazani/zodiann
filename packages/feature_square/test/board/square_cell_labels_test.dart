// ZOD-SQR-011: what a screen reader says about each cell (plan D6).
import 'package:feature_square/feature_square.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, OffsetDateTime, SquareMode;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/square_harness.dart';

final _zone = FixedOffsetTimeZone(120);
final OffsetDateTime _anchor = anchorAtLocalMidnight(2026, 4, 15, _zone);

Future<ZodiannLocalizations> _l10n(
  WidgetTester tester, [
  Locale locale = const Locale('en'),
]) async {
  await pumpSquare(
    tester,
    const SizedBox.shrink(key: Key('probe')),
    locale: locale,
  );
  await tester.pumpAndSettle();
  return ZodiannLocalizations.of(
    tester.element(find.byKey(const Key('probe'))),
  );
}

SquareCellLabels _labels(
  ZodiannLocalizations l, [
  SquareMode mode = SquareMode.numbers,
  int stepHours = 4,
  DateFormatRule rule = const DateFormatRule(hebrew: false),
]) => SquareCellLabels(
  l,
  mode: mode,
  side: 13,
  anchor: _anchor,
  stepHours: stepHours,
  zone: _zone,
  zoneRevision: 0,
  rule: rule,
);

void main() {
  testWidgets('numbers mode: the number and the highlight', (tester) async {
    final labels = _labels(await _l10n(tester));
    expect(labels[1], 'Cell 1, Center');
    expect(labels[2], 'Cell 2, Axis');
    expect(labels[3], 'Cell 3, Diagonal');
  });

  testWidgets('a plain cell says only its number', (tester) async {
    final labels = _labels(await _l10n(tester));
    final plain = [
      for (var n = 2; n <= 169; n++)
        if (SquareCellFacts.of(n).category == null) n,
    ].first;
    expect(labels[plain], 'Cell $plain');
  });

  testWidgets('the step shows in a date and time label', (tester) async {
    final l = await _l10n(tester);
    final four = _labels(l, SquareMode.datetime)[2];
    final six = _labels(l, SquareMode.datetime, 6)[2];
    expect(six, isNot(four));
  });

  testWidgets('date modes add the long date, and the time', (tester) async {
    final l = await _l10n(tester);
    for (final mode in [SquareMode.dates, SquareMode.datetime]) {
      final date = squareCellDateLines(
        l,
        mode: mode,
        anchor: _anchor,
        n: 2,
        stepHours: 4,
        zone: _zone,
        rule: const DateFormatRule(hebrew: false),
      )!.date;
      expect(_labels(l, mode)[2], 'Cell 2, $date, Axis');
    }
  });

  testWidgets('Hebrew uses the Hebrew words', (tester) async {
    final labels = _labels(await _l10n(tester, const Locale('he')));
    expect(labels[1], 'תא 1, מרכז');
  });

  testWidgets('a label is built once', (tester) async {
    final labels = _labels(await _l10n(tester));
    expect(labels[3], same(labels[3]));
  });

  testWidgets('it says whether it still fits', (tester) async {
    final l = await _l10n(tester);
    final labels = _labels(l);
    bool fits({
      SquareMode mode = SquareMode.numbers,
      int side = 13,
      OffsetDateTime? anchor,
      int stepHours = 4,
      int zoneRevision = 0,
      String localeName = 'en',
      bool monthFirst = false,
    }) => labels.isFor(
      mode: mode,
      side: side,
      anchor: anchor ?? _anchor,
      stepHours: stepHours,
      zone: _zone,
      zoneRevision: zoneRevision,
      localeName: localeName,
      monthFirst: monthFirst,
    );
    expect(fits(), isTrue);
    expect(fits(mode: SquareMode.dates), isFalse);
    expect(fits(side: 11), isFalse);
    expect(fits(anchor: anchorAtLocalMidnight(2026, 4, 16, _zone)), isFalse);
    expect(fits(stepHours: 6), isFalse);
    expect(fits(zoneRevision: 1), isFalse);
    expect(fits(localeName: 'he'), isFalse);
  });
}
