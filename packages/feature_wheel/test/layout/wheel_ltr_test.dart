// ZOD-L10-005 (L-6, MASTER §13): the wheel drawing is the same in English and
// Hebrew while the panels around it mirror. The canvas is compared through its
// own repaint boundary (`canvasRaster`), never a crop of the page: the page
// puts the Hebrew wheel at another x, and anti-aliasing depends on position.
import 'package:astro_core/astro_core.dart' show Body;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/canvas_raster.dart';
import '../support/fake_port.dart';
import '../support/load_wheel_fonts.dart';
import '../support/screen_harness.dart';

void main() {
  setUpAll(() async {
    await loadWheelTextFonts();
    await loadWheelMediumFonts();
    await loadWheelGlyphFonts();
  });

  void expectHebrew(WidgetTester tester) {
    final context = tester.element(find.byType(WheelCanvas));
    expect(Localizations.localeOf(context).languageCode, 'he');
    expect(Directionality.of(context), TextDirection.rtl);
  }

  Future<List<int>> capture(WidgetTester tester) async {
    await tester.pumpAndSettle();
    return (await canvasRaster(tester)).rgba;
  }

  Future<void> expectSame(
    WidgetTester tester, {
    required double width,
    bool light = false,
    FakePort Function()? port,
    double? pointer,
  }) async {
    Future<List<int>> shot(Locale locale) async {
      await pumpWheelScreen(
        tester,
        size: Size(width, 2400),
        locale: locale,
        light: light,
        port: port?.call(),
      );
      if (pointer != null) {
        screenContainer(tester)
            .read(wheelStateProvider.notifier)
            .setPointerLongitude(pointer);
      }
      return capture(tester);
    }

    final english = await shot(const Locale('en'));
    final hebrew = await shot(const Locale('he'));
    expectHebrew(tester);
    expect(hebrew.length, english.length);
    expect(
      differingPixels(english, hebrew),
      0,
      reason: 'the Hebrew wheel canvas differs from the English one',
    );
  }

  for (final width in [390.0, 834.0, 1440.0]) {
    testWidgets(
      'L-6: the wheel canvas is the same in English and Hebrew '
      'at $width',
      (tester) => expectSame(tester, width: width),
    );
  }

  testWidgets('L-6: the light theme too', (tester) async {
    await expectSame(tester, width: 834, light: true);
  });

  testWidgets('L-6: the pointer away from 0° and a retrograde body too', (
    tester,
  ) async {
    await expectSame(
      tester,
      width: 1440,
      port: () => FakePort(speeds: {Body.mercury: -1}),
      pointer: 312.4,
    );
  });

  testWidgets('L-6: switching the language on screen draws the Hebrew wheel', (
    tester,
  ) async {
    final locale = ValueNotifier(const Locale('en'));
    addTearDown(locale.dispose);
    await pumpWheelScreen(
      tester,
      size: const Size(1440, 2400),
      localeNotifier: locale,
    );
    final english = await capture(tester);
    final canvas = tester.element(find.byType(WheelCanvas));
    locale.value = const Locale('he');
    final hebrew = await capture(tester);
    expectHebrew(tester);
    expect(
      tester.element(find.byType(WheelCanvas)),
      same(canvas),
      reason: 'the canvas must stay mounted: this is a live switch',
    );
    expect(differingPixels(english, hebrew), 0);
  });

  testWidgets('the comparison sees a difference', (tester) async {
    await pumpWheelScreen(tester, size: const Size(1440, 2400));
    final before = await capture(tester);
    screenContainer(tester)
        .read(wheelStateProvider.notifier)
        .setPointerLongitude(1);
    final after = await capture(tester);
    expect(differingPixels(before, after), greaterThan(0));
  });

  testWidgets('the capture does not depend on where the page puts the canvas', (
    tester,
  ) async {
    // The reason for `canvasRaster`: the Hebrew panel order moves the wheel.
    await pumpWheelScreen(tester, size: const Size(1440, 2400));
    final englishAt = tester.getTopLeft(find.byType(WheelCanvas));
    await pumpWheelScreen(
      tester,
      size: const Size(1440, 2400),
      locale: const Locale('he'),
    );
    expect(tester.getTopLeft(find.byType(WheelCanvas)).dx, isNot(englishAt.dx));
  });
}
