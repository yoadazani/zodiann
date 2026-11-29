/// What a degree-crossing query asks and answers (ZOD-CRS-004,
/// docs/superpowers/specs/2026-11-29-zod-crs-004-crossing-query-design.md).
///
/// All of it can cross isolates (ARCH-1). The results are derived from the
/// ephemeris and **never persisted** (DATA-2).
library;

import '../crossing.dart';
import '../ephemeris/body.dart';
import '../zodiac/zodiac_sign.dart';
import 'crossing_event.dart';

/// The bodies a query computes: one, or all except the Moon (WH-16, WH-20).
/// There is no free set of bodies, so "all" cannot include the Moon.
sealed class CrossingBodies {
  const CrossingBodies();

  /// The bodies to compute, in [Body] order. Unmodifiable.
  List<Body> get included;
}

/// One body, the Moon included.
final class SingleBody extends CrossingBodies {
  const SingleBody(this.body);

  final Body body;

  @override
  List<Body> get included => List.unmodifiable([body]);
}

/// Every body but the Moon, the mean node included (WH-20): the Moon moves about
/// 13 degrees a day and is computed only when it is asked for alone.
final class AllExceptMoon extends CrossingBodies {
  const AllExceptMoon();

  @override
  List<Body> get included =>
      List.unmodifiable(Body.values.where((body) => body != Body.moon));
}

/// A request for the crossings of a date range (WH-16).
///
/// The dates are limited to `SupportedDateRange`, the span to [maxSpan] and the
/// rows to [maxRows] ("Product limits"). A range that breaks a limit is not a
/// programming error: the query answers it with [CrossingQueryRejected].
final class CrossingQuery {
  /// Throws [ArgumentError] if [start] or [end] is not UTC, or [degreeInSign]
  /// is outside 0 to 29.
  CrossingQuery({
    required this.bodies,
    required this.start,
    required this.end,
    this.sign,
    this.degreeInSign,
    this.allRows = false,
  }) {
    if (!start.isUtc) {
      throw ArgumentError.value(start, 'start', 'must be a UTC DateTime');
    }
    if (!end.isUtc) {
      throw ArgumentError.value(end, 'end', 'must be a UTC DateTime');
    }
    final degree = degreeInSign;
    if (degree != null && (degree < 0 || degree > 29)) {
      throw ArgumentError.value(degree, 'degreeInSign', 'must be in 0…29');
    }
  }

  /// The longest range: the time that passes between [start] and [end], not a
  /// count of calendar dates.
  static const Duration maxSpan = Duration(days: 3660);

  /// The most rows returned unless [allRows] is set (WH-17).
  static const int maxRows = 2500;

  final CrossingBodies bodies;

  /// The first instant of the range, in UTC, included.
  final DateTime start;

  /// The last instant of the range, in UTC, included.
  final DateTime end;

  /// Only the degrees of this sign, or of any sign.
  final ZodiacSign? sign;

  /// Only this degree within a sign, 0 to 29, or any.
  final int? degreeInSign;

  /// Whether every row is returned, as an export needs, not the first
  /// [maxRows].
  final bool allRows;

  /// The absolute degrees the filters ask for, or null for every degree.
  Set<int>? get degrees {
    final sign = this.sign;
    final degree = degreeInSign;
    if (sign == null && degree == null) return null;
    return {
      for (final each in sign == null ? ZodiacSign.values : [sign])
        if (degree != null)
          each.index * 30 + degree
        else
          for (var within = 0; within < 30; within++) each.index * 30 + within,
    };
  }
}

/// The outcome of a query.
sealed class CrossingQueryResult {
  const CrossingQueryResult();
}

/// Every crossing asked for was found.
final class CrossingQuerySuccess extends CrossingQueryResult {
  /// [rows] copied.
  CrossingQuerySuccess({required List<Crossing> rows, required this.total})
    : rows = List.unmodifiable(rows);

  /// The crossings in time order, two at one instant in [Body] order (WH-17):
  /// the first [CrossingQuery.maxRows] unless all rows were asked for.
  /// Unmodifiable.
  final List<Crossing> rows;

  /// How many crossings the range holds, whether or not [rows] has them all.
  final int total;
}

/// Why a range is not accepted.
enum CrossingQueryRejectionReason {
  endBeforeStart,
  outsideSupportedRange,
  rangeTooLong,
}

/// The range breaks a limit, and nothing was computed (NFR-R2).
final class CrossingQueryRejected extends CrossingQueryResult {
  const CrossingQueryRejected(this.reason);

  final CrossingQueryRejectionReason reason;

  @override
  String toString() => 'CrossingQueryRejected(${reason.name})';
}

/// One body could not be computed, so there are no rows: a table with a body
/// missing is never presented as complete.
final class CrossingQueryFailed extends CrossingQueryResult {
  const CrossingQueryFailed({required this.body, required this.failure});

  final Body body;

  final CrossingSearchFailure failure;

  @override
  String toString() => 'CrossingQueryFailed(${body.name}, $failure)';
}
