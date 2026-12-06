import 'package:astro_core/astro_core.dart' show Aspect;
import 'package:flutter/foundation.dart';

/// One aspect to draw on the inner disc (ZOD-WHL-007, WH-6): which aspect, and
/// where its two bodies really are.
///
/// It carries true longitudes only. The display-spread (WH-4) moves a body's
/// disc, never its chord end, so a displayed position is never an input here.
/// An [Aspect] cannot name the node, so neither can a chord.
@immutable
final class AspectChord {
  /// A chord for [aspect], between [firstLongitude] and [secondLongitude]
  /// (the true ecliptic longitudes of `aspect.first` and `aspect.second`).
  const AspectChord({
    required this.aspect,
    required this.firstLongitude,
    required this.secondLongitude,
  });

  /// The detected aspect (its kind decides the colour).
  final Aspect aspect;

  /// The true longitude of `aspect.first`, in degrees.
  final double firstLongitude;

  /// The true longitude of `aspect.second`, in degrees.
  final double secondLongitude;

  @override
  bool operator ==(Object other) =>
      other is AspectChord &&
      other.aspect == aspect &&
      other.firstLongitude == firstLongitude &&
      other.secondLongitude == secondLongitude;

  @override
  int get hashCode => Object.hash(aspect, firstLongitude, secondLongitude);

  @override
  String toString() =>
      'AspectChord($aspect, $firstLongitude to $secondLongitude)';
}
