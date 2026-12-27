import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/src/ooxml/excel_dates.dart';

void main() {
  group('excelSerialOfDate', () {
    test('the 1900 system: 1900-01-01 is 1, 1900-03-01 is 61, never 60', () {
      expect(excelSerialOfDate(DateTime.utc(1900, 1, 1)), 1);
      expect(excelSerialOfDate(DateTime.utc(1900, 1, 31)), 31);
      expect(excelSerialOfDate(DateTime.utc(1900, 2, 28)), 59);
      expect(excelSerialOfDate(DateTime.utc(1900, 3, 1)), 61);
    });

    test('known later dates', () {
      expect(excelSerialOfDate(DateTime.utc(2026, 12, 27)), 46383);
      expect(excelSerialOfDate(DateTime.utc(2100, 12, 31)), 73415);
      expect(excelSerialOfDate(DateTime.utc(9999, 12, 31)), 2958465);
    });

    test('a date before 1900-01-01 or after 9999-12-31 throws', () {
      expect(
        () => excelSerialOfDate(DateTime.utc(1899, 12, 31)),
        throwsArgumentError,
      );
      expect(
        () => excelSerialOfDate(DateTime.utc(10000, 1, 1)),
        throwsArgumentError,
      );
    });

    test('only the calendar fields count, not the clock', () {
      expect(excelSerialOfDate(DateTime.utc(2026, 12, 27, 23, 59, 59)), 46383);
    });
  });

  group('excelSerialOfWallClock', () {
    test('adds the time of day as a fraction', () {
      expect(excelSerialOfWallClock(DateTime.utc(2026, 12, 27)), 46383);
      expect(excelSerialOfWallClock(DateTime.utc(2026, 12, 27, 12)), 46383.5);
      expect(
        excelSerialOfWallClock(DateTime.utc(2026, 12, 27, 18, 30)),
        closeTo(46383 + 18.5 / 24, 1e-12),
      );
    });

    test('the last second of the last day is below the validation bound', () {
      final v = excelSerialOfWallClock(DateTime.utc(9999, 12, 31, 23, 59, 59));
      expect(v, lessThanOrEqualTo(ExcelDateLimits.lastMoment));
      expect(v, lessThan(ExcelDateLimits.beyondLastSerial));
    });

    test('a wall clock before 1900-01-01 throws', () {
      expect(
        () => excelSerialOfWallClock(DateTime.utc(1899, 12, 31, 23)),
        throwsArgumentError,
      );
    });
  });

  group('excelDateOfSerial', () {
    test('round trips every day from 1900-01-01 to 2100-12-31 except 60', () {
      var d = DateTime.utc(1900, 1, 1);
      final end = DateTime.utc(2100, 12, 31);
      while (!d.isAfter(end)) {
        expect(excelDateOfSerial(excelSerialOfDate(d)), d, reason: '$d');
        d = DateTime.utc(d.year, d.month, d.day + 1);
      }
    });

    test('round trips the last day', () {
      expect(excelDateOfSerial(2958465), DateTime.utc(9999, 12, 31));
    });

    test('serial 0, 60, a negative and one past the last throw', () {
      for (final bad in [-1, 0, 60, 2958466]) {
        expect(() => excelDateOfSerial(bad), throwsArgumentError);
      }
    });
  });

  group('ExcelDateLimits', () {
    test('the bounds agree with each other', () {
      expect(ExcelDateLimits.firstSerial, 1);
      expect(ExcelDateLimits.phantomSerial, 60);
      expect(ExcelDateLimits.anchorFloorSerial, 61);
      expect(ExcelDateLimits.lastSerial, 2958465);
      expect(ExcelDateLimits.beyondLastSerial, 2958466);
      expect(ExcelDateLimits.rejectGridCrossingPhantomDay, isTrue);
    });
  });
}
