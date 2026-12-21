// ZOD-SET-004: the Square defaults panel's strings. The labels and the 4 hours
// value are the design kit's, verbatim; the singular, the Hebrew dual and the
// two stepper-button labels are not in the kit and are pinned to the text the
// product owner approved (2026-12-21).
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

final _en = lookupZodiannLocalizations(const Locale('en'));
final _he = lookupZodiannLocalizations(const Locale('he'));

/// kit.js key -> the generated getter.
final _keys = <String, String Function(ZodiannLocalizations)>{
  'defMode': (l) => l.settingsSquareModeLabel,
  'numbers': (l) => l.settingsSquareModeNumbers,
  'dates': (l) => l.settingsSquareModeDates,
  'datetime': (l) => l.settingsSquareModeDateTime,
  'defSize': (l) => l.settingsSquareSizeLabel,
  'stepHours': (l) => l.settingsSquareStepLabel,
  'stepHoursV': (l) => l.settingsSquareStepValue(4),
};

void main() {
  test('the labels and the 4 hours value are the kit.js strings', () {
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

  test('the step value: kit text for 4, approved text for 1 and 2', () {
    expect(_en.settingsSquareStepValue(1), '1 hour');
    expect(_en.settingsSquareStepValue(2), '2 hours');
    expect(_en.settingsSquareStepValue(4), '4 hours');
    expect(_en.settingsSquareStepValue(24), '24 hours');
    expect(_he.settingsSquareStepValue(1), 'שעה אחת');
    expect(_he.settingsSquareStepValue(2), 'שעתיים');
    expect(_he.settingsSquareStepValue(4), '4 שעות');
    expect(_he.settingsSquareStepValue(24), '24 שעות');
  });

  test('the stepper button labels are the approved text', () {
    expect(_en.settingsSquareStepDecrease, 'Decrease step by one hour');
    expect(_en.settingsSquareStepIncrease, 'Increase step by one hour');
    expect(_he.settingsSquareStepDecrease, 'הקטנת הצעד בשעה אחת');
    expect(_he.settingsSquareStepIncrease, 'הגדלת הצעד בשעה אחת');
  });
}
