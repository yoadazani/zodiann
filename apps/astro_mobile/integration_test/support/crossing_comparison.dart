// ZOD-TST-007: the degree-crossing query compared, row by row, with the
// dense-scan oracle
// (docs/superpowers/specs/2026-11-29-zod-tst-007-crossing-completeness-oracle-design.md).
//
// Test code only. It calls the query it checks, and nothing else of the
// crossing code.
import 'package:astro_core/astro_core.dart'
    show
        Body,
        Crossing,
        CrossingQuery,
        CrossingQuerySuccess,
        EphemerisPort,
        SingleBody,
        queryCrossings;

import 'crossing_scan.dart';

/// How far a row may be outside the two samples the scan saw its degree between.
const _slack = Duration(seconds: 1);

/// The query did not give every row.
final class QueryStopped implements Exception {
  QueryStopped(this.message);

  final String message;

  @override
  String toString() => 'QueryStopped: $message';
}

/// The rows of [body] from [from] to [to], lazy: asked in consecutive pieces of
/// at most [CrossingQuery.maxSpan], each starting at the previous one's end, so
/// no instant is left out. A degree two pieces report at the instant they share
/// is one row.
///
/// Throws [QueryStopped] when a piece is not answered in full.
Iterable<Crossing> queryInPieces(
  EphemerisPort port,
  Body body, {
  required DateTime from,
  required DateTime to,
}) sync* {
  var start = from;
  // The degrees the previous piece reported at its end.
  var shared = <int>{};
  while (true) {
    var end = start.add(CrossingQuery.maxSpan);
    if (end.isAfter(to)) end = to;
    final result = queryCrossings(
      port,
      CrossingQuery(
        bodies: SingleBody(body),
        start: start,
        end: end,
        allRows: true,
      ),
    );
    if (result is! CrossingQuerySuccess) {
      throw QueryStopped('${body.name} from $start to $end: $result');
    }
    if (result.total != result.rows.length) {
      throw QueryStopped(
        '${body.name} from $start to $end: ${result.total} found, '
        '${result.rows.length} rows',
      );
    }
    for (final row in result.rows) {
      if (row.timeUtc == start && shared.contains(row.degree)) continue;
      yield row;
    }
    if (!end.isBefore(to)) return;
    shared = {
      for (final row in result.rows)
        if (row.timeUtc == end) row.degree,
    };
    start = end;
  }
}

/// [compared] pairs matched before the first difference, [retrograde] of them.
typedef Comparison = ({int compared, int retrograde, String? difference});

/// Walks the scan and the rows of [body] together. A pair matches when the row
/// is [body]'s, has the scanned degree and mark, and lies between the two
/// samples, widened by one second. Stops at the first pair that does not, when
/// one side ends first, or when either side stops ([ScanStopped],
/// [QueryStopped]), which is a difference too: the pairs matched before it are
/// still counted.
Comparison compareCrossings(
  Body body,
  Iterable<ScannedCrossing> scanned,
  Iterable<Crossing> rows,
) {
  final expected = scanned.iterator;
  final actual = rows.iterator;
  var compared = 0;
  var retrograde = 0;
  var previous = 'none';
  Comparison differs(String problem) => (
    compared: compared,
    retrograde: retrograde,
    difference:
        '${body.name}, pair $compared: $problem; previous match: $previous',
  );
  try {
    while (true) {
      final hasScanned = expected.moveNext();
      final hasRow = actual.moveNext();
      if (!hasScanned && !hasRow) {
        return (compared: compared, retrograde: retrograde, difference: null);
      }
      if (!hasRow) {
        return differs(
          'the scan has ${expected.current}, the query has no more rows',
        );
      }
      if (!hasScanned) {
        return differs('the query has ${actual.current}, the scan has no more');
      }
      if (!_matches(body, expected.current, actual.current)) {
        return differs(
          'the scan has ${expected.current}, the query ${actual.current} '
          '(${actual.current.retrograde ? 'retrograde' : 'forward'})',
        );
      }
      compared++;
      if (actual.current.retrograde) retrograde++;
      previous = '${actual.current}';
    }
  } on ScanStopped catch (stop) {
    return differs('$stop');
  } on QueryStopped catch (stop) {
    return differs('$stop');
  }
}

bool _matches(Body body, ScannedCrossing scanned, Crossing row) {
  if (row.body != body) return false;
  if (row.degree != scanned.degree) return false;
  if (row.retrograde != scanned.retrograde) return false;
  if (row.timeUtc.isBefore(scanned.after.subtract(_slack))) return false;
  if (row.timeUtc.isAfter(scanned.until.add(_slack))) return false;
  return true;
}
