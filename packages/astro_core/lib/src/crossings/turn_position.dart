/// A longitude with the number of turns made to reach it, so that "before",
/// "equal" and "past" a whole degree are decided without rounding (ZOD-CRS-002).
///
/// The two are never added: `40.99999999999999 + 360` equals `401`, and would
/// report a degree the longitude never reached.
final class TurnPosition implements Comparable<TurnPosition> {
  /// [longitude] in `[0, 360)`.
  const TurnPosition(this.turns, this.longitude);

  /// The position of the unwrapped whole degree [degree]: 361 is 1° one turn on.
  factory TurnPosition.degree(int degree) {
    final within = degree % 360;
    return TurnPosition((degree - within) ~/ 360, within.toDouble());
  }

  final int turns;

  /// In degrees, in `[0, 360)`.
  final double longitude;

  /// The position of [longitude] next to this one: the same turn, one more when
  /// it is more than 180° below this longitude, one less when more than 180°
  /// above.
  TurnPosition follow(double longitude) {
    var next = turns;
    if (this.longitude - longitude > 180) next++;
    if (longitude - this.longitude > 180) next--;
    return TurnPosition(next, longitude);
  }

  /// The unwrapped whole degree this position is exactly on, or null.
  int? get wholeDegree => longitude == longitude.floorToDouble()
      ? turns * 360 + longitude.toInt()
      : null;

  @override
  int compareTo(TurnPosition other) => turns != other.turns
      ? turns.compareTo(other.turns)
      : longitude.compareTo(other.longitude);

  @override
  bool operator ==(Object other) =>
      other is TurnPosition &&
      other.turns == turns &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(turns, longitude);

  @override
  String toString() => 'TurnPosition($turns, $longitude°)';
}

/// The unwrapped whole degrees strictly between [a] and [b], in order from [a]
/// to [b].
List<int> degreesBetween(TurnPosition a, TurnPosition b) {
  final ascending = a.compareTo(b) < 0;
  final low = ascending ? a : b;
  final high = ascending ? b : a;
  final first = low.turns * 360 + low.longitude.floor() + 1;
  var last = high.turns * 360 + high.longitude.floor();
  if (high.wholeDegree != null) last--;
  final degrees = [for (var degree = first; degree <= last; degree++) degree];
  return ascending ? degrees : degrees.reversed.toList();
}
