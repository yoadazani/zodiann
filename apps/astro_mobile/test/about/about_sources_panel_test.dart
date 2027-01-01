// ZOD-ABT-002: the Computation sources panel (about.html `.panel` with a
// `.tbl`: Source, Role, Accuracy; four rows; first column weight 500, the
// others text-2; wrapping, top-aligned cells with 10 block padding).
import 'package:astro_mobile/src/about/about_sources_panel.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/bundled_fonts.dart';
import '../support/page_harness.dart';

Future<void> _pump(
  WidgetTester tester,
  double width, {
  String lang = 'en',
  bool light = false,
  double textScale = 1,
}) => pumpAt(
  tester,
  const Padding(padding: EdgeInsets.all(16), child: AboutSourcesPanel()),
  width: width,
  height: 900,
  locale: Locale(lang),
  light: light,
  textScale: textScale,
);

TextStyle _style(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(find.text(text)).text.style!;

ZodiannSurfaces _surfaces(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(AboutSourcesPanel)))
        .extension<ZodiannSurfaces>()!;

const _names = [
  'Swiss Ephemeris, JPL data files',
  'Swiss Ephemeris, Moshier',
  'astronomy-engine',
  'JPL Horizons',
];

void main() {
  setUpAll(loadPlexFonts);

  testWidgets('shows the title, the three headers and the four rows in order', (
    tester,
  ) async {
    await _pump(tester, 1440);
    expect(find.text('Computation sources'), findsOneWidget);
    for (final h in ['Source', 'Role', 'Accuracy']) {
      expect(find.text(h), findsOneWidget, reason: h);
    }
    final ys = [for (final n in _names) tester.getTopLeft(find.text(n)).dy];
    expect([...ys]..sort(), ys, reason: 'rows run top to bottom');
    expect(find.byType(ZodiannTableRow), findsNWidgets(4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('first column is weight 500 in text, the others text-2', (
    tester,
  ) async {
    await _pump(tester, 1440);
    final s = _surfaces(tester);
    final name = _style(tester, 'Swiss Ephemeris, Moshier');
    expect(name.fontWeight, FontWeight.w500);
    expect(name.color, s.text);
    for (final t in ['Primary source', 'Sub-arcsecond']) {
      final style = _style(tester, t);
      expect(style.color, s.text2, reason: t);
      expect(style.fontWeight, isNot(FontWeight.w500), reason: t);
    }
  });

  testWidgets('desktop: the columns share the width 4 : 5 : 3 (the mockup)', (
    tester,
  ) async {
    await _pump(tester, 1440);
    final panel = tester.getRect(find.byType(AboutSourcesPanel));
    final x1 = tester.getTopLeft(find.text('Source')).dx;
    final x2 = tester.getTopLeft(find.text('Role')).dx;
    final x3 = tester.getTopLeft(find.text('Accuracy')).dx;
    final w = panel.width - 2; // the panel's 1 px border each side
    expect(x1 - (panel.left + 1), closeTo(16, 0.6), reason: 'inline 16');
    expect(x2 - x1, closeTo(w * 4 / 12, 1));
    expect(x3 - x2, closeTo(w * 5 / 12, 1));
  });

  testWidgets('each cell sits 10 below the row top; rows grow to fit', (
    tester,
  ) async {
    await _pump(tester, 1440);
    final row = tester.getRect(find.byType(ZodiannTableRow).at(1));
    final cell = tester.getTopLeft(find.text('Swiss Ephemeris, Moshier'));
    expect(cell.dy - row.top, closeTo(10, 0.5));
    // A one-line row keeps the shared 44 minimum (including its divider).
    final last = tester.getRect(find.byType(ZodiannTableRow).last);
    expect(last.height, greaterThanOrEqualTo(43));
  });

  testWidgets(
    'a phone uses the compact density, wraps, and does not overflow',
    (tester) async {
      await _pump(tester, 390);
      expect(tester.takeException(), isNull);
      final panel = tester.getRect(find.byType(AboutSourcesPanel));
      final x1 = tester.getTopLeft(find.text('Source')).dx;
      expect(x1 - (panel.left + 1), closeTo(10, 0.6), reason: 'compact inline');
      final role = tester.getSize(
        find.text('When the files are missing, with a message'),
      );
      expect(role.height, greaterThan(20), reason: 'wraps onto two lines');
      expect(panel.left, 16);
      expect(panel.right, 390 - 16);
    },
  );

  testWidgets('on a phone the Source names wrap to two lines, as the mockup', (
    tester,
  ) async {
    for (final c in [
      ('en', 'Swiss Ephemeris, JPL data files'),
      ('he', '\u2066Swiss Ephemeris\u2069, קובצי \u2066JPL\u2069'),
    ]) {
      await _pump(tester, 390, lang: c.$1);
      // A one-line cell of the same column and weight, for scale.
      final line = tester.getSize(find.textContaining('JPL Horizons')).height;
      final h = tester.getSize(find.text(c.$2)).height;
      expect(h, greaterThan(1.5 * line), reason: '${c.$1}: more than a line');
      expect(h, lessThan(2.5 * line), reason: '${c.$1}: not three lines');
    }
  });

  testWidgets('on a phone the columns share the width 4 : 4 : 3', (
    tester,
  ) async {
    await _pump(tester, 390);
    final panel = tester.getRect(find.byType(AboutSourcesPanel));
    final x1 = tester.getTopLeft(find.text('Source')).dx;
    final x2 = tester.getTopLeft(find.text('Role')).dx;
    final x3 = tester.getTopLeft(find.text('Accuracy')).dx;
    final w = panel.width - 2;
    expect(x2 - x1, closeTo(w * 4 / 11, 1));
    expect(x3 - x2, closeTo(w * 4 / 11, 1));
  });

  testWidgets(
    'text scale 2 at phone and desktop widths: no overflow, rows grow',
    (tester) async {
      for (final width in [390.0, 1440.0]) {
        await _pump(tester, width, textScale: 2);
        expect(tester.takeException(), isNull, reason: 'width $width');
        expect(find.text('JPL Horizons'), findsOneWidget);
        // Rows grow with the text: the last row's bottom stays inside the panel.
        final panel = tester.getRect(find.byType(AboutSourcesPanel));
        final last = tester.getRect(find.byType(ZodiannTableRow).last);
        expect(last.bottom, lessThanOrEqualTo(panel.bottom), reason: '$width');
      }
    },
  );

  testWidgets('Hebrew mirrors: Source at the right edge, kit text', (
    tester,
  ) async {
    await _pump(tester, 1440, lang: 'he');
    expect(tester.takeException(), isNull);
    expect(find.text('מקורות החישוב'), findsOneWidget);
    final panel = tester.getRect(find.byType(AboutSourcesPanel));
    final source = tester.getTopRight(find.text('מקור'));
    final role = tester.getTopRight(find.text('תפקיד'));
    expect(source.dx, closeTo(panel.right - 1 - 16, 0.6));
    expect(role.dx, lessThan(source.dx));
    expect(tester.getTopRight(find.text('דיוק')).dx, lessThan(role.dx));
  });

  testWidgets('light theme pumps with no overflow, in both languages', (
    tester,
  ) async {
    for (final lang in ['en', 'he']) {
      await _pump(tester, 1440, lang: lang, light: true);
      expect(tester.takeException(), isNull, reason: lang);
    }
  });

  testWidgets('the panel head is a semantics header', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, 1440);
    expect(
      tester.getSemantics(find.text('Computation sources')),
      matchesSemantics(label: 'Computation sources', isHeader: true),
    );
    handle.dispose();
  });
}
