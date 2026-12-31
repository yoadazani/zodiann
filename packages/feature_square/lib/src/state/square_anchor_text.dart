import 'package:gann_core/gann_core.dart' show LocalTimeZone, OffsetDateTime;
import 'package:shared_ui/shared_ui.dart' show DateFormatRule;

import 'square_anchor.dart'
    show anchorAtInstant, anchorAtLocalMidnight, utcFromLocalWallClock;

// The Square anchor field's text (ZOD-SQR-002, SQ-5, L-7, L-12). The formats
// and the reading of the typed fields belong to `DateFormatRule`
// (ZOD-L10-010); this file adds the zone (a skipped time) and the anchor.
// Pure: no riverpod, no widgets (ARCH-3).

/// The result of reading the field's text.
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

/// Whether [f] is a date the anchor accepts: years 1 to 9999.
bool _anchorYear(int year) => year >= 1;

/// Reads [text] as a date in [rule]'s format: that day at 00:00 in [zone]
/// (dates mode).
ParsedAnchor parseAnchorDate(
  String text,
  LocalTimeZone zone, {
  required DateFormatRule rule,
}) {
  final f = rule.parseDate(text);
  if (f == null || !_anchorYear(f.year)) return const AnchorMalformed();
  return AnchorParsed(anchorAtLocalMidnight(f.year, f.month, f.day, zone));
}

/// Reads [text] as a date and time on [zone]'s wall clock in [rule]'s format
/// (date-and-time mode). A skipped time is [AnchorTimeSkipped]; a repeated one
/// takes the first occurrence.
ParsedAnchor parseAnchorDateTime(
  String text,
  LocalTimeZone zone, {
  required DateFormatRule rule,
}) {
  final f = rule.parseDateTime(text);
  if (f == null || !_anchorYear(f.year)) return const AnchorMalformed();
  final utc = utcFromLocalWallClock(
    f.year,
    f.month,
    f.day,
    f.hour,
    f.minute,
    zone,
  );
  if (utc == null) return const AnchorTimeSkipped();
  return AnchorParsed(anchorAtInstant(utc, zone));
}
