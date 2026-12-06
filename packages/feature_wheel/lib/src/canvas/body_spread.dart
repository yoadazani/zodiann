import 'package:astro_core/astro_core.dart' show Body;

/// How far apart close bodies are pushed on the wheel, in degrees (WH-4).
abstract final class BodySpread {
  /// Bodies closer than this are pushed apart on the desktop wheel: WH-4's 11°
  /// (the kit's `sz.sep`).
  static const double desktopSeparation = 11;

  /// The compact (phone and tablet) wheel's separation: 16°, because a phone
  /// needs more room (`DESIGN_DECISIONS.md` D6, **pending approval**; WH-4
  /// says 11°). Not used by any screen yet: ZOD-WHL-024 wires it in compact
  /// mode once D6 is approved. Until then the compact wheel spreads at
  /// [desktopSeparation].
  static const double compactSeparation = 16;
}

/// Where each body's disc is drawn: [longitudes] with bodies closer than
/// [separation] degrees pushed apart (WH-4). Only the displayed position
/// changes; a body no neighbour pushes comes back bit for bit, and the true
/// longitude is never an output.
///
/// An exact port of the design kit's `spreadDisplay` (`kit.js` 282-294): sort
/// by displayed longitude, push each too-close neighbour pair (around the
/// circle, across 0°) apart by `(separation - gap) / 2 + 0.01` each, and
/// repeat until nothing moves, at most 400 passes. Ties break by [Body] order
/// (the kit's sort is stable; Dart's is not). Because it is the kit's
/// algorithm, a push can carry one body past another: with the kit's sample
/// positions at [BodySpread.compactSeparation] the Sun and Moon discs swap
/// places and their connectors cross. That is the reference behaviour and is
/// kept.
///
/// [longitudes] must be finite and in `[0, 360)` (the ephemeris port's output);
/// the result for a pushed body is in `[0, 360)`.
Map<Body, double> spreadBodyLongitudes(
  Map<Body, double> longitudes, {
  required double separation,
}) {
  if (longitudes.length < 2) return Map.of(longitudes);
  final items = [
    for (final MapEntry(:key, :value) in longitudes.entries) _Item(key, value),
  ];
  for (var pass = 0; pass < _maxPasses; pass++) {
    items.sort((p, q) {
      final byLongitude = p.shown.compareTo(q.shown);
      return byLongitude != 0 ? byLongitude : p.body.index - q.body.index;
    });
    var moved = false;
    for (var i = 0; i < items.length; i++) {
      final p = items[i];
      final q = items[(i + 1) % items.length];
      final gap = (q.shown - p.shown + 360) % 360;
      if (gap < separation) {
        final push = (separation - gap) / 2 + _overshoot;
        p.shown = (p.shown - push + 360) % 360;
        q.shown = (q.shown + push) % 360;
        moved = true;
      }
    }
    if (!moved) break;
  }
  return {for (final item in items) item.body: item.shown};
}

/// The kit's pass limit.
const int _maxPasses = 400;

/// The kit's extra push, so a pushed pair ends just beyond the separation.
const double _overshoot = 0.01;

final class _Item {
  _Item(this.body, this.shown);

  final Body body;
  double shown;
}
