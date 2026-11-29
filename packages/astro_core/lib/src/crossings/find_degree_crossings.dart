/// Finds every moment a body reaches a whole degree in a split range
/// (ZOD-CRS-002, docs/superpowers/specs/2026-11-29-zod-crs-002-crossing-solver-design.md).
library;

import '../ephemeris/angles.dart';
import '../ephemeris/ephemeris_port.dart';
import '../ephemeris/ephemeris_result.dart';
import '../time/leap_second_table.dart';
import 'crossing_event.dart';
import 'motion_segment.dart';
import 'solve_bracket.dart';
import 'turn_position.dart';
import 'turn_search.dart';
import 'walk_points.dart';

/// Every moment the longitude of [split]'s body reaches a whole degree, in time
/// order (CRS-A3, CRS-A5).
///
/// [port] must be the one that produced [split]. [degrees] limits the search to
/// those degrees, 0 to 359; null asks for all of them, and an empty set returns
/// an empty success without asking the port anything. [leapSeconds] is the table
/// the port converts time with, [LeapSecondTable.bundled] when null.
///
/// ## What is a crossing
///
/// A degree is reported only when longitudes the port returned reach it: one
/// before it and one past it, or one exactly on it. They are compared without
/// any rounding margin. Between two turning points a degree is reached once; a
/// repeat of time passes a stretch twice, and it is reported once. The result is
/// within 0.01 arcseconds and 1 second, relative to the port.
///
/// ## Direction
///
/// An event's direction is that of the longitude: of the step it was found in,
/// or, for an instant exactly on the degree, of the step leaving it. When the
/// range ends there, the port is asked past the end, so that a crossing at a
/// turning point has the same direction and touch wherever the range was cut.
/// That is not possible where the port or the supported range ends; the arriving
/// step decides then.
///
/// ## Failures
///
/// A port failure, a longitude jumping over a degree for no known reason, or one
/// reaching a degree twice where no turn is shown ([CrossingUnshownReversal])
/// returns a [CrossingSearchFailure] with no events. A reversal no sample and no
/// search sees cannot be detected. The function keeps no
/// state, so it can run in a background isolate (ARCH-1), and only
/// [EphemerisPort.position] is called.
///
/// Throws [ArgumentError] for a degree outside 0 to 359.
CrossingSearchResult findDegreeCrossings(
  EphemerisPort port,
  SegmentSplitSuccess split, {
  Set<int>? degrees,
  LeapSecondTable? leapSeconds,
}) {
  for (final degree in degrees ?? const <int>{}) {
    if (degree < 0 || degree > 359) {
      throw ArgumentError.value(degree, 'degrees', 'must be in 0…359');
    }
  }
  if (degrees != null && degrees.isEmpty) {
    return CrossingSearchSuccess(body: split.body, events: const []);
  }
  try {
    return CrossingSearchSuccess(
      body: split.body,
      events: _Walk(
        port,
        split,
        degrees,
        leapSeconds ?? LeapSecondTable.bundled,
      ).events(),
    );
  } on _PortFailure catch (stop) {
    return CrossingEphemerisFailure(stop.failure);
  } on _Unexplained catch (stop) {
    return CrossingUnexplainedJump(
      body: split.body,
      degree: stop.degree,
      before: stop.before,
      after: stop.after,
    );
  } on _Reversal catch (stop) {
    return CrossingUnshownReversal(
      body: split.body,
      degree: stop.degree,
      first: stop.first,
      again: stop.again,
    );
  }
}

/// Carries a port failure out of the walk.
final class _PortFailure implements Exception {
  const _PortFailure(this.failure);

  final EphemerisFailure failure;
}

/// Carries an unexplained jump out of the walk.
final class _Unexplained implements Exception {
  const _Unexplained(this.degree, this.before, this.after);

  final int degree;
  final LongitudeSample before;
  final LongitudeSample after;
}

/// Carries a reversal nothing shows out of the walk.
final class _Reversal implements Exception {
  const _Reversal(this.degree, this.first, this.again);

  final int degree;
  final DateTime first;
  final LongitudeSample again;
}

/// Which side of a degree the longitude is on, near a point on it: 1 above, -1
/// below.
typedef _Side = int;

/// One search: the walked points, their positions and the events found.
final class _Walk {
  _Walk(this._port, this._split, this._degrees, this._table);

  final EphemerisPort _port;
  final SegmentSplitSuccess _split;
  final Set<int>? _degrees;
  final LeapSecondTable _table;

  /// The points walked, in time order, each instant once.
  late final List<LongitudeSample> _points;

