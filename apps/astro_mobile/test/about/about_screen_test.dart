// ZOD-ABT-001: the About screen's page frame (kit `.content`, max 1180, the
// gutter and the top inset the Settings screen uses) around the hero, and the
// route that shows it. The Sources and Method sections are later tasks.
import 'package:astro_mobile/src/about/about_hero.dart';
import 'package:astro_mobile/src/about/about_note.dart';
import 'package:astro_mobile/src/about/about_screen.dart';
import 'package:astro_mobile/src/about/build_date.dart';
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/navigation/screen_stub.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

  testWidgets('the Privacy block follows the hero, with the kit text', (
    tester,
  ) async {
    await _pump(tester, 1440);
    final hero = tester.getRect(find.byType(AboutHero));
    final note = tester.getRect(find.byType(AboutNote));
    // The kit's `gap: var(--s5)` between the blocks.
    expect(note.top - hero.bottom, 20);
    expect(note.width, hero.width);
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
    final note = tester.getRect(find.byType(AboutNote));
    expect(note.left, closeTo(16, 0.01));
    expect(note.right, closeTo(390 - 16, 0.01));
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
