import 'dart:ui' show Paint, PaintingStyle, StrokeCap;

import 'package:flutter/foundation.dart';

import '../geometry/wheel_proportions.dart';
import 'aspect_chord.dart';
import 'wheel_layer.dart';

/// The aspect chords (ZOD-WHL-007, WH-6): a line between the two bodies of
/// each detected aspect, on the rim of the inner disc, at their **true**
/// longitudes (never the spread, displayed ones).
///
/// The kit draws them after the inner disc and before the bodies
/// (`kit.js` `wheelSVG`), so this layer runs between `InnerDiscLayer` and
/// `BodyMarkersLayer` and the true-position dots paint over the chord ends.
/// Each chord is `kit.css` `.wheel .asp`: 1.3 units wide, 90 % opacity, in the
/// colour of its aspect kind. It draws exactly the chords it is given, and
/// never branches on text direction (L-6). The node cannot appear: an
/// `Aspect` cannot name it.
@immutable
final class AspectChordsLayer implements WheelLayer {
  /// A layer drawing [chords], in order.
  AspectChordsLayer(Iterable<AspectChord> chords)
    : chords = List.unmodifiable(chords);

  /// The chords; unmodifiable.
  final List<AspectChord> chords;

  /// `kit.css` `.wheel .asp` `stroke-width: 1.3`, in kit units.
  static const double _strokeUnits = 1.3;

  /// `kit.css` `.wheel .asp` `opacity: .9`.
  static const double _opacity = 0.9;

  @override
  void paint(WheelPaintContext context) {
    final g = context.geometry;
    final unit = g.radius / WheelProportions.referenceRadius;
    for (final chord in chords) {
      final color = context.aspectColors.colorFor(chord.aspect.kind);
      // One Paint per draw: a recording canvas keeps the object it was given.
      context.canvas.drawLine(
        g.offsetOf(
          chord.firstLongitude,
          g.proportions.innerDiscRadius,
          pointerLongitude: context.pointerLongitude,
        ),
        g.offsetOf(
          chord.secondLongitude,
          g.proportions.innerDiscRadius,
          pointerLongitude: context.pointerLongitude,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.butt
          ..strokeWidth = unit * _strokeUnits
          ..color = color.withValues(alpha: color.a * _opacity),
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      other is AspectChordsLayer && listEquals(other.chords, chords);

  @override
  int get hashCode => Object.hashAll(chords);
}
