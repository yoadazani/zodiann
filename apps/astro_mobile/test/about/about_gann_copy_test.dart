// ZOD-ABT-004: the Gann method panel's translated copy is the kit's, exactly
// (about.html: the `gannMethod` title and the prose paragraph, English and
// Hebrew). The formula block is mathematics, not copy (plan D2).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

ZodiannLocalizations _l(String lang) =>
    lookupZodiannLocalizations(Locale(lang));

void main() {
  test('English copy is the kit text', () {
    final l = _l('en');
    expect(l.aboutGannTitle, 'Gann method');
    expect(
      l.aboutGannText,
      '1 sits in the center, 2 to its left, and the spiral continues '
      'clockwise. The angle is measured from the axis of cell 2.',
    );
  });

  test('Hebrew copy is the kit text', () {
    final l = _l('he');
    expect(l.aboutGannTitle, 'שיטת גאן');
    expect(
      l.aboutGannText,
      '1 במרכז, 2 משמאלו, והספירלה ממשיכה עם כיוון השעון. '
      'הזווית נמדדת מהציר של תא 2.',
    );
  });

  test('the Hebrew text has Hebrew letters and no Latin word', () {
    final l = _l('he');
    for (final s in [l.aboutGannTitle, l.aboutGannText]) {
      expect(RegExp('[\u0590-\u05FF]').hasMatch(s), isTrue, reason: s);
      expect(RegExp('[A-Za-z]').hasMatch(s), isFalse, reason: s);
    }
  });
}
