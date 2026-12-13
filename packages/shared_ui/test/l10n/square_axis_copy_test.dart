// ZOD-SQR-017: the square's four edge letters are the design kit's `axW`,
// `axN`, `axE` and `axS`, verbatim, in English and Hebrew.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// kit.js key → the generated getter.
final _keys = <String, String Function(ZodiannLocalizations)>{
  'axW': (l) => l.squareAxisWest,
  'axN': (l) => l.squareAxisNorth,
  'axE': (l) => l.squareAxisEast,
  'axS': (l) => l.squareAxisSouth,
};

void main() {
  test('kit.js agrees', () {
    final kit = File('../../design-reference/zodiann/_source/kit.js')
        .readAsStringSync();

    for (final (locale, index) in [
      (const Locale('en'), 0),
      (const Locale('he'), 1),
    ]) {
      final l = lookupZodiannLocalizations(locale);
      _keys.forEach((key, getter) {
        // Each key appears once per language, English first.
        final values = RegExp("(?<![A-Za-z])$key: '([^']*)'")
            .allMatches(kit)
            .map((m) => m.group(1)!)
            .toList();
        expect(values, hasLength(2), reason: key);
        expect(getter(l), values[index], reason: '$locale $key');
      });
    }
  });

  test('each Hebrew letter ends in a geresh, not an apostrophe', () {
    final l = lookupZodiannLocalizations(const Locale('he'));
    for (final MapEntry(:key, :value) in _keys.entries) {
      expect(value(l).runes.last, 0x05F3, reason: key);
    }
  });
}
