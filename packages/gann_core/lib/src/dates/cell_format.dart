/// Cell text in the Square of Nine (SQ-3, SQ-4; T-FMT-1; MASTER.md §8.2).
///
/// Dates are `d.m.yy`: **no leading zero on the day or month**, and the
/// **year always two digits** (2005 → `05`), matching `yy` in MASTER §8.2/§13
/// and Excel's `d.m.yy` (EX-1). Times are `HH:MM`, 24-hour, zero-padded.
///
/// The day-first form is the default. English month-first order (L-12) is
/// `monthFirst: true`, which the date-format rule in `shared_ui` sets (ZOD-L10-010).
library;

/// Formats a calendar date as `d.m.yy`, e.g. `4.1.24`, `14.11.24`, `5.1.05`;
/// with [monthFirst] as `m.d.yy` (`1.4.24`), the English month-first order.
/// [date] must be a UTC-flagged carrier (as returned by `cellDate` and
/// `localWallClock`); otherwise [ArgumentError].
String formatCellDate(DateTime date, {bool monthFirst = false}) {
  _requireUtc(date, 'date');
  final yy = (date.year % 100).toString().padLeft(2, '0');
  return monthFirst
      ? '${date.month}.${date.day}.$yy'
      : '${date.day}.${date.month}.$yy';
}

/// Formats a wall clock as `HH:MM`, e.g. `04:00`, `23:59`. [wallClock] must
/// be a UTC-flagged carrier (as returned by `localWallClock`); otherwise
/// [ArgumentError].
String formatCellTime(DateTime wallClock) {
  _requireUtc(wallClock, 'wallClock');
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(wallClock.hour)}:${two(wallClock.minute)}';
}

void _requireUtc(DateTime value, String name) {
  if (!value.isUtc) throw ArgumentError.value(value, name, 'must be UTC');
}

/// Formats a cell number with a comma between each group of three digits,
/// e.g. `1,771` (SQ-2; `kit.js` `fmtInt`). The separator is fixed, not taken
/// from the locale: Western digits are used in both languages (L-14).
/// Throws [ArgumentError] for [n] below 1.
String formatCellNumber(int n) {
  if (n < 1) throw ArgumentError.value(n, 'n', 'must be at least 1');
  final digits = n.toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return out.toString();
}
