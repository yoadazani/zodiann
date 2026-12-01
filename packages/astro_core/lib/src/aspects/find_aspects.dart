/// Aspect detection (spec "Aspects", WH-6, ZOD-ASP-001).
///
/// An aspect exists when `|Δ − angle| ≤ orb`, Δ being the separation of the two
/// longitudes ([degreesApart]). The rows are checked in [AspectKind] order and
/// the first match decides. The rule judges the numbers as stored, with no
/// added tolerance.
library;

import '../ephemeris/angles.dart';
import '../ephemeris/body.dart';
import '../ephemeris/ecliptic_position.dart';
import 'aspect.dart';
import 'aspect_kind.dart';

/// The aspect between two ecliptic longitudes in degrees, or null.
///
/// [orbs] replaces the orb of the rows it holds; a row it does not hold has
/// [AspectKind.defaultOrb].
///
/// Throws [ArgumentError] if a longitude is not finite, or an orb is negative or
/// not finite.
AspectKind? aspectBetween(
  double first,
  double second, {
  Map<AspectKind, double> orbs = const {},
}) {
  _checkOrbs(orbs);
  final apart = degreesApart(first, second);
  for (final kind in AspectKind.values) {
    if ((apart - kind.angle).abs() <= (orbs[kind] ?? kind.defaultOrb)) {
      return kind;
    }
  }
  return null;
}

/// Every aspect among the bodies in [positions], at most one for each pair, in
/// [Body] order whatever the map's order. Unmodifiable.
///
/// The node never takes part. Only the bodies given are reported on: a body
/// missing from [positions] is not noticed here. [orbs] is as for
/// [aspectBetween].
///
/// Throws [ArgumentError] if an orb is negative or not finite.
List<Aspect> findAspects(
  Map<Body, EclipticPosition> positions, {
  Map<AspectKind, double> orbs = const {},
}) {
  _checkOrbs(orbs);
  final present = [
    for (final body in Body.values)
      if (body != Body.node)
        if (positions[body] case final position?) (body, position.longitude),
  ];
  return List.unmodifiable([
    for (final (index, (first, longitude)) in present.indexed)
      for (final (second, other) in present.skip(index + 1))
        if (aspectBetween(longitude, other, orbs: orbs) case final kind?)
          Aspect(first: first, second: second, kind: kind),
  ]);
}

void _checkOrbs(Map<AspectKind, double> orbs) {
  for (final MapEntry(:key, :value) in orbs.entries) {
    if (!value.isFinite || value < 0) {
      throw ArgumentError.value(
        value,
        'orbs[${key.name}]',
        'must be a finite number of degrees, 0 or more',
      );
    }
  }
}