  /// The turn-counted position of each point.
  late final List<TurnPosition> _positions;

  /// What the pair ending at each point does across a time step.
  late final List<StepKind?> _steps;

  final _events = <CrossingEvent>[];

  /// The segment that owns the latest event; events come in time order.
  var _segment = 0;

  /// The unwrapped degrees reached in the current run, and when.
  final _reached = <int, DateTime>{};

  /// Those a repeat of time passes again, still to be reached once more.
  final _repeated = <int>{};

  List<CrossingEvent> events() {
    final walked = walkPoints(_split, _table, _sample);
    final (:turns, :runEnds) = findTurns(
      _sample,
      _split,
      walked,
      _table,
      _degrees,
      beyond: _probe,
    );
    _points = _merged(walked, turns);
    _steps = [
      null,
      for (var i = 1; i < _points.length; i++)
        stepKind(_points[i - 1], _points[i], _table),
    ];
    _positions = [TurnPosition(0, _points.first.longitude)];
    for (var i = 1; i < _points.length; i++) {
      _positions.add(_positions.last.follow(_points[i].longitude));
    }
    for (var i = 0; i < _points.length; i++) {
      if (i > 0) _pair(i - 1);
      // The point ending a run belongs to the next one.
      if (runEnds.contains(_points[i].timeUtc)) {
        _reached.clear();
        _repeated.clear();
      }
      final degree = _positions[i].wholeDegree;
      if (degree != null &&
          (i == 0 || _positions[i - 1].wholeDegree != degree) &&
          _requested(degree) &&
          _isNew(degree, _points[i].timeUtc, _points[i])) {
        _atPoint(i, degree);
      }
    }
    return _events;
  }

  /// Whether [degree], reached at [at] as [shownBy] shows, is to be reported:
  /// true the first time in the run, false once more for a degree a repeat of
  /// time passes again. Any other second time the longitude reversed where
  /// nothing shows a turn, and the search fails.
  bool _isNew(int degree, DateTime at, LongitudeSample shownBy) {
    final first = _reached[degree];
    if (first == null) {
      _reached[degree] = at;
      return true;
    }
    if (_repeated.remove(degree)) return false;
    throw _Reversal(degree % 360, first, shownBy);
  }

  /// [walked] with the [turns] added, each instant once.
  List<LongitudeSample> _merged(
    List<LongitudeSample> walked,
    List<LongitudeSample> turns,
  ) {
    if (turns.isEmpty) return walked;
    final instants = {for (final point in walked) point.timeUtc};
    return [
      ...walked,
      for (final turn in turns)
        if (instants.add(turn.timeUtc)) turn,
    ]..sort((a, b) => a.timeUtc.compareTo(b.timeUtc));
  }

  bool _requested(int degree) => _degrees?.contains(degree % 360) ?? true;

  LongitudeSample _sample(DateTime utc) =>
      switch (_port.position(_split.body, utc)) {
        EphemerisSuccess(:final position) => LongitudeSample(
          timeUtc: utc,
          longitude: position.longitude,
          speed: position.speed,
        ),
        final EphemerisFailure failure => throw _PortFailure(failure),
      };

  /// The ephemeris past a range end: null outside the port's coverage, and where
  /// the supported range ends, as no wider range could be asked there either.
  LongitudeSample? _probe(DateTime utc) {
    if (!_port.coveredRange.contains(utc)) return null;
    return switch (_port.position(_split.body, utc)) {
      EphemerisSuccess(:final position) => LongitudeSample(
        timeUtc: utc,
        longitude: position.longitude,
        speed: position.speed,
      ),
      OutsideSupportedRange() => null,
      final EphemerisFailure failure => throw _PortFailure(failure),
    };
  }

  MotionSegment _owner(DateTime utc) {
    while (!_split.segments[_segment].owns(utc)) {
      _segment++;
    }
    return _split.segments[_segment];
  }

  /// The degrees passed between the points [from] and `from + 1`.
  void _pair(int from) {
    final passed = degreesBetween(_positions[from], _positions[from + 1]);
    final requested = passed.where(_requested).toList();
    final before = _points[from];
    final after = _points[from + 1];
    final step = _steps[from + 1];
    if (step == StepKind.repeat) {
      // Those of the repeated stretch already reached will be reached again.
      _repeated.addAll(
        [
          _positions[from].wholeDegree,
          ...passed,
          _positions[from + 1].wholeDegree,
        ].nonNulls.where(_reached.containsKey),
      );
    }
    if (requested.isEmpty) return;
    // A degree the earlier point is exactly on counts as one a leap second
    // holds: its crossing and a jump would share an instant.
    final onStart = _positions[from].wholeDegree == null ? 0 : 1;
    if (step != null &&
        (stepTooLarge(before, after) ||
            (step == StepKind.leap && passed.length + onStart > 1))) {
      throw _Unexplained(requested.first % 360, before, after);
    }
    // The stretch a repeat of time passes again is crossed before or after it.
    if (step == StepKind.repeat) return;
    for (final degree in requested) {
      if (!_isNew(degree, before.timeUtc, after)) continue;
      if (step == StepKind.leap) {
        _leap(from, degree);
      } else {
        _solve(from, degree);
      }
    }
  }

