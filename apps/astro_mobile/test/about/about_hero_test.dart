// ZOD-ABT-001: the About hero (MASTER §9, `screens/05-*`, kit `.hero`): the logo
// at 132, the "Zodiann" wordmark (56/300, phone 40), the version line (version,
// then the build date), and the one-sentence purpose. Reference values come
// from kit.css / about.html, not from pixels.
import 'package:astro_mobile/src/about/about_hero.dart';
import 'package:astro_mobile/src/app_version.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/bundled_fonts.dart';
import '../support/page_harness.dart';

const _purposeEn =
    'A precise instrument for time cycles: real planet positions on a zodiac '
    'wheel, and the Gann Square of Nine where every cell is a number, a day or '
    'a 4-hour block.';
const _purposeHe =
    'כלי מדויק למחזורי זמן: מיקומי כוכבים אמיתיים על גלגל המזלות, וריבוע התשע '
    'של גאן שבו כל תא הוא מספר, יום או בלוק של 4 שעות.';
const _date = '2026.12.23';

ZodiannLocalizations _l(String lang) =>
    lookupZodiannLocalizations(Locale(lang));

Future<void> _pump(
  WidgetTester tester,
  double width, {
  String lang = 'en',
  String? buildDate = _date,
  bool light = false,
  double textScale = 1,
}) => pumpAt(
  tester,
  AboutHero(buildDate: buildDate),
  width: width,
  height: 900,
  locale: Locale(lang),
  light: light,
  textScale: textScale,
);

Finder get _logo => find.byType(ZodiannLogo);
Finder _text(String s) => find.text(s);

Rect _rect(WidgetTester tester, Finder f) => tester.getRect(f);

TextStyle _style(WidgetTester tester, Finder f) =>
    tester.widget<Text>(f).style!;

ZodiannSurfaces _surfaces(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(AboutHero)))
        .extension<ZodiannSurfaces>()!;

String _logoAsset(WidgetTester tester) {
  final image = tester.widget<Image>(
    find.descendant(of: _logo, matching: find.byType(Image)),
  );
  var provider = image.image;
  if (provider is ResizeImage) provider = provider.imageProvider;
  return (provider as AssetImage).assetName;
}

