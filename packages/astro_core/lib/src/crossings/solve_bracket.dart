/// The bracketed search for the moment a longitude reaches one whole degree
/// (ZOD-CRS-002, design section 5).
library;

import '../ephemeris/angles.dart';
import 'motion_segment.dart';
import 'turn_position.dart';

/// A crossing is accurate to this, in degrees: CRS-A3's 0.01 arcseconds.
const crossingTolerance = 0.01 / 3600;

/// A crossing is returned from a bracket no longer than this.
const _timeAccuracy = Duration(seconds: 1);

/// A bracket is not narrowed below this.
const _floor = Duration(microseconds: 1);

const _probeOffset = Duration(milliseconds: 500);
const _maxCorrections = 3;

/// The ephemeris at an instant.
typedef Sampler = LongitudeSample Function(DateTime utc);

/// How a search for one degree ended.
sealed class BracketOutcome {
  const BracketOutcome();
}

/// The longitude reaches the degree at [at].
final class BracketFound extends BracketOutcome {
  const BracketFound(this.at);

  final LongitudeSample at;
}

/// The longitude passes the degree between [lower] and [upper], at most one
/// microsecond apart, and neither is a result: it jumps over the degree.
final class BracketUnresolved extends BracketOutcome {
  const BracketUnresolved(this.lower, this.upper);

  final LongitudeSample lower;
  final LongitudeSample upper;
}

/// Searches between [lower] and [upper] for the unwrapped whole degree
/// [degree], counted in the turns of [lowerPosition]. It must lie strictly
/// between the two longitudes.
///
/// A result is a longitude exactly on the degree, or a point within 0.01
/// arcseconds in a bracket no longer than one second. It is never [upper]
/// itself. Every longitude asked of [sampleAt] lies strictly inside the bracket
/// and replaces one of its ends, so the search always ends: an estimate, up to
/// three corrections with the ephemeris speed, one closing probe toward each
/// end, and halving.
BracketOutcome solveBracket(
  Sampler sampleAt, {
  required LongitudeSample lower,
  required TurnPosition lowerPosition,
  required LongitudeSample upper,
  required int degree,
}) => _Bracket(sampleAt, lower, lowerPosition, upper, degree).solve();

/// One end of the bracket, and when it was evaluated.
typedef _End = ({LongitudeSample sample, int order});

final class _Bracket {
  _Bracket(
    this._sampleAt,
    LongitudeSample lower,
    this._lowerPosition,
    this._originalUpper,
    int degree,
  ) : _degree = TurnPosition.degree(degree),
      // The original ends are the oldest; of the two the lower counts later.
      _lower = (sample: lower, order: 1),
      _upper = (sample: _originalUpper, order: 0),
      _ascending = _lowerPosition.compareTo(TurnPosition.degree(degree)) < 0;

  final Sampler _sampleAt;
  final LongitudeSample _originalUpper;
  final TurnPosition _degree;
  final bool _ascending;

  _End _lower;
  TurnPosition _lowerPosition;
  _End _upper;

  var _evaluations = 1;
  var _estimated = false;
  var _probedFromLower = false;
  var _probedFromUpper = false;
  var _corrections = 0;
  var _correctionsStopped = false;

  /// The latest evaluated point, null before the first.
  LongitudeSample? _latest;

  /// The deviations before and after the last correction.
  ({double before, double after})? _correction;

  Duration get _width =>
      _upper.sample.timeUtc.difference(_lower.sample.timeUtc);

  /// How far [sample] is from the degree, the short way round. Only its size and
  /// the correction step use it; no side is decided from it.
  double _deviation(LongitudeSample sample) =>
      signedDegreesBetween(_degree.longitude, sample.longitude);

  bool _within(LongitudeSample sample) =>
      _deviation(sample).abs() <= crossingTolerance;

