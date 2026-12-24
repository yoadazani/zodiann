// ZOD-ABT-005: the Not advice notice's copy is the kit's, exactly (kit.js
// `disclaimer` and `disclaimerText`, English and Hebrew; R-5).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

ZodiannLocalizations _l(String lang) =>
    lookupZodiannLocalizations(Locale(lang));

void main() {
  test('English copy is the kit text', () {
    final l = _l('en');
    expect(l.aboutNotAdviceTitle, 'Not advice');
    expect(
      l.aboutNotAdviceText,
      'Zodiann computes positions and geometry. It does not interpret them, '
      'and nothing in the app or its exports is a recommendation to buy or '
      'sell.',
    );
  });

  test('Hebrew copy is the kit text', () {
    final l = _l('he');
    expect(l.aboutNotAdviceTitle, 'לא ייעוץ');
    expect(
      l.aboutNotAdviceText,
      'Zodiann מחשבת מיקומים וגאומטריה. היא לא מפרשת אותם, ושום דבר '
      'באפליקציה או בקבצים המיוצאים אינו המלצה לקנות או למכור.',
    );
  });
}
