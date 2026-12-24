// ZOD-ABT-007: the Open-source licenses panel's translated copy: the kit's
// title (kit.js `licenses`, English and Hebrew) and the Swiss Ephemeris
// attribution sentence (plan D3, with the repository location as plain text).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

ZodiannLocalizations _l(String lang) =>
    lookupZodiannLocalizations(Locale(lang));

void main() {
  test('English copy', () {
    final l = _l('en');
    expect(l.aboutLicensesTitle, 'Open-source licenses');
    expect(
      l.aboutLicensesSwissNote,
      'Swiss Ephemeris is used under the GNU Affero General Public License. '
      'The source of each build is published at github.com/yoadazani/zodiann, '
      "under that build's release tag.",
    );
  });

  test('Hebrew copy', () {
    final l = _l('he');
    expect(l.aboutLicensesTitle, 'רישיונות קוד פתוח');
    expect(
      l.aboutLicensesSwissNote,
      // The three Latin runs are isolated (U+2066 ... U+2069) so the sentence
      // reads in order in a right-to-left paragraph.
      '\u2066Swiss Ephemeris\u2069 בשימוש לפי הרישיון '
      '\u2066GNU Affero General Public License\u2069. '
      'קוד המקור של כל גרסה מתפרסם בכתובת '
      '\u2066github.com/yoadazani/zodiann\u2069, '
      'תחת תג השחרור של אותה גרסה.',
    );
  });

  test(
    'the Hebrew texts have Hebrew letters; Latin is only the named items',
    () {
      final l = _l('he');
      expect(RegExp('[\u0590-\u05FF]').hasMatch(l.aboutLicensesTitle), isTrue);
      expect(l.aboutLicensesTitle, isNot(contains(RegExp('[A-Za-z]'))));
      final latin = l.aboutLicensesSwissNote
          .replaceAll('Swiss Ephemeris', '')
          .replaceAll('GNU Affero General Public License', '')
          .replaceAll('github.com/yoadazani/zodiann', '');
      expect(latin, isNot(contains(RegExp('[A-Za-z]'))));
    },
  );

  test('the sentence names no AGPL version and does not promote', () {
    for (final lang in ['en', 'he']) {
      final s = _l(lang).aboutLicensesSwissNote;
      expect(s, isNot(contains(RegExp(r'version|v3|3\.0|גרסה 3'))));
      expect(s, isNot(contains('Astrodienst')));
    }
  });
}
