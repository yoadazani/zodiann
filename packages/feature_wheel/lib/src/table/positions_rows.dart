import 'package:astro_core/astro_core.dart'
    show
        Body,
        BodyMotion,
        EphemerisResult,
        EphemerisSuccess,
        ZodiacPosition,
        degreesApart,
        motionOf;

import '../readout/bodies_near_pointer.dart';

/// The body the positions table selects (ZOD-WHL-018, DESIGN_DECISIONS D8): the
/// one nearest [pointerLongitude] among those within [pointerOrbDegrees], the
/// same rule as the readout's chips.
///
/// On an exact tie the earlier [Body] wins, so the choice never flickers.
/// Returns null when no body is that near. Throws [ArgumentError] if a
/// longitude is NaN or infinite.
Body? bodyUnderPointer(Map<Body, double> longitudes, double pointerLongitude) {
  Body? nearest;
  var nearestGap = double.infinity;
  // `bodiesNearPointer` is in `Body` order, so a strict `<` keeps the earlier
  // body on a tie.
  for (final body in bodiesNearPointer(longitudes, pointerLongitude)) {
    final gap = degreesApart(longitudes[body]!, pointerLongitude);
    if (gap < nearestGap) {
      nearest = body;
      nearestGap = gap;
    }
  }
  return nearest;
}

/// What one row of the positions table shows (ZOD-WHL-018): a body, and its
/// position and motion when they were computed.
final class PositionsRow {
  /// A row for [body].
  const PositionsRow(this.body, {this.position, this.motion});

  /// Which body.
  final Body body;

  /// Its sign, degree and minute, or null when no position was computed.
  final ZodiacPosition? position;

  /// How it moves, or null when no position was computed.
  final BodyMotion? motion;
}

/// One row per [Body], in `Body` order, from the screen's [results]. A body
/// whose result is not a success, or that is missing, keeps its row with no
/// position and no motion.
List<PositionsRow> positionsRows(Map<Body, EphemerisResult> results) => [
  for (final body in Body.values)
    if (results[body] case EphemerisSuccess(:final position))
      PositionsRow(
        body,
        position: ZodiacPosition.fromLongitude(position.longitude),
        motion: motionOf(body, position),
      )
    else
      PositionsRow(body),
];
