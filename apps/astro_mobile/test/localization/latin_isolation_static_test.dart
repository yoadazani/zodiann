// ZOD-L10-006 (L-7): the static Hebrew sentences draw each Latin run as one
// left-to-right unit, at render time; English is drawn as written.
import 'package:astro_mobile/src/about/about_screen.dart';
import 'package:astro_mobile/src/app_version.dart';
import 'package:astro_mobile/src/settings/settings_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/bundled_fonts.dart';
import '../support/page_harness.dart';

const _lri = '\u2066';
const _pdi = '\u2069';

String _i(String s) => '$_lri$s$_pdi';

/// Every drawn paragraph's text, the way the probe reads it.
List<String> _drawn(WidgetTester tester) {
  final out = <String>[];
  void walk(RenderObject o) {
    if (o is RenderParagraph) {
      out.add(o.text.toPlainText(includeSemanticsLabels: false));
    }
    o.visitChildren(walk);
  }

  walk(tester.binding.renderViews.first);
  return out;
}

Future<void> _pump(WidgetTester tester, Widget screen, String locale) async {
  await pumpAt(
    tester,
    screen,
    width: 1440,
    height: 2400,
    locale: Locale(locale),
    scroll: false,
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadPlexFonts);

  testWidgets('Hebrew About: the source names, the Time row, the version and '
      'the not-advice note', (tester) async {
    await _pump(tester, const AboutScreen(), 'he');
    final drawn = _drawn(tester);
    expect(drawn, contains('${_i('Swiss Ephemeris')}, קובצי ${_i('JPL')}'));
    expect(drawn, contains('${_i('Swiss Ephemeris')}, ${_i('Moshier')}'));
    for (final name in ['astronomy-engine', 'JPL Horizons']) {
      expect(drawn, contains(_i(name)), reason: name);
    }
    expect(
      drawn,
      contains('זמן מקומי מומר ל-${_i('UTC')} ומשם לזמן ארצי (${_i('ΔT')})'),
    );
    expect(drawn, contains('גרסה ${_i(appVersion)}'));
    expect(
      drawn.where((t) => t.startsWith('${_i('Zodiann')} מחשבת')),
      hasLength(1),
    );
  });

  testWidgets('English About is drawn as written', (tester) async {
    await _pump(tester, const AboutScreen(), 'en');
    final drawn = _drawn(tester);
    expect(drawn.join(), isNot(contains(_lri)));
    expect(drawn, contains('Version $appVersion'));
  });

  testWidgets('Hebrew Settings: the data-export hint', (tester) async {
    await _pump(tester, const SettingsScreen(), 'he');
    expect(
      _drawn(tester),
      contains('קובץ ${_i('JSON')} אחד עם ההגדרות והריבועים השמורים'),
    );
  });
}
