import '../ephemeris/angles.dart';
import '../ephemeris/body.dart';
import '../ephemeris/ephemeris_port.dart';
import '../ephemeris/ephemeris_result.dart';
import '../ephemeris/utc_range.dart';
import 'motion_segment.dart';

/// The most a body may move between neighbouring samples, in degrees (spec
/// "Degree crossings").
const _maxMotionDegrees = 0.7;

/// Intervals are not halved below this length.
const _minimumInterval = Duration(minutes: 1);

/// A boundary is bisected until its bracket is no longer than this.
const _boundaryTolerance = Duration(seconds: 1);

/// Past this travel from a segment's start, a start that is no longer ahead
/// means the body is back there.
const _returnCheckDegrees = 270.0;

/// A reversal in which the body travels less than this, CRS-A3's 0.01
/// arcseconds, is ignored when no whole degree lies in it.
const _negligibleReversalDegrees = 0.01 / 3600;

/// Whether a whole degree lies between the longitudes [a] and [b], both ends
/// included, across 0 degrees too. For two longitudes less than a degree apart.
/// Their sum with a signed difference is not formed: it can round an exactly
/// whole end below itself.
bool _containsWholeDegree(double a, double b) =>
    a.floor() != b.floor() || a == a.floorToDouble() || b == b.floorToDouble();

/// How one body is sampled: the base step, which keeps its motion under
/// [_maxMotionDegrees] at its largest speed, and a bound on the change of its
/// speed near a stationary point, in degrees per day squared: about 1.5 times
/// the largest measured from 1900 to 2100
/// (docs/spikes/ZOD-CRS-001-station-scan.md section 1). Zero for a body that is
/// never stationary.
({Duration step, double accelerationBound}) _samplingOf(Body body) =>
    switch (body) {
      Body.sun => (step: const Duration(hours: 12), accelerationBound: 0),
      Body.moon => (step: const Duration(hours: 1), accelerationBound: 0),
      Body.mercury => (step: const Duration(hours: 6), accelerationBound: 0.3),
      Body.venus => (step: const Duration(hours: 12), accelerationBound: 0.065),
      Body.mars => (step: const Duration(hours: 12), accelerationBound: 0.023),
      Body.jupiter => (
        step: const Duration(days: 1),
        accelerationBound: 0.0055,
      ),
      Body.saturn => (step: const Duration(days: 1), accelerationBound: 0.003),
      Body.uranus => (step: const Duration(days: 1), accelerationBound: 0.0015),
      Body.neptune => (step: const Duration(days: 1), accelerationBound: 0.001),
      Body.pluto => (step: const Duration(days: 1), accelerationBound: 0.001),
      Body.node => (step: const Duration(days: 1), accelerationBound: 0),
    };

/// Splits [range] into segments in which [body] moves in one direction over
/// less than 360 degrees, so that each segment crosses a whole degree at most
/// once (CRS-A2), and keeps the stationary points among their boundaries
/// (CRS-A4).
///
/// * The range is walked on a grid of the body's base step that starts at
///   `range.start`; the last sample is `range.end`.
/// * An interval is halved, down to one minute, when the longitude moved more
///   than 0.7°, or when the speed can reach zero inside it, so two sign
///   changes cannot hide in a longer interval (R-1).
/// * Where the speed changes sign, the stationary point is bisected to one
///   second. Its sample is the first one found with the new direction; it closes
///   one segment and opens the next.
/// * A reversal in which the body travels less than 0.01 arcseconds between two
///   stationary points, with no whole degree between their longitudes (either
///   one included), is ignored: both points are dropped and the segments around
///   them are joined, without the samples that move the other way. Dropping such
///   a pair cannot change how often a degree is crossed, within the difference
///   between the zero of the speed and the true turning point. A small reversal
///   that holds a degree is kept, so that no segment crosses it twice. The one
///   known case from 1900 to 2100 is Neptune on 1920-08-03, behind the Sun, from
///   the light-deflection model; it holds no degree. A range that starts or ends
///   inside such a reversal reports the one stationary point it contains.
/// * A segment is cut with a [FullRevolutionBoundary] at the last instant,
///   bisected to one second, before the body returns to the segment's start
///   longitude. Its travel is therefore short of 360 degrees by at most one
///   second of motion.
///
/// For every reversal the sampling detects, a segment crosses each whole degree
/// at most once, except within the two resolution limits stated on
/// [MotionSegment]. A reversal shorter than 1 minute, or shorter than the body's
/// base step with its speed changing faster than the body's bound, can be
/// missed.
///
/// If the port fails for any instant, its failure is returned and nothing is
/// split (R-2). Only [EphemerisPort.position] is called. The function keeps no
/// state, so it can run in a background isolate (ARCH-1).
///
/// [maxStep] caps the body's base step (a larger value changes nothing).
///
/// Throws [ArgumentError] if [maxStep] is zero or negative.
SegmentSplitResult splitIntoSegments(
  EphemerisPort port,
  Body body,
  UtcRange range, {
  Duration? maxStep,
}) {
  if (maxStep != null && maxStep <= Duration.zero) {
    throw ArgumentError.value(maxStep, 'maxStep', 'must be positive');
  }
  final sampling = _samplingOf(body);
  final step = maxStep != null && maxStep < sampling.step
      ? maxStep
      : sampling.step;
  try {
    return _Splitter(port, body, sampling.accelerationBound).split(range, step);
  } on _PortFailure catch (stop) {
    return SegmentSplitFailure(stop.failure);
  }
}

