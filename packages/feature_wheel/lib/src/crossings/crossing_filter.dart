import 'package:astro_core/astro_core.dart';
import 'package:flutter/foundation.dart';
import 'package:gann_core/gann_core.dart' show LocalTimeZone, localWallClock;

import '../time/wheel_time_format.dart';

// The degree-crossings filter (ZOD-WHL-020, WH-16): what the five fields hold,
// and how its calendar dates become the instants of a query.
//
// A calendar date is a UTC-flagged midnight [DateTime] that stands for that
// date in the device's zone. A range includes both days, so From to From is
// one day and the longest range is `CrossingQuery.maxSpan` counted in days.

/// What the degree-crossings fields hold.
@immutable
final class CrossingFilter {
  /// Throws [ArgumentError] if [from] or [to] is not a UTC midnight, or
  /// [degree] is outside 0 to 29.
  CrossingFilter({
    this.body,
    required this.from,
    required this.to,
    this.sign,
    this.degree = 0,
  }) {
    _requireDate(from, 'from');
    _requireDate(to, 'to');
    if (degree < 0 || degree > 29) {
      throw ArgumentError.value(degree, 'degree', 'must be in 0…29');
    }
  }

  /// One body, or null for all except the Moon (WH-20).
  final Body? body;

  /// The first calendar date, included.
  final DateTime from;

  /// The last calendar date, included.
  final DateTime to;

  /// One sign, or null for any sign.
  final ZodiacSign? sign;

  /// The degree within the sign, 0 to 29.
  final int degree;

  /// This filter for [body], null for all except the Moon.
  CrossingFilter withBody(Body? body) => CrossingFilter(
    body: body,
    from: from,
    to: to,
    sign: sign,
    degree: degree,
  );

  /// This filter for [sign], null for any sign.
  CrossingFilter withSign(ZodiacSign? sign) => CrossingFilter(
    body: body,
    from: from,
    to: to,
    sign: sign,
    degree: degree,
  );

  /// This filter with the given fields replaced.
  CrossingFilter copyWith({DateTime? from, DateTime? to, int? degree}) =>
      CrossingFilter(
        body: body,
        from: from ?? this.from,
        to: to ?? this.to,
        sign: sign,
        degree: degree ?? this.degree,
      );

  @override
  bool operator ==(Object other) =>
      other is CrossingFilter &&
      other.body == body &&
      other.from == from &&
      other.to == to &&
      other.sign == sign &&
      other.degree == degree;

  @override
  int get hashCode => Object.hash(body, from, to, sign, degree);

  @override
  String toString() =>
      'CrossingFilter(${body?.name}, $from to $to, ${sign?.name}, $degree)';

  static void _requireDate(DateTime value, String name) {
    if (!value.isUtc || value != _dateOf(value)) {
      throw ArgumentError.value(value, name, 'must be a UTC midnight');
    }
  }
}

DateTime _dateOf(DateTime d) => DateTime.utc(d.year, d.month, d.day);

/// `0°`: a whole degree within a sign, for the filter and the results table.
String wholeDegree(int degree) => '$degree°';

/// The first and last dates [zone] can ask for: the local dates of the
/// supported range's two ends.
({DateTime first, DateTime last}) crossingDateBounds(LocalTimeZone zone) => (
  first: _dateOf(localWallClock(SupportedDateRange.start, zone)),
  last: _dateOf(localWallClock(SupportedDateRange.end, zone)),
);

/// The latest To that [from] accepts, both days counted.
DateTime latestCrossingTo(DateTime from) =>
    from.add(CrossingQuery.maxSpan - const Duration(days: 1));

/// The filter the screen opens with: all except the Moon, today in [zone] to
/// the same date next year, any sign, 0 degrees. Both dates are kept inside
/// [crossingDateBounds].
CrossingFilter defaultCrossingFilter(DateTime nowUtc, LocalTimeZone zone) {
  final bounds = crossingDateBounds(zone);
  DateTime clamp(DateTime date) => date.isBefore(bounds.first)
      ? bounds.first
      : date.isAfter(bounds.last)
      ? bounds.last
      : date;
  final from = clamp(_dateOf(localWallClock(nowUtc, zone)));
  // 29 February has no date next year: use the 28th.
  final day = from.month == 2 && from.day == 29 ? 28 : from.day;
  return CrossingFilter(
    from: from,
    to: clamp(DateTime.utc(from.year + 1, from.month, day)),
  );
}

/// Why [from] to [to] is not accepted, or null.
///
/// An unsupported date is judged first, unlike in the core, so that it is
/// reported as such and not as a reversed range.
CrossingQueryRejectionReason? checkCrossingDates(
  DateTime from,
  DateTime to,
  LocalTimeZone zone,
) {
  final bounds = crossingDateBounds(zone);
  bool outside(DateTime date) =>
      date.isBefore(bounds.first) || date.isAfter(bounds.last);
  if (outside(from) || outside(to)) {
    return CrossingQueryRejectionReason.outsideSupportedRange;
  }
  if (to.isBefore(from)) return CrossingQueryRejectionReason.endBeforeStart;
  if (to.isAfter(latestCrossingTo(from))) {
    return CrossingQueryRejectionReason.rangeTooLong;
  }
  return null;
}

/// The query for [filter]'s dates in [zone]: from the start of From to the end
/// of To, trimmed to the supported range and to `CrossingQuery.maxSpan` (a
/// clock change can make the longest range an hour longer).
///
/// It does not throw for dates that [zone] no longer accepts (the zone can
/// change after the filter was set): a date just past an end is trimmed, and a
/// range left empty or outside is answered by `queryCrossings` with a
/// rejection.
CrossingQuery crossingQueryFor(
  CrossingFilter filter,
  LocalTimeZone zone, {
  bool allRows = false,
}) {
  var start = _startOfDay(filter.from, zone);
  if (start.isBefore(SupportedDateRange.start)) {
    start = SupportedDateRange.start;
  }
  var end = _startOfDay(
    filter.to.add(const Duration(days: 1)),
    zone,
  ).subtract(const Duration(microseconds: 1));
  for (final limit in [
    start.add(CrossingQuery.maxSpan),
    SupportedDateRange.end,
  ]) {
    if (end.isAfter(limit)) end = limit;
  }
  final body = filter.body;
  return CrossingQuery(
    bodies: body == null ? const AllExceptMoon() : SingleBody(body),
    start: start,
    end: end,
    sign: filter.sign,
    degreeInSign: filter.degree,
    allRows: allRows,
  );
}

/// The first instant of the local [date]. A zone can skip midnight, and once
/// skipped a whole day (Samoa, 2011), so later wall times are tried.
DateTime _startOfDay(DateTime date, LocalTimeZone zone) {
  const step = Duration(minutes: 15);
  const limit = Duration(hours: 48);
  for (var skipped = Duration.zero; skipped <= limit; skipped += step) {
    final wall = date.add(skipped);
    final utc = utcFromLocalWallClock(
      wall.year,
      wall.month,
      wall.day,
      wall.hour,
      wall.minute,
      zone,
    );
    if (utc != null) return utc;
  }
  throw StateError('no instant on or after $date in the zone');
}
