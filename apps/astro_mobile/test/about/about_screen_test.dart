// ZOD-ABT-001: the About screen's page frame (kit `.content`, max 1180, the
// gutter and the top inset the Settings screen uses) around the hero, and the
// route that shows it. The Sources and Method panels are ZOD-ABT-002 and 003.
import 'package:astro_mobile/src/about/about_gann_panel.dart';
import 'package:astro_mobile/src/about/about_hero.dart';
import 'package:astro_mobile/src/about/about_licenses_panel.dart';
import 'package:astro_mobile/src/about/about_method_panel.dart';
import 'package:astro_mobile/src/about/about_note.dart';
import 'package:astro_mobile/src/about/about_screen.dart';
import 'package:astro_mobile/src/about/about_sources_panel.dart';
import 'package:astro_mobile/src/about/build_date.dart';
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/navigation/screen_stub.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/bundled_fonts.dart';
import '../support/page_harness.dart';

Future<void> _pump(WidgetTester tester, double width, {String lang = 'en'}) =>
    pumpAt(
      tester,
      const AboutScreen(),
      width: width,
      height: 900,
      locale: Locale(lang),
      scroll: false,
    );

/// The [AboutNote] whose title is [title] (the screen holds two notes).
Finder _note(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(AboutNote));

void main() {
  setUpAll(loadPlexFonts);

  testWidgets('the screen shows the hero with the build date of this build', (
    tester,
  ) async {
    await _pump(tester, 1440);
    final hero = tester.widget<AboutHero>(find.byType(AboutHero));
    expect(hero.buildDate, appBuildDate);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the content is capped at 1180 and centred, below the top bar', (
    tester,
  ) async {
    await _pump(tester, 1440);
    final page = tester.getRect(find.byKey(const ValueKey('about-page')));
    // The page box is the full width; the hero sits inside 1180 less the gutters.
    expect(page.width, 1440);
    final hero = tester.getRect(find.byType(AboutHero));
    expect(hero.width, lessThanOrEqualTo(1180 - 2 * 24));
    expect(hero.center.dx, closeTo(720, 0.01));
  });

  testWidgets('on a phone the gutter is 16', (tester) async {
    await _pump(tester, 390);
    final hero = tester.getRect(find.byType(AboutHero));
    expect(hero.left, closeTo(16, 0.01));
    expect(hero.right, closeTo(390 - 16, 0.01));
  });

  testWidgets(
    'the blocks run hero, sources, Method, Gann method, Not advice, Privacy, licenses, 20 apart',
    (tester) async {
      await _pump(tester, 1440);
      final hero = tester.getRect(find.byType(AboutHero));
      final sources = tester.getRect(find.byType(AboutSourcesPanel));
      final method = tester.getRect(find.byType(AboutMethodPanel));
      final gann = tester.getRect(find.byType(AboutGannPanel));
      final advice = tester.getRect(_note('Not advice'));
      final privacy = tester.getRect(_note('Privacy'));
      final licenses = tester.getRect(find.byType(AboutLicensesPanel));
      // The kit's `gap: var(--s5)` between the blocks.
      expect(sources.top - hero.bottom, 20);
      expect(method.top - sources.bottom, 20);
      expect(gann.top - method.bottom, 20);
      expect(advice.top - gann.bottom, 20);
      expect(gann.width, hero.width);
      expect(method.width, hero.width);
      expect(privacy.top - advice.bottom, 20);
      expect(licenses.top - privacy.bottom, 20);
      expect(licenses.width, hero.width);
      expect(sources.width, hero.width);
      expect(advice.width, hero.width);
      expect(privacy.width, hero.width);
      expect(find.byType(AboutNote), findsNWidgets(2));
      expect(find.byType(AboutSourcesPanel), findsOneWidget);
    },
  );

  testWidgets('the sources panel keeps the 1180 cap and the phone gutter', (
    tester,
  ) async {
    await _pump(tester, 1440);
    final desktop = tester.getRect(find.byType(AboutSourcesPanel));
    expect(desktop.width, lessThanOrEqualTo(1180 - 2 * 24));
    expect(desktop.center.dx, closeTo(720, 0.01));
    await _pump(tester, 390);
    final phone = tester.getRect(find.byType(AboutSourcesPanel));
    expect(phone.left, closeTo(16, 0.01));
    expect(phone.right, closeTo(390 - 16, 0.01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the sources panel shows its Hebrew rows in Hebrew', (
    tester,
  ) async {
    await _pump(tester, 1440, lang: 'he');
    expect(find.text('מקורות החישוב'), findsOneWidget);
    expect(
      find.text('\u2066Swiss Ephemeris\u2069, קובצי \u2066JPL\u2069'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Method panel keeps the 1180 cap and the phone gutter', (
    tester,
  ) async {
    await _pump(tester, 1440);
    final desktop = tester.getRect(find.byType(AboutMethodPanel));
    expect(desktop.width, lessThanOrEqualTo(1180 - 2 * 24));
    expect(desktop.center.dx, closeTo(720, 0.01));
    await _pump(tester, 390);
    final phone = tester.getRect(find.byType(AboutMethodPanel));
    expect(phone.left, closeTo(16, 0.01));
    expect(phone.right, closeTo(390 - 16, 0.01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Method panel shows its Hebrew rows in Hebrew', (
    tester,
  ) async {
    await _pump(tester, 1440, lang: 'he');
    expect(find.text('הגדרות השיטה'), findsOneWidget);
    expect(find.text('נקודת מבט'), findsOneWidget);
    expect(find.text('לפי סימן המהירות מהאפמריס'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Gann panel keeps the 1180 cap and the phone gutter', (
    tester,
  ) async {
    await _pump(tester, 1440);
    final desktop = tester.getRect(find.byType(AboutGannPanel));
    expect(desktop.width, lessThanOrEqualTo(1180 - 2 * 24));
    expect(desktop.center.dx, closeTo(720, 0.01));
    await _pump(tester, 390);
    final phone = tester.getRect(find.byType(AboutGannPanel));
    expect(phone.left, closeTo(16, 0.01));
    expect(phone.right, closeTo(390 - 16, 0.01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Gann panel shows Hebrew prose and the Latin formula', (
    tester,
  ) async {
    await _pump(tester, 1440, lang: 'he');
    expect(find.text('שיטת גאן'), findsOneWidget);
    expect(find.textContaining('1 במרכז'), findsOneWidget);
    expect(find.textContaining('k = \u2308'), findsOneWidget);
    expect(find.text('i mod 2k = 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Not advice notice has the alert icon and the kit text', (
    tester,
  ) async {
    await _pump(tester, 1440);
    expect(
      tester.widget<AboutNote>(_note('Not advice')).icon,
      ZodiannIcons.alert,
    );
    expect(
      tester.widget<AboutNote>(_note('Privacy')).icon,
      ZodiannIcons.shield,
    );
    expect(
      find.text(
        'Zodiann computes positions and geometry. It does not interpret '
        'them, and nothing in the app or its exports is a recommendation to '
        'buy or sell.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Not advice notice in Hebrew, right to left', (tester) async {
    await _pump(tester, 1440, lang: 'he');
    final note = _note('לא ייעוץ');
    expect(note, findsOneWidget);
    expect(Directionality.of(tester.element(note)), TextDirection.rtl);
    expect(
      find.text(
        '\u2066Zodiann\u2069 מחשבת מיקומים וגאומטריה. היא לא מפרשת אותם, ושום דבר '
        'באפליקציה או בקבצים המיוצאים אינו המלצה לקנות או למכור.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('both notes wrap at text scale 2.0 on a phone and a desktop', (
    tester,
  ) async {
    for (final width in [390.0, 1440.0]) {
      await pumpAt(
        tester,
        const AboutScreen(),
        width: width,
        height: 900,
        textScale: 2,
        scroll: false,
      );
      expect(tester.takeException(), isNull, reason: 'width $width');
      expect(find.byType(AboutNote), findsNWidgets(2));
    }
  });

  testWidgets('the Hebrew screen ends with the Hebrew licenses title over '
      'Latin tags', (tester) async {
    await pumpAt(
      tester,
      const AboutScreen(),
      width: 1440,
      height: 900,
      locale: const Locale('he'),
      scroll: false,
    );
    expect(find.text('רישיונות קוד פתוח'), findsOneWidget);
    expect(find.text('Swiss Ephemeris \u00B7 AGPL'), findsOneWidget);
    final licenses = tester.getRect(find.byType(AboutLicensesPanel));
    final privacy = tester.getRect(_note('פרטיות'));
    expect(licenses.top, greaterThan(privacy.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Privacy block keeps the kit text', (tester) async {
    await _pump(tester, 1440);
    expect(find.text('Privacy'), findsOneWidget);
    expect(
      find.text(
        'No account, no network access, no analytics. Settings and saved '
        'squares stay on this device.',
      ),
      findsOneWidget,
    );
    final panel = tester.getRect(find.byKey(const ValueKey('about-page')));
    expect(panel.width, 1440);
  });

  testWidgets('Privacy block on a phone is full width, no overflow', (
    tester,
  ) async {
    await _pump(tester, 390);
    expect(tester.takeException(), isNull);
    for (final title in ['Not advice', 'Privacy']) {
      final note = tester.getRect(_note(title));
      expect(note.left, closeTo(16, 0.01), reason: title);
      expect(note.right, closeTo(390 - 16, 0.01), reason: title);
    }
  });

  testWidgets('Privacy block in Hebrew shows the Hebrew kit text', (
    tester,
  ) async {
    await _pump(tester, 1440, lang: 'he');
    expect(find.text('פרטיות'), findsOneWidget);
    expect(
      find.text(
        'בלי חשבון, בלי גישה לרשת ובלי אנליטיקה. ההגדרות והריבועים השמורים '
        'נשארים במכשיר.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('Hebrew lays out without overflow', (tester) async {
    await _pump(tester, 1440, lang: 'he');
    expect(tester.takeException(), isNull);
    expect(find.byType(AboutHero), findsOneWidget);
  });

  test('the About route builds the About screen, not the stub', () {
    final screen = appScreenFor(AppRoute.about);
    expect(screen, isA<AboutScreen>());
    expect(screen, isNot(isA<ScreenStub>()));
  });
}
