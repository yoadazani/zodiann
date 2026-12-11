// ZOD-SQR-012: the Square cell details' strings. All wording is kit.js
// (`cell` … `lineCenter`, `tagAxis` … `tagCenter`, and `HE_ADJ`).
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

void main() {
  final en = lookupZodiannLocalizations(const Locale('en'));
  final he = lookupZodiannLocalizations(const Locale('he'));

  test('tags', () {
    expect(
      [en.tagAxis, en.tagDiag, en.tagEighth, en.tagNone, en.tagCenter],
      ['Axis', 'Diagonal', 'Eighth', 'No highlight', 'Center'],
    );
    expect(
      [he.tagAxis, he.tagDiag, he.tagEighth, he.tagNone, he.tagCenter],
      ['ציר', 'אלכסון', 'שמינית', 'ללא הדגשה', 'מרכז'],
    );
  });

  List<String> labels(ZodiannLocalizations l) => [
    l.squareDetailsCell,
    l.squareDetailsSquared,
    l.squareDetailsRoot,
    l.squareDetailsRing,
    l.squareDetailsAngle,
    l.squareDetailsDirection,
    l.squareDetailsOffset,
    l.squareDetailsMultiple45,
    l.squareDetailsMultiple22Half,
    l.squareDetailsYes,
    l.squareDetailsNo,
  ];

  test('labels', () {
    expect(labels(en), [
      'Cell',
      'Squared',
      'Square root',
      'Ring',
      'Angle',
      'Direction',
      'Offset from center',
      'Multiple of 45°',
      'Multiple of 22.5°',
      'Yes',
      'No',
    ]);
    expect(labels(he), [
      'תא',
      'בריבוע',
      'שורש ריבועי',
      'טבעת',
      'זווית',
      'כיוון',
      'היסט מהמרכז',
      'כפולה של 45°',
      'כפולה של 22.5°',
      'כן',
      'לא',
    ]);
  });

  test('ring, direction and offset', () {
    expect(en.squareDetailsRingCells(6, 48), '6 (48 cells)');
    expect(he.squareDetailsRingCells(6, 48), '6 (48 תאים)');
    expect(en.squareDirectionAxis('north'), 'Axis, north');
    expect(he.squareDirectionAxis('צפון'), 'ציר, צפון');
    expect(en.squareDirectionDiagonal('south-west'), 'Diagonal, south-west');
    expect(he.squareDirectionDiagonal('דרום-מערב'), 'אלכסון, דרום-מערב');
    expect(en.squareDirectionBetween, 'Between the axes and the diagonals');
    expect(he.squareDirectionBetween, 'בין הצירים לאלכסונים');
    expect(
      [
        en.squareOffsetLeft(3),
        en.squareOffsetRight(3),
        en.squareOffsetUp(2),
        en.squareOffsetDown(2),
        en.squareOffsetAtCenter,
      ],
      ['3 left', '3 right', '2 up', '2 down', 'At the center'],
    );
    expect(
      [
        he.squareOffsetLeft(3),
        he.squareOffsetRight(3),
        he.squareOffsetUp(2),
        he.squareOffsetDown(2),
        he.squareOffsetAtCenter,
      ],
      ['3 שמאלה', '3 ימינה', '2 למעלה', '2 למטה', 'במרכז'],
    );
    expect(en.squareOffsetBoth('3 left', '2 up'), '3 left, 2 up');
    expect(he.squareOffsetBoth('3 שמאלה', '2 למעלה'), '3 שמאלה, 2 למעלה');
  });

  test('the compass form inside the sentence', () {
    const keys = [
      'west',
      'northWest',
      'north',
      'northEast',
      'east',
      'southEast',
      'south',
      'southWest',
    ];
    expect(keys.map(en.squareCompassTowards), [
      'west',
      'north-west',
      'north',
      'north-east',
      'east',
      'south-east',
      'south',
      'south-west',
    ]);
    expect(keys.map(he.squareCompassTowards), [
      'מערבית',
      'צפון-מערבית',
      'צפונית',
      'צפון-מזרחית',
      'מזרחית',
      'דרום-מזרחית',
      'דרומית',
      'דרום-מערבית',
    ]);
  });

  test('the highlight sentences', () {
    expect(
      en.squareLineAxis('90', 'north'),
      'Blue: on the 90° axis, north of the center',
    );
    expect(he.squareLineAxis('90', 'צפונית'), 'כחול: על ציר 90°, צפונית למרכז');
    expect(
      en.squareLineDiagonal('315', 'south-west'),
      'Yellow: on the 315° diagonal, south-west of the center',
    );
    expect(
      he.squareLineDiagonal('315', 'דרום-מערבית'),
      'צהוב: על אלכסון 315°, דרום-מערבית למרכז',
    );
    expect(en.squareLineEighth('337.5'), 'Gray: 337.5° is a multiple of 22.5°');
    expect(he.squareLineEighth('337.5'), 'אפור: 337.5° היא כפולה של 22.5°');
    expect(
      en.squareLineNone('330'),
      'Not highlighted: 330° is not a multiple of 22.5°',
    );
    expect(he.squareLineNone('330'), 'לא מודגש: 330° אינה כפולה של 22.5°');
    expect(en.squareLineCenter, 'The center has no angle');
    expect(he.squareLineCenter, 'למרכז אין זווית');
  });
}
