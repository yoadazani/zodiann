/// The degree-crossing query (ZOD-CRS-004,
/// docs/superpowers/specs/2026-11-29-zod-crs-004-crossing-query-design.md).
library;

import '../crossing.dart';
import '../ephemeris/ephemeris_port.dart';
import '../ephemeris/supported_date_range.dart';
import '../ephemeris/supported_range_ephemeris.dart';
import '../ephemeris/utc_range.dart';
import '../time/leap_second_table.dart';
import 'crossing_event.dart';
import 'crossing_query.dart';
import 'crossings_from.dart';
import 'find_degree_crossings.dart';
import 'motion_segment.dart';
import 'split_into_segments.dart';

/// Every crossing [query] asks for: each of its bodies split and searched over
/// the whole range, the rows merged in time order and capped (WH-16, WH-17,
/// WH-20). [leapSeconds] is the table [port] converts time with,
/// [LeapSecondTable.bundled] when null.
///
/// ## Limits
///
/// A range is rejected, with nothing asked of [port], for the first of these
/// that holds: it ends before it starts; an instant of it is outside
/// [SupportedDateRange]; it spans more than [CrossingQuery.maxSpan].
///
/// ## Failures
///
/// All or nothing: the first body that cannot be computed, in `Body` order, ends
/// the query with [CrossingQueryFailed] and no rows.
///
/// ## What is asked of the port
///
/// [port] is wrapped in [SupportedRangeEphemeris], so it is never asked outside
/// the supported range. Inside it, the solver looks up to about a day past
/// either end of the range to settle direction and turns, which adds no row.
///
/// It keeps no state, so it can run in a background isolate (ARCH-1), where
/// [port] must be built.
CrossingQueryResult queryCrossings(
  EphemerisPort port,
  CrossingQuery query, {
  LeapSecondTable? leapSeconds,
}) {
  final rejection = _rejectionOf(query);
  if (rejection != null) return CrossingQueryRejected(rejection);

  final guarded = SupportedRangeEphemeris(port);
  final range = UtcRange(query.start, query.end);
  final degrees = query.degrees;
  final rows = <Crossing>[];
  for (final body in query.bodies.included) {
    final CrossingSearchResult search;
    switch (splitIntoSegments(guarded, body, range)) {
      case SegmentSplitFailure(:final failure):
        search = CrossingEphemerisFailure(failure);
      case final SegmentSplitSuccess split:
        search = findDegreeCrossings(
          guarded,
          split,
          degrees: degrees,
          leapSeconds: leapSeconds,
        );
    }
    switch (search) {
      case final CrossingSearchFailure failure:
        return CrossingQueryFailed(body: body, failure: failure);
      case final CrossingSearchSuccess success:
        rows.addAll(crossingsFrom(success));
    }
  }
  // `List.sort` is not stable, so the order at one instant is stated.
  rows.sort((a, b) {
    final byTime = a.timeUtc.compareTo(b.timeUtc);
    return byTime != 0 ? byTime : a.body.index.compareTo(b.body.index);
  });
  return CrossingQuerySuccess(
    rows: query.allRows
        ? rows
        : rows.take(CrossingQuery.maxRows).toList(growable: false),
    total: rows.length,
  );
}

/// The first limit [query] breaks, or null.
CrossingQueryRejectionReason? _rejectionOf(CrossingQuery query) {
  if (query.end.isBefore(query.start)) {
    return CrossingQueryRejectionReason.endBeforeStart;
  }
  if (!SupportedDateRange.range.contains(query.start) ||
      !SupportedDateRange.range.contains(query.end)) {
    return CrossingQueryRejectionReason.outsideSupportedRange;
  }
  if (query.end.difference(query.start) > CrossingQuery.maxSpan) {
    return CrossingQueryRejectionReason.rangeTooLong;
  }
  return null;
}
