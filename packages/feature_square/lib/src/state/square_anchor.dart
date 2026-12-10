import 'package:gann_core/gann_core.dart'
    show LocalTimeZone, OffsetDateTime, SquareMode, localWallClock;

import 'square_anchor_text.dart' show utcFromLocalWallClock;

// Building and reading the Square anchor (ZOD-SQR-002, SQ-5, DATA-4).
// Pure functions of an instant and a zone: no riverpod, no widgets (ARCH-3).

/// The anchor at [utc] with the offset [zone] has at that instant.
OffsetDateTime anchorAtInstant(DateTime utc, LocalTimeZone zone) =>
    OffsetDateTime(utc, zone.offsetMinutesAt(utc));

/// The anchor at local 00:00 of the given date in [zone].
///
/// When [zone] skips that midnight, the anchor takes the offset in effect at
/// noon of that date, so it still reads that date at 00:00.
OffsetDateTime anchorAtLocalMidnight(
  int year,
  int month,
  int day,
  LocalTimeZone zone,
) {
  final utc = utcFromLocalWallClock(year, month, day, 0, 0, zone);
  if (utc != null) return anchorAtInstant(utc, zone);
  final offset = zone.offsetMinutesAt(DateTime.utc(year, month, day, 12));
  return OffsetDateTime(
    DateTime.utc(year, month, day).subtract(Duration(minutes: offset)),
    offset,
  );
}

/// Today (in [zone]) at 00:00: the default anchor, and "Anchor to today".
OffsetDateTime todayAnchor(DateTime nowUtc, LocalTimeZone zone) {
  final local = localWallClock(nowUtc, zone);
  return anchorAtLocalMidnight(local.year, local.month, local.day, zone);
}

/// [nowUtc] to the minute: "Anchor to now".
OffsetDateTime nowAnchor(DateTime nowUtc, LocalTimeZone zone) {
  final us = nowUtc.microsecondsSinceEpoch;
  final floored = DateTime.fromMicrosecondsSinceEpoch(
    us - us % Duration.microsecondsPerMinute,
    isUtc: true,
  );
  return anchorAtInstant(floored, zone);
}

/// The wall clock the anchor field shows: in date-and-time mode the instant in
/// the device [zone] (so it matches the centre cell after travel); otherwise
/// the anchor's own wall clock, whose date does not move with travel.
DateTime anchorShownWallClock(
  OffsetDateTime anchor,
  SquareMode mode,
  LocalTimeZone zone,
) => mode == SquareMode.datetime
    ? localWallClock(anchor.instant, zone)
    : anchor.wallClock;