  BracketOutcome solve() {
    while (true) {
      if (_width <= _timeAccuracy) {
        final found = _usable();
        if (found != null) return BracketFound(found);
      }
      if (_width <= _floor) {
        return BracketUnresolved(_lower.sample, _upper.sample);
      }
      var startDeviation = 0.0;
      var instant = _probe();
      var corrected = false;
      if (instant == null && !_estimated) instant = _estimate();
      if (instant == null) {
        instant = _correct();
        if (instant != null) {
          corrected = true;
          startDeviation = _deviation(_latest!).abs();
        }
      }
      instant ??= _middle();
      final sample = _sampleAt(instant);
      final position = _lowerPosition.follow(sample.longitude);
      final side = position.compareTo(_degree);
      if (side == 0) return BracketFound(sample);
      final end = (sample: sample, order: ++_evaluations);
      if ((side < 0) == _ascending) {
        _lower = end;
        _lowerPosition = position;
      } else {
        _upper = end;
      }
      _latest = sample;
      if (corrected) {
        _correction = (before: startDeviation, after: _deviation(sample).abs());
      }
    }
  }

  /// The best end within the tolerance, never the original upper one: the
  /// smallest deviation, then the earliest.
  LongitudeSample? _usable() {
    LongitudeSample? best;
    for (final end in [_lower, _upper]) {
      final sample = end.sample;
      if (identical(sample, _originalUpper) || !_within(sample)) continue;
      if (best == null || _deviation(sample).abs() < _deviation(best).abs()) {
        best = sample;
      }
    }
    return best;
  }

  DateTime _middle() => _lower.sample.timeUtc.add(_width ~/ 2);

  bool _inside(DateTime instant) =>
      instant.isAfter(_lower.sample.timeUtc) &&
      instant.isBefore(_upper.sample.timeUtc);

  /// Half a second from the latest end within the tolerance toward the other
  /// one, once toward each end, to close the bracket.
  DateTime? _probe() {
    if (_width <= _timeAccuracy) return null;
    final ends = [_lower, _upper]..sort((a, b) => b.order.compareTo(a.order));
    for (final end in ends) {
      if (!_within(end.sample)) continue;
      final fromLower = identical(end.sample, _lower.sample);
      if (fromLower ? _probedFromLower : _probedFromUpper) continue;
      final instant = fromLower
          ? end.sample.timeUtc.add(_probeOffset)
          : end.sample.timeUtc.subtract(_probeOffset);
      if (!_inside(instant)) continue;
      if (fromLower) {
        _probedFromLower = true;
      } else {
        _probedFromUpper = true;
      }
      return instant;
    }
    return null;
  }

  /// The linear estimate between the ends, or the middle when it is not strictly
  /// inside.
  DateTime _estimate() {
    _estimated = true;
    final below = _deviation(_lower.sample).abs();
    final total = below + _deviation(_upper.sample).abs();
    if (total == 0) return _middle();
    final instant = _lower.sample.timeUtc.add(
      Duration(microseconds: (_width.inMicroseconds * (below / total)).round()),
    );
    return _inside(instant) ? instant : _middle();
  }

  /// `t - (l(t) - d) / v` from the latest point, or null once corrections have
  /// stopped. The first unsafe one stops them.
  DateTime? _correct() {
    final from = _latest;
    if (from == null ||
        _correctionsStopped ||
        _corrections >= _maxCorrections) {
      return null;
    }
    final instant = _correctedFrom(from);
    if (instant == null) {
      _correctionsStopped = true;
      return null;
    }
    _corrections++;
    return instant;
  }

  /// Null when the correction is unsafe.
  DateTime? _correctedFrom(LongitudeSample from) {
    final last = _correction;
    if (last != null && last.after > last.before / 2) return null;
    final speed = from.speed;
    if (speed == 0 || (speed > 0) != _ascending) return null;
    final target =
        from.timeUtc.microsecondsSinceEpoch -
        _deviation(from) / speed * Duration.microsecondsPerDay;
    // Checked before the conversion: a tiny speed gives an unbounded step.
    if (!(target > _lower.sample.timeUtc.microsecondsSinceEpoch &&
        target < _upper.sample.timeUtc.microsecondsSinceEpoch)) {
      return null;
    }
    final instant = DateTime.fromMicrosecondsSinceEpoch(
      target.round(),
      isUtc: true,
    );
    return _inside(instant) ? instant : null;
  }
}