void main() {
  // The wrap and width checks measure the real IBM Plex glyphs, as the design
  // screenshot does; without them every glyph is a square.
  setUpAll(loadPlexFonts);

  group('wide (desktop)', () {
    testWidgets('logo, wordmark, version line and purpose, in the kit order', (
      tester,
    ) async {
      await _pump(tester, 1440);
      final l = _l('en');
      final logo = _rect(tester, _logo);
      expect(logo.size, const Size(132, 132));

      final wordmark = _text('Zodiann');
      expect(_style(tester, wordmark).fontSize, 56);
      expect(_style(tester, wordmark).fontWeight, FontWeight.w300);

      // The version and build texts are built from the app's constants, not
      // from literals.
      final version = _text(l.aboutVersion(appVersion));
      final build = _text(l.aboutBuildDate(_date));
      expect(version, findsOneWidget);
      expect(build, findsOneWidget);
      final s = _surfaces(tester);
      expect(_style(tester, version).color, s.text2);
      expect(_style(tester, build).color, s.text3);
      expect(
        tester.getTopLeft(version).dx,
        lessThan(tester.getTopLeft(build).dx),
      );
      expect(tester.getTopLeft(version).dy, tester.getTopLeft(build).dy);
      // 12 between the version and the build (the kit's margin-inline-start).
      expect(
        tester.getTopLeft(build).dx - tester.getRect(version).right,
        closeTo(12, 0.01),
      );

      // Vertical order: wordmark, version line, purpose.
      final purpose = _text(_purposeEn);
      expect(purpose, findsOneWidget);
      expect(
        tester.getRect(wordmark).bottom,
        lessThan(tester.getRect(version).top),
      );
      expect(
        tester.getRect(version).bottom,
        lessThan(tester.getRect(purpose).top),
      );
      // Margins: 8 under the wordmark, 16 above the purpose (kit `.ver`).
      expect(
        tester.getRect(version).top - tester.getRect(wordmark).bottom,
        closeTo(8, 0.01),
      );
      expect(
        tester.getRect(purpose).top - tester.getRect(version).bottom,
        closeTo(16, 0.01),
      );
    });

    testWidgets('the logo sits at the start, 32 from the text', (tester) async {
      await _pump(tester, 1440);
      final logo = _rect(tester, _logo);
      final wordmark = tester.getTopLeft(_text('Zodiann'));
      expect(logo.right + 32, closeTo(wordmark.dx, 0.01));
      // Centred vertically against the text block.
      final block = Rect.fromLTRB(
        wordmark.dx,
        tester.getTopLeft(_text('Zodiann')).dy,
        wordmark.dx,
        tester.getRect(_text(_purposeEn)).bottom,
      );
      expect(logo.center.dy, closeTo(block.center.dy, 1));
    });

    testWidgets('the purpose is 16 / 1.6, two lines, within 62ch', (
      tester,
    ) async {
      await _pump(tester, 1440);
      final purpose = _text(_purposeEn);
      final style = _style(tester, purpose);
      expect(style.fontSize, 16);
      expect(style.height, 1.6);
      // Two lines at 1440, as in the screenshot.
      expect(tester.getSize(purpose).height, closeTo(2 * 16 * 1.6, 1));
      // CSS `62ch`: 62 times the advance of "0" in the purpose's style.
      final zero = TextPainter(
        text: TextSpan(text: '0', style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      expect(tester.getSize(purpose).width, lessThanOrEqualTo(62 * zero.width));
    });

    testWidgets('a tablet width uses the same row', (tester) async {
      await _pump(tester, 834);
      final logo = _rect(tester, _logo);
      final wordmark = tester.getTopLeft(_text('Zodiann'));
      expect(logo.right, lessThan(wordmark.dx));
      expect(_style(tester, _text('Zodiann')).fontSize, 56);
    });

    testWidgets('without a build date the version stands alone', (
      tester,
    ) async {
      await _pump(tester, 1440, buildDate: null);
      expect(find.textContaining('Build'), findsNothing);
      expect(_text(_l('en').aboutVersion(appVersion)), findsOneWidget);
    });

    testWidgets('a wider text scale breaks and does not overflow', (
      tester,
    ) async {
      await _pump(tester, 1440, textScale: 2);
      expect(tester.takeException(), isNull);
      expect(_text(_purposeEn), findsOneWidget);
    });
  });

  group('phone', () {
    testWidgets('the logo is above the text, the wordmark is 40', (
      tester,
    ) async {
      await _pump(tester, 390);
      final logo = _rect(tester, _logo);
      expect(logo.size, const Size(132, 132));
      expect(logo.bottom, lessThan(tester.getTopLeft(_text('Zodiann')).dy));
      // 16 between the logo and the text (kit `.hero` gap).
      expect(
        tester.getTopLeft(_text('Zodiann')).dy - logo.bottom,
        closeTo(16, 0.01),
      );
      // The same start edge.
      expect(tester.getTopLeft(_text('Zodiann')).dx, closeTo(logo.left, 0.01));
      expect(_style(tester, _text('Zodiann')).fontSize, 40);
      expect(_style(tester, _text(_purposeEn)).fontSize, 14);
    });

    testWidgets('at 2x text the version line wraps without overflow', (
      tester,
    ) async {
      await _pump(tester, 390, textScale: 2);
      expect(tester.takeException(), isNull);
      final l = _l('en');
      final version = tester.getRect(_text(l.aboutVersion(appVersion)));
      final build = tester.getRect(_text(l.aboutBuildDate(_date)));
      // The build wrapped onto its own line.
      expect(build.top, greaterThanOrEqualTo(version.bottom));
    });
  });

  group('Hebrew (rtl)', () {
    testWidgets('the logo is at the start (right), copy localized', (
      tester,
    ) async {
      await _pump(tester, 1440, lang: 'he');
      final l = _l('he');
      final logo = _rect(tester, _logo);
      final wordmark = tester.getRect(_text('Zodiann'));
      expect(logo.left, greaterThan(wordmark.right - 1));
      expect(logo.right - wordmark.right, greaterThan(0));
      // The version comes before (to the right of) the build.
      final version = tester.getRect(
        _text(l.aboutVersion('\u2066$appVersion\u2069')),
      );
      final build = tester.getRect(
        _text(l.aboutBuildDate('\u2066$_date\u2069')),
      );
      expect(version.right, greaterThan(build.right));
      expect(l.aboutVersion('1.0.0'), startsWith('גרסה'));
      expect(l.aboutBuildDate(_date), 'בנייה 2026.12.23');
      expect(_text(_purposeHe), findsOneWidget);
    });
  });

  group('themes', () {
    testWidgets('dark uses the on-dark mark', (tester) async {
      await _pump(tester, 1440);
      expect(_logoAsset(tester), contains('on-dark'));
    });

    testWidgets('light uses the on-light mark and does not overflow', (
      tester,
    ) async {
      await _pump(tester, 1440, light: true);
      expect(tester.takeException(), isNull);
      expect(_logoAsset(tester), contains('on-light'));
    });
  });
}
