// ZOD-SET-002: the Language and region panel's strings. The labels and values
// are the design kit's, verbatim; the two hints are in the mock only and, in
// Hebrew, the text the product owner approved (2026-12-30), as is the Hebrew
// of the zone value when the device gives no name.
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

final _en = lookupZodiannLocalizations(const Locale('en'));
final _he = lookupZodiannLocalizations(const Locale('he'));

/// kit.js key -> the generated getter.
final _keys = <String, String Function(ZodiannLocalizations)>{
  'language': (l) => l.settingsLanguageLabel,
  'system': (l) => l.settingsLanguageSystem,
  'dateOrder': (l) => l.settingsDateOrderLabel,
  'dmy': (l) => l.settingsDateOrderDmy,
  'mdy': (l) => l.settingsDateOrderMdy,
  'timeFormat': (l) => l.settingsTimeFormatLabel,
  'h24': (l) => l.settingsTimeFormatValue,
  'timeZone': (l) => l.settingsTimeZoneLabel,
  'deviceTz': (l) => l.settingsTimeZoneValue('Asia/Jerusalem', 'UTC+2'),
};

void main() {
  test('the labels and values are the kit.js strings', () {
    final kit = File('../../design-reference/zodiann/_source/kit.js')
        .readAsStringSync();
    final heStart = RegExp(
      r'^  he: \{',
      multiLine: true,
    ).firstMatch(kit)!.start;
    for (final entry in _keys.entries) {
      final matches = RegExp("[ ,{]${entry.key}: '([^']*)'")
          .allMatches(kit)
          .toList();
      final en = matches.firstWhere((m) => m.start < heStart).group(1);
      final he = matches.firstWhere((m) => m.start > heStart).group(1);
      expect(entry.value(_en), en, reason: '${entry.key} (en)');
      expect(entry.value(_he), he, reason: '${entry.key} (he)');
    }
  });

  test('the language names are the same in both languages', () {
    for (final l in [_en, _he]) {
      expect(l.settingsLanguageHebrew, 'עברית');
      expect(l.settingsLanguageEnglish, 'English');
    }
  });

  test('the hints are the mock English and the approved Hebrew', () {
    expect(_en.settingsDateOrderHint, 'Hebrew always uses day.month.year');
    expect(
      _he.settingsDateOrderHint,
      'בעברית, סדר התאריך הוא תמיד יום.חודש.שנה',
    );
    expect(
      _en.settingsTimeZoneHint,
      '4-hour steps are measured in absolute time',
    );
    expect(_he.settingsTimeZoneHint, 'מרווחים של 4 שעות מחושבים לפי זמן מוחלט');
  });

  test('the zone value without a name carries only the offset', () {
    expect(_en.settingsTimeZoneValueNoName('UTC+3'), 'Device (UTC+3)');
    expect(_he.settingsTimeZoneValueNoName('UTC+3'), 'המכשיר (UTC+3)');
  });
}
