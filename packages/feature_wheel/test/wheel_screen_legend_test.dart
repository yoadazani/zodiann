// ZOD-WHL-025: the aspect legend on the assembled screen at the phone widths
// the design targets, with the real fonts. At 390 the panel's content is 324 px
// (390 less 32 of page gutters, 2 of borders and 32 of readout padding), not the
// width of a hand-picked box, so the legend is checked where it really sits.
//
// The English labels are the longer ones. At the design text size they need
// 326.6 px with the kit's spacing and 310.6 px with the spacing tightened to its
// floor (4 px between a swatch and its label, 4 px between columns). The panel
// is 324, 309 and 294 px at 390, 375 and 360: English fits one row at 390 by
// tightening the spacing, and still stacks at 375 (1.6 px short) and 360
// (16.6 px short), because the text is not reduced below the design size.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

import 'support/load_wheel_fonts.dart';
import 'support/screen_harness.dart';

const _ids = ['conj', 'soft', 'hard'];

Finder _row(String id) => find.byKey(ValueKey('aspect-legend-$id'));
Finder _swatch(String id) => find.byKey(ValueKey('aspect-legend-$id-swatch'));
Finder _label(String id) => find.byKey(ValueKey('aspect-legend-$id-text'));

bool _oneRow(WidgetTester tester) {
  final tops = [for (final id in _ids) tester.getRect(_row(id)).top];
  return tops[1] == tops[0] && tops[2] == tops[0];
}

void main() {
  setUpAll(() async {
    await loadWheelTextFonts();
    await loadWheelMediumFonts();
  });

  for (final (locale, width) in [
    ('en', 390.0),
    ('en', 393.0),
    ('en', 411.0),
    ('he', 360.0),
    ('he', 375.0),
    ('he', 390.0),
    ('he', 393.0),
    ('he', 411.0),
  ]) {
    testWidgets('$locale: one row at $width dp, design text size', (
      tester,
    ) async {
      await pumpWheelScreen(
        tester,
        size: Size(width, 900),
        locale: Locale(locale),
      );
      expect(_oneRow(tester), isTrue);
      for (final id in _ids) {
        expect(
          tester.getRect(_row(id)).right,
          lessThanOrEqualTo(width),
          reason: id,
        );
        expect(
          tester.widget<Text>(_label(id)).textScaler!.scale(12),
          greaterThanOrEqualTo(12),
          reason: '$id is not drawn below the design size',
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final width in [360.0, 375.0]) {
    testWidgets('en: still stacks at $width dp rather than shrink the text', (
      tester,
    ) async {
      await pumpWheelScreen(tester, size: Size(width, 900));
      expect(_oneRow(tester), isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('en at 390 tightens the spacing, not the text', (tester) async {
    await pumpWheelScreen(tester, size: const Size(390, 900));
    for (final id in _ids) {
      final gap =
          tester.getRect(_label(id)).left - tester.getRect(_swatch(id)).right;
      expect(gap, lessThan(ZodiannSpace.s2), reason: id);
      expect(gap, greaterThanOrEqualTo(4), reason: id);
      expect(tester.widget<Text>(_label(id)).textScaler!.scale(12), 12);
    }
  });

  testWidgets('en at 411 keeps the kit spacing', (tester) async {
    await pumpWheelScreen(tester, size: const Size(411, 900));
    for (final id in _ids) {
      final gap =
          tester.getRect(_label(id)).left - tester.getRect(_swatch(id)).right;
      expect(gap, ZodiannSpace.s2, reason: id);
    }
  });
}
