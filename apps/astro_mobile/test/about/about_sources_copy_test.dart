// ZOD-ABT-002: the Computation sources copy is the kit's, exactly (about.html
// `src` rows, kit.js `sources`, `role`, `accuracy`, English and Hebrew;
// Appendix F). Criterion 1 is read as "the spec's four rows and meaning,
// wording per the mockup and the task file".
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

ZodiannLocalizations _l(String lang) =>
    lookupZodiannLocalizations(Locale(lang));

List<String> _cells(ZodiannLocalizations l) => [
  l.aboutSourceSwissName,
  l.aboutSourceSwissRole,
  l.aboutSourceSwissAccuracy,
  l.aboutSourceMoshierName,
  l.aboutSourceMoshierRole,
  l.aboutSourceMoshierAccuracy,
  l.aboutSourceEngineName,
  l.aboutSourceEngineRole,
  l.aboutSourceEngineAccuracy,
  l.aboutSourceHorizonsName,
  l.aboutSourceHorizonsRole,
  l.aboutSourceHorizonsAccuracy,
];

void main() {
  test('English copy is the kit text', () {
    final l = _l('en');
    expect(l.aboutSourcesTitle, 'Computation sources');
    expect(l.aboutSourcesColSource, 'Source');
    expect(l.aboutSourcesColRole, 'Role');
    expect(l.aboutSourcesColAccuracy, 'Accuracy');
    expect(_cells(l), [
      'Swiss Ephemeris, JPL data files',
      'Primary source',
      'Sub-arcsecond',
      'Swiss Ephemeris, Moshier',
      'When the files are missing, with a message',
      'Lower than the files',
      'astronomy-engine',
      'Backup and test comparison',
      'An arcminute or better',
      'JPL Horizons',
      'Reference data for tests only',
      'The reference',
    ]);
  });

  test('Hebrew copy is the kit text', () {
    final l = _l('he');
    expect(l.aboutSourcesTitle, 'מקורות החישוב');
    expect(l.aboutSourcesColSource, 'מקור');
    expect(l.aboutSourcesColRole, 'תפקיד');
    expect(l.aboutSourcesColAccuracy, 'דיוק');
    expect(_cells(l), [
      'Swiss Ephemeris, קובצי JPL',
      'מקור ראשי',
      'מתחת לשנייה קשת',
      'Swiss Ephemeris, Moshier',
      'כשהקבצים חסרים, עם הודעה',
      'נמוך יותר מהקבצים',
      'astronomy-engine',
      'גיבוי ובדיקות השוואה',
      'דקת קשת או טוב יותר',
      'JPL Horizons',
      'נתוני ייחוס לבדיקות בלבד',
      'מקור הייחוס',
    ]);
  });
}
