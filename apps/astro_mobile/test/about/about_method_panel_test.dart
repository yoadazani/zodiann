// ZOD-ABT-003: the Method settings panel (about.html `.panel` with a `.tbl`:
// Parameter, Value; seven rows; first column weight 500, the value column
// text-2; wrapping, top-aligned cells with 10 block padding).
import 'package:astro_mobile/src/about/about_method_panel.dart';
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
  const Padding(padding: EdgeInsets.all(16), child: AboutMethodPanel()),
  width: width,
  height: 1100,
  locale: Locale(lang),
  light: light,
  textScale: textScale,
);

TextStyle _style(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(find.text(text)).text.style!;

ZodiannSurfaces _surfaces(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(AboutMethodPanel)))
        .extension<ZodiannSurfaces>()!;

const _names = [
  'Viewpoint',
  'Position type',
  'Reference frame',
  'Lunar node',
  'Time',
  'Date range',
  'Retrograde',
];

void main() {
  setUpAll(loadPlexFonts);

  testWidgets('shows the title, the two headers and the seven rows in order', (
    tester,
  ) async {
    await _pump(tester, 1440);
    expect(find.text('Method settings'), findsOneWidget);
    for (final h in ['Parameter', 'Value']) {
      expect(find.text(h), findsOneWidget, reason: h);
    }
    final ys = [for (final n in _names) tester.getTopLeft(find.text(n)).dy];
    expect([...ys]..sort(), ys, reason: 'rows run top to bottom');
    expect(find.byType(ZodiannTableRow), findsNWidgets(7));
    expect(find.text('Mean'), findsOneWidget);
    expect(find.text('Geocentric'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('first column is weight 500 in text, the value column text-2', (
    tester,
  ) async {
    await _pump(tester, 1440);
    final s = _surfaces(tester);
    final name = _style(tester, 'Reference frame');
    expect(name.fontWeight, FontWeight.w500);
    expect(name.color, s.text);
    final value = _style(tester, 'Geocentric');
    expect(value.color, s.text2);
    expect(value.fontWeight, isNot(FontWeight.w500));
  });

  testWidgets('desktop: the columns share the width 1 : 3 (the mockup)', (
    tester,
  ) async {
    await _pump(tester, 1440);
    final panel = tester.getRect(find.byType(AboutMethodPanel));
    final x1 = tester.getTopLeft(find.text('Parameter')).dx;
    final x2 = tester.getTopLeft(find.text('Value')).dx;
    final w = panel.width - 2; // the panel's 1 px border each side
    expect(x1 - (panel.left + 1), closeTo(16, 0.6), reason: 'inline 16');
    expect(x2 - x1, closeTo(w / 4, 1));
  });

  testWidgets('each cell sits 10 below the row top', (tester) async {
    await _pump(tester, 1440);
    final row = tester.getRect(find.byType(ZodiannTableRow).at(2));
    final cell = tester.getTopLeft(find.text('Reference frame'));
    expect(cell.dy - row.top, closeTo(10, 0.5));
  });

  testWidgets(
    'a phone uses the compact density, wraps, and does not overflow',
    (tester) async {
      await _pump(tester, 390);
      expect(tester.takeException(), isNull);
      final panel = tester.getRect(find.byType(AboutMethodPanel));
      final x1 = tester.getTopLeft(find.text('Parameter')).dx;
      expect(x1 - (panel.left + 1), closeTo(10, 0.6), reason: 'compact inline');
      final value = tester.getSize(
        find.text(
          'Ecliptic and equinox of date (tropical), no extra precession correction',
        ),
      );
      expect(value.height, greaterThan(20), reason: 'wraps');
      expect(panel.left, 16);
      expect(panel.right, 390 - 16);
    },
  );

  testWidgets('phone: columns share 2 : 3 (provisional, D5)', (tester) async {
    await _pump(tester, 390);
    final panel = tester.getRect(find.byType(AboutMethodPanel));
    final x1 = tester.getTopLeft(find.text('Parameter')).dx;
    final x2 = tester.getTopLeft(find.text('Value')).dx;
    final w = panel.width - 2;
    expect(x2 - x1, closeTo(w * 2 / 5, 1));
  });

  testWidgets('text scale 2 at phone and desktop widths: no overflow', (
    tester,
  ) async {
    for (final width in [390.0, 1440.0]) {
      await _pump(tester, width, textScale: 2);
      expect(tester.takeException(), isNull, reason: 'width $width');
      final panel = tester.getRect(find.byType(AboutMethodPanel));
      final last = tester.getRect(find.byType(ZodiannTableRow).last);
      expect(last.bottom, lessThanOrEqualTo(panel.bottom), reason: '$width');
    }
  });

  testWidgets('Hebrew mirrors: Parameter at the right edge, kit text', (
    tester,
  ) async {
    await _pump(tester, 1440, lang: 'he');
    expect(tester.takeException(), isNull);
    expect(find.text('הגדרות השיטה'), findsOneWidget);
    final panel = tester.getRect(find.byType(AboutMethodPanel));
    final param = tester.getTopRight(find.text('פרמטר'));
    final value = tester.getTopRight(find.text('ערך'));
    expect(param.dx, closeTo(panel.right - 1 - 16, 0.6));
    expect(value.dx, lessThan(param.dx));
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
      tester.getSemantics(find.text('Method settings')),
      matchesSemantics(label: 'Method settings', isHeader: true),
    );
    handle.dispose();
  });
}
