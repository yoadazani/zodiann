import 'package:astro_core/astro_core.dart' show Body, degreesApart;

/// How far from the pointer a body still counts as under it, in degrees
/// (WH-7).
const double pointerOrbDegrees = 3;

/// The bodies of [longitudes] within [pointerOrbDegrees] of
/// [pointerLongitude], in `Body` order.
///
/// The limit is inclusive and has no tolerance, as the aspect orbs are. The
/// separation is the short way round, so 359° and 2° are 3° apart.
///
/// Throws [ArgumentError] if a longitude is NaN or infinite.
List<Body> bodiesNearPointer(
  Map<Body, double> longitudes,
  double pointerLongitude,
) => [
  for (final body in Body.values)
    if (longitudes[body] case final longitude?
        when degreesApart(longitude, pointerLongitude) <= pointerOrbDegrees)
      body,
];
