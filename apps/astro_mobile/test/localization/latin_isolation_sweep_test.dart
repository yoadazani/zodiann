// ZOD-L10-006 (L-7, MASTER §13): every Latin run, date and time inside Hebrew
// text on the app's own screens is isolated and drawn in order. The wheel and
// the square screens are swept in their packages
// (test/layout/latin_isolation_sweep_test.dart).
import 'package:astro_mobile/src/about/about_screen.dart';
import 'package:astro_mobile/src/saved/saved_squares_screen.dart';
import 'package:astro_mobile/src/settings/settings_screen.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:feature_square/feature_square.dart' show squareTimeZoneProvider;
import 'package:feature_wheel/feature_wheel.dart' show deviceZoneNameProvider;
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:material_ui/material_ui.dart';

import '../saved/fake_square_store.dart';
import '../support/bundled_fonts.dart';
import '../support/latin_isolation_probe.dart';
import '../support/page_harness.dart';

List<Override> _savedOverrides() => [
  squareStoreProvider.overrideWithValue(
    FakeSquareStore([
      fakeSquare('Gann 2026', mode: SquareMode.numbers, size: 17),
      fakeSquare('ריבוע שלי', mode: SquareMode.dates, day: 2),
      fakeSquare(
        'Gann 2026 ריבוע',
        mode: SquareMode.datetime,
        size: 13,
        day: 21,
      ),
    ]),
  ),
  squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
];

List<Override> _settingsOverrides() => [
  deviceZoneNameProvider.overrideWithValue('Asia/Jerusalem'),
];

/// The text of every laid-out paragraph that holds an isolate mark.
List<String> _marked(WidgetTester tester) {
  final found = <String>[];
  void walk(RenderObject object) {
    if (object is RenderParagraph) {
      final text = object.text.toPlainText(includeSemanticsLabels: false);
      if (RegExp('[\u2066-\u2069]').hasMatch(text)) found.add(text);
    }
    object.visitChildren(walk);
  }

  walk(tester.binding.renderViews.first);
  return found;
}

void main() {
  setUpAll(loadPlexFonts);

  testWidgets('the probe flags an unisolated run and passes an isolated one '
      '(control)', (tester) async {
    Future<LatinIsolationReport> scan(String text) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Align(alignment: Alignment.topLeft, child: Text(text)),
          ),
        ),
      );
      return scanLatinIsolation(tester);
    }

    expect((await scan('שמש (ΔT)')).unisolated, hasLength(1));
    expect((await scan('שמש (\u2066ΔT\u2069)')).unisolated, isEmpty);
    expect((await scan('Swiss Ephemeris (ΔT)')).runs, 0);
    expect((await scan('עוגן 12.8.2026 00:00')).unisolated, hasLength(1));
    expect(
      (await scan('עוגן \u206612.8.2026\u00A000:00\u2069')).unisolated,
      isEmpty,
    );
  });

  Future<LatinIsolationReport> sweep(
    WidgetTester tester,
    Widget screen, {
    required double width,
    List<Override> overrides = const [],
  }) async {
    await pumpAt(
      tester,
      screen,
      width: width,
      height: 2400,
      locale: const Locale('he'),
      scroll: false,
      overrides: overrides,
    );
    await tester.pumpAndSettle();
    return scanLatinIsolation(tester);
  }

  for (final width in [390.0, 1440.0]) {
    testWidgets('L-7: Hebrew saved squares isolate every run ($width wide)', (
      tester,
    ) async {
      final r = await sweep(
        tester,
        const SavedSquaresScreen(),
        width: width,
        overrides: _savedOverrides(),
      );
      expect(r.unisolated, isEmpty);
      expect(r.scrambled, isEmpty);
      expect(r.kinds, containsAll(['word', 'unit']));
    });

    testWidgets('L-7: Hebrew settings isolate every run ($width wide)', (
      tester,
    ) async {
      final r = await sweep(
        tester,
        const SettingsScreen(),
        width: width,
        overrides: _settingsOverrides(),
      );
      expect(r.unisolated, isEmpty);
      expect(r.scrambled, isEmpty);
      expect(r.kinds, containsAll(['word', 'zone']));
    });

    testWidgets('L-7: Hebrew about isolates every run ($width wide)', (
      tester,
    ) async {
      final r = await sweep(tester, const AboutScreen(), width: width);
      expect(r.unisolated, isEmpty);
      expect(r.scrambled, isEmpty);
      expect(r.runs, greaterThanOrEqualTo(8));
      expect(r.kinds, contains('word'));
    });
  }

  testWidgets('English about draws no isolate mark', (tester) async {
    await pumpAt(
      tester,
      const AboutScreen(),
      width: 1440,
      height: 2400,
      scroll: false,
    );
    await tester.pumpAndSettle();
    expect(_marked(tester), isEmpty);
  });

  testWidgets('English saved squares draw only the name isolate', (
    tester,
  ) async {
    await pumpAt(
      tester,
      const SavedSquaresScreen(),
      width: 1440,
      height: 2400,
      scroll: false,
      overrides: _savedOverrides(),
    );
    await tester.pumpAndSettle();
    for (final text in _marked(tester)) {
      expect(
        RegExp('[\u2066\u2067\u2069]').allMatches(text).length,
        RegExp('\u2068').allMatches(text).length,
        reason: text,
      );
      expect(text.contains('\u2066'), isFalse, reason: text);
    }
  });

  testWidgets('English settings draw marks only around the zone', (
    tester,
  ) async {
    await pumpAt(
      tester,
      const SettingsScreen(),
      width: 1440,
      height: 2400,
      scroll: false,
      overrides: _settingsOverrides(),
    );
    await tester.pumpAndSettle();
    for (final text in _marked(tester)) {
      expect(text, contains('Asia/'), reason: text);
    }
  });
}
