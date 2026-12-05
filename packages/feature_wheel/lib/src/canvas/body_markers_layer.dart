import 'dart:ui' show Color, Offset, Paint, PaintingStyle, StrokeCap;

import 'package:astro_core/astro_core.dart' show ZodiacPosition;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart'
    show FontWeight, StrutStyle, TextPainter, TextSpan, TextStyle;
import 'package:shared_ui/shared_ui.dart' show ZodiannGlyphs;

import 'body_marker.dart';
import 'wheel_layer.dart';

/// The body markers (ZOD-WHL-004, WH-3): for each body a connector from its
/// true position on the scale, its glyph disc, its whole degree within the
/// sign, and a dot at its true position on the inner disc.
///
/// A body is never identified by colour alone: its glyph is always drawn
/// (MASTER §2.3). The drawing order is the kit's (`kit.js` `wheelSVG`): body
/// by body, in `Body` order. It draws exactly the markers it is given, and
/// never branches on text direction (L-6).
@immutable
final class BodyMarkersLayer implements WheelLayer {
  /// A layer drawing [markers].
  ///
  /// Throws [ArgumentError] if a body appears twice.
  BodyMarkersLayer(Iterable<BodyMarker> markers)
    : markers = _inBodyOrder(markers);

  /// The markers, in `Body` order; unmodifiable.
  final List<BodyMarker> markers;

  /// Extra vertical shift of each glyph, as a fraction of the glyph size, on
  /// top of the kit's rise (the `SignRingLayer.glyphCentringFactor` pattern).
  static const double glyphCentringFactor = 0;

  /// Vertical shift of each label, as a fraction of the label size.
  static const double labelCentringFactor = 0;

  /// `kit.css` `.wheel .connector` `opacity: .75`.
  static const double _connectorOpacity = 0.75;

  static List<BodyMarker> _inBodyOrder(Iterable<BodyMarker> markers) {
    final sorted = [...markers]
      ..sort((a, b) => a.body.index.compareTo(b.body.index));
    for (var i = 1; i < sorted.length; i++) {
      if (sorted[i].body == sorted[i - 1].body) {
        throw ArgumentError.value(sorted[i].body, 'markers', 'repeated body');
      }
    }
    return List.unmodifiable(sorted);
  }

  @override
  void paint(WheelPaintContext context) {
    final g = context.geometry;
    final p = g.proportions;
    final surfaces = context.surfaces;
    final canvas = context.canvas;
    final pointer = context.pointerLongitude;
    final glyphSize = p.bodyGlyphSize * g.radius;
    final labelStyle = context.labelStyle.copyWith(
      fontSize: p.bodyLabelFontSize * g.radius,
      fontWeight: FontWeight.w600,
      color: surfaces.text,
    );
    final discRadius = g.ringRadius(p.bodyDiscRadius);
    final connectorStart = p.tickInnerEdge - p.bodyConnectorClearance;
    final connectorEnd =
        p.bodyDiscRadiusAt + p.bodyDiscRadius + p.bodyConnectorClearance;

    Offset at(double longitude, double ring) =>
        g.offsetOf(longitude, ring, pointerLongitude: pointer);

    void text(
      String value,
      TextStyle style,
      Offset centre, {
      StrutStyle? strut,
    }) {
      final painter = TextPainter(
        text: TextSpan(text: value, style: style),
        textDirection: context.textDirection,
        strutStyle: strut,
      )..layout();
      painter.paint(
        canvas,
        centre - Offset(painter.width / 2, painter.height / 2),
      );
      painter.dispose();
    }

    // Every glyph sits on the primary glyph font's baseline, as the kit's
    // `dominant-baseline: central` does. Without the strut a glyph from a
    // fallback font (☉, from Noto Sans Symbols 2) takes that font's metrics
    // and sits high.
    StrutStyle strutOf(TextStyle style) =>
        StrutStyle.fromTextStyle(style, forceStrutHeight: true);

    for (final marker in markers) {
      final Color color = context.bodyColors.of(marker.body);
      final shown = marker.displayLongitude;
      // One Paint per draw: a recording canvas keeps the object it was given.
      canvas.drawLine(
        at(marker.longitude, connectorStart),
        at(shown, connectorEnd),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.butt
          ..strokeWidth = g.ringRadius(p.bodyConnectorStroke)
          ..color = color.withValues(alpha: color.a * _connectorOpacity),
      );
      final disc = at(shown, p.bodyDiscRadiusAt);
      canvas
        ..drawCircle(
          disc,
          discRadius,
          Paint()
            ..style = PaintingStyle.fill
            ..color = surfaces.surface,
        )
        ..drawCircle(
          disc,
          discRadius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = g.ringRadius(p.bodyDiscStroke)
            ..color = color,
        );
      final glyphStyle = context.glyphStyle.copyWith(
        fontSize: glyphSize,
        color: color,
      );
      text(
        ZodiannGlyphs.body(marker.body),
        glyphStyle,
        disc +
            Offset(0, glyphCentringFactor * glyphSize) -
            Offset(0, g.ringRadius(p.bodyGlyphRise)),
        strut: strutOf(glyphStyle),
      );
      text(
        '${ZodiacPosition.fromLongitude(marker.longitude).degree}°',
        labelStyle,
        at(shown, p.bodyLabelRadiusAt) +
            Offset(0, labelCentringFactor * labelStyle.fontSize!),
      );
      canvas.drawCircle(
        at(marker.longitude, p.innerDiscRadius),
        g.ringRadius(p.trueDotRadius),
        Paint()
          ..style = PaintingStyle.fill
          ..color = color,
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      other is BodyMarkersLayer && listEquals(other.markers, markers);

  @override
  int get hashCode => Object.hashAll(markers);
}
