// ZOD-SQR-003: the Square size selector's strings. Label wording is kit.js
// (`size`, `custom`, `cells`, `cellsLine`); the error text is not in the kit
// and was approved with the ZOD-SQR-003 plan.
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

void main() {
  final en = lookupZodiannLocalizations(const Locale('en'));
  final he = lookupZodiannLocalizations(const Locale('he'));

  test('English labels', () {
    expect(en.squareSizeLabel, 'Size');
    expect(en.squareSizeCustom, 'Custom');
    expect(en.squareCellsLabel, 'Cells');
  });

  test('Hebrew labels', () {
    expect(he.squareSizeLabel, 'גודל');
    expect(he.squareSizeCustom, 'מותאם');
    expect(he.squareCellsLabel, 'תאים');
  });

  test('the summary line groups the count', () {
    expect(en.squareCellsSummary(289, 17), '289 cells, 17 × 17');
    expect(en.squareCellsSummary(3721, 61), '3,721 cells, 61 × 61');
    expect(he.squareCellsSummary(289, 17), '289 תאים, 17 × 17');
    expect(he.squareCellsSummary(3721, 61), '3,721 תאים, 61 × 61');
  });

  test('the error names the range and the largest square', () {
    expect(
      en.squareCellsError(9, 3721, 61),
      'Enter a whole number of cells from 9 to 3,721 '
      '(the largest square is 61 × 61).',
    );
    expect(
      he.squareCellsError(9, 3721, 61),
      'הזינו מספר תאים שלם מ-9 עד 3,721 (הריבוע הגדול ביותר הוא 61 × 61).',
    );
  });
}
