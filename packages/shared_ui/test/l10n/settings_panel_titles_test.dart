// ZOD-SET-001: the five Settings panel titles are the design kit's, verbatim,
// in English and Hebrew (kit.js: langRegion, appearance, sqDefaults, data,
// wheelSettings).
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

/// kit.js key → the generated getter.
final _keys = <String, String Function(ZodiannLocalizations)>{
  'langRegion': (l) => l.settingsPanelLanguageRegion,
  'appearance': (l) => l.settingsPanelAppearance,
  'sqDefaults': (l) => l.settingsPanelSquareDefaults,
  'data': (l) => l.settingsPanelYourData,
  'wheelSettings': (l) => l.settingsPanelWheelComputation,
};

void main() {
  test('the titles are the kit.js strings in English and Hebrew', () {
    final kit = File('../../design-reference/zodiann/_source/kit.js')
        .readAsStringSync();
    // The `en` block comes first in kit.js, then the `he` block.
    final heStart = RegExp(
      r'^  he: \{',
      multiLine: true,
    ).firstMatch(kit)!.start;
    for (final entry in _keys.entries) {
      final pattern = RegExp("[ ,{]${entry.key}: '([^']*)'");
      final matches = pattern.allMatches(kit).toList();
      final en = matches.firstWhere((m) => m.start < heStart).group(1);
      final he = matches.firstWhere((m) => m.start > heStart).group(1);
      expect(
        entry.value(lookupZodiannLocalizations(const Locale('en'))),
        en,
        reason: '${entry.key} (en)',
      );
      expect(
        entry.value(lookupZodiannLocalizations(const Locale('he'))),
        he,
        reason: '${entry.key} (he)',
      );
    }
  });
}
