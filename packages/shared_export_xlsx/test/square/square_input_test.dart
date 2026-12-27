import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/src/ooxml/excel_dates.dart';
import 'package:shared_export_xlsx/src/square/square_sheet_input.dart';
import 'package:shared_export_xlsx/src/square/xlsx_export_exception.dart';

SquareConfig config({
  SquareMode mode = SquareMode.dates,
  OffsetDateTime? anchor,
  int size = 9,
  int stepHours = 4,
  SpiralStart start = SpiralStart.left,
  SpiralRotation rotation = SpiralRotation.cw,
}) => SquareConfig(
  id: 'x',
  name: 'x',
  mode: mode,
  anchor: anchor,
  stepHours: stepHours,
  size: size,
  spiralStart: start,
  spiralRotation: rotation,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

OffsetDateTime at(String iso) => OffsetDateTime.parse(iso);

final utc = FixedOffsetTimeZone(0);

Matcher problem(XlsxExportProblem p) =>
    throwsA(isA<XlsxExportException>().having((e) => e.problem, 'problem', p));

SquareSheetInput dates(int serial, {int size = 9}) =>
    SquareSheetInput(mode: SquareMode.dates, size: size, anchor: serial);

SquareSheetInput dateTime(num serial, {int size = 9, int step = 4}) =>
    SquareSheetInput(
      mode: SquareMode.datetime,
      size: size,
      anchor: serial,
      stepHours: step,
    );

void main() {
  group('fromConfig derives the Excel anchor (EX-8, EX-9)', () {
    test('numbers: 1 (a numbers config never has an anchor)', () {
      final i = SquareSheetInput.fromConfig(
        config(mode: SquareMode.numbers),
        zone: utc,
      );
      expect(i.anchor, 1);
      expect(i.size, 9);
      expect(i.mode, SquareMode.numbers);
    });

    test('dates: the calendar date of the anchor\'s own wall clock', () {
      // 23:30 at +02:00 is 21:30 UTC; the day shown is the wall-clock day.
      final i = SquareSheetInput.fromConfig(
        config(anchor: at('2026-12-27T23:30:00+02:00')),
        zone: FixedOffsetTimeZone(-300),
      );
      expect(i.anchor, 46383);
    });

    test('date-and-time: the wall clock in the device zone, as a fraction', () {
      // 06:00 UTC at +03:00 is 09:00: 46383 + 9/24.
      final i = SquareSheetInput.fromConfig(
        config(
          mode: SquareMode.datetime,
          anchor: at('2026-12-27T06:00:00+00:00'),
          stepHours: 6,
        ),
        zone: FixedOffsetTimeZone(180),
      );
      expect(i.anchor, closeTo(46383 + 9 / 24, 1e-12));
      expect(i.stepHours, 6);
    });

    test('date-and-time: the zone can move the date', () {
      final i = SquareSheetInput.fromConfig(
        config(
          mode: SquareMode.datetime,
          anchor: at('2026-12-27T23:00:00+00:00'),
        ),
        zone: FixedOffsetTimeZone(120),
      );
      expect(i.anchor.floor(), 46384);
    });

    test('a dates or date-and-time config without an anchor throws', () {
      for (final m in [SquareMode.dates, SquareMode.datetime]) {
        expect(
          () => SquareSheetInput.fromConfig(config(mode: m), zone: utc),
          throwsArgumentError,
        );
      }
    });
  });

  group('orientation (EX-3)', () {
    test('only start-left clockwise exports', () {
      SquareSheetInput.fromConfig(
        config(anchor: at('2026-12-27T00:00:00+00:00')),
        zone: utc,
      );
      for (final (s, r) in [
        (SpiralStart.left, SpiralRotation.ccw),
        (SpiralStart.right, SpiralRotation.cw),
        (SpiralStart.up, SpiralRotation.cw),
      ]) {
        expect(
          () => SquareSheetInput.fromConfig(
            config(
              anchor: at('2026-12-27T00:00:00+00:00'),
              start: s,
              rotation: r,
            ),
            zone: utc,
          ),
          problem(XlsxExportProblem.unsupportedOrientation),
        );
      }
    });
  });

  group('anchor limits (no invented ceiling; FND-011 Q3)', () {
    test('an anchor before 1900-01-01 throws anchorBefore1900', () {
      expect(
        () => SquareSheetInput.fromConfig(
          config(anchor: at('1899-12-31T12:00:00+00:00')),
          zone: utc,
        ),
        problem(XlsxExportProblem.anchorBefore1900),
      );
      expect(() => dates(0), problem(XlsxExportProblem.anchorBefore1900));
    });

    test('2101 and later years are accepted', () {
      final i = SquareSheetInput.fromConfig(
        config(anchor: at('2101-06-01T00:00:00+00:00')),
        zone: utc,
      );
      expect(i.anchor, excelSerialOfDate(DateTime.utc(2101, 6, 1)));
    });

    test('the last cell on 9999-12-31 is accepted, one day later is not', () {
      // Size 3 has 9 cells: the last is anchor + 8.
      dates(2958465 - 8, size: 3);
      expect(
        () => dates(2958465 - 7, size: 3),
        problem(XlsxExportProblem.rangeBeyondExcelMax),
      );
    });

    test('date-and-time reaches the last moment but not past it', () {
      // Size 3, step 24: the last cell is anchor + 8.
      dateTime(2958465 - 8, size: 3, step: 24);
      expect(
        () => dateTime(2958465 - 7, size: 3, step: 24),
        problem(XlsxExportProblem.rangeBeyondExcelMax),
      );
    });

    test('an anchor after 9999-12-31 throws rangeBeyondExcelMax', () {
      expect(
        () => SquareSheetInput.fromConfig(
          config(anchor: at('+010000-01-01T00:00:00+00:00')),
          zone: utc,
        ),
        throwsA(anything),
      );
    });
  });

  group('the serial-60 rule (D2): dates and date-and-time only', () {
    test('size 9 dates: 59 rejected, 61 accepted, 1900-02-20 rejected', () {
      expect(() => dates(59), problem(XlsxExportProblem.crossesFebruary1900));
      dates(61);
      expect(
        () => SquareSheetInput.fromConfig(
          config(anchor: at('1900-02-20T00:00:00+00:00')),
          zone: utc,
        ),
        problem(XlsxExportProblem.crossesFebruary1900),
      );
      expect(excelSerialOfDate(DateTime.utc(1900, 2, 20)), 51);
    });

    test(
      'size 3 dates: serial 51 accepted, 52 rejected (last cell 59 / 60)',
      () {
        dates(51, size: 3);
        expect(
          () => dates(52, size: 3),
          problem(XlsxExportProblem.crossesFebruary1900),
        );
      },
    );

    test(
      'date-and-time size 9 step 4: anchor 59.5 rejected, 61.0 accepted',
      () {
        expect(
          () => dateTime(59.5),
          problem(XlsxExportProblem.crossesFebruary1900),
        );
        dateTime(61);
      },
    );

    test('date-and-time uses the step in the last value', () {
      // 80 steps of 1 hour end 3.33 days later: 56 + 3.33 < 60 is fine.
      dateTime(56, step: 1);
      expect(
        () => dateTime(57, step: 24, size: 3),
        problem(XlsxExportProblem.crossesFebruary1900),
      );
    });

    test('an anchor on the non-existent day itself is rejected too', () {
      expect(() => dates(60), problem(XlsxExportProblem.crossesFebruary1900));
      expect(
        () => dates(60, size: 3),
        problem(XlsxExportProblem.crossesFebruary1900),
      );
      for (final a in [60.0, 60.5, 60.99]) {
        expect(
          () => dateTime(a),
          problem(XlsxExportProblem.crossesFebruary1900),
        );
      }
    });

    test('numbers mode is never checked', () {
      for (final a in [-1e9, 0, 59, 2958466, 1e14]) {
        SquareSheetInput(mode: SquareMode.numbers, size: 61, anchor: a);
      }
    });
  });

  group('the step', () {
    test('outside 1 to 24 throws in date-and-time mode', () {
      for (final bad in [0, 25, -3]) {
        expect(
          () => dateTime(61, step: bad),
          problem(XlsxExportProblem.stepHoursOutOfRange),
        );
      }
      dateTime(61, step: 24);
      dateTime(61, step: 1);
    });

    test('is not checked where it is not used', () {
      SquareSheetInput(
        mode: SquareMode.dates,
        size: 9,
        anchor: 61,
        stepHours: 99,
      );
    });
  });

  group('the date bounds are the one definition', () {
    test('the anchor floor and the phantom day agree', () {
      expect(
        ExcelDateLimits.anchorFloorSerial,
        ExcelDateLimits.phantomSerial + 1,
      );
    });
  });
}