/// Carries a port failure out of the walk.
final class _PortFailure implements Exception {
  const _PortFailure(this.failure);

  final EphemerisFailure failure;
}

/// One split: the walk's open and closed segments.
final class _Splitter {
  _Splitter(this._port, this._body, this._accelerationBound);

  final EphemerisPort _port;
  final Body _body;

  /// The body's bound on `|dv/dt|` near a stationary point, deg/day².
  final double _accelerationBound;

  /// The closed segments, in time order.
  final _closed = <MotionSegment>[];

  /// The samples of the segment being walked.
  var _open = <LongitudeSample>[];

  /// The open segment's travel in its own direction, in degrees.
  var _travel = 0.0;

  SegmentSplitSuccess split(UtcRange range, Duration step) {
    var previous = _sample(range.start);
    _open = [previous];
    while (previous.timeUtc.isBefore(range.end)) {
      var instant = previous.timeUtc.add(step);
      if (instant.isAfter(range.end)) instant = range.end;
      final next = _sample(instant);
      _advance(previous, next);
      previous = next;
    }
    return SegmentSplitSuccess(
      body: _body,
      segments: [
        ..._closed,
        MotionSegment(retrograde: _open.first.isRetrograde, samples: _open),
      ],
    );
  }

  LongitudeSample _sample(DateTime utc) => switch (_port.position(_body, utc)) {
    EphemerisSuccess(:final position) => LongitudeSample(
      timeUtc: utc,
      longitude: position.longitude,
      speed: position.speed,
    ),
    final EphemerisFailure failure => throw _PortFailure(failure),
  };

  /// Adds everything after [a] up to and including [b].
  void _advance(LongitudeSample a, LongitudeSample b) {
    final length = b.timeUtc.difference(a.timeUtc);
    if (length > _minimumInterval && _needsHalving(a, b)) {
      final middle = _sample(a.timeUtc.add(length ~/ 2));
      _advance(a, middle);
      _advance(middle, b);
      return;
    }
    if (a.isRetrograde != b.isRetrograde) {
      // The upper sample: the first one found with b's direction.
      final (_, station) = _bisect(
        a,
        b,
        (middle) => middle.isRetrograde == a.isRetrograde,
      );
      _extend(station);
      _turn(station);
      if (station.timeUtc == b.timeUtc) return;
    }
    _extend(b);
  }

  /// The longitude moved too far, or the speed can be zero inside `[a, b]`: if
  /// a speed whose rate of change is at most the bound is zero anywhere in the
  /// interval, `|v_a| + |v_b|` cannot exceed `bound * length`. With a bound of
  /// zero only speeds that are exactly zero at both ends are halved, which no
  /// real body produces.
  bool _needsHalving(LongitudeSample a, LongitudeSample b) {
    final motion = signedDegreesBetween(a.longitude, b.longitude).abs();
    final days =
        b.timeUtc.difference(a.timeUtc).inMicroseconds /
        Duration.microsecondsPerDay;
    return motion > _maxMotionDegrees ||
        a.speed.abs() + b.speed.abs() <= _accelerationBound * days;
  }

