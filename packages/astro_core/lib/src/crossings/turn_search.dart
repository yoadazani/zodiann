/// Finding where the longitude itself turns near a whole degree (ZOD-CRS-002,
/// design section 4).
///
/// The splitter's stationary point is where the speed is zero. The longitude can
/// turn up to 0.0011 arcseconds beyond it, minutes away, so near a degree the
/// longitude is searched for its own highest or lowest point.
library;

import '../ephemeris/angles.dart';
import '../time/leap_second_table.dart';
import 'motion_segment.dart';
import 'solve_bracket.dart';
import 'turn_position.dart';
import 'walk_points.dart';

/// A degree this close to a stationary point or a range end, in degrees, is
/// looked at more closely. It only decides where to look, never whether a degree
/// is reached.
const _closeEnough = 1 / 3600;

/// A window is not narrowed below this.
const _floor = Duration(microseconds: 1);

/// The highest (when [highest]) or lowest point of [window], its samples from
/// its first to its last instant, if it lies strictly beyond both ends; null
/// when the longitude shows no turn there.
///
/// It keeps the part of the window around the best of five equally spaced
/// instants until that part is 1 microsecond long or stops shrinking. The result
/// is the best of everything seen, the earliest of equals. It assumes one
/// turning point in the window, and ends within about 120 evaluations for a
/// window of a day.
LongitudeSample? searchTurn(
  Sampler sampleAt,
  List<LongitudeSample> window, {
  required bool highest,
}) {
  final anchor = TurnPosition(0, window.first.longitude);
  // Positive when [a] is further than [b] in the searched direction.
  int compare(LongitudeSample a, LongitudeSample b) {
    final order = anchor
        .follow(a.longitude)
        .compareTo(anchor.follow(b.longitude));
    return highest ? order : -order;
  }

  var best = window.first;
  void consider(LongitudeSample sample) {
    final order = compare(sample, best);
    if (order > 0 || (order == 0 && sample.timeUtc.isBefore(best.timeUtc))) {
      best = sample;
    }
  }

  final seen = {for (final sample in window) sample.timeUtc: sample};
  window.forEach(consider);

  var low = window.first.timeUtc;
  var high = window.last.timeUtc;
  while (high.difference(low) > _floor) {
    final quarter = high.difference(low) ~/ 4;
    final instants = <DateTime>{
      low,
      low.add(quarter),
      low.add(quarter * 2),
      low.add(quarter * 3),
      high,
    }.toList();
    final samples = [
      for (final instant in instants)
        seen.putIfAbsent(instant, () => sampleAt(instant)),
    ];
    samples.forEach(consider);
    var first = 0;
    var last = 0;
    for (var i = 1; i < samples.length; i++) {
      final order = compare(samples[i], samples[first]);
      if (order > 0) first = i;
      if (order >= 0) last = i;
    }
    final newLow = instants[first == 0 ? 0 : first - 1];
    final newHigh = instants[last == instants.length - 1 ? last : last + 1];
    if (newLow == low && newHigh == high) break;
    low = newLow;
    high = newHigh;
  }
  return compare(best, window.first) > 0 && compare(best, window.last) > 0
      ? best
      : null;
}

/// The ephemeris beyond a range end, or null where the port or the supported
/// range ends.
typedef Beyond = LongitudeSample? Function(DateTime utc);

/// A turn found by one search: whether the speed shows it, and the window it was
/// found in.
typedef _Found = ({
  LongitudeSample turn,
  bool highest,
  bool shown,
  DateTime from,
  DateTime to,
});

