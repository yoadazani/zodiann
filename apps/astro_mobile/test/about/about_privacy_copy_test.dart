// ZOD-ABT-006: the Privacy block's copy is the kit's, exactly (kit.js `privacy`
// and `privacyText`, English and Hebrew; DATA-5 to DATA-8).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

ZodiannLocalizations _l(String lang) =>
    lookupZodiannLocalizations(Locale(lang));

void main() {
  test('English copy is the kit text', () {
    final l = _l('en');
    expect(l.aboutPrivacyTitle, 'Privacy');
    expect(
      l.aboutPrivacyText,
      'No account, no network access, no analytics. Settings and saved '
      'squares stay on this device.',
    );
  });

  test('Hebrew copy is the kit text', () {
    final l = _l('he');
    expect(l.aboutPrivacyTitle, 'פרטיות');
    expect(
      l.aboutPrivacyText,
      'בלי חשבון, בלי גישה לרשת ובלי אנליטיקה. ההגדרות והריבועים השמורים '
      'נשארים במכשיר.',
    );
  });
}
