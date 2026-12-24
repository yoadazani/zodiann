// ZOD-ABT-003: the Method settings copy is the kit's, exactly (about.html
// `meth` rows, kit.js `method`, `param`, `value`, English and Hebrew; the
// specification's "Computation settings that must be fixed and documented").
// Criterion 1 is read as "the spec's seven rows and meaning, wording per the
// mockup and the task file" (plan D2). Criterion 2 (D22): no specific value
// where the specification leaves one open, so no digit appears in any value.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

ZodiannLocalizations _l(String lang) =>
    lookupZodiannLocalizations(Locale(lang));

List<String> _cells(ZodiannLocalizations l) => [
  l.aboutMethodViewpointName,
  l.aboutMethodViewpointValue,
  l.aboutMethodPositionTypeName,
  l.aboutMethodPositionTypeValue,
  l.aboutMethodReferenceFrameName,
  l.aboutMethodReferenceFrameValue,
  l.aboutMethodLunarNodeName,
  l.aboutMethodLunarNodeValue,
  l.aboutMethodTimeName,
  l.aboutMethodTimeValue,
  l.aboutMethodDateRangeName,
  l.aboutMethodDateRangeValue,
  l.aboutMethodRetrogradeName,
  l.aboutMethodRetrogradeValue,
];

void main() {
  test('English copy is the kit text', () {
    final l = _l('en');
    expect(l.aboutMethodTitle, 'Method settings');
    expect(l.aboutMethodColParameter, 'Parameter');
    expect(l.aboutMethodColValue, 'Value');
    expect(_cells(l), [
      'Viewpoint',
      'Geocentric',
      'Position type',
      'Apparent: light time, aberration, light deflection and nutation',
      'Reference frame',
      'Ecliptic and equinox of date (tropical), no extra precession correction',
      'Lunar node',
      'Mean',
      'Time',
      'Local time converted to UTC, then to terrestrial time (ΔT)',
      'Date range',
      'The coverage of the packaged data files. Outside it, a message replaces the result',
      'Retrograde',
      'By the sign of the speed from the ephemeris',
    ]);
  });

  test('Hebrew copy is the kit text', () {
    final l = _l('he');
    expect(l.aboutMethodTitle, 'הגדרות השיטה');
    expect(l.aboutMethodColParameter, 'פרמטר');
    expect(l.aboutMethodColValue, 'ערך');
    expect(_cells(l), [
      'נקודת מבט',
      'גאוצנטרית',
      'סוג מיקום',
      'מיקום נראה: זמן אור, אברציה, הסטת אור ונוטציה',
      'מערכת ייחוס',
      'אקליפטיקה ושוויון של התאריך (טרופי), ללא תיקון פרצסיה נוסף',
      'ראש הדרקון',
      'ממוצע',
      'זמן',
      'זמן מקומי מומר ל-UTC ומשם לזמן ארצי (ΔT)',
      'טווח תאריכים',
      'לפי כיסוי קובצי הנתונים הארוזים. מחוץ לטווח מוצגת הודעה במקום תוצאה',
      'נסיגה',
      'לפי סימן המהירות מהאפמריס',
    ]);
  });

  test('no Method value carries a digit (D22: no invented specific)', () {
    for (final lang in ['en', 'he']) {
      final c = _cells(_l(lang));
      for (var i = 1; i < c.length; i += 2) {
        expect(
          c[i],
          isNot(contains(RegExp(r'[0-9]'))),
          reason: '$lang: ${c[i]}',
        );
      }
    }
  });
}