  /// A leap second passing [degree] between the points [from] and `from + 1`: a
  /// crossing at whichever is within the tolerance, the earlier first, else a
  /// jump.
  void _leap(int from, int degree) {
    final before = _points[from];
    final after = _points[from + 1];
    final retrograde = _positions[from + 1].compareTo(_positions[from]) < 0;
    for (final point in [before, after]) {
      final deviation = signedDegreesBetween(
        (degree % 360).toDouble(),
        point.longitude,
      );
      if (deviation.abs() > crossingTolerance) continue;
      _events.add(
        DegreeCrossing(
          degree: degree % 360,
          retrograde: retrograde,
          segment: _owner(point.timeUtc),
          timeUtc: point.timeUtc,
          longitude: point.longitude,
          touch: false,
        ),
      );
      return;
    }
    _events.add(
      DegreeJump(
        degree: degree % 360,
        retrograde: retrograde,
        segment: _owner(before.timeUtc),
        before: before,
        after: after,
      ),
    );
  }

  /// The crossing of [degree] between the points [from] and `from + 1`.
  void _solve(int from, int degree) {
    final outcome = solveBracket(
      _sample,
      lower: _points[from],
      lowerPosition: _positions[from],
      upper: _points[from + 1],
      degree: degree,
    );
    switch (outcome) {
      case BracketFound(:final at):
        _events.add(
          DegreeCrossing(
            degree: degree % 360,
            retrograde: _positions[from + 1].compareTo(_positions[from]) < 0,
            segment: _owner(at.timeUtc),
            timeUtc: at.timeUtc,
            longitude: at.longitude,
            touch: false,
          ),
        );
      case BracketUnresolved(:final lower, :final upper):
        throw _Unexplained(degree % 360, lower, upper);
    }
  }

  /// The crossing at the point [index], which is exactly on [degree].
  void _atPoint(int index, int degree) {
    final point = _points[index];
    final target = TurnPosition.degree(degree);
    final after = _sideAfter(index, target);
    final before = _sideBefore(index, target);
    final segment = _owner(point.timeUtc);
    _events.add(
      DegreeCrossing(
        degree: degree % 360,
        // Leaving the degree; else arriving at it.
        retrograde: after != null
            ? after < 0
            : before != null
            ? before > 0
            : segment.retrograde,
        segment: segment,
        timeUtc: point.timeUtc,
        longitude: point.longitude,
        touch: before != null && before == after,
      ),
    );
  }

  /// The side of the first later point off [degree], looking past the range end
  /// when there is none. A step that repeats time says nothing.
  _Side? _sideAfter(int index, TurnPosition degree) {
    for (var i = index + 1; i < _points.length; i++) {
      if (_steps[i] == StepKind.repeat) continue;
      final side = _positions[i].compareTo(degree).sign;
      if (side != 0) return side;
    }
    return _lookPast(_points.length - 1, degree, 1);
  }

  /// The side of the last earlier point off [degree], looking before the range
  /// start when there is none.
  _Side? _sideBefore(int index, TurnPosition degree) {
    for (var i = index - 1; i >= 0; i--) {
      if (_steps[i + 1] == StepKind.repeat) continue;
      final side = _positions[i].compareTo(degree).sign;
      if (side != 0) return side;
    }
    return _lookPast(0, degree, -1);
  }

  /// The side of the longitude beyond the range end at [end], later when
  /// [direction] is 1 and earlier when -1, looking [probeOffsets] past it until
  /// it is off [degree]. Null where the port or the supported range ends, and
  /// when it stays on the degree.
  _Side? _lookPast(int end, TurnPosition degree, int direction) {
    for (final offset in probeOffsets) {
      final sample = _probe(_points[end].timeUtc.add(offset * direction));
      if (sample == null) return null;
      final side = _positions[end]
          .follow(sample.longitude)
          .compareTo(degree)
          .sign;
      if (side != 0) return side;
    }
    return null;
  }
}
