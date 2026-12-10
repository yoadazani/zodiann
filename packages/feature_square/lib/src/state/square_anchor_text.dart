import 'package:flutter/foundation.dart' show immutable;
import 'package:gann_core/gann_core.dart' show LocalTimeZone, OffsetDateTime;

import 'square_anchor.dart' show anchorAtInstant, anchorAtLocalMidnight;

// The Square anchor field's text (ZOD-SQR-002, SQ-5, L-7, L-12).
//
// INTERIM: ZOD-L10-010 centralises date formatting and the English date-order
// setting, and replaces this file (the wheel has the same interim copy). English
// is day-first, Hebrew is `d.M.yyyy`; both use Western digits and 24-hour time.
// Pure: no riverpod, no widgets (ARCH-3).

/// The result of reading the field's text.
@immutable
sealed class ParsedAnchor {
  const ParsedAnchor();
}

/// The text names this anchor.
final class AnchorParsed extends ParsedAnchor {
  /// A valid anchor.
  const AnchorParsed(this.anchor);

  /// The anchor, with the zone's offset at its instant.
  final OffsetDateTime anchor;
}

/// The text is not a real date (or date and time) in the language's format.
final class AnchorMalformed extends ParsedAnchor {
  /// A malformed value.
  const AnchorMalformed();
}

/// The wall-clock time is skipped by a clock change in the zone (NFR-A3).
final class AnchorTimeSkipped extends ParsedAnchor {
  /// A skipped time.
  const AnchorTimeSkipped();
}

String _two(int n) => n.toString().padLeft(2, '0');

/// The date part, from a UTC-flagged carrier of wall-clock fields.
String formatAnchorDate(DateTime wall, {required bool hebrew}) {
  final year = wall.year.toString().padLeft(4, '0');
  return hebrew
      ? '${wall.day}.${wall.month}.$year'
      : '${_two(wall.day)}/${_two(wall.month)}/$year';
}

/// The date and time, 24-hour.
String formatAnchorDateTime(DateTime wall, {required bool hebrew}) =>
    '${formatAnchorDate(wall, hebrew: hebrew)} '
    '${_two(wall.hour)}:${_two(wall.minute)}';

final RegExp _englishDate = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$');
final RegExp _hebrewDate = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4})$');
final RegExp _englishMoment = RegExp(
  r'^(\d{1,2})/(\d{1,2})/(\d{4}) +(\d{1,2}):(\d{2})$',
);
final RegExp _hebrewMoment = RegExp(
  r'^(\d{1,2})\.(\d{1,2})\.(\d{4}) +(\d{1,2}):(\d{2})$',
);

/// Whether [day]/[month]/[year] is a real calendar date, years 1 to 9999.
bool _realDate(int year, int month, int day) {
  if (year < 1 || month < 1 || month > 12 || day < 1) return false;
  final probe = DateTime.utc(year, month, day);
  return probe.month == month && probe.day == day;
}

/// Reads [text] as a date: that day at 00:00 in [zone] (dates mode).
ParsedAnchor parseAnchorDate(
  String text,
  LocalTimeZone zone, {
  required bool hebrew,
}) {
  final m = (hebrew ? _hebrewDate : _englishDate).firstMatch(text.trim());
  if (m == null) return const AnchorMalformed();
  final day = int.parse(m[1]!);
  final month = int.parse(m[2]!);
  final year = int.parse(m[3]!);
  if (!_realDate(year, month, day)) return const AnchorMalformed();
  return AnchorParsed(anchorAtLocalMidnight(year, month, day, zone));
}

/// Reads [text] as a date and time on [zone]'s wall clock (date-and-time
/// mode). A skipped time is [AnchorTimeSkipped]; a repeated one takes the
/// first occurrence.
ParsedAnchor parseAnchorDateTime(
  String text,
  LocalTimeZone zone, {
  required bool hebrew,
}) {
  final m = (hebrew ? _hebrewMoment : _englishMoment).firstMatch(text.trim());
  if (m == null) return const AnchorMalformed();
  final day = int.parse(m[1]!);
  final month = int.parse(m[2]!);
  final year = int.parse(m[3]!);
  final hour = int.parse(m[4]!);
  final minute = int.parse(m[5]!);
  if (!_realDate(year, month, day) || hour > 23 || minute > 59) {
    return const AnchorMalformed();
  }
  final utc = utcFromLocalWallClock(year, month, day, hour, minute, zone);
  if (utc == null) return const AnchorTimeSkipped();
  return AnchorParsed(anchorAtInstant(utc, zone));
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
