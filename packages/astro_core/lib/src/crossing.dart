import 'ephemeris/body.dart';

/// A degree crossing: the moment a body's longitude equals a whole degree
/// (spec "Degree crossings" and "Data model and user settings").
///
/// **Derived, never persisted** (spec data model: Crossing — Saved? No;
/// DATA-2: computation results are not saved because they can be
/// recomputed). It deliberately has no JSON form, and a workspace
/// architecture test fails if a storage layer refers to it.
///
/// `crossingsFrom` builds these from a search. Two kinds of its rows differ
/// from that plain meaning: a touch carries the direction after the turn, and a
/// degree passed inside a leap second is timed at the last instant before it,
/// where the longitude is not within 0.01 arcseconds of the degree.
final class Crossing {
  /// Throws [ArgumentError] if [timeUtc] is not UTC or [degree] is outside
  /// 0…359 (the absolute whole degree; T-CRS-3: never 360 or negative).
  Crossing({
    required this.timeUtc,
    required this.body,
    required this.degree,
    required this.retrograde,
  }) {
    if (!timeUtc.isUtc) {
      throw ArgumentError.value(timeUtc, 'timeUtc', 'must be UTC');
    }
    if (degree < 0 || degree > 359) {
      throw ArgumentError.value(degree, 'degree', 'must be in 0…359');
    }
  }

  /// The crossing moment, in UTC.
  final DateTime timeUtc;

  final Body body;

  /// The absolute whole degree crossed, 0…359.
  final int degree;

  /// Whether the longitude was decreasing at the crossing; for a turning point
  /// exactly on the degree, after it. Where the ephemeris cannot be asked past
  /// that point (the end of its coverage or of the supported range), the
  /// arriving direction.
  final bool retrograde;

  @override
  bool operator ==(Object other) =>
      other is Crossing &&
      other.timeUtc == timeUtc &&
      other.body == body &&
      other.degree == degree &&
      other.retrograde == retrograde;

  @override
  int get hashCode => Object.hash(timeUtc, body, degree, retrograde);

  @override
  String toString() =>
      'Crossing(${body.name} $degree° at $timeUtc${retrograde ? ' ℞' : ''})';
}
