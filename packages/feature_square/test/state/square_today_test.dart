import 'package:feature_square/feature_square.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, OffsetDateTime, SquareMode;

void main() {
  final plus2 = FixedOffsetTimeZone(120);
  final april15 = anchorAtLocalMidnight(2026, 4, 15, plus2);
  final nov9 = DateTime.utc(2026, 11, 9, 12);

  int? cell(
    SquareMode mode,
    OffsetDateTime anchor,
    DateTime now, {
    int stepHours = 4,
  }) => squareTodayCell(
    mode: mode,
    anchor: anchor,
    nowUtc: now,
    zone: plus2,
    stepHours: stepHours,
  );

  test("dates mode: the design's anchor puts 9 Nov 2026 in cell 209", () {
    expect(cell(SquareMode.dates, april15, nov9), 209);
  });

  test('date and time mode counts blocks of the step', () {
    final anchor = nowAnchor(DateTime.utc(2026, 12, 1, 6), plus2);
    final now = anchor.instant.add(const Duration(hours: 13));
    expect(cell(SquareMode.datetime, anchor, now), 4);
    expect(cell(SquareMode.datetime, anchor, now, stepHours: 6), 3);
  });

  test('numbers mode has no today', () {
    expect(cell(SquareMode.numbers, april15, nov9), isNull);
  });

  test('an anchor after today has no today', () {
    expect(cell(SquareMode.dates, april15, DateTime.utc(2026, 4, 1)), isNull);
  });

  test('date and time mode: four-hour blocks from the anchor instant', () {
    final anchor = anchorAtInstant(DateTime.utc(2026, 11, 9, 10), plus2);
    int? at(int h, int m) =>
        cell(SquareMode.datetime, anchor, DateTime.utc(2026, 11, 9, h, m));
    expect(at(9, 59), isNull);
    expect(at(10, 0), 1);
    expect(at(13, 59), 1);
    expect(at(14, 0), 2);
  });

  test('a cell beyond the largest square is still returned', () {
    final old = anchorAtLocalMidnight(2000, 1, 1, plus2);
    expect(cell(SquareMode.dates, old, nov9), greaterThan(maxCustomCells));
  });

  test('the delay ends on the next whole minute', () {
    expect(
      squareDelayToNextMinute(DateTime.utc(2026, 11, 9, 12)),
      const Duration(minutes: 1),
    );
    expect(
      squareDelayToNextMinute(DateTime.utc(2026, 11, 9, 12, 0, 45)),
      const Duration(seconds: 15),
    );
    expect(
      squareDelayToNextMinute(DateTime.utc(2026, 11, 9, 12, 0, 59, 999, 999)),
      const Duration(milliseconds: 1),
    );
  });
}
