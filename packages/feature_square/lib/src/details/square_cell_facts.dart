/// What the cell details say about a cell, before any language (ZOD-SQR-012,
/// SQ-17). Pure: it reads no provider and no theme.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:gann_core/gann_core.dart'
    show
        CompassDirection,
        HighlightCategory,
        SpiralCell,
        classifyHighlight,
        formatCellNumber,
        spiralCell;

/// The facts of one cell, by its spiral position, as the canvas classifies it.
@immutable
final class SquareCellFacts {
  const SquareCellFacts._(this.spiral, this.category);

  /// The facts of cell [n]. Throws [ArgumentError] below 1.
  factory SquareCellFacts.of(int n) {
    final spiral = spiralCell(n);
    return SquareCellFacts._(spiral, classifyHighlight(spiral));
  }

  /// The cell's ring, angle and offset from the centre.
  final SpiralCell spiral;

  /// The highlight category; null for a cell with none and for the centre.
  final HighlightCategory? category;

  /// The cell number.
  int get n => spiral.n;

  /// Whether this is the centre cell, which has no ring angle.
  bool get isCenter => spiral.isCenter;

  bool get _onAxisOrDiagonal =>
      category == HighlightCategory.axis ||
      category == HighlightCategory.diagonal;

  /// The compass direction of a cell on an axis or a diagonal, else null.
  CompassDirection? get direction =>
      _onAxisOrDiagonal ? CompassDirection.atAngle(spiral.angle!) : null;

  /// Whether the angle is a multiple of 45°; null for the centre.
  bool? get isMultipleOf45 => isCenter ? null : _onAxisOrDiagonal;

  /// Whether the angle is a multiple of 22.5°; null for the centre.
  bool? get isMultipleOf22Half => isCenter ? null : category != null;

  @override
  bool operator ==(Object other) => other is SquareCellFacts && other.n == n;

  @override
  int get hashCode => n.hashCode;
}

/// The number squared, for example `139² = 19,321`.
String squareSquaredText(int n) =>
    '${formatCellNumber(n)}² = ${formatCellNumber(n * n)}';

/// The square root to four decimals, for example `√139 = 11.7898`.
String squareRootText(int n) =>
    '√${formatCellNumber(n)} = ${math.sqrt(n).toStringAsFixed(4)}';

final RegExp _trailingZeros = RegExp(r'\.?0+$');

/// An angle without its degree sign, with at most two decimals and no
/// trailing zeros: `90`, `337.5`, `6.43` (kit.js `fmtAngle`).
String squareAngleNumber(double degrees) =>
    degrees.toStringAsFixed(2).replaceFirst(_trailingZeros, '');
