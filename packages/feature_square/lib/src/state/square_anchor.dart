import 'package:gann_core/gann_core.dart'
    show LocalTimeZone, OffsetDateTime, SquareMode, localWallClock;

// Building and reading the Square anchor (ZOD-SQR-002, SQ-5, DATA-4).
// Pure functions of an instant and a zone: no riverpod, no widgets (ARCH-3).

/// The anchor at [utc] with the offset [zone] has at that instant.
OffsetDateTime anchorAtInstant(DateTime utc, LocalTimeZone zone) =>
    OffsetDateTime(utc, zone.offsetMinutesAt(utc));

/// The anchor at local 00:00 of the given date in [zone].
///
/// When [zone] skips that midnight (a clock change at 00:00), there is no 00:00:
/// the anchor is the instant of the change, the first valid time of that day,
/// with the offset in effect then, so it reads that date in both modes.
OffsetDateTime anchorAtLocalMidnight(
  int year,
  int month,
  int day,
  LocalTimeZone zone,
) {
  final utc = utcFromLocalWallClock(year, month, day, 0, 0, zone);
  if (utc != null) return anchorAtInstant(utc, zone);
  final before = zone.offsetMinutesAt(
    DateTime.utc(year, month, day).subtract(const Duration(hours: 24)),
  );
  return anchorAtInstant(
    DateTime.utc(year, month, day).subtract(Duration(minutes: before)),
    zone,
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
