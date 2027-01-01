/// The cell details in words, tags and colours (ZOD-SQR-012, SQ-17; kit.js
/// `cellDetails`).
library;

import 'dart:ui' show Color;

import 'package:gann_core/gann_core.dart'
    show
        HighlightCategory,
        LocalTimeZone,
        OffsetDateTime,
        SquareMode,
        cellDate,
        cellMoment,
        cellsInRing,
        daysAfterAnchor,
        formatCellTime,
        hoursAfterAnchor,
        localWallClock;
import 'package:shared_ui/shared_ui.dart'
    show
        SquareColors,
        ZodiannEntityNames,
        DateFormatRule,
        ZodiannGlyphs,
        ZodiannLocalizations,
        ZodiannSurfaces,
        ZodiannTagVariant;

import 'square_cell_facts.dart';

/// The head's highlight tag. The switch is exhaustive, so a new category does
/// not compile until it has a tag.
ZodiannTagVariant squareCellTagVariant(SquareCellFacts f) =>
    switch ((f.isCenter, f.category)) {
      (true, _) => ZodiannTagVariant.center,
      (false, HighlightCategory.axis) => ZodiannTagVariant.axis,
      (false, HighlightCategory.diagonal) => ZodiannTagVariant.diagonal,
      (false, HighlightCategory.eighth) => ZodiannTagVariant.eighth,
      (false, null) => ZodiannTagVariant.noHighlight,
    };

/// The text of that tag.
String squareCellTagLabel(ZodiannLocalizations l, SquareCellFacts f) =>
    switch ((f.isCenter, f.category)) {
      (true, _) => l.tagCenter,
      (false, HighlightCategory.axis) => l.tagAxis,
      (false, HighlightCategory.diagonal) => l.tagDiag,
      (false, HighlightCategory.eighth) => l.tagEighth,
      (false, null) => l.tagNone,
    };

/// The ring and its cell count, `6 (48 cells)`.
String squareCellRingText(ZodiannLocalizations l, SquareCellFacts f) {
  if (f.isCenter) return ZodiannGlyphs.noValue;
  final ring = f.spiral.ring;
  return l.squareDetailsRingCells(ring, cellsInRing(ring));
}

/// The ring angle, `90°`.
String squareCellAngleText(SquareCellFacts f) => f.isCenter
    ? ZodiannGlyphs.noValue
    : '${squareAngleNumber(f.spiral.angle!)}°';

/// "Axis, north", "Diagonal, south-west", or between the two.
String squareCellDirectionText(ZodiannLocalizations l, SquareCellFacts f) {
  if (f.isCenter) return ZodiannGlyphs.noValue;
  return switch (f.category) {
    HighlightCategory.axis => l.squareDirectionAxis(
      l.directionName(f.direction!),
    ),
    HighlightCategory.diagonal => l.squareDirectionDiagonal(
      l.directionName(f.direction!),
    ),
    HighlightCategory.eighth || null => l.squareDirectionBetween,
  };
}

/// The steps from the centre, sideways first: `3 left, 2 up`.
String squareCellOffsetText(ZodiannLocalizations l, SquareCellFacts f) {
  final x = f.spiral.x;
  final y = f.spiral.y;
  final horizontal = x == 0
      ? null
      : x < 0
      ? l.squareOffsetLeft(-x)
      : l.squareOffsetRight(x);
  // y grows downward, as on screen.
  final vertical = y == 0
      ? null
      : y < 0
      ? l.squareOffsetUp(-y)
      : l.squareOffsetDown(y);
  if (horizontal != null && vertical != null) {
    return l.squareOffsetBoth(horizontal, vertical);
  }
  return horizontal ?? vertical ?? l.squareOffsetAtCenter;
}

/// Yes, No, or the dash when the question does not apply.
String squareCellYesNo(ZodiannLocalizations l, bool? value) => switch (value) {
  true => l.squareDetailsYes,
  false => l.squareDetailsNo,
  null => ZodiannGlyphs.noValue,
};

/// The highlight in a sentence, "Blue: on the 90° axis, north of the center".
String squareCellHighlightLine(ZodiannLocalizations l, SquareCellFacts f) {
  if (f.isCenter) return l.squareLineCenter;
  final angle = squareAngleNumber(f.spiral.angle!);
  return switch (f.category) {
    HighlightCategory.axis => l.squareLineAxis(
      angle,
      l.squareCompassTowards(f.direction!.name),
    ),
    HighlightCategory.diagonal => l.squareLineDiagonal(
      angle,
      l.squareCompassTowards(f.direction!.name),
    ),
    HighlightCategory.eighth => l.squareLineEighth(angle),
    null => l.squareLineNone(angle),
  };
}

/// The colour of the bar beside that sentence. An eighth has no accent token,
/// so it takes the gray of its ink.
Color squareCellAccent(
  SquareCellFacts f,
  SquareColors square,
  ZodiannSurfaces surfaces,
) => switch (f.category) {
  HighlightCategory.axis => square.axis,
  HighlightCategory.diagonal => square.diag,
  HighlightCategory.eighth => square.eighthInk,
  null => surfaces.line,
};

/// The date block's two lines, the full date and the distance from the anchor,
/// or null in numbers mode, which has neither (SQ-18).
///
/// Dates mode shows the cell's calendar date; date-and-time mode shows the
/// cell's moment on [zone]'s wall clock, as the cell labels do.
({String date, String distance})? squareCellDateLines(
  ZodiannLocalizations l, {
  required SquareMode mode,
  required OffsetDateTime anchor,
  required int n,
  required int stepHours,
  required LocalTimeZone zone,
  required DateFormatRule rule,
}) {
  switch (mode) {
    case SquareMode.numbers:
      return null;
    case SquareMode.dates:
      return (
        date: rule.longDate(l, cellDate(anchor, n)),
        distance: l.squareDaysAfter(daysAfterAnchor(n)),
      );
    case SquareMode.datetime:
      final wall = localWallClock(
        cellMoment(anchor, n, stepHours: stepHours),
        zone,
      );
      return (
        date: l.squareDetailsDateTime(
          rule.longDate(l, wall),
          rule.shown(formatCellTime(wall)),
        ),
        distance: l.squareHoursAfter(hoursAfterAnchor(n, stepHours: stepHours)),
      );
  }
}
