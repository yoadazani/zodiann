import 'package:astro_core/astro_core.dart'
    show SupportedDateRange, SupportedRangeSide;
import 'package:flutter/foundation.dart';
import 'package:gann_core/gann_core.dart' show LocalTimeZone, localWallClock;
import 'package:shared_ui/shared_ui.dart'
    show DateFormatRule, ZodiannLocalizations;

// The wheel's date-and-time field text (ZOD-WHL-014, WH-11, L-12). The formats
// and the reading of typed text belong to `DateFormatRule` (ZOD-L10-010); this
// file adds the zone and the supported range.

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
  required DateFormatRule rule,
}) => l10n.rangeOutsideSupported(
  rule.shown(
    rule.formatDateTime(localWallClock(SupportedDateRange.start, zone)),
  ),
  rule.shown(rule.formatDateTime(localWallClock(SupportedDateRange.end, zone))),
);

/// The field text for [utc], in [zone]'s wall clock.
String formatWheelMoment(
  DateTime utc,
  LocalTimeZone zone, {
  required DateFormatRule rule,
}) => rule.formatDateTime(localWallClock(utc, zone));

/// Reads [text] as a local date and time in [zone], in [rule]'s format.
///
/// Strict: a real calendar date, hours 0 to 23, minutes 0 to 59. A skipped
/// wall-clock time is [NonexistentLocalTime]; a repeated one takes the first
/// occurrence. The range check is on the UTC instant (so year 0 is a real
/// date here and lands outside the range).
ParsedMomentResult parseWheelMoment(
  String text,
  LocalTimeZone zone, {
  required DateFormatRule rule,
}) {
  final f = rule.parseDateTime(text);
  if (f == null) return const MalformedMoment();
  final utc = utcFromLocalWallClock(
    f.year,
    f.month,
    f.day,
    f.hour,
    f.minute,
    zone,
  );
  if (utc == null) return const NonexistentLocalTime();
  if (SupportedDateRange.classify(utc) != SupportedRangeSide.inside) {
    return const MomentOutsideSupportedRange();
  }
  return ParsedMoment(utc);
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

String _two(int n) => n.toString().padLeft(2, '0');

/// "UTC+2", "UTC+5:30", "UTC-3". Locale-neutral: the caller lays it out left
/// to right inside right-to-left text (L-7).
String formatUtcOffset(int minutes) {
  final sign = minutes < 0 ? '-' : '+';
  final abs = minutes.abs();
  final h = abs ~/ 60;
  final m = abs % 60;
  return m == 0 ? 'UTC$sign$h' : 'UTC$sign$h:${_two(m)}';
}
