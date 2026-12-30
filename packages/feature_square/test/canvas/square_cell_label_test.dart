import 'package:feature_square/src/canvas/square_cell_label.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show FixedOffsetTimeZone, LocalTimeZone, OffsetDateTime, SquareMode;

import '../support/dst_zone.dart';

final OffsetDateTime _utcAnchor = OffsetDateTime(DateTime.utc(2022, 1, 4), 0);

SquareCellLabel _label(
  SquareMode mode,
  int n, {
  OffsetDateTime? anchor,
  int step = 4,
  LocalTimeZone? zone,
  bool monthFirst = false,
}) => squareCellLabel(
  mode: mode,
  anchor: anchor ?? _utcAnchor,
  n: n,
  stepHours: step,
  zone: zone ?? FixedOffsetTimeZone(0),
  monthFirst: monthFirst,
);

void main() {
  group('numbers mode', () {
    test('passes the cell number through, grouped', () {
      expect(_label(SquareMode.numbers, 1).primary, '1');
      expect(_label(SquareMode.numbers, 1771).primary, '1,771');
      expect(_label(SquareMode.numbers, 3721).primary, '3,721');
      expect(_label(SquareMode.numbers, 1771).secondary, isNull);
    });
  });

  group('dates mode', () {
    test('cell 1 is the anchor date, then one day per cell', () {
      expect(_label(SquareMode.dates, 1).primary, '4.1.22');
      expect(_label(SquareMode.dates, 2).primary, '5.1.22');
      expect(_label(SquareMode.dates, 2).secondary, isNull);
    });

    test('rolls over the year', () {
      expect(_label(SquareMode.dates, 362).primary, '31.12.22');
      expect(_label(SquareMode.dates, 363).primary, '1.1.23');
    });

    test("uses the anchor's own calendar date, not its UTC date", () {
      // 4 Jan 2022 00:30 at +02:00 is 3 Jan 22:30 UTC.
      final anchor = OffsetDateTime(DateTime.utc(2022, 1, 3, 22, 30), 120);
      expect(_label(SquareMode.dates, 1, anchor: anchor).primary, '4.1.22');
    });
  });

  group('date and time mode', () {
    test('date over time, four hours per cell', () {
      final first = _label(SquareMode.datetime, 1);
      expect(first.primary, '4.1.22');
      expect(first.secondary, '00:00');
      expect(_label(SquareMode.datetime, 2).secondary, '04:00');
      final seventh = _label(SquareMode.datetime, 7);
      expect(seventh.primary, '5.1.22');
      expect(seventh.secondary, '00:00');
    });

    test('shows the device zone', () {
      final cell = _label(
        SquareMode.datetime,
        2,
        zone: FixedOffsetTimeZone(120),
      );
      expect(cell.primary, '4.1.22');
      expect(cell.secondary, '06:00');
    });

    test('a clock change shows as a one-hour jump', () {
      // Anchor 26 Mar 2026 18:00Z (20:00 local, +120): cell 2 is 22:00Z, the
      // moment the clock moves to +180, so it reads 01:00 local, not 00:00.
      final anchor = OffsetDateTime(DateTime.utc(2026, 3, 26, 18), 0);
      const zone = DstTestZone();
      expect(
        _label(SquareMode.datetime, 1, anchor: anchor, zone: zone).secondary,
        '20:00',
      );
      expect(
        _label(SquareMode.datetime, 2, anchor: anchor, zone: zone).secondary,
        '01:00',
      );
    });
  });

  test('labels with equal text are equal', () {
    expect(
      const SquareCellLabel('4.1.22', '04:00'),
      const SquareCellLabel('4.1.22', '04:00'),
    );
    expect(
      const SquareCellLabel('4.1.22'),
      isNot(const SquareCellLabel('4.1.22', '04:00')),
    );
  });
}
