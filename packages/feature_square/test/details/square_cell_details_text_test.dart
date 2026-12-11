import 'dart:ui' show Locale;

import 'package:feature_square/feature_square.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

void main() {
  final en = lookupZodiannLocalizations(const Locale('en'));
  final he = lookupZodiannLocalizations(const Locale('he'));

  test('cell 139 in English', () {
    final f = SquareCellFacts.of(139);
    expect(squareCellTagLabel(en, f), 'Axis');
    expect(squareCellRingText(en, f), '6 (48 cells)');
    expect(squareCellAngleText(f), '90°');
    expect(squareCellDirectionText(en, f), 'Axis, north');
    expect(squareCellOffsetText(en, f), '6 up');
    expect(squareCellYesNo(en, f.isMultipleOf45), 'Yes');
    expect(
      squareCellHighlightLine(en, f),
      'Blue: on the 90° axis, north of the center',
    );
  });

  test('cell 49, the numbers reference', () {
    final f = SquareCellFacts.of(49);
    expect(squareCellTagLabel(en, f), 'Diagonal');
    expect(squareCellDirectionText(en, f), 'Diagonal, south-west');
    expect(squareCellOffsetText(en, f), '3 left, 3 down');
    expect(squareCellRingText(en, f), '3 (24 cells)');
    expect(
      squareCellHighlightLine(en, f),
      'Yellow: on the 315° diagonal, south-west of the center',
    );
  });

  test('cell 139 in Hebrew', () {
    final f = SquareCellFacts.of(139);
    expect(squareCellDirectionText(he, f), 'ציר, צפון');
    expect(squareCellOffsetText(he, f), '6 למעלה');
    expect(squareCellRingText(he, f), '6 (48 תאים)');
    expect(squareCellHighlightLine(he, f), 'כחול: על ציר 90°, צפונית למרכז');
  });

  test('a cell right of and above the centre', () {
    // Cell 5 is the north-east corner of ring 1.
    expect(squareCellOffsetText(en, SquareCellFacts.of(5)), '1 right, 1 up');
  });

  test('eighth, none, a long angle', () {
    final eighth = SquareCellFacts.of(10);
    expect(
      squareCellHighlightLine(en, eighth),
      'Gray: 337.5° is a multiple of 22.5°',
    );
    expect(
      squareCellDirectionText(en, eighth),
      'Between the axes and the diagonals',
    );
    expect(squareCellOffsetText(en, eighth), '2 left, 1 down');
    expect(squareCellYesNo(en, eighth.isMultipleOf45), 'No');
    final long = SquareCellFacts.of(177);
    expect(squareCellAngleText(long), '6.43°');
    expect(
      squareCellHighlightLine(en, long),
      'Not highlighted: 6.43° is not a multiple of 22.5°',
    );
    expect(squareCellTagLabel(en, long), 'No highlight');
  });

  test('the centre', () {
    final f = SquareCellFacts.of(1);
    expect(squareCellTagLabel(en, f), 'Center');
    for (final s in [
      squareCellRingText(en, f),
      squareCellAngleText(f),
      squareCellDirectionText(en, f),
      squareCellYesNo(en, f.isMultipleOf45),
    ]) {
      expect(s, ZodiannGlyphs.noValue);
    }
    expect(squareCellOffsetText(en, f), 'At the center');
    expect(squareCellHighlightLine(en, f), 'The center has no angle');
  });

  test('each kind of cell has its tag and accent', () {
    final theme = ZodiannTheme.graphite;
    final square = theme.extension<SquareColors>()!;
    final surfaces = theme.extension<ZodiannSurfaces>()!;
    final facts = [
      for (final n in [2, 3, 10, 26, 1]) SquareCellFacts.of(n),
    ];
    expect(facts.map(squareCellTagVariant), [
      ZodiannTagVariant.axis,
      ZodiannTagVariant.diagonal,
      ZodiannTagVariant.eighth,
      ZodiannTagVariant.noHighlight,
      ZodiannTagVariant.center,
    ]);
    expect(facts.map((f) => squareCellAccent(f, square, surfaces)), [
      square.axis,
      square.diag,
      square.eighthInk,
      surfaces.line,
      surfaces.line,
    ]);
  });
}
