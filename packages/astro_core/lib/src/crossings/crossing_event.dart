/// What a degree-crossing search finds (ZOD-CRS-002): the moments a body reaches
/// a whole degree, the jumps that pass one at a time step, and why a search
/// failed.
///
/// All of it is derived from the ephemeris and **never persisted** (DATA-2). It
/// does not replace `Crossing`, the data-model type with a retrograde mark.
library;

import '../ephemeris/body.dart';
import '../ephemeris/ephemeris_result.dart';
import 'motion_segment.dart';

String _direction(bool retrograde) => retrograde ? 'retrograde' : 'forward';

/// A whole degree passed by the longitude: a [DegreeCrossing] or a
/// [DegreeJump]. Sealed, so a consumer cannot read a jump as a crossing.
sealed class CrossingEvent {
  /// Throws [ArgumentError] if [degree] is outside 0 to 359.
  CrossingEvent({
    required this.degree,
    required this.retrograde,
    required this.segment,
  }) {
    if (degree < 0 || degree > 359) {
      throw ArgumentError.value(degree, 'degree', 'must be in 0…359');
    }
  }

  /// The whole degree reached, 0 to 359.
  final int degree;

  /// Whether the longitude is decreasing: the sign of the longitude step the
  /// event was found in. For an instant exactly on the degree it is the step
  /// leaving it, so at a turning point it is the direction after the turn. It
  /// can differ from [segment]'s direction near a turn.
  final bool retrograde;

  /// The segment that owns [instant].
  final MotionSegment segment;

  /// The instant events are ordered by.
  DateTime get instant;
}

/// The longitude reaches [degree]: within 0.01 arcseconds at [timeUtc], which is
/// within 1 second of the moment, both relative to the ephemeris that answered.
final class DegreeCrossing extends CrossingEvent {
  /// Throws [ArgumentError] if [timeUtc] is not UTC or [degree] is outside 0 to
  /// 359.
  DegreeCrossing({
    required super.degree,
    required super.retrograde,
    required super.segment,
    required this.timeUtc,
    required this.longitude,
    required this.touch,
  }) {
    if (!timeUtc.isUtc) {
      throw ArgumentError.value(timeUtc, 'timeUtc', 'must be a UTC DateTime');
    }
  }

  /// The moment, in UTC, at full precision.
  final DateTime timeUtc;

  /// The longitude at [timeUtc], in degrees.
  final double longitude;

  /// Whether the longitude arrives at the degree and goes back without passing
  /// it.
  final bool touch;

  @override
  DateTime get instant => timeUtc;

  @override
  String toString() =>
      'DegreeCrossing($degree° at $timeUtc, $longitude°, '
      '${_direction(retrograde)}${touch ? ', touch' : ''})';
}

/// The longitude passes [degree] between [before] and [after], 1 microsecond
/// apart, at a leap second: no UTC instant has it at the degree, because that
/// moment fell inside the inserted second. It makes **no** 0.01 arcsecond claim:
/// the two longitudes can be about 0.64 arcseconds apart (the Moon).
final class DegreeJump extends CrossingEvent {
  /// Throws [ArgumentError] if [after] is not later than [before] or [degree] is
  /// outside 0 to 359.
  DegreeJump({
    required super.degree,
    required super.retrograde,
    required super.segment,
    required this.before,
    required this.after,
  }) {
    if (!after.timeUtc.isAfter(before.timeUtc)) {
      throw ArgumentError.value(
        after.timeUtc,
        'after',
        'must be later than before (${before.timeUtc})',
      );
    }
  }

  final LongitudeSample before;

  final LongitudeSample after;

  @override
  DateTime get instant => before.timeUtc;

  @override
  String toString() =>
      'DegreeJump($degree° between ${before.timeUtc} and ${after.timeUtc}, '
      '${_direction(retrograde)})';
}

/// The outcome of a search.
sealed class CrossingSearchResult {
  const CrossingSearchResult();
}

/// Every requested crossing in the range.
final class CrossingSearchSuccess extends CrossingSearchResult {
  /// [events] copied. Throws [ArgumentError] unless their instants strictly
  /// increase.
  CrossingSearchSuccess({
    required this.body,
    required List<CrossingEvent> events,
  }) : events = List.unmodifiable(events) {
    for (var i = 1; i < this.events.length; i++) {
      if (!this.events[i].instant.isAfter(this.events[i - 1].instant)) {
        throw ArgumentError.value(
          this.events[i],
          'events',
          'instants must strictly increase',
        );
      }
    }
  }

  final Body body;

  /// The events in time order. Unmodifiable.
  final List<CrossingEvent> events;
}

/// The search could not be completed. It carries no events: a result with a
/// crossing missing is never presented as complete.
sealed class CrossingSearchFailure extends CrossingSearchResult {
  const CrossingSearchFailure();
}

/// The ephemeris could not answer for some instant.
final class CrossingEphemerisFailure extends CrossingSearchFailure {
  const CrossingEphemerisFailure(this.failure);

  /// The source's failure, unchanged.
  final EphemerisFailure failure;

  @override
  String toString() => 'CrossingEphemerisFailure($failure)';
}

/// The longitude reaches [degree] a second time between two turning points: it
/// reversed where the speed shows no turn, so the number of crossings cannot be
/// told. Neither is a repeat of time. No real body does this away from the turns
/// the search finds; it means the source's speed and longitude disagree, or a
/// turn lies where the search cannot see it.
final class CrossingUnshownReversal extends CrossingSearchFailure {
  const CrossingUnshownReversal({
    required this.body,
    required this.degree,
    required this.first,
    required this.again,
  });

  final Body body;

  /// The degree reached twice, 0 to 359.
  final int degree;

  /// When it was first reached, or the end of the interval it was reached in.
  final DateTime first;

  /// The point that shows it reached again.
  final LongitudeSample again;

  @override
  String toString() =>
      'CrossingUnshownReversal(${body.name} $degree° at $first and again by '
      '${again.timeUtc} (${again.longitude}°))';
}

/// The longitude passes [degree] between [before] and [after] in a jump with no
/// known cause, or one too large for its time step.
final class CrossingUnexplainedJump extends CrossingSearchFailure {
  const CrossingUnexplainedJump({
    required this.body,
    required this.degree,
    required this.before,
    required this.after,
  });

  final Body body;

  /// The degree being searched for, 0 to 359.
  final int degree;

  final LongitudeSample before;

  final LongitudeSample after;

  @override
  String toString() =>
      'CrossingUnexplainedJump(${body.name} $degree° between '
      '${before.timeUtc} (${before.longitude}°) and '
      '${after.timeUtc} (${after.longitude}°))';
}
