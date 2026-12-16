import 'package:astro_core/astro_core.dart'
    show SupportedDateRange, SupportedRangeSide;
import 'package:flutter/foundation.dart';
import 'package:gann_core/gann_core.dart' show LocalTimeZone, localWallClock;
import 'package:shared_ui/shared_ui.dart' show ZodiannLocalizations;

// The wheel's date-and-time field text (ZOD-WHL-014, WH-11, L-12).
//
// INTERIM: ZOD-L10-010 centralises date formatting and the English date-order
// setting, and replaces this file. English is day-first (the kit's `fmtField`),
// Hebrew is `d.M.yyyy`; both use Western digits and 24-hour time (L-7, L-12).

/// Why the field's text was not accepted, or the instant it names.
@immutable
sealed class ParsedMomentResult {
  const ParsedMomentResult();
}

/// The text names this UTC instant, inside the supported range.
final class ParsedMoment extends ParsedMomentResult {
  /// A valid instant.
  const ParsedMoment(this.utc);

  /// The instant, UTC.
  final DateTime utc;
}

/// The text is not a real date and time in the locale's format.
final class MalformedMoment extends ParsedMomentResult {
  /// A malformed value.
  const MalformedMoment();
}

/// The wall-clock time is skipped by a clock change in the zone (NFR-A3).
final class NonexistentLocalTime extends ParsedMomentResult {
  /// A skipped time.
  const NonexistentLocalTime();
}

/// The instant is outside `SupportedDateRange`, judged on the UTC instant.
final class MomentOutsideSupportedRange extends ParsedMomentResult {
  /// An out-of-range instant.
  const MomentOutsideSupportedRange();
}

/// The out-of-range message (R-2, NFR-R2): the supported range's ends as
/// [zone]'s wall clock, so the text agrees with what was typed (the range is
/// judged on the UTC instant). Used by the time field and the wheel banner.
String wheelRangeMessage(
  ZodiannLocalizations l10n,
  LocalTimeZone zone, {
  required bool hebrew,
}) => l10n.rangeOutsideSupported(
  formatWallClock(
    localWallClock(SupportedDateRange.start, zone),
    hebrew: hebrew,
  ),
  formatWallClock(localWallClock(SupportedDateRange.end, zone), hebrew: hebrew),
);

String _two(int n) => n.toString().padLeft(2, '0');

/// The field text for [utc], in [zone]'s wall clock.
String formatWheelMoment(
  DateTime utc,
  LocalTimeZone zone, {
  required bool hebrew,
}) => formatWallClock(localWallClock(utc, zone), hebrew: hebrew);

/// The field text for [wall], a UTC-flagged carrier of wall-clock fields (as
/// `localWallClock` returns).
String formatWallClock(DateTime wall, {required bool hebrew}) =>
    '${formatWallDate(wall, hebrew: hebrew)} ${formatWallTime(wall)}';

/// The time part of [formatWallClock], 24-hour.
String formatWallTime(DateTime wall) =>
    '${_two(wall.hour)}:${_two(wall.minute)}';

/// The date part of [formatWallClock].
String formatWallDate(DateTime wall, {required bool hebrew}) {
  final year = wall.year.toString().padLeft(4, '0');
  return hebrew
      ? '${wall.day}.${wall.month}.$year'
      : '${_two(wall.day)}/${_two(wall.month)}/$year';
}

final RegExp _english = RegExp(
  r'^(\d{1,2})/(\d{1,2})/(\d{4})\s+(\d{1,2}):(\d{2})$',
);
final RegExp _hebrew = RegExp(
  r'^(\d{1,2})\.(\d{1,2})\.(\d{4})\s+(\d{1,2}):(\d{2})$',
);

/// Reads [text] as a local date and time in [zone].
///
/// Strict: a real calendar date, hours 0 to 23, minutes 0 to 59. A skipped
/// wall-clock time is [NonexistentLocalTime]; a repeated one takes the first
/// occurrence. The range check is on the UTC instant.
ParsedMomentResult parseWheelMoment(
  String text,
  LocalTimeZone zone, {
  required bool hebrew,
}) {
  final m = (hebrew ? _hebrew : _english).firstMatch(text.trim());
  if (m == null) return const MalformedMoment();
  final day = int.parse(m[1]!);
  final month = int.parse(m[2]!);
  final year = int.parse(m[3]!);
  final hour = int.parse(m[4]!);
  final minute = int.parse(m[5]!);
  if (month < 1 || month > 12 || hour > 23 || minute > 59) {
    return const MalformedMoment();
  }
  final probe = DateTime.utc(year, month, day);
  if (probe.month != month || probe.day != day) return const MalformedMoment();
  final utc = utcFromLocalWallClock(year, month, day, hour, minute, zone);
  if (utc == null) return const NonexistentLocalTime();
  if (SupportedDateRange.classify(utc) != SupportedRangeSide.inside) {
    return const MomentOutsideSupportedRange();
  }
  return ParsedMoment(utc);
}

final RegExp _englishDate = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$');
final RegExp _hebrewDate = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4})$');

/// The date typed in the locale's format (that of [formatWallDate]), as a UTC
/// midnight, or null when [text] is not a real date in it.
DateTime? parseWallDate(String text, {required bool hebrew}) {
  final m = (hebrew ? _hebrewDate : _englishDate).firstMatch(text.trim());
  if (m == null) return null;
  final day = int.parse(m[1]!);
  final month = int.parse(m[2]!);
  final date = DateTime.utc(int.parse(m[3]!), month, day);
  return date.month == month && date.day == day ? date : null;
}

/// The UTC instant whose wall clock in [zone] reads the given fields, or null
/// when [zone] skips that time. A repeated time gives the first occurrence.
///
/// [LocalTimeZone] only maps an instant to an offset, so the candidates are
/// built from the offsets a day either side and kept when they round-trip.
DateTime? utcFromLocalWallClock(
  int year,
  int month,
  int day,
  int hour,
  int minute,
  LocalTimeZone zone,
) {
  final wall = DateTime.utc(year, month, day, hour, minute);
  const day1 = Duration(hours: 24);
  DateTime? best;
  for (final probe in [wall.subtract(day1), wall.add(day1)]) {
    final candidate = wall.subtract(
      Duration(minutes: zone.offsetMinutesAt(probe)),
    );
    final roundTrip = candidate.add(
      Duration(minutes: zone.offsetMinutesAt(candidate)),
    );
    if (roundTrip != wall) continue;
    if (best == null || candidate.isBefore(best)) best = candidate;
  }
  return best;
}

/// "UTC+2", "UTC+5:30", "UTC-3". Locale-neutral: the caller lays it out left
/// to right inside right-to-left text (L-7).
String formatUtcOffset(int minutes) {
  final sign = minutes < 0 ? '-' : '+';
  final abs = minutes.abs();
  final h = abs ~/ 60;
  final m = abs % 60;
  return m == 0 ? 'UTC$sign$h' : 'UTC$sign$h:${_two(m)}';
}
