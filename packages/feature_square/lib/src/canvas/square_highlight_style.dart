import 'dart:ui' show Color;

import 'package:flutter/painting.dart' show FontWeight;
import 'package:gann_core/gann_core.dart' show HighlightCategory;
import 'package:shared_ui/shared_ui.dart' show SquareColors, ZodiannGlyphs;

/// The weight of the text of a highlighted cell (MASTER §8; `kit.css`
/// `.cell.axis`).
const FontWeight squareHighlightWeight = FontWeight.w500;

/// The centre cell's text weight (`kit.css` `.cell.center`).
const FontWeight squareCenterWeight = FontWeight.w600;

/// The non-colour mark's size, weight and opacity (`kit.css` `.cell .mk`).
const double squareMarkFontSize = 9;

/// The weight of the mark.
const FontWeight squareMarkWeight = FontWeight.w500;

/// The opacity of the mark, over its cell's ink.
const double squareMarkOpacity = 0.7;

/// The gap between the cell's top edge and the mark.
const double squareMarkTop = 1;

/// The gap between the mark and the cell's right edge. The square is always
/// left to right (SQ-21), so the kit's "end" is the right in both languages.
const double squareMarkRight = 3;

/// The fill of a cell of [category]: `axis-fill`, `diag-fill` or
/// `eighth-fill` (SQ-12 to SQ-14). The switch is exhaustive, so a new
/// category does not compile until it has colours.
Color squareHighlightFill(HighlightCategory category, SquareColors colors) =>
    switch (category) {
      HighlightCategory.axis => colors.axisFill,
      HighlightCategory.diagonal => colors.diagFill,
      HighlightCategory.eighth => colors.eighthFill,
    };

/// The text colour on a cell of [category]: the fill's matching `-ink` token.
Color squareHighlightInk(HighlightCategory category, SquareColors colors) =>
    switch (category) {
      HighlightCategory.axis => colors.axisInk,
      HighlightCategory.diagonal => colors.diagInk,
      HighlightCategory.eighth => colors.eighthInk,
    };

/// The mark that tells a category apart without colour (NFR-X4): `+` for an
/// axis cell, `×` for a diagonal, and nothing for an eighth, which its
/// lighter neutral fill sets apart.
String? squareHighlightMark(HighlightCategory category) => switch (category) {
  HighlightCategory.axis => ZodiannGlyphs.markAxis,
  HighlightCategory.diagonal => ZodiannGlyphs.markDiagonal,
  HighlightCategory.eighth => null,
};
