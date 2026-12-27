/// Excel's 1900 date system: the conversion between calendar values and the
/// serial numbers a worksheet stores, and the bounds the Square export keeps
/// in one place (ZOD-XLS-003).
///
/// Excel counts a 29.2.1900 that never existed: serial 60 is that day, so
/// dates from 1900-03-01 count from 1899-12-30 and the two months before it
/// from 1899-12-31. LibreOffice and Google Sheets show serials 1 to 59 one day
/// earlier (spike finding F3). Serial 60 is never produced here.
library;

/// The date bounds of the export, as named constants so the validation, the
/// exporter's checks and the tests all read one definition. After the owner's
/// Excel and Google Sheets checks they can be relaxed together: set
/// [anchorFloorSerial] to [firstSerial] and [rejectGridCrossingPhantomDay] to
/// `false`.
abstract final class ExcelDateLimits {
  /// 1900-01-01, the spec's floor ("an anchor date before 1900 is not
  /// supported in Excel").
  static const firstSerial = 1;

  /// The non-existent 29.2.1900.
  static const phantomSerial = 60;

  /// The lowest anchor the export accepts and the lower bound of the anchor
  /// cell's own validation in the date modes: 1900-03-01, so a grid never
  /// crosses [phantomSerial] unnoticed (owner decision, ZOD-XLS-003).
  static const anchorFloorSerial = 61;

  /// Whether a dates or date-and-time grid that reaches [phantomSerial] is
  /// refused at export.
  static const rejectGridCrossingPhantomDay = true;

  /// 9999-12-31, Excel's last day.
  static const lastSerial = 2958465;

  /// The first serial Excel cannot hold: a last cell at or above it is
  /// refused.
  static const beyondLastSerial = 2958466;

  /// The upper bound of the date-and-time anchor validation: above 23:59:59
  /// (0.99998842) on the last day, so every time on it is accepted.
  static const lastMoment = 2958465.99999999;
}

final _day0 = DateTime.utc(1899, 12, 30);
final _day0Early = DateTime.utc(1899, 12, 31);
final _march1900 = DateTime.utc(1900, 3, 1);
final _first = DateTime.utc(1900, 1, 1);
final _last = DateTime.utc(9999, 12, 31);

const _msPerDay = 86400000;

/// The Excel serial of the calendar date of [date] (UTC-flagged, as
/// `gann_core` returns dates; only year, month and day count).
///
/// Throws [ArgumentError] for a date before 1900-01-01 or after 9999-12-31.
int excelSerialOfDate(DateTime date) {
  final d = DateTime.utc(date.year, date.month, date.day);
  if (d.isBefore(_first) || d.isAfter(_last)) {
    throw ArgumentError.value(date, 'date', 'outside 1900-01-01 to 9999-12-31');
  }
  final base = d.isBefore(_march1900) ? _day0Early : _day0;
  return d.difference(base).inDays;
}

/// The Excel serial of [wallClock] (UTC-flagged calendar and clock fields):
/// the date's serial plus the time of day as a fraction of a day, to the
/// millisecond. Throws [ArgumentError] like [excelSerialOfDate].
double excelSerialOfWallClock(DateTime wallClock) {
  final days = excelSerialOfDate(wallClock);
  final ms =
      ((wallClock.hour * 60 + wallClock.minute) * 60 + wallClock.second) *
          1000 +
      wallClock.millisecond;
  return days + ms / _msPerDay;
}

/// The calendar date (UTC-flagged) of the serial [serial]. Throws
/// [ArgumentError] for serial 60 (the non-existent day), anything below 1 and
/// anything above 2958465.
DateTime excelDateOfSerial(int serial) {
  if (serial < ExcelDateLimits.firstSerial ||
      serial == ExcelDateLimits.phantomSerial ||
      serial > ExcelDateLimits.lastSerial) {
    throw ArgumentError.value(serial, 'serial', 'not a representable date');
  }
  final base = serial < ExcelDateLimits.phantomSerial ? _day0Early : _day0;
  return DateTime.utc(base.year, base.month, base.day + serial);
}
