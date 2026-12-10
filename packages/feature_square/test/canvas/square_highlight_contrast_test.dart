import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:feature_square/src/canvas/square_highlight_style.dart';
import 'package:feature_square/src/canvas/square_label_cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

/// WCAG 2.x relative luminance.
double _luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  // NFR-X5: text on a highlighted cell reaches WCAG AA (4.5:1).
  for (final (name, theme) in [
    ('graphite', ZodiannTheme.graphite),
    ('porcelain', ZodiannTheme.porcelain),
  ]) {
    final c = theme.extension<SquareColors>()!;
    for (final (pair, ink, fill) in [
      ('axis', c.axisInk, c.axisFill),
      ('diag', c.diagInk, c.diagFill),
      ('eighth', c.eighthInk, c.eighthFill),
      ('cell', c.cellInk, c.cellFill),
    ]) {
      test('$name: $pair-ink on $pair-fill is at least 4.5:1', () {
        expect(_contrast(ink, fill), greaterThanOrEqualTo(4.5));
      });
    }

    // The time line of a highlighted cell is highlighted-cell text too: the
    // ink at the time line's opacity over the fill.
    for (final (pair, ink, fill) in [
      ('axis', c.axisInk, c.axisFill),
      ('diag', c.diagInk, c.diagFill),
      ('eighth', c.eighthInk, c.eighthFill),
    ]) {
      test('$name: the $pair time line is at least 4.5:1', () {
        final shown = Color.alphaBlend(
          ink.withValues(alpha: ink.a * squareTimeLineOpacity),
          fill,
        );
        expect(_contrast(shown, fill), greaterThanOrEqualTo(4.5));
      });
    }

    // The + and × marks are indicators, not text: WCAG 1.4.11 asks 3:1.
    for (final (pair, ink, fill) in [
      ('axis', c.axisInk, c.axisFill),
      ('diag', c.diagInk, c.diagFill),
    ]) {
      test('$name: the $pair mark is at least 3:1', () {
        final shown = Color.alphaBlend(
          ink.withValues(alpha: ink.a * squareMarkOpacity),
          fill,
        );
        expect(_contrast(shown, fill), greaterThanOrEqualTo(3));
      });
    }
  }
}