  /// Halves `[from, to]` until it is no longer than [_boundaryTolerance], moving
  /// the lower end while [isBefore] holds, and returns both ends.
  (LongitudeSample, LongitudeSample) _bisect(
    LongitudeSample from,
    LongitudeSample to,
    bool Function(LongitudeSample middle) isBefore,
  ) {
    var lower = from;
    var upper = to;
    while (upper.timeUtc.difference(lower.timeUtc) > _boundaryTolerance) {
      final half = upper.timeUtc.difference(lower.timeUtc) ~/ 2;
      final middle = _sample(lower.timeUtc.add(half));
      if (isBefore(middle)) {
        lower = middle;
      } else {
        upper = middle;
      }
    }
    return (lower, upper);
  }

  /// The motion from [from] to [to] in the open segment's direction, in
  /// degrees.
  double _directed(LongitudeSample from, LongitudeSample to) =>
      (_open.first.isRetrograde ? -1 : 1) *
      signedDegreesBetween(from.longitude, to.longitude);

  /// Whether the open segment's start longitude is still ahead of [sample].
  bool _startAhead(LongitudeSample sample) =>
      _directed(sample, _open.first) > 0;

  /// Appends [next], first cutting the open segment if it completes a revolution
  /// on the way.
  ///
  /// The return is tested on the start longitude itself, so no rounding
  /// accumulates. The travel only tells the return from the start, and the check
  /// stays clear of half a circle, where the shortest signed difference changes
  /// sign and rounding in the sum could report a return. The condition on the
  /// direction is defensive: it matters only if an interval held more than one
  /// sign change.
  void _extend(LongitudeSample next) {
    final from = _open.last;
    final travelled = _travel + _directed(from, next);
    if (travelled > _returnCheckDegrees && !_startAhead(next)) {
      // The lower sample: the last one before the body is back at the start.
      final (last, _) = _bisect(
        from,
        next,
        (middle) =>
            middle.isRetrograde == _open.first.isRetrograde &&
            _startAhead(middle),
      );
      if (last.timeUtc != from.timeUtc) _open.add(last);
      _close(
        FullRevolutionBoundary(
          timeUtc: last.timeUtc,
          longitude: last.longitude,
        ),
        last,
      );
      _extend(next);
      return;
    }
    _travel = travelled;
    _open.add(next);
  }

  /// Closes the open segment at the stationary point [station], which is already
  /// its last sample, or drops it and the one that opened the segment when they
  /// are a reversal to ignore.
  ///
  /// The size of the reversal is the segment's travel, never the difference of
  /// the two longitudes, which is as small after an almost complete circle.
  void _turn(LongitudeSample station) {
    final previous = _closed.isEmpty ? null : _closed.last;
    final opened = previous?.closingBoundary;
    if (opened is StationaryBoundary &&
        _travel.abs() < _negligibleReversalDegrees &&
        !_containsWholeDegree(opened.longitude, station.longitude)) {
      // Undo the last turn: rejoin the segment before it, without the samples
      // that moved the other way.
      _closed.removeLast();
      _open = [
        ...previous!.samples.sublist(0, previous.samples.length - 1),
        station,
      ];
      _travel = 0;
      for (var i = 1; i < _open.length; i++) {
        _travel += _directed(_open[i - 1], _open[i]);
      }
      return;
    }
    _close(
      StationaryBoundary(
        timeUtc: station.timeUtc,
        longitude: station.longitude,
        turnsRetrograde: station.isRetrograde,
      ),
      station,
    );
  }

  /// Closes the open segment at [boundary], whose [sample] is its last one and
  /// opens the next.
  void _close(SegmentBoundary boundary, LongitudeSample sample) {
    _closed.add(
      MotionSegment(
        retrograde: _open.first.isRetrograde,
        samples: _open,
        closingBoundary: boundary,
      ),
    );
    _open = [sample];
    _travel = 0;
  }
}