/// The turns near the requested [degrees] (all when null), and the instants that
/// end a run.
///
/// Every turn found is returned, to be walked. A run ends at every stationary
/// point (at its turn where one is found) and at every turn the speed shows. A
/// turn found from a range end is shown when the speed is zero or changes sign
/// between it and the end, or [beyond] the end; where nothing past the end can
/// be asked, when the speed is slowing to reach zero within a day. A turn that
/// is not shown ends no run, so a degree it reaches twice is seen twice, and the
/// search says so instead of dropping or doubling it.
///
/// [points] are the walked points before any turn joins them.
({List<LongitudeSample> turns, Set<DateTime> runEnds}) findTurns(
  Sampler sampleAt,
  SegmentSplitSuccess split,
  List<LongitudeSample> points,
  LeapSecondTable table,
  Set<int>? degrees, {
  required Beyond beyond,
}) => _Turns(
  sampleAt,
  beyond,
  points,
  table,
  degrees,
).find(split.stationaryPoints);

final class _Turns {
  _Turns(
    this._sampleAt,
    this._beyond,
    this._points,
    this._table,
    this._degrees,
  );

  final Sampler _sampleAt;
  final Beyond _beyond;
  final List<LongitudeSample> _points;
  final LeapSecondTable _table;
  final Set<int>? _degrees;

  final _found = <_Found>[];

  ({List<LongitudeSample> turns, Set<DateTime> runEnds}) find(
    List<StationaryBoundary> stations,
  ) {
    final runEnds = <DateTime>{};
    var index = 0;
    for (var k = 0; k < stations.length; k++) {
      final station = stations[k];
      while (_points[index].timeUtc.isBefore(station.timeUtc)) {
        index++;
      }
      final found = !_near(station.longitude)
          ? null
          : _search(
              index,
              station.longitude,
              highest: station.turnsRetrograde,
              earlier: k == 0 ? null : _halfway(station, stations[k - 1]),
              later: k == stations.length - 1
                  ? null
                  : _halfway(station, stations[k + 1]),
            );
      if (found == null) {
        runEnds.add(station.timeUtc);
      } else {
        _found.add((
          turn: found.turn,
          highest: station.turnsRetrograde,
          // A stationary point is where the speed shows it.
          shown: true,
          from: found.from,
          to: found.to,
        ));
      }
    }
    _searchRangeEnd(0, stations.firstOrNull, later: true);
    _searchRangeEnd(_points.length - 1, stations.lastOrNull, later: false);

    final turns = _distinct();
    return (
      turns: [for (final found in turns) found.turn],
      runEnds: {
        ...runEnds,
        for (final found in turns)
          if (found.shown) found.turn.timeUtc,
      },
    );
  }

  /// Searches inward from the range end at [index], both ways, no farther than
  /// halfway to the [nearest] stationary point.
  void _searchRangeEnd(
    int index,
    StationaryBoundary? nearest, {
    required bool later,
  }) {
    final end = _points[index];
    if (!_near(end.longitude)) return;
    final limit = nearest == null
        ? null
        : end.timeUtc.add(nearest.timeUtc.difference(end.timeUtc) ~/ 2);
    for (final highest in [true, false]) {
      final found = _search(
        index,
        end.longitude,
        highest: highest,
        // The side beyond the range is empty.
        earlier: later ? end.timeUtc : limit,
        later: later ? limit : end.timeUtc,
      );
      if (found == null) continue;
      _found.add((
        turn: found.turn,
        highest: highest,
        shown: _speedShows(found.turn, end, later ? -1 : 1),
        from: found.from,
        to: found.to,
      ));
    }
  }

  /// Whether the speed shows the [turn] found from the range end [end]: it is
  /// zero or changes sign between them, or past the end, later when [direction]
  /// is 1 and earlier when -1.
  bool _speedShows(LongitudeSample turn, LongitudeSample end, int direction) {
    if (turn.speed * end.speed <= 0) return true;
    for (final offset in probeOffsets) {
      final sample = _beyond(end.timeUtc.add(offset * direction));
      if (sample == null) return _slowsToZero(turn, end);
      if (sample.speed * end.speed <= 0) return true;
    }
    return false;
  }

