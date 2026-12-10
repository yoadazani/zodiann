import 'dart:ui' show Color;

import 'package:flutter/painting.dart' show FontWeight;
import 'package:gann_core/gann_core.dart' show HighlightCategory;
import 'package:shared_ui/shared_ui.dart' show SquareColors;

/// The weight of the text of a highlighted cell (MASTER §8; `kit.css`
/// `.cell.axis`).
const FontWeight squareHighlightWeight = FontWeight.w500;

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
