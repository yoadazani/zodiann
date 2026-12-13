// ZOD-SQR-018: the square legend's copy is the design kit's `legend…` keys,
// verbatim, in English and Hebrew.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// kit.js key → the generated getter.
final _keys = <String, String Function(ZodiannLocalizations)>{
  'legendAxis': (l) => l.squareLegendAxis,
  'legendAxisV': (l) => l.squareLegendAxisAngles,
  'legendDiag': (l) => l.squareLegendDiagonal,
  'legendDiagV': (l) => l.squareLegendDiagonalAngles,
  'legendEighth': (l) => l.squareLegendEighth,
  'legendEighthV': (l) => l.squareLegendEighthAngles,
  'legendCenter': (l) => l.squareLegendCenter,
  'legendToday': (l) => l.squareLegendToday,
  'legendSel': (l) => l.squareLegendSelected,
  'legendHow': (l) => l.squareLegendAngleRule,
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
}