  /// Whether the speed, going on as it does from [turn] to [end], reaches zero
  /// within a day past [end]. A real turn does: its speed is zero minutes beyond.
  bool _slowsToZero(LongitudeSample turn, LongitudeSample end) {
    final slowing = turn.speed.abs() - end.speed.abs();
    if (slowing <= 0) return false;
    final elapsed = end.timeUtc.difference(turn.timeUtc).abs().inMicroseconds;
    return elapsed * (end.speed.abs() / slowing) <= Duration.microsecondsPerDay;
  }

  DateTime _halfway(StationaryBoundary from, StationaryBoundary to) =>
      from.timeUtc.add(to.timeUtc.difference(from.timeUtc) ~/ 2);

  /// Whether a requested degree is within one arcsecond of [longitude].
  bool _near(double longitude) {
    final nearest = longitude.roundToDouble();
    return signedDegreesBetween(nearest % 360, longitude).abs() <=
            _closeEnough &&
        (_degrees?.contains(nearest.toInt() % 360) ?? true);
  }

  /// Searches the window around the point at [index]; null when it shows no
  /// turn.
  ({LongitudeSample turn, DateTime from, DateTime to})? _search(
    int index,
    double longitude, {
    required bool highest,
    required DateTime? earlier,
    required DateTime? later,
  }) {
    final window = [
      ..._side(index, longitude, -1, earlier).reversed,
      _points[index],
      ..._side(index, longitude, 1, later),
    ];
    final turn = searchTurn(_sampleAt, window, highest: highest);
    if (turn == null) return null;
    return (turn: turn, from: window.first.timeUtc, to: window.last.timeUtc);
  }

  /// The samples from the point at [index] outward in [direction], nearest
  /// first, to whichever comes first: the first one more than an arcsecond from
  /// [longitude], a range end, the instant [limit], or a repeat of time.
  List<LongitudeSample> _side(
    int index,
    double longitude,
    int direction,
    DateTime? limit,
  ) {
    final samples = <LongitudeSample>[];
    var at = index;
    while (limit != _points[at].timeUtc) {
      final next = at + direction;
      if (next < 0 || next >= _points.length) break;
      final repeats =
          stepKind(
            _points[direction > 0 ? at : next],
            _points[direction > 0 ? next : at],
            _table,
          ) ==
          StepKind.repeat;
      if (repeats) break;
      final sample = _points[next];
      if (limit != null &&
          (direction > 0
              ? !sample.timeUtc.isBefore(limit)
              : !sample.timeUtc.isAfter(limit))) {
        samples.add(sample.timeUtc == limit ? sample : _sampleAt(limit));
        break;
      }
      samples.add(sample);
      if (signedDegreesBetween(longitude, sample.longitude).abs() >
          _closeEnough) {
        break;
      }
      at = next;
    }
    return samples;
  }

  /// The turns in time order, one for each extreme: of two found for the same
  /// one in overlapping windows, the further, or the earlier of equals. It is
  /// shown when either was.
  List<_Found> _distinct() {
    final kept = <_Found>[];
    for (final found in _found) {
      final same = kept.indexWhere(
        (other) =>
            other.highest == found.highest &&
            !other.to.isBefore(found.from) &&
            !found.to.isBefore(other.from),
      );
      if (same < 0) {
        kept.add(found);
        continue;
      }
      final other = kept[same].turn;
      final anchor = TurnPosition(0, other.longitude);
      var order = anchor
          .follow(found.turn.longitude)
          .compareTo(anchor.follow(other.longitude));
      if (!found.highest) order = -order;
      final further =
          order > 0 ||
          (order == 0 && found.turn.timeUtc.isBefore(other.timeUtc));
      final chosen = further ? found : kept[same];
      kept[same] = (
        turn: chosen.turn,
        highest: chosen.highest,
        shown: found.shown || kept[same].shown,
        from: chosen.from,
        to: chosen.to,
      );
    }
    return kept..sort((a, b) => a.turn.timeUtc.compareTo(b.turn.timeUtc));
  }
}
