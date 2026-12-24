// ZOD-ABT-006: AboutNote, the kit's `.panel.note` (about.html lines 14-17): a
// panel holding the icon and a column of a bold title and a secondary text.
import 'package:astro_mobile/src/about/about_note.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/bundled_fonts.dart';
import '../support/page_harness.dart';

const _title = 'Privacy';
const _text =
    'No account, no network access, no analytics. Settings and saved squares '
    'stay on this device.';

Future<void> _pump(
  WidgetTester tester,
  double width, {
  String lang = 'en',
  bool light = false,
  double textScale = 1,
}) => pumpAt(
  tester,
  const AboutNote(icon: ZodiannIcons.shield, title: _title, text: _text),
  width: width,
  height: 900,
  locale: Locale(lang),
  light: light,
  textScale: textScale,
);

Finder get _icon => find.byType(ZodiannIcon);
Finder get _titleText => find.text(_title);
Finder get _bodyText => find.text(_text);

ZodiannSurfaces _surfaces(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(AboutNote)))
        .extension<ZodiannSurfaces>()!;

void main() {
  setUpAll(loadPlexFonts);

  testWidgets('wide: icon, then title above text, kit gaps and styles', (
    tester,
  ) async {
    await _pump(tester, 1440);
    final panel = tester.getRect(find.byType(ZodiannPanel));
    final icon = tester.getRect(_icon);
    final title = tester.getRect(_titleText);
    final body = tester.getRect(_bodyText);

    // The icon is the shield, in accent-strong.
    expect(tester.widget<ZodiannIcon>(_icon).icon, same(ZodiannIcons.shield));
    // Padding 20 inside the 1 px border: the icon starts 21 from the edge.
    expect(icon.left - panel.left, 21);
    // 12 between the icon and the text column.
    expect(title.left - icon.right, 12);
    // The title and the text share the column's start edge.
    expect(body.left, title.left);
    // The title is above the text, 4 apart (the row boxes touch otherwise).
    expect(body.top - title.bottom, 4);

    final surfaces = _surfaces(tester);
    final titleStyle = tester.widget<Text>(_titleText).style!;
    expect(titleStyle.fontSize, 14);
    expect(titleStyle.fontWeight, FontWeight.w600);
    final bodyStyle = tester.widget<Text>(_bodyText).style!;
    expect(bodyStyle.fontSize, 13);
    expect(bodyStyle.height, 1.55);
    expect(bodyStyle.color, surfaces.text2);
  });

  testWidgets('the icon is decorative and the texts are separate nodes', (
    tester,
  ) async {
    await _pump(tester, 1440);
    final handle = tester.ensureSemantics();
    expect(tester.widget<ZodiannIcon>(_icon).semanticLabel, isNull);
    // Nothing in the semantics tree announces the icon (its name is "shield").
    expect(
      find.bySemanticsLabel(RegExp('shield', caseSensitive: false)),
      findsNothing,
    );
    // The title and the text are read as the block's two lines.
    expect(find.bySemanticsLabel(_title), findsOneWidget);
    expect(find.bySemanticsLabel(_text), findsOneWidget);
    handle.dispose();
    expect(_titleText, findsOneWidget);
    expect(_bodyText, findsOneWidget);
  });

  testWidgets(
    'phone: no overflow, padding stays 20 (kit .note, no phone override)',
    (tester) async {
      await _pump(tester, 390);
      expect(tester.takeException(), isNull);
      final panel = tester.getRect(find.byType(ZodiannPanel));
      final icon = tester.getRect(_icon);
      // The kit has no phone override of `.note` padding: 20, not the layout 16.
      expect(icon.left - panel.left, 21);
      expect(panel.width, 390);
    },
  );

  testWidgets('hebrew: the icon is at the start (right) edge', (tester) async {
    await _pump(tester, 1440, lang: 'he');
    final icon = tester.getRect(_icon);
    final title = tester.getRect(_titleText);
    expect(icon.left, greaterThan(title.left));
    expect(tester.getRect(find.byType(ZodiannPanel)).right - icon.right, 21);
  });

  testWidgets('light theme: pumps cleanly, the icon uses the light accent', (
    tester,
  ) async {
    await _pump(tester, 1440, light: true);
    expect(tester.takeException(), isNull);
    final context = tester.element(_icon);
    final surfaces = _surfaces(tester);
    expect(Theme.of(context).brightness, Brightness.light);
    // The theme tokens themselves, not the widget's own read of them: the
    // light accent-strong, which differs from the dark one.
    final porcelain = ZodiannTheme.porcelain.extension<ZodiannSurfaces>()!;
    final graphite = ZodiannTheme.graphite.extension<ZodiannSurfaces>()!;
    expect(porcelain.accentStrong, isNot(graphite.accentStrong));
    expect(surfaces.accentStrong, porcelain.accentStrong);
    final icon = tester.widget<ZodiannIcon>(_icon);
    expect(icon.color, porcelain.accentStrong);
  });

  for (final width in [390.0, 1440.0]) {
    testWidgets('text scale 2.0 at ${width.toInt()}: wraps, no overflow', (
      tester,
    ) async {
      await _pump(tester, width, textScale: 2);
      expect(tester.takeException(), isNull);
      final panel = tester.getRect(find.byType(ZodiannPanel));
      expect(panel.contains(tester.getRect(_bodyText).bottomRight), isTrue);
    });
  }
}
