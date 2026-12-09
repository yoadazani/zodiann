import 'package:astro_core/astro_core.dart'
    show
        Body,
        EclipticPosition,
        EphemerisPort,
        EphemerisResult,
        EphemerisSuccess,
        findAspects,
        motionOf;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../canvas/aspect_chord.dart';
import '../canvas/body_marker.dart';
import '../canvas/body_spread.dart';

/// The wheel's position source (ZOD-WHL-014, D1): a feature package cannot
/// import the app layer, so the wheel declares its own provider and the app
/// binds it to the same range-guarded source as `ephemerisPortProvider`.
///
/// Unbound it throws: an unbound source must never produce positions. It is
/// one of the named injection providers in the ARCH-3 guard.
final Provider<EphemerisPort> wheelEphemerisProvider = Provider<EphemerisPort>(
  (ref) => throw StateError(
    'No EphemerisPort is bound for the wheel. bootstrapOverrides '
    '(apps/astro_mobile/lib/src/bootstrap.dart) binds wheelEphemerisProvider.',
  ),
);

/// The result for every [Body] at [utc], from [port] (D9). Pure: it keeps
/// nothing, and a failure stays in the map.
Map<Body, EphemerisResult> computeWheelPositions(
  EphemerisPort port,
  DateTime utc,
) =>
    {for (final body in Body.values) body: port.position(body, utc)};

/// The longitude of each body whose position succeeded; the input of the
/// readout and the markers.
Map<Body, double> wheelLongitudes(Map<Body, EphemerisResult> results) => {
      for (final MapEntry(:key, :value) in results.entries)
        if (value case EphemerisSuccess(:final position))
          key: position.longitude,
    };

/// The bodies whose position failed, in [Body] order.
List<Body> wheelFailedBodies(Map<Body, EphemerisResult> results) => [
      for (final body in Body.values)
        if (results[body] != null && results[body] is! EphemerisSuccess) body,
    ];

/// A marker per body whose position in [results] succeeded, in [Body] order:
/// at its true longitude, with its disc pushed apart from close bodies by
/// [separation] degrees (WH-4; `spreadBodyLongitudes`), and with its motion
/// (WH-5; `motionOf`).
List<BodyMarker> wheelMarkers(
  Map<Body, EphemerisResult> results, {
  required double separation,
}) {
  final shown = spreadBodyLongitudes(
    wheelLongitudes(results),
    separation: separation,
  );
  return [
    for (final body in Body.values)
      if (results[body] case EphemerisSuccess(:final position))
        BodyMarker(
          body,
          position.longitude,
          displayLongitude: shown[body],
          motion: motionOf(body, position),
        ),
  ];
}

/// The last computed positions, kept while the port and the moment stay the
/// same, so a pointer drag never asks the port again (D9).
final class WheelPositionsCache {
  EphemerisPort? _port;
  DateTime? _moment;
  Map<Body, EphemerisResult> _results = const {};

  /// The positions for [moment] from [port]: the cached map when neither
  /// changed, a new one otherwise.
  Map<Body, EphemerisResult> resolve(EphemerisPort port, DateTime moment) {
    if (!identical(_port, port) || _moment != moment) {
      _results = computeWheelPositions(port, moment);
      _port = port;
      _moment = moment;
    }
    return _results;
  }
}

/// The aspect chords for [results] (ZOD-WHL-007, WH-6): one per aspect that
/// `findAspects` (ZOD-ASP-001, default orbs) detects among the bodies whose
/// position succeeded, each with the two true longitudes. Detection is not
/// repeated here. A failed body is absent, so it has no chord; the screen
/// names it separately. Unmodifiable, in `findAspects` order (the kit's pair
/// order).
List<AspectChord> wheelAspectChords(Map<Body, EphemerisResult> results) {
  final positions = <Body, EclipticPosition>{
    for (final MapEntry(:key, :value) in results.entries)
      if (value case EphemerisSuccess(:final position)) key: position,
  };
  return List.unmodifiable([
    for (final aspect in findAspects(positions))
      AspectChord(
        aspect: aspect,
        firstLongitude: positions[aspect.first]!.longitude,
        secondLongitude: positions[aspect.second]!.longitude,
      ),
  ]);
}

/// The Sun's longitude at [utc] from [port], or null when its position failed
/// (ZOD-WHL-023, WH-14). One port call.
double? sunLongitudeAt(EphemerisPort port, DateTime utc) =>
    switch (port.position(Body.sun, utc)) {
      EphemerisSuccess(:final position) => position.longitude,
      _ => null,
    };
